import Foundation

struct Command: Decodable {
  var op: String
  var scope: [String]?
  var id: Int?
  var key: String?
  var draft: Draft?
}
struct Visible: Encodable {
  var id: Int, received: Bool, stamp: String, unread: Bool, status: String, text: String
  var lines: [Int]?
  var postedFrom: String?, zoneID: String?
}
struct Page: Encodable {
  var address: String?, configured: Bool, issue: String, letters: [Visible], drafts: [Draft]
  var used: Int, limit: Int, tokens: Int, missing: Int
  var models: ModelOptions
  var locations: [LocationPath]?
}

// Only postal metadata. Opening the status menu never loads letters, drafts or the pen pal's life.
public struct MailboxOverview {
  public let registered: Bool, canWrite: Bool
  public let unread: Int, incomingStamp: String?, incomingCity: String?
  public let sentStamp: String?, sentStatus: String?
  public let newDrafts: Int, replyDrafts: Int
}

@MainActor public final class Mailbox {
  let db: Store
  let engine: Engine
  let gateway = Gateway()
  let config: URL
  let now: () -> Tick
  public init(directory: URL, template: URL) throws {
    let fs = FileManager.default
    try fs.createDirectory(
      at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    config = directory.appendingPathComponent(".env")
    if !fs.fileExists(atPath: config.path) { try fs.copyItem(at: template, to: config) }
    try fs.setAttributes([.posixPermissions: 0o600], ofItemAtPath: config.path)
    db = try Store(directory.appendingPathComponent("post.sqlite"))
    now = { Date().timeIntervalSince1970 }
    engine = Engine(db, api: gateway, settings: Settings(""), now: now)
    reload()
  }
  init(db: Store, engine: Engine) {
    self.db = db
    self.engine = engine
    now = engine.now
    config = URL(fileURLWithPath: "/dev/null")
  }
  private var revision = UUID()
  private var models: ModelOptions { ModelOptions(engine.settings, revision: revision) }

  public func reload() {
    let current = Settings((try? String(contentsOf: config, encoding: .utf8)) ?? "")
    if current != engine.settings {
      engine.settings = current
      revision = UUID()
    }
  }

  public func saveConnection(_ raw: String) async throws -> String {
    let edit = try decode(ModelEdit.self, raw)
    let file = try String(contentsOf: config, encoding: .utf8)
    guard edit.revision == revision, Settings(file) == engine.settings else {
      reload()
      throw Problem.settingsChanged
    }
    let updated = try engine.settings.updating(edit, in: file)
    if updated == file { return try snapshot() }
    let settings = Settings(updated)
    if settings.local { try await gateway.checkLocal(settings, model: settings.model) }
    try Task.checkCancellation()
    guard edit.revision == revision, try String(contentsOf: config, encoding: .utf8) == file else {
      reload()
      throw Problem.settingsChanged
    }
    try updated.write(to: config, atomically: true, encoding: .utf8)
    try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: config.path)
    engine.settings = settings
    revision = UUID()
    try retryIfNeeded()
    return try snapshot()
  }
  private func retryIfNeeded() throws {
    guard !engine.busy, var w = try db.world(), w.retry > 0, w.job?.attempt != 4 else { return }
    w.retry = 0
    try db.save(w)
  }
  public func tick() async throws -> Bool {
    let more = try await engine.step()
    if engine.didWork { nextChange = 0 }
    return more
  }
  public func stop() { gateway.stop() }
  public func unread() throws -> Bool {
    try !db.run(
      "SELECT 1 FROM mail WHERE received=1 AND due<=? AND opened IS NULL LIMIT 1", [now()]
    ).isEmpty
  }
  public func overview() throws -> MailboxOverview {
    let t = now()
    let incoming = try db.run(
      """
      SELECT COUNT(*)-COUNT(opened), COUNT(opened)
      FROM mail WHERE received=1 AND due<=?
      """, [t])[0]
    let latest = try db.run(
      """
      SELECT stamp,COALESCE(city,'日本') FROM mail WHERE received=1 AND due<=?
      ORDER BY opened IS NULL DESC,due DESC,id DESC LIMIT 1
      """, [t]).first
    let counts = try db.run(
      """
      SELECT EXISTS(SELECT 1 FROM state),
        COUNT(CASE WHEN key LIKE 'new-%' THEN 1 END),
        COUNT(CASE WHEN key LIKE 'reply%' THEN 1 END) FROM drafts
      """)[0]
    let sent = try db.run(
      "SELECT stamp,sent,due FROM mail WHERE received=0 AND sent<=? ORDER BY sent DESC,id DESC LIMIT 1",
      [t]
    ).first
    var status: String?
    if let sent, let posted = Double(sent[1]), let due = Double(sent[2]) {
      status = Mail.status(at: t, sent: posted, due: due)
    }
    return MailboxOverview(
      registered: counts[0] == "1", canWrite: incoming[1] != "0",
      unread: Int(incoming[0]) ?? 0, incomingStamp: latest?.first, incomingCity: latest?.last,
      sentStamp: sent?.first, sentStatus: status,
      newDrafts: Int(counts[1]) ?? 0, replyDrafts: Int(counts[2]) ?? 0)
  }
  func page() throws -> Page {
    let w = try db.world()
    let t = now()
    let visible = try db.letters(
      "received=0 OR due<=? ORDER BY CASE WHEN received=1 THEN due ELSE sent END DESC,id DESC", [t])
    var layout = [Int: [Int]]()
    for row in try db.run("SELECT id,lines FROM mail_layout") {
      if let id = Int(row[0]) { layout[id] = try? decode([Int].self, row[1]) }
    }
    let letters = visible.map { m in
      let unopened = m.received && m.opened == nil
      return Visible(
        id: m.id, received: m.received, stamp: m.stamp, unread: unopened,
        status: m.received ? "" : m.status(t), text: unopened ? "" : m.text,
        lines: m.received ? nil : layout[m.id], postedFrom: m.received ? m.postedFrom ?? "日本" : nil,
        zoneID: m.zoneID)
    }
    let totals = try db.run(
      "SELECT COUNT(*),SUM(input+output),COUNT(*)-COUNT(input+output) FROM calls WHERE day=?",
      [String(stamp(t, zone: w?.quotaZone ?? town).prefix(10))])[0]
    var issue = ""
    if let w = w {
      if w.firstSent {
        issue = w.issue
      } else if t >= w.deadline {
        issue = w.issue.isEmpty ? "邮局暂时无法投递，请稍后再看。" : w.issue
      }
    }
    return Page(
      address: w?.address,
      configured: engine.settings.issue == nil, issue: issue,
      letters: letters, drafts: try db.drafts(), used: Int(totals[0]) ?? 0,
      limit: engine.settings.limit, tokens: Int(totals[1]) ?? 0, missing: Int(totals[2]) ?? 0,
      models: models,
      locations: w == nil ? City.candidates([]).map(\.path) : nil)
  }
  // Do not deserialize years of letters every time the wall clock ticks.
  private var nextChange: Tick = 0
  private var lastModels: ModelOptions?
  private var lastLimit = 0
  public var needsRefresh: Bool {
    now() >= nextChange || lastLimit != engine.settings.limit
      || lastModels != models
  }
  public func snapshot() throws -> String {
    let t = now()
    let deadlines = try db.run(
      """
      SELECT MIN(t) FROM (
        SELECT MIN(due) AS t FROM mail WHERE due>?
        UNION ALL SELECT MIN(sent+300) FROM mail WHERE received=0 AND sent+300>?
        UNION ALL SELECT json_extract(value,'$.deadline') FROM state
      ) WHERE t>?
      """, [t, t, t])
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try db.world()?.quotaZone ?? town
    let tomorrow = calendar.dateInterval(of: .day, for: Date(timeIntervalSince1970: t))!.end.timeIntervalSince1970
    let state = try page()
    let encoded = try json(state)
    nextChange = min(tomorrow, Double(deadlines[0][0]) ?? tomorrow)
    lastLimit = state.limit
    lastModels = state.models
    return encoded
  }
  public func message(_ raw: String) throws -> String {
    let c = try decode(Command.self, raw)
    let t = now()
    switch c.op {
    case "start":
      if let issue = engine.settings.issue { throw issue }
      try db.atomic {
        guard try db.world() == nil else { throw Problem.invalid }
        let geo = try Geography(scope: c.scope ?? [])
        try db.save(.create(at: t, geography: geo))
      }
    case "save":
      guard let draft = c.draft else { throw Problem.invalid }
      try db.save(draft, at: t)
      return "{}"
    case "discard": try db.discard(c.key ?? "")
    case "post": try db.post(c.key ?? "", at: t, delay: Double.random(in: Mail.transit))
    case "read":
      guard let id = c.id else { throw Problem.invalid }
      try db.run(
        "UPDATE mail SET opened=? WHERE received=1 AND id=? AND due<=? AND opened IS NULL",
        [t, id, t])
    case "retry": try retryIfNeeded()
    case "state": break
    default: throw Problem.invalid
    }
    return try snapshot()
  }
  public static func describe(_ error: Error) -> String { (error as? Problem ?? .storage).hint }
}
