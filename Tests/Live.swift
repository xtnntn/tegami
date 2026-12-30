import Foundation

// Runs only with explicit --live. The clock, letters, usage and profile stay in a sandbox.
@main struct Live {
  @MainActor static func main() async throws {
    guard CommandLine.arguments.contains("--live") else { return }
    let root = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(
      "Library/Application Support/Tegami")
    let settings = Settings(
      try String(contentsOf: root.appendingPathComponent(".env"), encoding: .utf8))
    let qwen = CommandLine.arguments.contains("--magpie")
    let astra = CommandLine.arguments.contains("--ai-pixel")
    guard !(qwen && astra) else { throw Problem.configuration }
    let magpie = qwen || astra
    let config = magpie ? settings.selecting(astra ? .aiPixel : .qwenwork) : settings
    guard config.issue == nil,
      magpie
        || (config.endpoint?.host == "api.deepseek.com" && config.model == Settings.flashModel)
    else { throw Problem.configuration }
    // A provider test must never pick up another provider's letters by default.
    let cityID = ProcessInfo.processInfo.environment["CITY"]
    let selected = City.catalog.first { $0.path.id == cityID }
    if cityID != nil && selected == nil { throw Problem.location }
    let name = ProcessInfo.processInfo.environment["CASE"] ?? (magpie || selected != nil ? UUID().uuidString : "live")
    guard !name.contains("/") else { throw Problem.invalid }
    let prefix = magpie ? config.provider!.rawValue + "-" : ""
    let db = try Store(URL(fileURLWithPath: ".build/" + prefix + name + ".sqlite"))
    let gateway = Gateway()
    var clock = Date().timeIntervalSince1970
    let engine = Engine(db, api: gateway, settings: config, now: { clock })
    let box = Mailbox(db: db, engine: engine)
    if let existing = try db.world() {
      if let cityID, existing.geography?.origin.path.id != cityID { throw Problem.location }
    } else {
      _ = try box.message("{\"op\":\"start\",\"scope\":\(json(selected?.path.keys ?? []))}")
    }
    print("Sandbox", prefix + name)
    if let row = try db.run("SELECT MAX(time) FROM calls").first {
      clock = max(clock, Double(row[0]) ?? 0)
    }
    var retries = 0
    let maxCalls = Int(ProcessInfo.processInfo.environment["MAX_CALLS"] ?? "32") ?? 32
    let startCount = Int(try db.run("SELECT COUNT(*) FROM calls")[0][0]) ?? 0
    for _ in 0..<50 {
      let calls = try db.run("SELECT COUNT(*),SUM(input),SUM(output) FROM calls")[0]
      guard let w = try db.world(), (Int(calls[0]) ?? 0) < startCount + maxCalls else { break }
      print(
        w.local(clock), calls, "progress", w.issue, w.person?.name ?? "", w.job?.attempt ?? -1,
        w.job?.correction.prefix(100) ?? "", w.rejected ?? "")
      fflush(stdout)
      if !w.issue.isEmpty {
        guard w.retry < clock + 3700 && retries < 2 else { break }
        retries += 1
        clock = max(clock, w.retry + 1)
      }
      let all = try db.letters("1 ORDER BY id")
      // An unsolicited second letter may cross the reply while its envelope is still sealed.
      if let opened = all.first(where: { !$0.received })?.opened,
        let last = all.last, last.received, last.sent >= opened
      {
        clock = last.due + 1
        _ = try box.message("{\"op\":\"read\",\"id\":\(last.id)}")
        print("FOLLOW UP", last.text)
        break
      }
      if let first = all.first, all.count == 1 {
        print("FIRST", first.text)
        guard let path = CommandLine.arguments.dropFirst().first(where: { !$0.hasPrefix("--") })
        else { break }
        clock = first.due + 60
        _ = try box.message("{\"op\":\"read\",\"id\":\(first.id)}")
        let reply = try String(contentsOfFile: path, encoding: .utf8)
        let draft = Draft(
          key: "reply" + String(first.id), values: ["", "", reply, "", "", ""], sealed: true)
        try db.save(draft, at: clock)
        clock += 360
        try db.post(draft.key, at: clock, delay: Mail.transit.lowerBound)
      }
      if !(try await box.tick()) {
        if let failed = try db.world(), !failed.issue.isEmpty { continue }
        guard let next = try engine.target(w), next > clock else {
          print(try db.world()?.issue ?? "")
          break
        }
        clock = next
      }
    }
    print(
      try db.run(
        "SELECT task,COUNT(*),sum(input),sum(output),result FROM calls GROUP BY task,result"))
    gateway.stop()
  }
}
