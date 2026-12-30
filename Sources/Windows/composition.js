'use strict'
const { stamp, day, delay } = require('./mailbox')
const { invalid, malformed, Problem } = require('./model')
const prompts = require('./prompts.json')

function timeConflict(text, t) {
  const hour = Number(stamp(t).slice(11, 13))
  const periods = { 早上: 5, 上午: 8, 中午: 11, 下午: 13, 傍晚: 16, 晚上: 18, 今晚: 18, 夜里: 20 }
  for (const line of text.split(/[。！？\n]/)) {
    const clause = line.trim()
    const label = clause.replace(/^(我?今天)/, '').slice(0, 2)
    if (!(hour < periods[label])) continue
    if (/打算|准备|要是|或许|希望|可能|计划|如果|想去|明天|昨天|往常|通常|以前|每天|等到|就要|要去|会去|要等|上周|前天/.test(clause)) continue
    if (/了|回来后|回到家后|刚刚|刚从/.test(clause))
      return `现在是${stamp(t)}。‘${clause.slice(0, 45)}’疑似提前叙述今天${label}的经历。明确真实的过去日期、改成计划，或删去并修订后文。`
  }
}

const words = new Intl.Segmenter('zh-CN', { granularity: 'word' })
function shortCue(cue) {
  if (!/^\p{Script=Han}{3,12}$/u.test(cue)) return
  const parts = [...words.segment(cue)]
  if (parts.length === 2 && [...parts[1].segment].length >= 2) return parts[1].segment
}

function onDesk(db, j) {
  if (j.first || j.justOpened == null) return
  const m = db.known(j.justOpened, j.time)
  if (!m || m.opened !== j.time) throw invalid()
  return m
}

function candidates(db, j) {
  const fields = 'SELECT id,time,kind,substr(content,1,3000) content,recalls,lastRecall,source FROM history WHERE time<=?'
  const rows = db.all(fields + " AND kind IN ('对方来信','自己寄出','私稿') ORDER BY id DESC LIMIT 8", j.time)
  rows.push(...db.all(fields + " AND kind='生活' ORDER BY id DESC LIMIT 5", j.time))
  const opened = onDesk(db, j), expanded = new Set()
  for (const cue of j.cues.slice(0, 5)) {
    if (cue) rows.push(...db.all(fields + ' AND instr(content,?)>0 ORDER BY id DESC LIMIT 4', j.time, cue.slice(0, 32)))
    if (expanded.size >= 2 || !opened?.text.includes(cue)) continue
    const word = shortCue(cue)
    if (!word || expanded.has(word)) continue
    expanded.add(word)
    rows.push(...db.all(fields + " AND kind='对方来信' AND source<>? AND instr(content,?)>0 ORDER BY id DESC LIMIT 2",
      j.time, opened.id, word))
  }
  const unique = new Map()
  for (const r of rows) {
    if (r.kind === '对方来信' && !db.known(r.source, j.time)) continue
    unique.set(r.id, [String(r.id), stamp(r.time), r.kind, r.content, String(r.recalls),
      r.lastRecall == null ? '无' : stamp(r.lastRecall), String(r.source ?? '')])
  }
  return [...unique.values()].slice(0, 22)
}

function revise(db, w, change, evidence, time) {
  if (!change?.basis.length || new Set(change.basis).size !== change.basis.length ||
      !change.basis.every(id => evidence.has(id))) return
  const old = change.before.trim(), next = change.after.trim()
  if ([...old].length < 2 || [...next].length < 2 || old === next || [...next].length > 120 ||
      w.relationship.split(old).length !== 2 ||
      [old, next].some(s => /[。！？；!?;\r\n\u2028\u2029]/.test(s.slice(0, -1)))) return
  w.relationship = w.relationship.replace(old, () => next)
  db.record('改观', '依据经历 ' + JSON.stringify(change.basis) + ' 她现在的看法是' + next, time)
  return next
}

async function remember(engine, w, j) {
  const db = engine.db
  const rows = candidates(db, j)
  const memory = await engine.call('memory', {
    ...engine.baseline(w, j.time), 打算: j.motive,
    ...(j.justOpened == null ? {} : { 这次刚拆开的信: '来信编号 ' + j.justOpened }),
    '候选：编号、时间、出处、内容、回忆次数、上次回忆、关联信号': JSON.stringify(rows)
  })
  if (!memory.scene) throw malformed()
  const fragments = [memory.scene]
  const used = new Set(), evidence = new Set()
  db.atomic(() => {
    for (const item of memory.recalled) {
      const row = rows.find(r => r[0] === String(item.id))
      if (!row || !item.impression.trim() || used.has(item.id)) continue
      used.add(item.id)
      if (row[2] === '生活') evidence.add(item.id)
      let fragment = `${row[2]}（${row[1]}）${item.impression}`
      if (row[2] === '对方来信') {
        const m = db.known(Number(row[6]), j.time)
        if (!m) throw invalid()
        evidence.add(item.id)
        if (m.id === j.justOpened) continue
        fragment += ` 来信编号 ${m.id}，邮戳 ${m.stamp}`
        j.references.push(m.id)
        if (item.reread) {
          fragment += ' 主动重读原文：' + m.text
          db.record('重读', item.impression, j.time, m.id)
        }
      }
      fragments.push(fragment)
      db.run('UPDATE history SET recalls=recalls+1,lastRecall=? WHERE id=?', j.time, item.id)
      db.record('想起', `出处 ${item.id} ${item.impression}`, j.time)
    }
    const view = revise(db, w, memory.revision, evidence, j.time)
    if (view) fragments.push('她自己刚有的看法（不能充当对方原话）：' + view)
    w.lastReflection = j.time
    if (memory.impulse) {
      if (!j.motive) j.motive = memory.impulse
      fragments.push('此刻想写：' + memory.impulse)
    }
    if (j.motive) j.context = fragments.join('\n')
    else w.job = null
    db.save(w)
  })
}

// Read only the envelope selected at this event, including on restart or revision.
function includeExchange(db, j, data) {
  const m = onDesk(db, j)
  if (!m) return
  if (!j.references.includes(m.id)) j.references.push(m.id)
  data[`刚刚拆开的来信原文（编号 ${m.id}）`] = m.text
  data.这封来信的时间 = `对方邮戳 ${m.stamp}，换算到日本是 ${stamp(m.sent)}。你在当地时间 ${stamp(j.time)} 拆开。`
  if (j.draft) return
  const prev = db.one('SELECT stamp,sent,text FROM mail WHERE received=1 AND sent<=? ORDER BY sent DESC,id DESC LIMIT 1', j.time)
  if (!prev) return
  data[`自己上一封寄出的信（${prev.stamp}）`] = prev.text
  if (prev.sent >= m.sent) data.邮路交错 = '对方寄出这封信时还没见到你的上一封。'
}

const lastDraft = '上次未寄的稿件（不是事实来源）：'
async function write(engine, w, j, data) {
  const db = engine.db
  if (j.first && j.attempt < 3 && j.motive) data.她想写的缘由 = j.motive
  if (j.attempt === 3) {
    data.换题 = '避开上一稿的题材，改写同一周另一件已经发生的小事，按新题材重新找出写给陌生人的缘由。只能写一次。'
    data['上一题（避开此题材，勿继承文字）'] = j.correction.split(lastDraft).at(-1).slice(0, 160)
  } else if (j.attempt) {
    data.修订要求 = j.correction
    if (j.first && j.attempt === 2) data.简化 = '仅保留一件确定的小事，简短、朴素，避免争议的因果和引语。'
  }
  const draft = await engine.call('write', data, (j.first ? prompts.firstWrite + '\n' : '') + prompts.write +
    (!j.first && j.justOpened != null ? '\n' + prompts.reply : ''))
  if (!['send', 'hold', 'drop'].includes(draft.action) || (j.first && draft.action !== 'send')) throw malformed()
  db.atomic(() => {
    if (draft.action === 'send') j.draft = draft
    else {
      w.job = null
      w.held = draft.action === 'hold' ? j.motive : ''
      if (draft.action === 'hold') db.record('私稿', draft.text, j.time)
    }
    db.save(w)
  })
}

async function review(engine, j, data, t) {
  const db = engine.db
  const { text, sources } = j.draft
  const reject = reason => ({ ok: false, reason })
  const unknown = reject('正文空白或引用了当时不可见的信件。')
  if (!text.trim() || t < j.time) return unknown
  for (const id of sources) {
    if (j.first || !j.references.includes(id)) return unknown
    if (id === j.justOpened) continue
    const m = db.known(id, j.time)
    if (!m) return unknown
    data['核对来信 ' + id] = m.text
  }
  const conflict = timeConflict(text, t)
  if (conflict) return reject(conflict)
  data.待审全文 = text
  data.已核验来源编号 = JSON.stringify(j.references)
  data.寄信人眼下能见的拆信记录 = JSON.stringify(db.all(
    'SELECT id,stamp,opened FROM mail WHERE received=0 AND opened<=? ORDER BY opened DESC LIMIT 8', j.time)
    .map(m => [String(m.id), m.stamp, stamp(m.opened)]))
  data.核对近期真实寄出 = JSON.stringify(db.all(
    'SELECT stamp,text FROM mail WHERE received=1 AND sent<=? ORDER BY sent DESC,id DESC LIMIT 3', j.time)
    .map(m => [m.stamp, m.text]))
  if (!j.first) data['候选出处仅供核查，不代表记得'] = JSON.stringify(candidates(db, j))
  const result = await engine.call('letterReview', data, j.first ? prompts.firstReview : prompts.letterReview)
  const quote = result.motiveQuote?.trim()
  if (j.first && result.ok && (!quote || !text.includes(quote)))
    return reject('正文里没找到可核实的缘由。请顺着这件事说说，怎么想起写给一个不认识的人。')
  if (!j.first && (result.reason === '记忆' || result.memoryQuote)) {
    const line = result.memoryQuote
    const focus = line && text.includes(line) ? '检查「' + line + '」。' : ''
    return reject(focus + '记不清只谈自己，别断定对方没提过。转述对方旧事要在所知中找到对应来信并列入 sources，找不到就删去相关断言及连带后文。')
  }
  return result
}

async function compose(engine, w) {
  const db = engine.db, j = w.job, t = db.now()
  if (!j.first && (t - j.time > 1800 || day(t) !== day(j.time))) {
    w.held = j.motive
    w.job = null
    w.next = Math.min(w.next, t)
    return db.save(w)
  }
  if (j.context == null) {
    if (!j.first) return remember(engine, w, j)
    const week = db.all("SELECT time,content FROM history WHERE kind='生活' AND time<=? ORDER BY id", j.time)
    if (!week.length) throw new Problem('首信暂时无法投递，请检查模型设置。')
    j.context = week.map(r => stamp(r.time) + ' ' + r.content).join('\n')
  }
  const data = {
    初始档案: JSON.stringify(w.person), 初始职业: w.occupation, 此刻: stamp(t), 所知: j.context,
    通信: j.first ? '首信：号码随手填在信封上，正文不用抄号码。不知是否有人收到，完全不认识对方。从所给七天经历取材，注意当前日期。'
      : '相识后，依据当时所知，自己决定写多少。'
  }
  includeExchange(db, j, data)
  if (!j.draft) return write(engine, w, j, data)
  const result = await review(engine, j, data, t)
  if (!result.ok) {
    j.attempt++
    j.correction = result.reason + '\n' + lastDraft + j.draft.text
    j.draft = null
    if (j.first && j.attempt >= 4) {
      w.issue = '首信暂时无法投递，请检查模型设置。'
      w.retry = Number.MAX_VALUE
    } else if (!j.first && j.attempt >= 3) {
      w.job = null
      w.held = j.motive
      w.next = Math.min(w.next, t + 43200)
    }
    return db.save(w)
  }
  const sent = db.now()
  if (sent < j.time) throw invalid()
  if (day(t) !== day(sent) || sent - t > 1800) {
    j.draft = null
    return db.save(w)
  }
  w.job = null
  w.held = ''
  w.failures = 0
  w.firstSent = true
  db.atomic(() => {
    const id = db.insert(j.draft.text, true, sent, j.first ? Math.max(0, w.deadline - sent) : delay())
    db.record('自己寄出', j.draft.text, sent, id)
    db.save(w)
  })
}
module.exports = { compose, timeConflict, candidates }
