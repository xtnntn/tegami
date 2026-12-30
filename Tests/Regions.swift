import Foundation

extension Suite {
  @MainActor static func regions(_ root: URL) async throws {
    let cities = City.catalog
    try check(
      cities.count == 20 && Set(cities.map(\.path.id)).count == cities.count
        && cities.allSatisfy { $0.valid && $0.facts.count >= 3 }, "20 distinct local profiles")
    try check(
      City.candidates(["cn", "gd"]).map(\.name) == ["广州", "珠海"]
        && City.candidates(["cn", "yn"]).map(\.name) == ["大理市"]
        && City.candidates([]).count == cities.count, "scope stops at province or anywhere")
    try check(
      Set(City.candidates(["us"]).map(\.name)) == ["纽约", "旧金山", "洛杉矶", "芝加哥", "西雅图"]
        && Set(City.candidates(["us", "ca"]).map(\.name)) == ["旧金山", "洛杉矶"]
        && City.candidates(["us", "wa", "new-york"]).isEmpty,
      "US state filtering and exclusion of mismatched cities")
    for city in cities {
      for level in 1...3 {
        let scope = Array(city.path.keys.prefix(level))
        let choices = City.candidates(scope)
        guard choices.contains(where: { $0.name == city.name }),
          choices.allSatisfy({ Array($0.path.keys.prefix(level)) == scope })
        else { throw Problem.location }
      }
    }
    let db = try Store(root.appendingPathComponent("scope.sqlite"))
    let script = Scripted()
    var clock = base
    let engine = Engine(db, api: script, settings: mock, now: { clock })
    let box = Mailbox(db: db, engine: engine)
    for scope in [
      ["jp", "gd"], ["cn", "gd", "dali"], ["fr", "ara", "lyon", "street"], ["unknown"], [""],
    ] {
      do {
        _ = try box.message("{\"op\":\"start\",\"scope\":\(json(scope))}")
        throw Problem.invalid
      } catch Problem.location {}
    }
    try check(
      try db.world() == nil && db.run("SELECT * FROM calls").isEmpty,
      "reject invalid paths before registration")
    _ = try box.message(#"{"op":"start","scope":["cn","gd"]}"#)
    let initial = try db.world()!
    do {
      _ = try box.message(#"{"op":"start","scope":["fr"]}"#)
      throw Problem.storage
    } catch Problem.invalid {}
    try script.queue(
      .profile,
      Person(
        name: "林", place: initial.geography!.origin.name,
        background: "异地", voice: "直率", grewUp: "巴黎"))
    _ = try await engine.step()
    try check(
      try db.world()?.issue == Problem.wrongCity.hint && db.world()?.person == nil,
      "matching present city but wrong upbringing rejected")
    clock += 60
    _ = try await engine.step()
    let retried = try db.world()!
    try check(
      retried.address == initial.address && retried.deadline == initial.deadline
        && retried.geography?.origin.name == initial.geography?.origin.name
        && retried.issue == Problem.network.hint,
      "model failure and retries preserve draw and deadline")

    let iso = ISO8601DateFormatter()
    for (date, duration, hour) in [
      ("2026-03-28T23:00:00Z", 23, "07:00"), ("2026-10-24T22:00:00Z", 25, "05:00"),
    ] {
      let file = root.appendingPathComponent("paris\(duration).sqlite")
      let paris = try Store(file)
      clock = iso.date(from: date)!.timeIntervalSince1970
      let midnight = clock
      let geo = try Geography(scope: ["fr", "idf"])
      var w = World.create(at: clock, geography: geo)
      w.deadline = midnight - 1
      try paris.save(w)
      let ui = Mailbox(
        db: paris, engine: Engine(paris, api: script, settings: mock, now: { clock }))
      _ = try ui.snapshot()
      clock += Double(duration * 3600) - 1
      try check(
        !ui.needsRefresh && w.local(midnight + 21600).hasSuffix(hour),
        "Paris \(duration)h day, six hours transit")
      clock += 1
      let next = World.create(at: clock, geography: geo)
      try check(
        ui.needsRefresh && next.local(next.cursor).hasSuffix("00:00")
          && next.cursor == midnight - 6 * 86400, "midnight refresh and calendar prehistory")
    }
    let instant = iso.date(from: "2026-12-26T15:30:00Z")!.timeIntervalSince1970
    let expected = [
      "Asia/Shanghai": "2026-12-26 23:30", "Asia/Tokyo": "2026-12-27 00:30",
      "Europe/Paris": "2026-12-26 16:30", "Europe/Rome": "2026-12-26 16:30",
      "Europe/London": "2026-12-26 15:30", "America/New_York": "2026-12-26 10:30",
      "America/Chicago": "2026-12-26 09:30", "America/Los_Angeles": "2026-12-26 07:30",
    ]
    let summer = iso.date(from: "2026-07-01T06:30:00Z")!.timeIntervalSince1970
    for (id, summerStamp, winterStamp) in [
      ("new-york", "2026-07-01 02:30", "2026-12-26 10:30"),
      ("chicago", "2026-07-01 01:30", "2026-12-26 09:30"),
      ("los-angeles", "2026-06-30 23:30", "2026-12-26 07:30"),
      ("san-francisco", "2026-06-30 23:30", "2026-12-26 07:30"),
      ("seattle", "2026-06-30 23:30", "2026-12-26 07:30"),
    ] {
      let path = cities.first { $0.path.id == id }!.path
      let w = World.create(at: instant, geography: try Geography(scope: path.keys))
      try check(
        w.local(summer) == summerStamp && w.local(instant) == winterStamp,
        "\(id) summer, winter and local date")
    }
    for city in cities {
      for sample in 1...2 {
        try await regionalExchange(root, city, sample, instant, expected[city.zoneID]!)
      }
    }
    try await relocation(root, instant)
    try await legacyStore(root)
  }

  // These deterministic roles exercise the pipeline, not literary quality or real-world facts.
  @MainActor static func regionalExchange(
    _ root: URL, _ city: City, _ sample: Int,
    _ at: Tick, _ expected: String
  ) async throws {
    let url = root.appendingPathComponent("\(city.path.id)-\(sample).sqlite")
    let db = try Store(url)
    var clock = at
    let ai = Scripted()
    let box = Mailbox(db: db, engine: Engine(db, api: ai, settings: mock, now: { clock }))
    let page = try box.message("{\"op\":\"start\",\"scope\":\(json(city.path.keys))}")
    let w = try db.world()!
    guard !page.contains(city.name), !page.contains("locations"), w.local(at) == expected,
      w.geography?.origin.name == city.name
    else { throw Problem.invalid }
    let person = Person(
      name: "测试\(sample)", place: city.name, background: "从小住在当地",
      voice: sample == 1 ? "文静" : "爽朗", grewUp: city.name)
    try ai.queue(.profile, person)
    for i in 1...4 {
      var event = day()
      event.planHours = 0
      event.nextHours = 48
      if i == 4 { event.motive = "问问陌生人" }
      try ai.queue(.life, event)
    }
    try ai.queue(.eventReview, yes)
    try ai.queue(.write, Manuscript(action: "send", text: "问问陌生人。", sources: []))
    try ai.queue(.letterReview, Verdict(ok: true, reason: "", motiveQuote: "问问陌生人"))
    while !ai.answers.isEmpty { guard try await box.tick() else { throw Problem.invalid } }
    let first = try db.letters()[0]
    guard first.postedFrom == city.name, first.zoneID == city.zoneID, first.stamp == expected,
      first.due == w.deadline, try box.page().letters.isEmpty,
      try box.overview().incomingCity == nil,
      try db.run("SELECT DISTINCT day FROM calls") == [[String(expected.prefix(10))]]
    else { throw Problem.storage }
    clock = first.due + 1
    guard try box.page().letters.first?.text == "", try box.overview().incomingCity == city.name
    else { throw Problem.invalid }
    _ = try box.message(#"{"op":"read","id":1}"#)
    let reopened = try Store(url)
    let newBox = Mailbox(
      db: reopened, engine: Engine(reopened, api: ai, settings: mock, now: { clock }))
    for (index, text) in ["我为了挑一只碗，在架子前站了好久。", "那只碗还在，我还是没买。"].enumerated() {
      clock = first.due + 1 + Double(index * 3 * 86400)
      let sheet = sheet(text)
      try reopened.save(sheet, at: clock)
      try reopened.post(sheet.key, at: clock, delay: 21600)
      let user = try reopened.letters().last!
      clock = user.due + 600
      var current = try reopened.world()!
      current.next = clock
      current.planAt = nil
      try reopened.save(current)
      try ai.queue(.life, EnvelopeChoice(open: user.id, reason: "回家", laterHours: 0))
      try ai.queue(.life, day(user.id, "我也想起一件事"))
      try ai.queue(.eventReview, yes)
      try ai.queue(.memory, Memories(recalled: [], scene: "想到碗"))
      try ai.queue(.write, Manuscript(action: "send", text: "我也挑过碗。", sources: [user.id]))
      try ai.queue(.letterReview, yes)
      while !ai.answers.isEmpty { guard try await newBox.tick() else { throw Problem.invalid } }
      let reply = try reopened.letters().last!
      guard reply.received, reply.postedFrom == city.name, reply.stamp == w.local(clock),
        Mail.transit.contains(reply.due - clock), ai.requests.last!.1.contains(text),
        ai.requests.last!.1.contains(w.local(user.sent))
      else { throw Problem.invalid }
    }
    try check(
      try reopened.world()?.person?.name == person.name && reopened.letters().count == 5
        && ai.instructions.allSatisfy {
          $0.contains(city.fullName) && $0.contains(city.facts[0]) && $0.contains(city.zoneID)
        },
      "\(city.name) #\(sample) · registration, all roles, sealed arrival, restart, two exchanges")
  }

  @MainActor static func relocation(_ root: URL, _ at: Tick) async throws {
    let db = try Store(root.appendingPathComponent("move.sqlite"))
    var w = world()
    w.geography = try Geography(scope: ["jp", "hokkaido", "hakodate"])
    w.next = at
    w.cursor = at - 3600
    try db.save(w)
    try db.insert("原信", received: true, at: at - 120, delay: 21600)
    var now = at
    let ai = Scripted()
    let e = Engine(db, api: ai, settings: mock, now: { now })
    var move = day(0, "", major: true)
    move.cues = []
    move.event = "完成迁居，抵达里昂"
    move.arrived = "里昂"
    move.moved = true
    try ai.queue(.life, move)
    try ai.queue(.eventReview, yes)
    _ = try await e.step()
    let arrived = try db.world()!
    try db.insert("迁居", received: true, at: at + 1, delay: 21600)
    let mail = try db.letters()
    try check(
      arrived.geography?.residence.name == "里昂" && arrived.quotaZone.identifier == "Asia/Tokyo"
        && mail.map(\.postedFrom) == ["函馆", "里昂"] && mail[0].stamp == arrived.local(at - 120)
        && mail[1].stamp == "2026-12-26 16:30" && mail[0].due == at - 120 + 21600,
      "approved move keeps old mail, original budget and in-flight due time")
    var visit = day()
    visit.cues = []
    visit.arrived = "巴黎"
    visit.event = "抵达巴黎看朋友"
    try ai.queue(.life, visit)
    try ai.queue(.eventReview, yes)
    now = arrived.planAt!
    _ = try await e.step()
    let visiting = try db.world()!
    try check(
      visiting.geography?.residence.name == "里昂" && visiting.geography?.here.name == "巴黎"
        && visiting.geography?.origin.name == "函馆",
      "trip changes whereabouts, not residence or origin")
    try db.insert("不可见的原信", received: false, at: now, delay: 60)
    now += 660
    var back = day()
    back.cues = []
    back.arrived = "里昂"
    back.event = "回到里昂"
    try ai.queue(.life, back)
    try ai.queue(.eventReview, yes)
    _ = try await e.step()
    try check(
      try db.world()?.geography?.away == false && db.world()?.checkAt == now + 600
        && db.letters("received=0")[0].opened == nil
        && ai.requests.allSatisfy { !$0.1.contains("不可见的原信") },
      "away cannot open mail, return schedules a new opportunity")
    now += 600
    try ai.queue(.life, EnvelopeChoice(open: 3, reason: "回家", laterHours: 0))
    _ = try await e.step()
    try check(try db.letters("received=0")[0].opened == now, "open only after return")
    let before = try db.world()!
    try check(
      before.geography?.location(at: at - 10).name == "函馆"
        && before.geography?.location(at: at + 1).name == "里昂"
        && before.geography?.location(at: now - 601).name == "巴黎",
      "earlier experiences retain their location")
  }

  @MainActor static func legacyStore(_ root: URL) async throws {
    let url = root.appendingPathComponent("legacy.sqlite")
    do {
      let db = try Store(url)
      try db.run("ALTER TABLE mail DROP COLUMN city")
      try db.run("ALTER TABLE mail DROP COLUMN zone")
      try db.run("INSERT INTO mail(received,stamp,sent,due,opened,text) VALUES(1,'原邮戳',1,2,3,'旧信')")
      var old = world()
      old.job = Composition(time: base, first: false, motive: "想念", cues: [])
      try db.save(old)
      try db.save(sheet("未寄原稿", false), at: base)
    }
    let db = try Store(url)
    let old = try db.world()!
    try check(
      try old.geography == nil && old.zone.identifier == "Asia/Tokyo" && old.job?.motive == "想念"
        && old.person?.place == profile.place && db.letters()[0].stamp == "原邮戳"
        && db.drafts()[0].text == "未寄原稿",
      "old schema, town, pending job, stamp and drafts preserved")
  }
}
