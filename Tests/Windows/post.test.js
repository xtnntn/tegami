'use strict'
const test = require('node:test')
const assert = require('node:assert/strict')
const { mkdtempSync } = require('node:fs')
const { join } = require('node:path')
const { Mailbox, stamp, day, createWorld } = require('../../.build/windows/mailbox')
const { Engine, job } = require('../../.build/windows/engine')
const { settings, generate, decode, payload } = require('../../.build/windows/model')
const { timeConflict, candidates } = require('../../.build/windows/composition')
const prompts = require('../../.build/windows/prompts.json')

const base = 1798192800
const config = settings('DEEPSEEK_API_KEY=offline-fixture')
const profile = { name: '小川', place: '日本石川县', background: '成年女性', voice: '直率' }
const life = { event: '散步', reaction: '想念', state: '在家', relationship: '相识', plan: '',
  planHours: 0, nextHours: 72, reason: '休息', major: false, cause: '', effect: '',
  check: false, open: 0, motive: '', cues: [] }
const yes = { ok: true, reason: '' }
const send = { action: 'send', text: '想找人评评理。', sources: [] }
const sheet = (text, sealed = true) => ({
  key: 'new-' + crypto.randomUUID(), values: ['', '', text, '', '', ''], sealed,
  current: 2, start: 0, end: 0, direction: 'none', scroll: 0
})

function fixture(t, registered = true) {
  let time = base
  const db = new Mailbox(':memory:', () => time)
  t.after(() => db.db.close())
  if (registered) db.save({ ...createWorld(base), person: profile, firstSent: true, cursor: base, next: base + 86400 })
  const requests = [], answers = []
  const engine = new Engine(db, config, async (_, role, prompt, data) => {
    requests.push({ role, prompt, data })
    const result = answers.shift()
    if (result instanceof Error || !result) throw new Error('test network failure')
    return { body: JSON.stringify(result), input: 11, output: 6 }
  })
  return { db, engine, requests, answers, advance: seconds => { time += seconds } }
}

test('Japan midnight, model tasks and isolated provider keys', () => {
  assert.equal(stamp(54000), '1970-01-02 00:00')
  assert.equal(day(53999), '1970-01-01')
  assert.match(prompts.firstWrite, /这一周的哪件小事/)
  assert.ok(prompts.firstReview.startsWith(prompts.letterFacts + '\n'))
  assert.equal(config.url.href, 'https://api.deepseek.com/chat/completions')
  for (const url of ['http://api.deepseek.com', 'https://api.deepseek.com.other.test',
    'https://api.deepseek.com@other.test', 'https://api.deepseek.com/?q=1', 'bad'])
    assert.equal(settings('DEEPSEEK_API_KEY=test\nBASE_URL=' + url).key, '')
  const s = settings('\uFEFFBASE_URL=https://subrouter.ai/v1/\r\nSUBROUTER_API_KEY="local"\r\nAPI_MODE=responses\nMODEL_WRITE=custom')
  assert.equal(s.url.href, 'https://subrouter.ai/v1/responses')
  assert.equal(s.key, 'local')
  assert.equal(payload(s, 'write', '', {}).model, 'custom')
  assert.equal(payload(s, 'write', '', {}).store, false)
  assert.equal(payload(config, 'profile', '', {}).thinking.type, 'disabled')
  assert.equal(payload(config, 'life', '', {}).reasoning_effort, 'low')
})

test('both HTTP response formats, token accounting and redirect refusal', async t => {
  const packets = [
    { choices: [{ message: { content: '```json\n{}\n```' } }], usage: { prompt_tokens: 5, completion_tokens: 2 } },
    { output: [{ content: [{ text: '{}' }] }], usage: { input_tokens: 5, output_tokens: 2 } }
  ]
  t.mock.method(global, 'fetch', async (url, init) => {
    assert.equal(init.redirect, 'error')
    assert.equal(init.headers.Authorization, 'Bearer offline-fixture')
    return Response.json(packets.shift())
  })
  for (let i = 0; i < 2; i++)
    assert.deepEqual(await generate(config, 'life', 'task', {}, new AbortController().signal), { body: '{}', input: 5, output: 2 })
  assert.throws(() => decode('life', { ...life, nextHours: '24' }))
  assert.throws(() => decode('review', { ok: 'false', reason: '' }))
  assert.deepEqual(decode('write', { ...send, sources: ['3'] }).sources, [3])
})

test('registration through first delivery, review and explicit opening', async t => {
  const { db, engine, requests, answers, advance } = fixture(t, false)
  assert.throws(() => db.message({ op: 'start' }, settings('')))
  const page = db.message({ op: 'start' }, config)
  assert.match(page.address, /^\d{6}$/)
  assert.throws(() => db.message({ op: 'start' }, config))
  assert.throws(() => db.saveDraft(sheet('不能提前写'), base))
  answers.push(profile, life, life, { ...life, motive: '好奇' }, yes, send, { ...yes, motiveQuote: '评评理' })
  for (let i = 0; i < 6; i++) assert.ok(await engine.step())
  assert.deepEqual(requests.map(r => r.role), ['profile', 'life', 'life', 'life', 'event_review', 'write', 'letter_review'])
  assert.equal(requests.at(-1).data.她想写的缘由, undefined)
  const mail = db.one('SELECT * FROM mail')
  assert.ok(mail.due - base >= 7200 && mail.due - base <= 18000)
  assert.equal(db.snapshot(config).letters.length, 0)
  assert.equal(db.snapshot(config).tokens, 119)
  db.message({ op: 'read', id: mail.id }, config)
  advance(mail.due - base)
  assert.equal(db.overview().unread, 1)
  assert.equal(db.snapshot(config).letters[0].text, '')
  assert.ok(!JSON.stringify(db.overview()).includes(send.text))
  assert.equal(db.message({ op: 'read', id: mail.id }, config).letters[0].text, send.text)
  assert.ok(db.overview().canWrite)
})

test('draft survives database close, atomic posting and duplicate prevention', () => {
  const path = join(mkdtempSync('.build/post-'), 'post.sqlite')
  const draft = sheet('一\n\n二', false)
  let db = new Mailbox(path)
  db.insert('来信', true, base - 3600, 15)
  db.message({ op: 'read', id: 1 }, config)
  db.saveDraft(draft, base)
  db.db.close()
  db = new Mailbox(path)
  assert.deepEqual(db.snapshot(config).drafts[0], draft)
  assert.throws(() => db.post(draft.key, base))
  db.saveDraft({ ...draft, sealed: true }, base)
  db.db.exec("CREATE TRIGGER stop BEFORE DELETE ON drafts BEGIN SELECT RAISE(ABORT,'test'); END")
  assert.throws(() => db.post(draft.key, base))
  assert.equal(db.overview().drafts, 1)
  assert.equal(db.all('SELECT * FROM mail_layout').length, 0)
  assert.equal(db.all('SELECT * FROM mail').length, 1)
  db.db.exec('DROP TRIGGER stop')
  db.post(draft.key, base)
  assert.throws(() => db.post(draft.key, base))
  const sent = db.snapshot(config).letters[0]
  assert.equal(sent.text, '一\n\n二')
  assert.deepEqual(sent.lines, [0, 0, 3, 0, 0, 0])
  assert.equal(sent.stamp, stamp(base, false))
  db.db.close()
})

test('same-direction order, transit and delivery without an API call', t => {
  const { db, advance } = fixture(t)
  db.insert('先', false, base, 10000)
  db.insert('后', false, base + 1, 3600)
  assert.equal(db.one('SELECT count(DISTINCT due) n FROM mail').n, 1)
  assert.equal(db.snapshot(config).letters[0].status, '已寄出')
  advance(301)
  assert.equal(db.snapshot(config).letters[0].status, '运输中')
  advance(9699)
  assert.equal(db.snapshot(config).letters[0].status, '已送达')
  assert.equal(db.snapshot(config).used, 0)
})

test('envelope-only choice, durable read, retry, memory and reviewed reply', async t => {
  const { db, engine, requests, answers, advance } = fixture(t)
  db.insert('原信', true, base - 10000, 100)
  db.message({ op: 'read', id: 1 }, config)
  db.saveDraft(sheet('私密草稿'), base)
  db.insert('收到之后才可见', false, base, 3600)
  db.insert('尚在路上', false, base, 9000)
  advance(4200)
  answers.push({ open: 2, reason: '在家', laterHours: 0 }, new Error())
  assert.ok(await engine.step())
  assert.doesNotMatch(JSON.stringify(requests[0].data), /才可见|尚在路上|私密草稿/)
  assert.equal(db.known(2, db.now()).text, '收到之后才可见')
  assert.equal(await engine.step(), false)
  assert.equal(db.world().fresh, 2)
  advance(30)
  answers.push(life, yes, { recalled: [{ id: 1, impression: '来信', reread: true }], scene: '收工', impulse: '回信' },
    { ...send, sources: [2] }, yes)
  for (let i = 0; i < 4; i++) assert.ok(await engine.step())
  assert.match(requests[2].data.刚拆开的信, /才可见/)
  assert.doesNotMatch(requests.at(-2).data.所知, /主动重读原文/)
  assert.match(requests.at(-2).prompt, /刚拆的信就在手边/)
  for (const request of requests.slice(-2))
    assert.equal(request.data['刚刚拆开的来信原文（编号 2）'], '收到之后才可见')
  assert.equal(db.one("SELECT count(*) n FROM history WHERE kind IN ('重读','想起')").n, 0)
  assert.doesNotMatch(JSON.stringify(requests), /尚在路上|私密草稿/)
  assert.equal(db.all("SELECT * FROM history WHERE kind='对方来信'").length, 1)
  assert.equal(db.all('SELECT * FROM mail WHERE received=1').length, 2)
  assert.equal(db.snapshot(config).missing, 1)
})

test('future history and unopened letters cannot be recalled or cited', async t => {
  const { db, engine, requests } = fixture(t)
  db.insert('未拆', false, base, 3600)
  db.record('对方来信', '未拆', base, 1)
  db.record('生活', '未来', base + 1)
  const j = { ...job(base, false), context: '散步', draft: { ...send, sources: [1] }, references: [1] }
  assert.deepEqual(candidates(db, j), [])
  db.save({ ...db.world(), job: j })
  assert.ok(await engine.step())
  assert.equal(requests.length, 0)
  assert.equal(db.world().job.attempt, 1)
  assert.match(timeConflict('傍晚关了店。', 1798345050), /提前/)
  assert.equal(timeConflict('昨天傍晚关了店。今晚打算再去。', 1798345050), undefined)
})

test('longer names can recover the correction, but guesses and sealed mail cannot', async t => {
  const { db } = fixture(t)
  function open(text, when) {
    const id = db.insert(text, false, when - 200, 100)
    db.run('UPDATE mail SET opened=? WHERE id=?', when, id)
    db.record('对方来信', text, when, id)
    return id
  }
  open('词典上的留言。', base - 6000)
  open('那本词典放回去了。', base - 5000)
  for (let i = 0; i < 8; i++) open('换个话题。', base - 4000 + i)
  db.insert('词典的另一件事', false, base - 300, 100)
  const current = open('那本旧词典，我和你说过吗？', base)
  const find = (cue, id) => candidates(db, job(base, false, '', [cue], id)).map(r => r[6])
  assert.deepEqual(find('旧词典', current).slice(8), ['2', '1'])
  assert.equal(find('新词典', current).length, 8)
  assert.equal(find('旧词典').length, 8)
  assert.throws(() => find('旧词典', 1))
  assert.throws(() => find('旧词典', 11))
})

test('review uses cited old originals, and cannot feed forgotten text into the revision', async t => {
  const { db, engine, requests, answers } = fixture(t)
  db.record('生活', JSON.stringify({ 经过: '一次散步。' }), base - 500)
  db.insert('我把词典放回去了。扉页画着小鹿。', false, base - 500, 100)
  db.run('UPDATE mail SET opened=? WHERE id=1', base - 300)
  db.record('对方来信', db.known(1, base).text, base - 300, 1)
  db.insert('我后来提过这本书吗？', false, base - 200, 100)
  db.run('UPDATE mail SET opened=? WHERE id=2', base)
  db.record('对方来信', db.known(2, base).text, base, 2)
  db.insert('上封寄出的信', true, base - 150, 300)
  db.record('私稿', '不能当成寄件。', base - 100)
  db.save({ ...db.world(), job: job(base, false, '回信', [], 2) })
  answers.push({ scene: '正在家里', recalled: [{ id: 2, impression: '词典放回去了。', reread: false }] },
    { ...send, text: '你没提过吧？', sources: [2] },
    { ok: false, reason: '不该透露小鹿', memoryQuote: '小鹿' },
    { ...send, text: '说过呀，你说放回去了。', sources: [1] }, yes)
  for (let i = 0; i < 5; i++) assert.ok(await engine.step())
  for (const { data } of requests.filter(r => r.role === 'write')) {
    assert.equal(data['刚刚拆开的来信原文（编号 2）'], '我后来提过这本书吗？')
    assert.equal(data['自己上一封寄出的信（' + stamp(base - 150) + '）'], '上封寄出的信')
    assert.ok(data.邮路交错)
    assert.doesNotMatch(JSON.stringify(data), /小鹿|不能当成寄件/)
  }
  assert.equal(requests[2].data['核对来信 1'], undefined)
  assert.match(requests[3].data.修订要求, /记不清/)
  assert.equal(requests[4].data['核对来信 1'], db.known(1, base).text)
  assert.equal(db.one('SELECT text FROM mail WHERE id=4').text, '说过呀，你说放回去了。')
  assert.equal(db.one("SELECT count(*) n FROM history WHERE kind='重读'").n, 0)
})

test('only a supported local change persists on a silent evening', async t => {
  const { db, engine, requests, answers, advance } = fixture(t)
  const before = '我觉得换工作对小满很轻松。', after = '其实我拿不准小满的心情。'
  const other = '也聊咖啡。'
  db.record('生活', JSON.stringify({ 经过: '妹妹说我想得开。' }), base)
  db.record('私稿', '我猜她很开心。', base)
  db.record('生活', JSON.stringify({ 经过: '这件事没有想起。' }), base)
  const recalled = [1, 2].map(id => ({ id, impression: '我说得很轻松。', reread: false }))
  const setup = (edit = {}) => {
    db.save({ ...db.world(), relationship: before + other, job: job(base, false) })
    answers.push({ scene: '熄灯', impulse: '', recalled, revision: { before, after, basis: [1], ...edit } })
  }
  for (const edit of [{ basis: [] }, { basis: [2] }, { basis: [1, 3] }, { basis: 'bad' },
    { basis: [1, 1] }, { after: '想'.repeat(121) }, { before: '没写过的' }, { before: before + other },
    { after: ' ' }, { after: '新话题。新承诺。' }]) {
    setup(edit)
    assert.ok(await engine.step())
    assert.equal(db.world().relationship, before + other)
  }
  setup()
  const oldRows = db.all('SELECT id, recalls, lastRecall FROM history')
  db.db.exec("CREATE TRIGGER stopChange BEFORE INSERT ON history WHEN NEW.kind='改观' BEGIN SELECT RAISE(ABORT,'test'); END")
  await assert.rejects(engine.step(), /test/)
  assert.deepEqual(db.all('SELECT id, recalls, lastRecall FROM history'), oldRows)
  assert.equal(db.world().relationship, before + other)
  db.db.exec('DROP TRIGGER stopChange')
  setup()
  assert.ok(await engine.step())
  assert.equal(db.world().relationship, after + other)
  assert.equal(db.world().job, null)
  assert.equal(db.one("SELECT count(*) n FROM history WHERE kind='改观'").n, 1)
  assert.equal(db.one("SELECT count(*) n FROM history WHERE kind='私稿'").n, 1)
  assert.equal(db.one('SELECT count(*) n FROM mail').n, 0)
  for (let i = 1; i <= 5; i++) db.record('生活', JSON.stringify({ 经过: '晾衣服。' }), base + i * 3600)
  advance(86400)
  answers.push(life)
  assert.ok(await engine.step())
  assert.equal(requests.at(-1).data.关系, after + other)
  assert.doesNotMatch(requests.at(-1).data.近期亲历, /妹妹/)
})

test('a revision can inform an immediate reply but is never a source of reader speech', async t => {
  const { db, engine, answers } = fixture(t)
  const before = '我羡慕小满的洒脱。', after = '其实我只知道小满写得很轻松。'
  db.record('生活', JSON.stringify({ 经过: '妹妹说我想得开。' }), base)
  db.save({ ...db.world(), relationship: before, job: job(base, false, '回信') })
  answers.push({ scene: '在家', recalled: [{ id: 1, impression: '妹妹的消息', reread: false }],
    revision: { before, after, basis: [1] } })
  assert.ok(await engine.step())
  assert.equal(db.world().relationship, after)
  assert.ok(db.world().job.context.includes('她自己刚有的看法（不能充当对方原话）：' + after))
  assert.deepEqual(db.world().job.references, [])
})

test('budget includes failures and blocks requests across restarts', async t => {
  const { db, engine, requests, answers, advance } = fixture(t, false)
  db.save(createWorld(base))
  engine.settings = settings('DEEPSEEK_API_KEY=test\nDAILY_CALLS=1')
  answers.push({ ...profile, place: '中国' })
  assert.equal(await engine.step(), false)
  assert.ok(!db.world().person)
  advance(30)
  const next = new Engine(db, engine.settings, engine.api)
  assert.equal(await next.step(), false)
  assert.match(db.world().issue, /上限/)
  assert.equal(requests.length, 1)
  assert.equal(db.world().retry, db.now() + 900)
})

test('four unverified first-letter motives suspend retry', async t => {
  const { db, engine, answers } = fixture(t)
  db.save({ ...db.world(), firstSent: false, job: { ...job(base, true), context: '过去一周' } })
  for (let i = 0; i < 4; i++) {
    answers.push(send, { ...yes, motiveQuote: '不存在' })
    assert.ok(await engine.step())
    assert.ok(await engine.step())
  }
  db.message({ op: 'retry' }, config)
  assert.equal(await engine.step(), false)
  assert.equal(db.world().job.attempt, 4)
  assert.equal(db.all('SELECT * FROM mail').length, 0)
})
