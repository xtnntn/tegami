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
  assert.match(requests.at(-2).data.所知, /主动重读原文/)
  assert.equal(requests.at(-1).data['核对来信 2'], '收到之后才可见')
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
