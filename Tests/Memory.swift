import Foundation

extension Suite {
  @MainActor static func memoryContinuity(_ root: URL) async throws {
    let path = root.appendingPathComponent("old-letters.sqlite")
    let db = try Store(path)
    let api = Scripted()
    let engine = Engine(db, api: api, settings: mock, now: { base })
    func incoming(_ text: String, at t: Tick) throws -> Int {
      try db.insert(text, received: false, at: t - 500, delay: 100)
      let id = db.lastID
      try db.run("UPDATE mail SET opened=? WHERE id=?", [t, id])
      try db.record("对方来信", text, at: t, source: id)
      return id
    }
    var w = world()
    try db.save(w)
    _ = try incoming("词典上写着小鹿。", at: base - 4000)
    try db.record("生活", json(["经过": "我以为对方会买。"]), at: base - 3500)
    let corrected = try incoming("我把词典放回去了。", at: base - 3000)
    let experience = db.lastID
    for i in 1...8 { _ = try incoming("这封聊下雨。", at: base - Double(2000 - i)) }
    try db.insert("词典背面有没拆过的秘密", received: false, at: base - 700, delay: 100)
    let sealed = db.lastID
    let fresh = try incoming("我后来提过那本旧词典吗？", at: base)
    var j = Composition(time: base, first: false, motive: "回信", cues: ["旧词典"], justOpened: fresh)
    let hits = try engine.candidates(j)
    try check(hits.suffix(2).map { $0[6] } == ["2", "1"] && hits.count == 11,
      "short name recovers only the two earlier opened letters, not another envelope")
    j.justOpened = nil
    try check(try engine.candidates(j).count == 9, "no fallback using guessed or older envelope")
    for wrong in [corrected, sealed] {
      j.justOpened = wrong
      do {
        try await engine.remember(&w, j)
        throw Problem.storage
      } catch Problem.invalid {}
    }
    try check(api.requests.isEmpty, "reject an older or unopened envelope before asking the model")
    j.justOpened = fresh
    j.cues = ["新词典"]
    try check(try engine.candidates(j).count == 9, "guessed modifier cannot trigger a wider search")
    j.cues = ["旧词典"]
    w.job = j
    try db.save(w)
    try api.queue(.memory, Memories(recalled: [
      Recall(id: experience, impression: "对方把词典放回去了。", reread: false),
      Recall(id: experience, impression: "重复", reread: true),
    ], scene: "吃过晚饭"))
    _ = try await engine.step()
    try check(try db.world()?.job?.references == [corrected] && experience != corrected,
      "bind the recalled correction to the mail ID, not the history ID")
    try api.queue(.write, Manuscript(action: "send", text: "你没说过呀。", sources: [fresh]))
    try api.queue(.letterReview, Verdict(ok: false, reason: "记忆", memoryQuote: "你没说过呀。"))
    try api.queue(.write, Manuscript(action: "send", text: "我想不起来了。", sources: []))
    try api.queue(.letterReview, Verdict(ok: false, reason: "不应泄露小鹿", memoryQuote: "小鹿"))
    try api.queue(.write, Manuscript(action: "send", text: "你说放回去了。", sources: [corrected]))
    try api.queue(.letterReview, yes)
    let resumed = Engine(try Store(path), api: api, settings: mock, now: { base + 1 })
    for _ in 0..<6 { _ = try await resumed.step() }
    let writes = try api.requests.filter { $0.0 == .write }.map { try decode([String:String].self, $0.1) }
    let checks = try api.requests.filter { $0.0 == .letterReview }.map { try decode([String:String].self, $0.1) }
    try check(writes.count == 3 && writes[1]["修订要求"]?.contains("检查「你没说过呀。」") == true
      && writes.allSatisfy { !$0.values.contains { $0.contains("小鹿") } },
      "only draft quotes pass back from memory review, never forgotten details")
    try check(checks.first?["核对来信 2"] == nil && checks.last?["核对来信 2"] == "我把词典放回去了。"
      && api.requests.allSatisfy { !$0.1.contains("没拆过的秘密") },
      "audit distinguishes available sources from cited originals at the opening cutoff")
    try check(try db.letters("received=1").map(\.text) == ["你说放回去了。"]
      && db.run("SELECT kind FROM history WHERE kind IN ('想起','重读')") == [["想起"]],
      "only approved revision posted, no extra recall for audit or revision")
    try await reflection(root)
  }

  @MainActor static func reflection(_ root: URL) async throws {
    let path = root.appendingPathComponent("reflection.sqlite")
    let db = try Store(path)
    let api = Scripted()
    var now = base
    let engine = Engine(db, api: api, settings: mock, now: { now })
    let old = "我以为辞职对小满很轻松。"
    let new = "我读着觉得轻松，其实拿不准小满当时的心情。"
    let other = "我们还聊过手冲咖啡。"
    var w = world()
    w.relationship = old + other
    w.job = Composition(time: base, first: false, motive: "", cues: ["工作"])
    try db.save(w)
    try db.record("生活", json(["经过": "妹妹说我想得开。"]), at: base)
    try db.record("私稿", "我猜小满很开心。", at: base)
    try db.record("生活", json(["经过": "没有想起这件事。"]), at: base)
    let recalled = [Recall(id: 1, impression: "说得轻松", reread: false),
                    Recall(id: 2, impression: "我猜的", reread: false)]
    func memory(_ from: String, _ to: String, _ ids: [Int]) -> Memories {
      Memories(recalled: recalled, scene: "准备休息", impulse: "",
        revision: .init(before: from, after: to, basis: ids))
    }
    let invalid = [
      memory(old, new, []), memory(old, new, [2]), memory(old, new, [1, 3]),
      memory(old, new, [1, 1]), memory(old, new, [99]), memory(old + other, new, [1]),
      memory("没有的原话", new, [1]), memory(old, String(repeating: "想", count: 121), [1]),
      memory(old, "", [1]), memory(old, "另一个话题。新的约定。", [1]),
    ]
    for proposal in invalid {
      try db.save(w)
      try api.queue(.memory, proposal)
      _ = try await engine.step()
      guard try db.world()?.relationship == old + other else { throw Problem.invalid }
    }
    try check(try db.run("SELECT id FROM history WHERE kind='改观'").isEmpty,
      "ignore drafts, unselected evidence, unknown basis, stale text and multi-topic rewrites")
    let legacy = try decode(Memories.self, #"{"scene":"休息","recalled":[],"revision":{"basis":"bad"}}"#)
    try check(legacy.revision == nil, "malformed optional revision does not lose the memory")
    try db.save(w)
    let beforeFailure = try db.run("SELECT id,recalls,lastRecall FROM history ORDER BY id")
    try db.run("CREATE TRIGGER stopChange BEFORE INSERT ON history WHEN NEW.kind='改观' BEGIN SELECT RAISE(ABORT,'test'); END")
    try api.queue(.memory, memory(old, new, [1]))
    do {
      _ = try await engine.step()
      throw Problem.invalid
    } catch Problem.storage {}
    try check(try db.world()?.relationship == old + other && db.world()?.job != nil
      && db.run("SELECT id,recalls,lastRecall FROM history ORDER BY id") == beforeFailure,
      "failure rolls back both the reflection and its effect")
    try db.run("DROP TRIGGER stopChange")
    now += 60
    try api.queue(.memory, memory(old, new, [1]))
    _ = try await engine.step()
    let reopened = try Store(path)
    guard let after = try reopened.world() else { throw Problem.invalid }
    try check(try after.relationship == new + other && after.job == nil && after.lastReflection == base
      && reopened.letters().isEmpty && reopened.drafts().isEmpty
      && reopened.run("SELECT count(*) FROM history WHERE kind='改观'") == [["1"]]
      && reopened.run("SELECT count(*) FROM history WHERE kind='私稿'") == [["1"]],
      "one corrected belief survives restart without posting or changing another topic")
    for i in 1...5 {
      try reopened.record("生活", json(["经过":"晾衣服。"]), at: base + Double(i) * 3600)
    }
    now = base + 86400
    let tomorrow = Engine(reopened, api: api, settings: mock, now: { now })
    try api.queue(.life, day())
    _ = try await tomorrow.step()
    let actual = try decode([String:String].self, api.requests.last!.1)
    try check(api.requests.last?.0 == .life && actual["关系"] == new + other
      && actual["近期亲历"]?.contains("妹妹") == false,
      "the changed view reaches the next life step after the trigger leaves recent history")

    let immediate = try Store(root.appendingPathComponent("changed-and-writing.sqlite"))
    w.job?.motive = "回信"
    try immediate.save(w)
    try immediate.record("生活", json(["经过": "妹妹说我想得开。"]), at: base)
    let writing = Engine(immediate, api: api, settings: mock, now: { base })
    try api.queue(.memory, memory(old, new, [1]))
    _ = try await writing.step()
    let saved = try immediate.world()
    try check(saved?.job?.context?.contains("她自己刚有的看法（不能充当对方原话）：" + new) == true
      && saved?.job?.references == [] && saved?.relationship == new + other,
      "same-evening writing receives the new impression without a fabricated letter source")
  }
}
