import Foundation

func check(_ condition: Bool, _ description: String, line: Int = #line) throws {
  guard condition else {
    print("FAIL", line, description)
    fflush(stdout)
    throw Problem.invalid
  }
  print("PASS", description)
}
let yes = Verdict(ok: true, reason: "")
let no = Verdict(ok: false, reason: "时间冲突")
let profile = Person(name: "小川澪", place: "日本石川县虚构的汐见町", background: "成年女性", voice: "直率")
func day(_ open: Int = 0, _ motive: String = "", major: Bool = false) -> Day {
  Day(
    event: "收工", reaction: "想念", state: "在家", relationship: "相识", plan: "明早取伞", planHours: 12,
    nextHours: 24, reason: "取伞", major: major, cause: "此前记录", effect: "持续影响", check: open > 0,
    open: open, motive: motive, cues: ["猫"])
}
final class Scripted: Model {
  var instructions: [String] = []
  var answers: [(Role, String)] = [], requests: [(Role, String)] = []
  func queue<T: Encodable>(_ role: Role, _ value: T) throws {
    answers.append((role, try json(value)))
  }
  func generate(_ role: Role, _ instruction: String, _ material: String, settings: Settings)
    async throws -> Answer
  {
    instructions.append(instruction)
    requests.append((role, material))
    if answers.isEmpty { throw Problem.network }
    let (expected, value) = answers.removeFirst()
    guard expected == role else { fatalError("expected \(expected), got \(role)") }
    return Answer(body: value, input: 11, output: 6)
  }
}
let mock = Settings("DEEPSEEK_API_KEY=fixture")
let base: Tick = 1_798_192_800
func world() -> World {
  var w = World.create(at: base)
  w.person = profile
  w.firstSent = true
  w.cursor = base
  w.next = base + 86400
  return w
}
func sheet(_ text: String, _ sealed: Bool = true) -> Draft {
  Draft(key: "new-" + UUID().uuidString, values: ["", "", text, "", "", ""], sealed: sealed)
}

@main struct Suite {
  @MainActor static func main() async throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    func storage(_ name: String) throws -> Store {
      try Store(root.appendingPathComponent(name + ".sqlite"))
    }
    try check(
      local(54000) == "1970-01-02 00:00" && town.identifier == "Asia/Tokyo",
      "Japan local day changes at 15:00 UTC")
    try check(
      promptTime(53999) == "1970-01-01 23:59（周四）" && promptTime(54000) == "1970-01-02 00:00（周五）",
      "weekday in prompts crosses midnight in Japan without changing stamps")
    let japanDB = try storage("Japan")
    try japanDB.insert("日本発", received: true, at: 54000, delay: 3600)
    let jp = try japanDB.letters()[0]
    try check(
      jp.stamp == "1970-01-02 00:00" && jp.due == 57600,
      "Japan postmark, unchanged absolute delivery")
    let wrong = Scripted()
    try wrong.queue(.profile, Person(name: "测试", place: "中国小城", background: "成年人", voice: "简短"))
    try japanDB.save(World.create(at: base))
    let gate = Engine(japanDB, api: wrong, settings: mock, now: { base })
    _ = try await gate.step()
    try check(
      try japanDB.world()?.person == nil && wrong.instructions[0].contains("日本姓名"),
      "reject off-setting profile before saving")
    let noon: Tick = 1_798_345_050
    try check(
      Engine.timeConflict("傍晚关了店，我去河边走半圈。", at: noon) != nil, "no evening described as past at noon"
    )
    try check(
      Engine.timeConflict("昨天傍晚关了店，我去河边走了走。今晚打算再去。", at: noon) == nil,
      "prior evenings and plans allowed")
    let long = sheet(String(repeating: "未寄的小秘密", count: 3000), false)
    let short = sheet("找到主人了")
    let db1 = try storage("draft")
    try db1.save(world())
    try db1.insert("首信", received: true, at: base - 3600, delay: 3600)
    try db1.run("UPDATE mail SET opened=?", [base])
    try db1.save(long, at: base)
    try db1.save(short, at: base)
    let db = try storage("draft")
    try check(try db.drafts().count == 2, "two sheets survive reopening")
    do {
      try db.post(long.key, at: base, delay: 3600)
      throw Problem.storage
    } catch Problem.invalid {}
    try db.run(
      "CREATE TRIGGER stopPost BEFORE DELETE ON drafts BEGIN SELECT RAISE(ABORT,'test'); END")
    do {
      try db.post(short.key, at: base, delay: 3600)
      throw Problem.invalid
    } catch Problem.storage {}
    try check(
      try db.letters().count == 1 && db.drafts().count == 2, "transaction rolls back both writes")
    try check(try db.run("SELECT id FROM mail_layout").isEmpty, "no layout after failed post")
    try db.run("DROP TRIGGER stopPost")
    try db.post(short.key, at: base + 86400, delay: 3600)
    do {
      try db.post(short.key, at: base, delay: 3600)
      throw Problem.storage
    } catch Problem.invalid {}
    let sent = try db.letters("received=0")[0]
    try check(
      try sent.stamp == stamp(base + 86400, zone: .current) && db.drafts().first?.text == long.text,
      "stamp on actual send, duplicate refused, long draft intact")
    try check(
      sent.status(sent.sent) == "已寄出" && sent.status(sent.sent + 600) == "运输中"
        && sent.status(sent.due) == "已送达", "postal states only")

    let paperDB = try storage("paper")
    var postTime = base
    let paperEngine = Engine(paperDB, api: Scripted(), settings: mock, now: { postTime })
    let postal = Mailbox(db: paperDB, engine: paperEngine)
    try check(try !postal.overview().registered, "status menu before registration")
    try paperDB.save(world())
    try paperDB.insert("一封仍在路上的来信", received: true, at: base, delay: 3600)
    let waiting = try postal.overview()
    try check(
      waiting.registered && waiting.unread == 0 && !waiting.canWrite
        && waiting.incomingStamp == nil,
      "status menu hides incoming travel and first-letter timing")
    postTime += 3600
    let arrived = try postal.overview()
    try check(
      try arrived.unread == 1 && !arrived.canWrite && arrived.incomingStamp == local(base)
        && paperDB.letters()[0].opened == nil, "opening menu never opens mail")
    _ = try postal.message(#"{"op":"read","id":1}"#)
    var reply = sheet("一\n\n二\n三。")
    reply.key = "reply1"
    reply.values[0] = "你好，"
    reply.values[4] = "我"
    try paperDB.save(reply, at: postTime)
    try paperDB.save(long, at: postTime)
    let draftSummary = try postal.overview()
    try check(
      draftSummary.canWrite && draftSummary.unread == 0 && draftSummary.newDrafts == 1
        && draftSummary.replyDrafts == 1,
      "menu separates new and reply drafts including sealed ones")
    try paperDB.post(reply.key, at: postTime, delay: 4500)
    let posted = try postal.page().letters[0]
    try check(
      posted.text == "你好，\n一\n\n二\n三。\n我" && posted.lines == [1, 0, 4, 0, 1, 0],
      "preserve raw body, blank lines and skipped fields separately")
    try check(
      try postal.page().letters[1].lines == nil && postal.overview().replyDrafts == 0,
      "incoming has no layout, posting clears only the selected draft")
    for (offset, status) in [(299, "已寄出"), (300, "运输中"), (4499, "运输中"), (4500, "已送达")] {
      postTime = base + 3600 + Double(offset)
      let menu = try postal.overview()
      try check(
        try menu.sentStatus == status && menu.sentStamp == posted.stamp
          && postal.page().letters[0].status == status, "menu matches window at +\(offset) seconds")
    }
    try paperDB.run("UPDATE mail SET opened=? WHERE received=0", [postTime])
    try check(
      try postal.overview().sentStatus == "已送达" && !postal.snapshot().contains("opened"),
      "menu never reports the recipient's opening")
    let cats = try storage("cats")
    var clock = base
    let ai = Scripted()
    let engine = Engine(cats, api: ai, settings: mock, now: { clock })
    let box = Mailbox(db: cats, engine: engine)
    try cats.save(world())
    try cats.insert("来信", received: true, at: base - 1000, delay: 1000)
    _ = try box.message(#"{"op":"read","id":1}"#)
    try cats.save(long, at: base)
    try cats.insert("面包店的橘猫叫栗子", received: false, at: base, delay: 10800)
    try cats.insert("找到主人了", received: false, at: base + 60, delay: 3600)
    try cats.insert("明日才寄的新消息", received: false, at: base + 86400, delay: 3600)
    let batch = try cats.letters("received=0 ORDER BY id")
    try check(batch[0].due == batch[1].due, "same direction FIFO and batch")
    clock = base + 11400
    try ai.queue(.life, EnvelopeChoice(open: 3, reason: "好奇", laterHours: 0))
    _ = try await engine.step()
    try check(
      try cats.letters("id=2")[0].opened == nil && cats.letters("id=3")[0].opened == clock,
      "later envelope chosen first")
    try check(
      ai.requests.allSatisfy { !$0.1.contains("找到主人") }, "no contents before actual opening")
    try ai.queue(.life, day(0, "写一封短笺"))
    try ai.queue(.eventReview, yes)
    _ = try await engine.step()
    let source = Int(try cats.run("SELECT id FROM history WHERE kind='对方来信'")[0][0])!
    try ai.queue(
      .memory,
      Memories(
        recalled: [Recall(id: source, impression: "找到了主人", reread: false)], scene: "她想告诉对方今天的事"))
    try ai.queue(.write, Manuscript(action: "send", text: "太好了。", sources: [3]))
    try ai.queue(.letterReview, yes)
    for _ in 0..<3 { _ = try await engine.step() }
    try check(
      ai.requests.count == 6 && ai.requests[1].1.contains("找到主人"),
      "reaction, memory, writing and independent audit")
    let exchange = try decode([String: String].self, ai.requests[4].1)
    try check(
      exchange["刚刚拆开的来信原文（编号 3）"] == "找到主人了"
        && exchange["这封来信的时间"]?.contains(local(clock)) == true
        && ai.instructions[4].contains(Instructions.reply),
      "the chosen envelope follows the opening through the live and memory steps")
    try check(
      !ai.instructions.contains { $0.contains("motiveQuote") || $0.contains(Instructions.firstMotive) },
      "ordinary correspondence needs no first-contact explanation")
    try check(
      ai.requests.allSatisfy {
        !$0.1.contains("面包店") && !$0.1.contains("栗子") && !$0.1.contains("未寄的小秘密")
          && !$0.1.contains("明日才寄")
      }, "no hints from sealed, future or draft letters in ANY call")
    let crossing = try cats.letters("received=1 ORDER BY id DESC")[0]
    try check(
      Mail.transit.contains(crossing.due - crossing.sent) && Mail.transit == 21600...43200,
      "subsequent pen pal mail uses 6-12h transit")
    try check(try !box.snapshot().contains("太好了") && !box.unread(), "in-transit mail hidden")
    clock = crossing.due + 1
    try check(try box.unread() && !box.snapshot().contains("太好了"), "delivery without opening")
    _ = try box.message("{\"op\":\"read\",\"id\":\(crossing.id)}")
    let original = try box.snapshot()
    try check(
      try original.contains("太好了") && original == box.snapshot() && !original.contains("opened"),
      "recovery idempotent and no read receipts")
    let slow = sheet("明天见")
    try cats.save(slow, at: clock)
    clock = base + 200000
    _ = try box.message("{\"op\":\"post\",\"key\":\"\(slow.key)\"}")
    let postedSlow = try cats.letters("received=0 ORDER BY id DESC")[0]
    try check(
      Mail.transit.contains(postedSlow.due - postedSlow.sent),
      "user mail uses 6-12h transit")
    let mdb = try storage("memory")
    try mdb.insert("橘猫叫栗子", received: false, at: base - 1000, delay: 600)
    try mdb.run("UPDATE mail SET opened=?", [base - 1])
    try mdb.record("对方来信", "橘猫叫栗子", at: base - 1, source: 1)
    let mem = Scripted()
    let recall = Engine(mdb, api: mem, settings: mock, now: { base })
    for reread in [false, true] {
      var w = world()
      w.job = Composition(time: base, first: false, motive: "搬家", cues: ["猫"])
      try mdb.save(w)
      try mem.queue(
        .memory,
        Memories(recalled: [Recall(id: 1, impression: "橘猫", reread: reread)], scene: "沙发下的瓶盖"))
      try mem.queue(.write, Manuscript(action: "hold", text: "没寄出的话", sources: []))
      _ = try await recall.step()
      _ = try await recall.step()
      let input = mem.requests.last!.1
      try check(
        input.contains("橘猫") && input.contains("栗子") == reread,
        "only explicit reread restores name: \(reread)")
    }
    try check(
      try mdb.run("SELECT recalls FROM history WHERE id=1")[0][0] == "2",
      "actual recall count excludes audit queries")
    for first in [true, false] {
      let store = try storage("review-\(first)")
      var w = world()
      w.firstSent = !first
      w.job = Composition(time: base, first: first, motive: "给你写信", cues: [], context: "雨停了")
      try store.save(w)
      let fake = Scripted()
      let e = Engine(store, api: fake, settings: mock, now: { clock })
      clock = base
      let rounds = first ? 4 : 3
      for _ in 0..<rounds {
        try fake.queue(.write, Manuscript(action: "send", text: "下雨", sources: []))
        try fake.queue(.letterReview, no)
        _ = try await e.step()
        _ = try await e.step()
      }
      let result = try store.world()!
      try check(
        try store.letters().isEmpty && fake.requests.count == rounds * 2,
        "failed versions never posted, cap \(rounds)")
      if first {
        try check(
          fake.requests[4].1.contains("简化") && fake.requests[6].1.contains("换题"),
          "simplify then change subject")
        let b = Mailbox(db: store, engine: e)
        try check(try b.page().issue.isEmpty, "do not disclose failure early")
        clock = w.deadline
        let more = try await b.tick()
        try check(try !more && !b.page().issue.isEmpty, "service error only at deadline")
      } else {
        try check(
          result.job == nil && result.held == "给你写信", "preserve intent for later reconsideration")
      }
    }
    let lifeDB = try storage("life")
    var w = world()
    w.next = base
    w.state = "原状"
    w.plan = "保留旧安排"
    try lifeDB.save(w)
    let life = Scripted()
    let e = Engine(lifeDB, api: life, settings: mock, now: { base })
    for _ in 0..<2 {
      try life.queue(.life, day(major: true))
      try life.queue(.eventReview, no)
      _ = try await e.step()
    }
    let kept = try lifeDB.world()!
    try check(
      try kept.state == "原状" && kept.plan == "保留旧安排" && lifeDB.run("SELECT * FROM history").isEmpty
        && life.requests[2].1.contains("时间冲突"), "major change rejected twice retains prior facts")
    let interrupted = try storage("interrupted")
    var before = world()
    before.next = base
    try interrupted.save(before)
    let offline = Scripted()
    try offline.queue(.life, day(major: true))
    let firstTry = Engine(interrupted, api: offline, settings: mock, now: { base })
    let completed = try await firstTry.step()
    try check(
      try !completed && interrupted.world()?.pendingDay?.event == "收工",
      "offline between life and review keeps proposal")
    let online = Scripted()
    try online.queue(.eventReview, yes)
    let restarted = Engine(
      try storage("interrupted"), api: online, settings: mock, now: { base + 60 })
    _ = try await restarted.step()
    let committed = try interrupted.world()!
    try check(
      try committed.pendingDay == nil && committed.planAt == base + 12 * 3600
        && interrupted.run("SELECT 1 FROM history WHERE kind='生活'").count == 1
        && online.requests.count == 1, "resume at audit, earlier plan beats next wake")
    let paused = try storage("paused")
    var pause = world()
    pause.job = Composition(
      time: base, first: false, motive: "想写的事", cues: [], context: "旧稿",
      draft: Manuscript(action: "send", text: "昨天的信", sources: []))
    try paused.save(pause)
    let api = Scripted()
    let resumed = Engine(paused, api: api, settings: mock, now: { base + 86400 })
    _ = try await resumed.step()
    try check(
      try paused.letters().isEmpty && paused.world()?.held == "想写的事" && api.requests.isEmpty,
      "no backdating an unsent draft after sleep")
    let firstDB = try storage("first")
    let initAI = Scripted()
    let genesis = Engine(firstDB, api: initAI, settings: mock, now: { base })
    let newBox = Mailbox(db: firstDB, engine: genesis)
    _ = try newBox.message(#"{"op":"start","scope":["jp","hokkaido","hakodate"]}"#)
    let start = try firstDB.world()!
    try check(
      start.cursor == base - 7 * 86400 && (7200...18000).contains(start.deadline - base),
      "seven-day prehistory and random first delivery")
    var localProfile = profile
    localProfile.grewUp = "函馆"
    localProfile.place = "函馆"
    try initAI.queue(.profile, localProfile)
    _ = try await genesis.step()
    let impulse = "收工时又看到门边那把伞，想问问镇子外面的人如何处理没人来认的东西。"
    for i in 0..<4 {
      var quiet = day()
      quiet.planHours = 0
      quiet.nextHours = 48
      if i == 3 {
        quiet.event = "收工时看见一直没人认领的伞"
        quiet.motive = impulse
      }
      try initAI.queue(.life, quiet)
      if i == 3 { try initAI.queue(.eventReview, yes) }
      _ = try await genesis.step()
    }
    let stages = initAI.requests.filter { $0.0 == .life }
    try check(
      stages.filter { $0.1.contains(Instructions.firstMotive) }.count == 1
        && stages.last!.1.contains(Instructions.firstMotive),
      "ask for a concrete first motive only at the end of the week")
    let weak = Manuscript(action: "send", text: "随手填了个号码，想试试看有没有人收到。门边那把伞还在。", sources: [])
    for verdict in [yes, Verdict(ok: true, reason: "", motiveQuote: impulse)] {
      try initAI.queue(.write, weak)
      try initAI.queue(.letterReview, verdict)
      _ = try await genesis.step()
      _ = try await genesis.step()
      try check(
        try firstDB.letters().isEmpty && firstDB.world()?.job?.correction.contains("缘由") == true
          && initAI.instructions.last!.contains("motiveQuote"),
        verdict.motiveQuote == nil ? "missing first motive evidence" : "motive in notes alone rejected")
    }
    let quote = "我们这里谁都说再等等，我就想问个外地人，看你们那儿会等多久。"
    let revised = "你好。门边那把伞一直没人来领。\(quote)所以我随手填了个号码。"
    try initAI.queue(.write, Manuscript(action: "send", text: revised, sources: []))
    try initAI.queue(.letterReview, Verdict(ok: true, reason: "", motiveQuote: quote))
    _ = try await genesis.step()
    _ = try await genesis.step()
    let writing = initAI.requests.filter { $0.0 == .write }
    let reviews = initAI.requests.filter { $0.0 == .letterReview }
    try check(
      reviews.count == 3 && reviews.allSatisfy { !$0.1.contains(impulse) && $0.1.contains("待审全文") },
      "private impulse withheld from the first-letter reviewer")
    try check(
      try writing.first!.1.contains(impulse) && writing.last!.1.contains("缘由")
        && firstDB.letters().map(\.text) == [revised],
      "first motive reaches writer and only the supported revision is posted")
    try check(
      try firstDB.letters().first?.due == start.deadline && newBox.page().letters.isEmpty
        && firstDB.world()?.cursor == base, "first letter held until original deadline")
    let invalid = try storage("invalid")
    var attempt = world()
    attempt.job = Composition(
      time: base, first: false, motive: "问候", cues: [], context: "私稿",
      draft: Manuscript(action: "send", text: "提前回应", sources: [99]))
    try invalid.save(attempt)
    let refusal = Engine(invalid, api: api, settings: mock, now: { base })
    _ = try await refusal.step()
    try check(
      try invalid.letters().isEmpty && invalid.world()?.job?.attempt == 1 && api.requests.isEmpty,
      "unverifiable source rejected before posting")
    try check(
      (ai.instructions + life.instructions).allSatisfy {
        $0.contains("Asia/Tokyo") && $0.contains("日本女性")
      } && initAI.instructions.allSatisfy { $0.contains("Asia/Tokyo") && $0.contains("函馆") },
      "legacy and selected Japanese settings shared by all roles")
    try check(
      initAI.instructions.contains { $0.contains("日常白话") && !$0.contains("有文采") },
      "plain personal voice reaches the actual writer")
    let budget = try storage("budget")
    try budget.save(World.create(at: base))
    let provider = Scripted()
    let capped = Engine(
      budget, api: provider, settings: Settings("DEEPSEEK_API_KEY=fixture\nDAILY_CALLS=1"),
      now: { base })
    try provider.queue(.profile, profile)
    _ = try await capped.step()
    _ = try await capped.step()
    try check(
      try provider.requests.count == 1 && budget.world()?.issue == Problem.budget.hint,
      "daily call guard")
    try check(
      Settings("BASE_URL=https://example.org\nDEEPSEEK_API_KEY=fixture").key.isEmpty,
      "provider credential isolation")
    let req = try Gateway().request(.write, "system", "letter", settings: mock)
    try check(
      req.url?.absoluteString == "https://api.deepseek.com/chat/completions"
        && !String(decoding: req.httpBody!, as: UTF8.self).contains("fixture"),
      "DeepSeek URL and credential outside prompt")
    try await exchangeContext(root)
    try await memoryContinuity(root)
    try await modelServices(root)
    try await regions(root)
  }

  @MainActor static func exchangeContext(_ root: URL) async throws {
    let path = root.appendingPathComponent("exchange.sqlite")
    let db = try Store(path)
    let t = base + 0.1234567
    let original = "你有收到吗？我也送你一块 🍫。"
    let sent = "我正在等下午的公交车。"
    try db.insert("旧的寄件", received: true, at: t - 9000, delay: 300)
    try db.insert(original, received: false, at: t - 5000, delay: 4000)
    try db.insert(sent, received: true, at: t - 900, delay: 5400)
    try db.insert("没拆开的信", received: false, at: t - 500, delay: 300)
    try db.insert("未来的寄件", received: true, at: t + 1, delay: 5400)
    try db.insert("稍后才拆", received: false, at: t - 200, delay: 100)
    try db.run("UPDATE mail SET opened=? WHERE id=2", [t])
    try db.run("UPDATE mail SET opened=? WHERE id=6", [t + 1])
    try db.record("对方来信", original, at: t, source: 2)
    let source = db.lastID
    try db.record("私稿", "没寄出的笔友私稿", at: t - 30)
    var w = world()
    w.job = Composition(time: t, first: false, motive: "想回几句", cues: [], justOpened: 2)
    try db.save(w)
    let model = Scripted()
    let e = Engine(db, api: model, settings: mock, now: { t + 15 })
    try model.queue(.memory, Memories(recalled: [], scene: "只想起天气"))
    _ = try await e.step()
    let restart = Engine(try Store(path), api: model, settings: mock, now: { t + 60 })
    try model.queue(.write, Manuscript(action: "send", text: "记错了。", sources: []))
    try model.queue(.letterReview, no)
    try model.queue(.write, Manuscript(action: "send", text: "我收到了。", sources: [2]))
    try model.queue(.letterReview, yes)
    for _ in 0..<4 { _ = try await restart.step() }
    let writes = try model.requests.filter { $0.0 == .write }.map { try decode([String:String].self, $0.1) }
    let audits = try model.requests.filter { $0.0 == .letterReview }.map { try decode([String:String].self, $0.1) }
    try check(
      writes.count == 2 && writes.allSatisfy {
        $0["刚刚拆开的来信原文（编号 2）"] == original
          && $0["自己上一封寄出的信（\(local(t - 900))）"] == sent && $0["邮路交错"] != nil
          && $0["所知"]?.contains(original) == false
          && !$0.values.contains { $0.contains("私稿") || $0.contains("旧的寄件") }
      }, "snapshot and revision recover both originals even when memory omitted the entire letter")
    try check(
      audits.count == 2 && audits.allSatisfy {
        $0["刚刚拆开的来信原文（编号 2）"] == original && $0["已核验来源编号"] == "[2]"
      } && model.requests.allSatisfy {
        !$0.1.contains("没拆开的信") && !$0.1.contains("未来的寄件") && !$0.1.contains("稍后才拆")
      }, "review checks uncited originals without disclosing later mail or unopened letters")
    try check(
      try db.letters("id>6").map(\.text) == ["我收到了。"]
        && db.run("SELECT COUNT(*) FROM history WHERE kind IN ('想起','重读')")[0][0] == "0",
      "verified reply can cite the new letter without fabricating recall or reread")
    var fields = [String:String]()
    for id in [1, 3, 4, 5, 6] {
      var invalid = Composition(time: t, first: false, motive: "", cues: [], justOpened: id)
      do {
        try e.includeExchange(&invalid, in: &fields)
        throw Problem.storage
      } catch Problem.invalid {}
    }
    try check(fields.isEmpty, "reject wrong direction and any envelope outside this opening")
    var previous = try decode(Composition.self, """
      {"time":\(t),"first":false,"motive":"","cues":[],"references":[],"attempt":0,"correction":""}
      """)
    try e.includeExchange(&previous, in: &fields)
    try check(
      fields.isEmpty && previous.justOpened == nil,
      "legacy jobs decode without guessing an envelope from the latest mail")
    w.job = Composition(time: t, first: false, motive: "", cues: [], justOpened: 2)
    try db.save(w)
    try model.queue(.memory, Memories(
      recalled: [Recall(id: source, impression: "新信", reread: true)], scene: "还不想回"))
    _ = try await e.step()
    try check(
      try db.world()?.job == nil && db.letters("id>6").count == 1
        && db.run("SELECT COUNT(*) FROM history WHERE kind='重读'")[0][0] == "0",
      "reading does not force a reply or count a redundant reread of the same envelope")
  }

  @MainActor static func modelServices(_ root: URL) async throws {
    let gateway = Gateway()
    let legacy = """
      # My settings
      DEEPSEEK_API_KEY="official-secret"
      SUBROUTER_API_KEY=other-secret
      API_KEY=custom-secret
      BASE_URL=https://api.deepseek.com
      MODEL=shared-direct
      MODEL_PROFILE=old-profile
      MODEL_LIFE=old-life
      MODEL_MEMORY=old-memory
      MODEL_WRITE=custom-writer
      MODEL_EVENT_REVIEW=old-event
      MODEL_LETTER_REVIEW=old-review
      API_MODE=responses
      DAILY_CALLS=13
      """
    let direct = Settings(legacy)
    let local = direct.selecting(.qwenwork)
    let astra = direct.selecting(.aiPixel)
    try check(
      direct.provider == .direct && direct.model == "shared-direct"
        && direct.key == "official-secret" && direct.responses,
      "legacy direct settings remain active")
    try check(
      local.key.isEmpty && local.issue == nil && !local.responses && local.limit == direct.limit
        && local.model == "qwenwork/deepseek-flash",
      "all six tasks use QwenWork Flash without direct overrides or keys")
    try check(
      astra.provider?.rawValue == "ai-pixel" && astra.magpie && astra.issue == nil
        && astra.key.isEmpty && !astra.responses && astra.limit == direct.limit
        && astra.model == "ai-pixel/gpt-6.3-astra",
      "all six AI Pixel tasks use Astra without remote overrides or keys")
    for (config, expected) in [
      (Settings("DEEPSEEK_API_KEY=fixture"), "deepseek-flash"),
      (Settings("CONFIG_VERSION=2\nBASE_URL=https://api.example/v1\nAPI_KEY=test\nMODEL=shared-direct"), "shared-direct"),
      (local, "qwenwork/deepseek-flash"), (astra, "ai-pixel/gpt-6.3-astra"),
    ] {
      let models = try Role.allCases.map { role in
        let request = try gateway.request(role, "test", "fiction", settings: config)
        let body = try JSONSerialization.jsonObject(with: request.httpBody!) as! [String: Any]
        return body["model"] as? String
      }
      try check(models.allSatisfy { $0 == expected }, "all task payloads use " + expected)
    }
    let oldWriter = try gateway.request(.write, "", "", settings: direct)
    let oldBody = try JSONSerialization.jsonObject(with: oldWriter.httpBody!) as! [String: Any]
    try check(oldBody["model"] as? String == "custom-writer", "direct role overrides still work")
    let astraRequest = try gateway.request(.write, "check", "fiction", settings: astra)
    let payload = try JSONSerialization.jsonObject(with: astraRequest.httpBody!) as! [String:Any]
    try check(
      astraRequest.url == local.endpoint && astraRequest.value(forHTTPHeaderField: "Authorization") == nil
        && payload["model"] as? String == Settings.astraModel && payload["messages"] != nil
        && payload["reasoning_effort"] as? String == "low" && payload["thinking"] == nil,
      "Astra uses the tested loopback chat request")
    let catalog = Data(#"{"data":[{"id":"ai-pixel/gpt-6.3-astra"}]}"#.utf8)
    try Gateway.validateCatalog(catalog, expecting: Settings.astraModel)
    do {
      try Gateway.validateCatalog(catalog, expecting: Settings.qwenModel)
      throw Problem.invalid
    } catch Problem.magpieModel(let model) {
      try check(model == Settings.qwenModel, "another provider cannot satisfy the selected route")
    }
    let similar = Data(#"{"data":[{"id":"other/gpt-6.3-astra"},{"id":"ai-pixel/gpt-6.2-astra"}]}"#.utf8)
    do {
      try Gateway.validateCatalog(similar, expecting: Settings.astraModel)
      throw Problem.invalid
    } catch Problem.magpieModel(let model) {
      try check(model == Settings.astraModel, "Astra needs an exact provider and model match")
    }
    let request = try gateway.request(.write, "instruction", "story", settings: local)
    let body = try JSONSerialization.jsonObject(with: request.httpBody!) as! [String: Any]
    try check(
      request.url?.absoluteString == "http://127.0.0.1:3425/v1/chat/completions"
        && request.value(forHTTPHeaderField: "Authorization") == nil
        && body["model"] as? String == Settings.qwenModel && body["messages"] != nil
        && body["stream"] as? Bool == false && body["thinking"] == nil
        && body["max_tokens"] as? Int == 16384 && body["reasoning_effort"] as? String == "low"
        && !String(decoding: request.httpBody!, as: UTF8.self).contains("secret"),
      "loopback chat payload contains no remote credential or vendor-specific thinking flag")
    let keyed = Settings(legacy + "\nMAGPIE_API_KEY=local-only\nMAGPIE_PORT=6363")
    let auth = try gateway.request(.life, "", "", settings: keyed.selecting(.qwenwork))
    let viaPixel = try gateway.request(.life, "", "", settings: keyed.selecting(.aiPixel))
    try check(
      auth.url?.port == 6363 && auth.url?.host == "127.0.0.1"
        && auth.value(forHTTPHeaderField: "Authorization") == "Bearer local-only"
        && viaPixel.url == auth.url && viaPixel.value(forHTTPHeaderField: "Authorization") == "Bearer local-only"
        && keyed.key == "official-secret",
      "optional gateway key and port stay on loopback")
    let forbidden =
      [
        "MODEL_PROVIDER=invalid", "BASE_URL=http://127.0.0.2:3425/v1",
        "BASE_URL=http://example.org", "MODEL_PROVIDER=qwenwork\nMAGPIE_API_KEY=bad key",
        "MODEL_PROVIDER=ai-pixel\nMAGPIE_PORT=0", "MODEL_PROVIDER=ai-pixel\nMAGPIE_API_KEY=bad key",
      ]
      + ["0", "65536", "-1", "3425@evil.test", "3425/path"].map {
        "MODEL_PROVIDER=qwenwork\nMAGPIE_PORT=" + $0
      }
    try check(
      forbidden.allSatisfy {
        let s = Settings(legacy + "\n" + $0)
        return s.issue != nil && (try? gateway.request(.profile, "", "", settings: s)) == nil
      }, "reject unknown services, arbitrary HTTP and malformed Magpie ports")
    let folder = root.appendingPathComponent("providers")
    let template = root.appendingPathComponent("example")
    let file = folder.appendingPathComponent(".env")
    let initial = legacy + "\nMODEL_PROVIDER=qwenwork\n"
    try initial.write(to: template, atomically: true, encoding: .utf8)
    let box = try Mailbox(directory: folder, template: template)
    let state = try box.message(#"{"op":"start"}"#)
    try check(
      try box.page().configured && !state.contains("secret") && !state.contains("custom-writer")
        && !state.contains("shared-direct") && state.contains("qwenwork"),
      "no inactive route or credential in WebKit")
    let address = try box.page().address
    func edit(_ url: String, _ key: String = "", model: String = "fiction-writer",
              mode: String = "chat", clear: Bool = false) throws -> ModelEdit {
      ModelEdit(revision: try box.page().models.revision, baseURL: url, model: model,
                mode: mode, key: key, clearKey: clear)
    }
    let newURL = "https://provider.example/v1"
    let valid = try edit(newURL + "/", "secret=$1")
    let windows = "# untouched\r\nCONFIG_VERSION=2\r\nMODEL=old\r\nDAILY_CALLS=13\r\n"
    let changed = try Settings(windows).updating(valid, in: windows)
    try check(changed.hasPrefix("# untouched\r\nDAILY_CALLS=13\r\n") && changed.hasSuffix("API_KEY=secret=$1\r\n"),
              "provider edit preserves comments, equals signs, dollar signs and line endings")
    let unchanged = try edit("http://127.0.0.1:3425/v1", model: Settings.qwenModel)
    _ = try await box.saveConnection(json(unchanged))
    try check(try String(contentsOf: file, encoding: .utf8) == initial, "unchanged local route preserved")
    let result = try await box.saveConnection(json(valid))
    let mode = try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int
    let active = box.engine.settings
    let current = try String(contentsOf: file, encoding: .utf8)
    try check(
      try active.endpoint?.absoluteString == newURL + "/chat/completions"
        && mode == 0o600 && !result.contains("secret") && box.page().address == address
        && active.key == "secret=$1" && active.limit == 13 && active.model(for: .write) == "fiction-writer"
        && !current.contains("MODEL_WRITE=") && !current.contains("MODEL_PROVIDER="),
      "new provider resets old overrides, preserves private file, quota and mailbox")
    for invalid in try [
      edit("https://other.example/v1"), edit(newURL + "/other"),
      edit("http://127.0.0.1.example/v1", "secret"), edit("https://person:pw@example.com", "secret"),
      edit("https://example.com?key=x", "secret"), edit("https://example.com/#frag", "secret"),
      edit("http://example.com", "secret"), edit(newURL, "a\nDAILY_CALLS=1000"),
      edit(newURL, model: "writer\rAPI_KEY=x"), edit(newURL, mode: "other"),
      edit(newURL, model: ""), edit(newURL + "/responses", "secret"), edit(newURL, clear: true)
    ] {
      do {
        _ = try await box.saveConnection(json(invalid))
        throw Problem.invalid
      } catch Problem.configuration {} catch Problem.missingKey {}
    }
    try check(try box.engine.settings == active && String(contentsOf: file, encoding: .utf8) == current,
              "rejected addresses, field injection and missing keys leave service untouched")
    let responses = try edit(newURL, model: "fiction-v2", mode: "responses")
    _ = try await box.saveConnection(json(responses))
    let req = try gateway.request(.life, "test", "fixture", settings: box.engine.settings)
    let packet = try JSONSerialization.jsonObject(with: req.httpBody!) as! [String: Any]
    try check(req.url?.absoluteString == newURL + "/responses" && packet["input"] != nil
      && packet["model"] as? String == "fiction-v2" && req.value(forHTTPHeaderField: "Authorization") == "Bearer secret=$1",
      "same base URL keeps key and changes protocol and model")
    do {
      _ = try await box.saveConnection(json(valid))
      throw Problem.invalid
    } catch Problem.settingsChanged {}
    let oldForm = try edit(newURL)
    try "MODEL_PROVIDER=qwenwork\nDAILY_CALLS=13".write(to: file, atomically: true, encoding: .utf8)
    do {
      _ = try await box.saveConnection(json(oldForm))
      throw Problem.invalid
    } catch Problem.settingsChanged {}
    try check(box.needsRefresh && box.engine.settings.magpie, "stale form cannot overwrite external changes")
    let loopback = try active.updating(edit("http://localhost:9999/v1"), in: current)
    let localRequest = try gateway.request(.life, "", "", settings: Settings(loopback))
    try check(localRequest.value(forHTTPHeaderField: "Authorization") == nil
      && localRequest.url?.absoluteString == "http://localhost:9999/v1/chat/completions",
      "local service accepts no key and never inherits remote credentials")
    let scripted = Scripted()
    let engine = Engine(
      box.db, api: scripted, settings: Settings("MODEL_PROVIDER=qwenwork"), now: { base })
    try scripted.queue(.profile, profile)
    let _: Person = try await engine.call(.profile, "", [:])
    try check(
      try box.db.run("SELECT model, result FROM calls") == [[Settings.qwenModel, "ok"]],
      "keyless QwenWork calls use the same ledger")
    engine.settings = astra
    try scripted.queue(.profile, profile)
    let _: Person = try await engine.call(.profile, "", [:])
    try check(
      try box.db.run("SELECT model FROM calls ORDER BY id") == [[Settings.qwenModel], [Settings.astraModel]]
        && Mailbox(db: box.db, engine: engine).page().used == 2,
      "Astra shares the same daily usage count and keeps its own model ID")
  }
}
