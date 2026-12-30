'use strict'
const { DatabaseSync } = require('node:sqlite')
const { randomInt } = require('node:crypto')
const { invalid, missingKey } = require('./model')

function stamp(t, received = true) {
  const offset = received ? 540 : -new Date(t * 1000).getTimezoneOffset()
  return new Date((t + offset * 60) * 1000).toISOString().slice(0, 16).replace('T', ' ')
}
const day = t => stamp(t).slice(0, 10)
const delay = () => randomInt(3600, 10801)
const status = (m, t) => t >= m.due ? '已送达' : t < m.sent + 300 ? '已寄出' : '运输中'
const jobs = ['图书馆员', '图书馆员', '自然插画师', '地方杂志编辑', '地方杂志编辑', '花店店员',
  '修复师', '陶器学徒', '小学教师', '咖啡馆店员', '舞台服装助理', '园艺师', '印刷工', '书店店员',
  '博物馆讲解员', '小旅馆前台']

function createWorld(t) {
  return {
    address: String(randomInt(100000, 1000000)), registration: t, deadline: t + randomInt(7200, 18001),
    occupation: jobs[randomInt(jobs.length)], cursor: t - 7 * 86400, next: t - 5 * 86400,
    state: '', relationship: '', plan: '', reason: '', held: '', firstSent: false,
    failures: 0, retry: 0, issue: ''
  }
}

class Mailbox {
  constructor(file, now = () => Date.now() / 1000) {
    this.now = now
    this.db = new DatabaseSync(file)
    // Keep the table and JSON formats aligned with Sources/Post/Store.swift.
    this.db.exec(`
      PRAGMA busy_timeout=1500;
      PRAGMA journal_mode=WAL;
      PRAGMA synchronous=FULL;
      CREATE TABLE IF NOT EXISTS state (id INTEGER PRIMARY KEY, value TEXT NOT NULL);
      CREATE TABLE IF NOT EXISTS drafts (key TEXT PRIMARY KEY, value TEXT NOT NULL, updated REAL);
      CREATE TABLE IF NOT EXISTS mail (
        id INTEGER PRIMARY KEY, received INTEGER NOT NULL, stamp TEXT NOT NULL,
        sent REAL NOT NULL, due REAL NOT NULL CHECK(due>=sent), opened REAL CHECK(opened>=due),
        text TEXT NOT NULL, reply INTEGER REFERENCES mail(id));
      CREATE INDEX IF NOT EXISTS transit ON mail(received,due);
      CREATE TABLE IF NOT EXISTS mail_layout (id INTEGER PRIMARY KEY REFERENCES mail(id), lines TEXT NOT NULL);
      CREATE TABLE IF NOT EXISTS history (
        id INTEGER PRIMARY KEY, time REAL NOT NULL, kind TEXT NOT NULL, content TEXT NOT NULL,
        recalls INTEGER DEFAULT 0, lastRecall REAL, source INTEGER REFERENCES mail(id));
      CREATE INDEX IF NOT EXISTS timeline ON history(time);
      CREATE TABLE IF NOT EXISTS calls (
        id INTEGER PRIMARY KEY, time REAL, day TEXT, task TEXT, model TEXT, input INTEGER, output INTEGER, result TEXT);
      CREATE INDEX IF NOT EXISTS daily ON calls(day);
    `)
  }
  run(sql, ...params) { return this.db.prepare(sql).run(...params) }
  all(sql, ...params) { return this.db.prepare(sql).all(...params) }
  one(sql, ...params) { return this.db.prepare(sql).get(...params) }
  atomic(fn) {
    this.db.exec('BEGIN IMMEDIATE')
    try {
      fn()
      this.db.exec('COMMIT')
    } catch (error) {
      this.db.exec('ROLLBACK')
      throw error
    }
  }
  world() {
    const row = this.one('SELECT value FROM state WHERE id=1')
    return row && JSON.parse(row.value)
  }
  save(w) {
    this.run('INSERT OR REPLACE INTO state VALUES(1,?)', JSON.stringify(w))
  }
  record(kind, text, time, source = null) {
    this.run('INSERT INTO history(time,kind,content,source) VALUES(?,?,?,?)', time, kind, text, source)
  }
  known(id, t) {
    return this.one('SELECT * FROM mail WHERE id=? AND received=0 AND opened<=? AND due<=? AND sent<=?', id, t, t, t)
  }
  insert(text, received, t, travel, reply = null) {
    const dir = Number(received)
    const last = this.one('SELECT MAX(due) due FROM mail WHERE received=?', dir)
    return this.run('INSERT INTO mail(received,stamp,sent,due,text,reply) VALUES(?,?,?,?,?,?)',
      dir, stamp(t, received), t, Math.max(t + travel, last.due ?? t), text, reply).lastInsertRowid
  }
  saveDraft(d, t) {
    if (!Array.isArray(d?.values) || d.values.length !== 6 || !d.values.every(v => typeof v === 'string') ||
      typeof d.key !== 'string' || typeof d.sealed !== 'boolean' || !Number.isInteger(d.current) ||
      d.current < 0 || d.current > 5 || ![d.start, d.end].every(Number.isSafeInteger) ||
      !['none', 'forward', 'backward'].includes(d.direction) || !Number.isFinite(d.scroll)) throw invalid()
    if (/^reply[1-9]\d*$/.test(d.key)) {
      if (!this.one('SELECT 1 FROM mail WHERE id=? AND received=1 AND opened IS NOT NULL', d.key.slice(5))) throw invalid()
    } else if (!/^new-[\da-f]{8}-(?:[\da-f]{4}-){3}[\da-f]{12}$/i.test(d.key) ||
      !this.one('SELECT 1 FROM mail WHERE received=1 AND opened IS NOT NULL LIMIT 1')) throw invalid()
    if (!d.values.some(v => v.trim())) return this.run('DELETE FROM drafts WHERE key=?', d.key)
    this.run('INSERT OR REPLACE INTO drafts VALUES(?,?,?)', d.key, JSON.stringify(d), t)
  }
  post(key, t) {
    this.atomic(() => {
      const row = this.one('SELECT value FROM drafts WHERE key=?', key)
      const d = row && JSON.parse(row.value)
      if (!d?.sealed || !d.values.some(v => v.trim())) throw invalid()
      const id = this.insert(d.values.filter(Boolean).join('\n'), false, t, delay(),
        key.startsWith('reply') ? Number(key.slice(5)) : null)
      const lines = d.values.map(v => v ? v.split('\n').length : 0)
      this.run('INSERT INTO mail_layout VALUES(?,?)', id, JSON.stringify(lines))
      this.run('DELETE FROM drafts WHERE key=?', key)
    })
  }
  overview() {
    const t = this.now()
    const { unread, opened } = this.one(`SELECT count(*)-count(opened) unread, count(opened) opened
      FROM mail WHERE received=1 AND due<=?`, t)
    const incoming = this.one(`SELECT stamp FROM mail WHERE received=1 AND due<=?
      ORDER BY opened IS NULL DESC, due DESC, id DESC LIMIT 1`, t)
    const sent = this.one('SELECT stamp,sent,due FROM mail WHERE received=0 AND sent<=? ORDER BY sent DESC,id DESC LIMIT 1', t)
    return {
      registered: !!this.one('SELECT 1 FROM state'), unread, canWrite: opened > 0, incoming: incoming?.stamp,
      sent: sent && sent.stamp + '　' + status(sent, t), drafts: this.one('SELECT count(*) n FROM drafts').n
    }
  }
  snapshot(settings) {
    const t = this.now()
    const w = this.world()
    const letters = this.all(`SELECT m.id,received,stamp,sent,due,opened,lines,
        CASE WHEN received=1 AND opened IS NULL THEN '' ELSE text END text
      FROM mail m LEFT JOIN mail_layout USING(id) WHERE received=0 OR due<=?
      ORDER BY CASE WHEN received=1 THEN due ELSE sent END DESC,m.id DESC`, t).map(m => ({
      id: m.id, received: !!m.received, stamp: m.stamp, postedFrom: m.received ? '日本' : undefined,
      unread: !!m.received && m.opened == null,
      status: m.received ? '' : status(m, t), text: m.text, lines: m.lines ? JSON.parse(m.lines) : undefined
    }))
    const drafts = this.all('SELECT value FROM drafts ORDER BY updated DESC').map(r => JSON.parse(r.value))
    const usage = this.one(`SELECT count(*) used, coalesce(sum(input+output),0) tokens,
      count(*)-count(input+output) missing FROM calls WHERE day=?`, day(t))
    const issue = w?.firstSent ? w.issue : t >= w?.deadline ? w.issue || '邮局暂时无法投递，请稍后再看。' : ''
    return { address: w?.address, configured: !!settings.key, issue, letters, drafts, limit: settings.limit, ...usage }
  }
  message({ op, draft, key, id }, settings, busy) {
    const t = this.now()
    switch (op) {
      case 'start':
        if (!settings.key || this.world()) throw missingKey()
        this.save(createWorld(t))
        break
      case 'save':
        this.saveDraft(draft, t)
        return {}
      case 'post': this.post(key, t); break
      case 'discard': this.run('DELETE FROM drafts WHERE key=?', key); break
      case 'read':
        this.run('UPDATE mail SET opened=? WHERE received=1 AND id=? AND due<=? AND opened IS NULL', t, id, t)
        break
      case 'retry': {
        const w = this.world()
        if (!busy && w && w.job?.attempt !== 4) this.save({ ...w, retry: 0 })
        break
      }
      case 'state': break
      default: throw invalid()
    }
    return this.snapshot(settings)
  }
}
module.exports = { Mailbox, stamp, day, delay, createWorld }
