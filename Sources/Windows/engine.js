'use strict'
const { stamp, day } = require('./mailbox')
const { Problem, missingKey, malformed, invalid, generate, decode } = require('./model')
const { compose } = require('./composition')
const prompts = require('./prompts.json')

function job(time, first, motive = '', cues = [], justOpened) {
  return { time, first, motive, cues, justOpened, references: [], attempt: 0, correction: '' }
}

class Engine {
  constructor(db, settings, api = generate) {
    this.db = db
    this.settings = settings
    this.api = api
    this.controller = new AbortController()
    this.busy = false
  }

  async call(task, data, prompt = prompts[task]) {
    const db = this.db
    const s = this.settings
    const signal = this.controller.signal
    signal.throwIfAborted()
    if (!s.key) throw missingKey()
    const role = { choose: 'life', eventReview: 'event_review', letterReview: 'letter_review' }[task] || task
    const t = db.now(), today = day(t)
    if (db.one('SELECT count(*) n FROM calls WHERE day=?', today).n >= s.limit)
      throw new Problem('已达本日调用上限，明天自动继续。', 900)
    const id = db.run('INSERT INTO calls(time,day,task,model,result) VALUES(?,?,?,?,?)',
      t, today, role, s.model(role), 'started').lastInsertRowid
    try {
      const answer = await this.api(s, role, prompts.setting + '\n' + prompt, data, signal)
      signal.throwIfAborted()
      db.run('UPDATE calls SET input=?,output=?,result=? WHERE id=?', answer.input, answer.output, 'ok', id)
      let value
      try { value = JSON.parse(answer.body) } catch { throw malformed() }
      return decode(task.endsWith('Review') ? 'review' : task, value)
    } catch (error) {
      signal.throwIfAborted()
      if (error.code === 'ERR_SQLITE_ERROR') throw error
      const problem = error instanceof Problem ? error : new Problem('暂时无法连接模型服务，稍后自动重试。')
      db.run('UPDATE calls SET result=? WHERE id=?', problem.message, id)
      throw problem
    }
  }

  async step() {
    const db = this.db
    if (this.busy) return false
    const w = db.world()
    if (!w || w.retry > db.now()) return false
    this.busy = true
    try {
      w.issue = ''
      w.retry = 0
      if (!w.person) {
        const p = await this.call('profile', { 职业: w.occupation, 日期: stamp(w.cursor) })
        if (!p.place.startsWith('日本') || !p.name || !p.voice || !p.background || p.background.includes('公交车司机'))
          throw malformed()
        w.person = p
      } else if (w.job) {
        await compose(this, w)
        return true
      } else if (w.cursor >= w.registration && !w.firstSent) {
        w.job = job(w.registration, true)
      } else {
        const t = this.target(w)
        if (t > db.now()) return false
        await this.live(w, t)
        return true
      }
      w.failures = 0
      db.save(w)
      return true
    } catch (error) {
      if (!(error instanceof Problem) || this.controller.signal.aborted) throw error
      // Resume from the last committed stage, including an envelope already opened.
      const saved = db.world()
      saved.failures++
      saved.issue = error.message
      saved.retry = db.now() + (error.retryAfter ?? Math.min(3600, 30 * 2 ** (saved.failures - 1)))
      db.save(saved)
      return false
    } finally {
      this.busy = false
    }
  }

  target(w) {
    if (w.pendingTime != null) return w.pendingTime
    if (w.cursor < w.registration) return Math.min(w.next, w.registration)
    const arrival = this.db.one('SELECT min(due) t FROM mail WHERE received=0 AND opened IS NULL AND due>?', w.cursor).t
    return Math.max(w.cursor, Math.min(w.next, w.planAt ?? Infinity, w.checkAt ?? Infinity, (arrival ?? Infinity) + 600))
  }

  baseline(w, t) {
    const events = this.db.all("SELECT time,content FROM history WHERE kind='生活' AND time<=? ORDER BY id DESC LIMIT 3", t)
    return {
      初始档案: JSON.stringify(w.person), 初始职业: w.occupation, 上次: stamp(w.cursor), 截止: stamp(t),
      近况: w.state, 关系: w.relationship, 计划: w.plan, 此次安排: w.reason, 计划时间: w.planAt ? stamp(w.planAt) : '无',
      近期亲历: events.reverse().map(r => stamp(r.time) + ' ' + JSON.parse(r.content).经过).join('\n')
    }
  }

  async live(w, t) {
    const db = this.db
    const before = w.cursor < w.registration
    const envelopes = db.all('SELECT id,stamp FROM mail WHERE received=0 AND due<=? AND opened IS NULL ORDER BY id', t)
    const data = this.baseline(w, t)
    data.阶段 = before ? (t === w.registration ? '相识前七天末，产生首信动机' : '相识前，不通信') : '正常生活'
    if (before && t === w.registration) data.首信动机 = prompts.firstMotive + '把具体缘由填入 motive，不代写信件。'
    let pick = w.pendingChoice
    if (!pick && envelopes.length && !w.fresh && !before && (w.checkAt ?? 0) <= t) {
      pick = await this.call('choose', {
        她: JSON.stringify(w.person), 当前: stamp(t), 生活: w.state, 关系: w.relationship, 安排: w.plan,
        可选编号及邮戳: JSON.stringify(envelopes.map(m => [String(m.id), m.stamp]))
      })
      if (pick.open && !envelopes.some(m => m.id === pick.open)) throw malformed()
      w.pendingTime = t
      w.pendingChoice = pick
      if (pick.open) {
        w.fresh = pick.open
        w.checkAt = envelopes.length > 1 ? t + 120 : null
        // Commit the choice before allowing any model task to see the body.
        db.atomic(() => {
          db.run('UPDATE mail SET opened=? WHERE id=? AND received=0 AND due<=? AND opened IS NULL', t, pick.open, t)
          const m = db.known(pick.open, t)
          if (!m) throw invalid()
          db.record('对方来信', m.text, t, m.id)
          db.save(w)
        })
        return
      }
      db.save(w)
    }
    if (pick) data.此刻的动作 = JSON.stringify(pick)
    data.未寄的心事 = w.held
    data['已拆信的记录：编号、拆阅当地时间'] = JSON.stringify(db.all(
      'SELECT id,opened FROM mail WHERE received=0 AND opened<=? ORDER BY opened DESC LIMIT 4', t)
      .map(m => [String(m.id), stamp(m.opened)]))
    data.最近实际寄出邮戳 = db.one('SELECT stamp FROM mail WHERE received=1 AND sent<=? ORDER BY id DESC LIMIT 1', t)?.stamp ?? '尚无'
    if (w.fresh) {
      const m = db.known(w.fresh, t)
      if (!m) throw invalid()
      data.刚拆开的信 = `编号 ${m.id} ${m.stamp}\n${m.text}`
    }
    if (w.rejected != null) data.前次被否决的理由 = w.rejected + '。重新推演一次，可平静度过。'
    const d = w.pendingDay ?? await this.call('life', data)
    d.open = w.fresh ?? 0
    if (d.open) d.check = true
    let verdict = { ok: false, reason: '拆阅编号、时序、近况或重大变化依据不成立' }
    if ((!d.open || !before) && d.state && (!d.major || (d.cause && d.effect))) {
      const risk = d.major || /失业|离职|辞职|升职|晋升|关停|倒闭|去世|重病|搬家|结婚|分手|裁员|转职|辞退|车祸|破产/.test(d.event + d.state)
      if (risk || d.open || t === w.registration || /已寄|投递|寄出|写好|封好|拆开|读了信/.test(d.event + d.reaction)) {
        w.pendingTime = t
        w.pendingDay = d
        db.save(w)
        verdict = await this.call('eventReview', { ...data, 候选: JSON.stringify(d) })
      } else verdict.ok = true
    }
    w.pendingDay = w.pendingTime = null
    w.failures = 0
    if (!verdict.ok) {
      if (w.rejected == null) {
        w.rejected = verdict.reason
        w.pendingTime = t
      } else {
        w.rejected = w.pendingChoice = w.checkAt = w.fresh = null
        w.cursor = t
        w.next = t + 21600
        if (w.planAt != null && w.planAt <= t) w.planAt = w.next
        w.reason = '上次无已确认的新进展，按原安排继续'
      }
      db.save(w)
      return
    }
    w.rejected = w.pendingChoice = null
    if ((w.checkAt ?? 0) <= t || !envelopes.length) w.checkAt = null
    if (pick?.open === 0) w.checkAt = t + Math.min(72, Math.max(1, pick.laterHours > 0 ? pick.laterHours : d.nextHours)) * 3600
    else if (w.fresh && envelopes.length) w.checkAt = t + 120
    w.cursor = t
    for (const k of ['state', 'relationship', 'plan', 'reason']) w[k] = d[k]
    w.planAt = d.planHours > 0 && d.plan ? t + Math.max(0.25, d.planHours) * 3600 : null
    const hours = Math.min(72, Math.max(before ? 12 : 1, d.nextHours > 0 ? d.nextHours : 24))
    w.next = Math.min(t + hours * 3600, w.planAt ?? Infinity, t < w.registration ? w.registration : Infinity)
    const read = w.fresh
    w.fresh = null
    const association = read || (d.cues.length && t - (w.lastReflection ?? 0) > 86400)
    if (before && t === w.registration) {
      w.job = job(t, true, d.motive, d.cues)
    } else if (!before && (d.motive || association)) {
      if (db.now() - t > 1800) {
        if (d.motive) w.held = d.motive
        w.next = Math.min(w.next, db.now())
      } else w.job = job(t, false, d.motive, d.cues, read)
    }
    db.atomic(() => {
      db.record('生活', JSON.stringify({ 经过: d.event, 反应: d.reaction, 后果: d.effect, 计划: d.plan }), t, read)
      db.save(w)
    })
  }
}
module.exports = { Engine, job }
