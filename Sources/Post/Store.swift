import Foundation
import SQLite3

typealias Tick = Double

enum Problem: Error, Equatable {
  case storage, invalid, missingKey, network, budget, malformed
  case configuration, settingsChanged, magpieOffline, magpieAccess
  case magpieModel(String)
  case http(Int)
  case magpieHTTP(Int)
  case exhausted, location, wrongCity
  var hint: String {
    switch self {
    case .location: return "所选地点资料暂不可用，请检查地区选择。"
    case .wrongCity: return "人物经历与登记地点不符，将在原地点重试。"
    case .storage: return "本机存储异常，请检查磁盘空间与文件权限。"
    case .invalid: return "信件状态已改变，请重新打开信箱。"
    case .missingKey: return "请填写这个服务地址对应的 API 密钥。"
    case .configuration: return "请检查服务地址、接口格式、模型名和密钥。请填写 HTTPS 根地址，省略末尾的 /chat/completions 或 /responses。"
    case .settingsChanged: return "配置已在别处更改，请关闭后重新打开模型配置。"
    case .magpieOffline: return "无法读取本机模型列表，请检查地址和 /models 接口。"
    case .magpieAccess: return "请检查本机模型服务的密钥和所选服务的访问权限。"
    case .magpieModel(let model): return "本机模型服务暂时没有提供 \(model)，请检查该服务和模型是否已启用。"
    case .budget: return "已达本日调用上限，明天自动继续。"
    case .network: return "暂时无法连接模型服务，稍后自动重试。"
    case .malformed: return "模型返回格式异常，请检查接口设置。"
    case .http(let code): return "模型服务返回 \(code)，请检查密钥、余额和型号。"
    case .magpieHTTP(let code): return "模型请求失败（\(code)），请在本机模型服务中检查所选服务的配置和额度。"
    case .exhausted: return "首信暂时无法投递，请检查模型设置。"
    }
  }
}

func json<T: Encodable>(_ item: T) throws -> String {
  let encoder = JSONEncoder()
  encoder.outputFormatting = [.sortedKeys]
  return String(decoding: try encoder.encode(item), as: UTF8.self)
}
func decode<T: Decodable>(_ type: T.Type, _ text: String) throws -> T {
  do { return try JSONDecoder().decode(type, from: Data(text.utf8)) } catch {
    throw Problem.malformed
  }
}
func stamp(_ time: Tick, zone: TimeZone) -> String {
  let f = DateFormatter()
  f.locale = Locale(identifier: "en_US_POSIX")
  f.timeZone = zone
  f.dateFormat = "yyyy-MM-dd HH:mm"
  return f.string(from: Date(timeIntervalSince1970: time))
}
let town = TimeZone(identifier: "Asia/Tokyo")!
func local(_ t: Tick) -> String { stamp(t, zone: town) }

// Model prompts include the actual weekday. The saved postmark format stays unchanged.
func promptTime(_ t: Tick, zone: TimeZone = town) -> String {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = zone
  let weekday = calendar.component(.weekday, from: Date(timeIntervalSince1970: t))
  return stamp(t, zone: zone) + "（周" + ["日", "一", "二", "三", "四", "五", "六"][weekday - 1] + "）"
}

struct Draft: Codable {
  var key: String
  var values: [String]
  var sealed: Bool
  var current: Int = 0, start: Int = 0, end: Int = 0
  var direction: String = "none"
  var scroll: Double = 0
  var text: String { values.filter { !$0.isEmpty }.joined(separator: "\n") }
  var lineCounts: [Int] { values.map { $0.isEmpty ? 0 : $0.components(separatedBy: "\n").count } }
  var empty: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}
struct Mail: Codable {
  static let transit: ClosedRange<Tick> = 21600...43200
  var id: Int
  var received: Bool
  var stamp: String
  var sent: Tick, due: Tick, opened: Tick?
  var text: String
  var reply: Int?
  var postedFrom: String?, zoneID: String?
  func status(_ now: Tick) -> String {
    Self.status(at: now, sent: sent, due: due)
  }
  static func status(at now: Tick, sent: Tick, due: Tick) -> String {
    now >= due ? "已送达" : now < sent + 300 ? "已寄出" : "运输中"
  }
}

// One connection on the main actor. Never keep a transaction open across an API call.
final class Store {
  private var handle: OpaquePointer?
  init(_ url: URL) throws {
    guard sqlite3_open(url.path, &handle) == SQLITE_OK else { throw Problem.storage }
    sqlite3_busy_timeout(handle, 1500)
    try run("PRAGMA journal_mode=WAL")
    try run("PRAGMA synchronous=FULL")
    try run("CREATE TABLE IF NOT EXISTS state (id INTEGER PRIMARY KEY, value TEXT NOT NULL)")
    try run(
      "CREATE TABLE IF NOT EXISTS drafts (key TEXT PRIMARY KEY, value TEXT NOT NULL, updated REAL)")
    try run(
      """
      CREATE TABLE IF NOT EXISTS mail (
        id INTEGER PRIMARY KEY, received INTEGER NOT NULL, stamp TEXT NOT NULL,
        sent REAL NOT NULL, due REAL NOT NULL CHECK(due>=sent), opened REAL CHECK(opened>=due),
        text TEXT NOT NULL, reply INTEGER REFERENCES mail(id))
      """)
    // Nullable postal metadata preserves legacy rows and the original stamped text.
    let columns = try run("PRAGMA table_info(mail)").map { $0[1] }
    if !columns.contains("city") { try run("ALTER TABLE mail ADD COLUMN city TEXT") }
    if !columns.contains("zone") { try run("ALTER TABLE mail ADD COLUMN zone TEXT") }
    try run("CREATE INDEX IF NOT EXISTS transit ON mail(received,due)")
    // Preserve the six field boundaries for display without altering the original or copying its text.
    try run(
      "CREATE TABLE IF NOT EXISTS mail_layout (id INTEGER PRIMARY KEY REFERENCES mail(id), lines TEXT NOT NULL)")
    try run(
      """
      CREATE TABLE IF NOT EXISTS history (
        id INTEGER PRIMARY KEY, time REAL NOT NULL, kind TEXT NOT NULL, content TEXT NOT NULL,
        recalls INTEGER DEFAULT 0, lastRecall REAL, source INTEGER REFERENCES mail(id))
      """)
    try run("CREATE INDEX IF NOT EXISTS timeline ON history(time)")
    try run(
      """
      CREATE TABLE IF NOT EXISTS calls (
        id INTEGER PRIMARY KEY, time REAL, day TEXT, task TEXT, model TEXT, input INTEGER, output INTEGER, result TEXT)
      """)
    try run("CREATE INDEX IF NOT EXISTS daily ON calls(day)")
  }
  deinit { sqlite3_close(handle) }

  @discardableResult func run(_ sql: String, _ params: [Any?] = []) throws -> [[String]] {
    var s: OpaquePointer?
    guard sqlite3_prepare_v2(handle, sql, -1, &s, nil) == SQLITE_OK else { throw Problem.storage }
    defer { sqlite3_finalize(s) }
    for (index, p) in params.enumerated() {
      let i = Int32(index + 1)
      let rc: Int32
      switch p {
      case nil: rc = sqlite3_bind_null(s, i)
      case let x as Int: rc = sqlite3_bind_int64(s, i, Int64(x))
      case let x as Double: rc = sqlite3_bind_double(s, i, x)
      case let x as String:
        rc = sqlite3_bind_text(
          s, i, x, Int32(x.utf8.count), unsafeBitCast(-1, to: sqlite3_destructor_type.self))
      default: throw Problem.storage
      }
      guard rc == SQLITE_OK else { throw Problem.storage }
    }
    var rows = [[String]]()
    while true {
      switch sqlite3_step(s) {
      case SQLITE_DONE: return rows
      case SQLITE_ROW:
        rows.append(
          (0..<sqlite3_column_count(s)).map { i in
            guard let p = sqlite3_column_text(s, i) else { return "" }
            return String(
              decoding: UnsafeBufferPointer(start: p, count: Int(sqlite3_column_bytes(s, i))),
              as: UTF8.self)
          })
      default: throw Problem.storage
      }
    }
  }
  var lastID: Int { Int(sqlite3_last_insert_rowid(handle)) }
  func atomic(_ change: () throws -> Void) throws {
    try run("BEGIN IMMEDIATE")
    do {
      try change()
      try run("COMMIT")
    } catch {
      try? self.rollback()
      throw error
    }
  }
  private func rollback() throws { try run("ROLLBACK") }
  func world() throws -> World? {
    guard let row = try run("SELECT value FROM state WHERE id=1").first else { return nil }
    let w = try decode(World.self, row[0])
    if let geo = w.geography {
      guard geo.origin.valid, geo.arrivals.allSatisfy({ $0.city.valid }) else { throw Problem.location }
    }
    return w
  }
  func save(_ w: World) throws {
    try run("INSERT OR REPLACE INTO state VALUES (1,?)", [json(w)])
  }
  func letters(_ condition: String = "1", _ params: [Any?] = []) throws -> [Mail] {
    try run(
      "SELECT id,received,stamp,sent,due,opened,text,reply,city,zone FROM mail WHERE " + condition, params
    ).map { r in
      guard let id = Int(r[0]), let sent = Double(r[3]), let due = Double(r[4]) else {
        throw Problem.storage
      }
      return Mail(
        id: id, received: r[1] == "1", stamp: r[2], sent: sent, due: due, opened: Double(r[5]),
        text: r[6], reply: Int(r[7]), postedFrom: r[8].isEmpty ? nil : r[8],
        zoneID: r[9].isEmpty ? nil : r[9])
    }
  }
  func insert(_ text: String, received: Bool, at t: Tick, delay: Tick, reply: Int? = nil) throws {
    let dir = received ? 1 : 0
    let previous = try run("SELECT MAX(due) FROM mail WHERE received=?", [dir])[0][0]
    let due = max(t + delay, Double(previous) ?? t)
    let city = received ? try world()?.geography?.location(at: t) : nil
    let zone = received ? (city?.zone ?? town) : .current
    try run(
      "INSERT INTO mail(received,stamp,sent,due,text,reply,city,zone) VALUES (?,?,?,?,?,?,?,?)",
      [dir, stamp(t, zone: zone), t, due, text, reply, received ? city?.name ?? "日本" : nil,
       zone.identifier])
  }
  func hasRead() throws -> Bool {
    try !run("SELECT 1 FROM mail WHERE received=1 AND opened IS NOT NULL LIMIT 1").isEmpty
  }
  func drafts() throws -> [Draft] {
    try run("SELECT value FROM drafts ORDER BY updated DESC").map { try decode(Draft.self, $0[0]) }
  }
  func save(_ d: Draft, at t: Tick) throws {
    guard d.values.count == 6, (0..<6).contains(d.current), try hasRead() else {
      throw Problem.invalid
    }
    if d.key.hasPrefix("reply"), let id = Int(d.key.dropFirst(5)) {
      guard
        try !run("SELECT 1 FROM mail WHERE id=? AND received=1 AND opened IS NOT NULL", [id])
          .isEmpty
      else { throw Problem.invalid }
    } else if !d.key.hasPrefix("new-") || UUID(uuidString: String(d.key.dropFirst(4))) == nil {
      throw Problem.invalid
    }
    if d.empty {
      try discard(d.key)
      return
    }
    try run("INSERT OR REPLACE INTO drafts VALUES (?,?,?)", [d.key, json(d), t])
  }
  func discard(_ key: String) throws { try run("DELETE FROM drafts WHERE key=?", [key]) }
  func post(_ key: String, at t: Tick, delay: Tick) throws {
    try atomic {
      guard let d = try drafts().first(where: { $0.key == key }), d.sealed, !d.empty else {
        throw Problem.invalid
      }
      try insert(
        d.text, received: false, at: t, delay: delay,
        reply: key.hasPrefix("reply") ? Int(key.dropFirst(5)) : nil)
      try run("INSERT INTO mail_layout VALUES (?,?)", [lastID, json(d.lineCounts)])
      try discard(key)
    }
  }
  func record(_ kind: String, _ content: String, at t: Tick, source: Int? = nil) throws {
    try run(
      "INSERT INTO history(time,kind,content,source) VALUES(?,?,?,?)", [t, kind, content, source])
  }
}
