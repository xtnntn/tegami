import Foundation

@MainActor final class Engine {
  let db: Store, api: Model
  let now: () -> Tick
  var settings: Settings
  var busy = false
  var didWork = false
  init(_ db: Store, api: Model, settings: Settings, now: @escaping () -> Tick) {
    self.db = db
    self.api = api
    self.settings = settings
    self.now = now
  }
  func call<T: Decodable>(_ role: Role, _ prompt: String, _ data: [String: String]) async throws
    -> T
  {
    try Task.checkCancellation()
    let settings = self.settings
    if let issue = settings.issue { throw issue }
    let world = try db.world()
    let geo = world?.geography
    let day = String(stamp(now(), zone: world?.quotaZone ?? town).prefix(10))
    let count = try db.run("SELECT COUNT(*) FROM calls WHERE day=?", [day])[0][0]
    guard (Int(count) ?? 0) < settings.limit else { throw Problem.budget }
    try db.run(
      "INSERT INTO calls(time,day,task,model,result) VALUES(?,?,?,?,?)",
      [now(), day, role.rawValue, settings.model(for: role), "started"])
    let id = db.lastID
    do {
      var instruction = (geo?.setting ?? Instructions.setting) + "\n" + prompt
      if let w = world, let geo {
        instruction += "\n" + geo.guidance(role, before: w.cursor < w.registration || prompt == Instructions.choose)
      }
      let a = try await api.generate(role, instruction, json(data), settings: settings)
      try Task.checkCancellation()
      try db.run(
        "UPDATE calls SET input=?,output=?,result='ok' WHERE id=?", [a.input, a.output, id])
      return try decode(T.self, a.body)
    } catch {
      try db.run(
        "UPDATE calls SET result=? WHERE id=?", [(error as? Problem ?? .network).hint, id])
      throw error
    }
  }

  // Each completed step commits its cursor. Delivery is a projection of due times,
  // so neither network trouble nor a replay can delay or duplicate existing mail.
  func step() async throws -> Bool {
    didWork = false
    guard !busy, var w = try db.world(), w.retry <= now() else { return false }
    busy = true
    didWork = true
    defer { busy = false }
    do {
      w.issue = ""
      w.retry = 0
      if w.person == nil {
        let p: Person = try await call(
          .profile, w.geography?.profilePrompt ?? Instructions.profile,
          ["职业": w.occupation, "日期": w.dated(w.cursor)])
        if let city = w.geography?.origin {
          guard p.place == city.name, p.grewUp == city.name else { throw Problem.wrongCity }
        } else if !p.place.hasPrefix("日本") { throw Problem.malformed }
        guard !p.name.isEmpty, !p.voice.isEmpty, !p.background.isEmpty,
          !p.background.contains("公交车司机")
        else { throw Problem.malformed }
        w.person = p
      } else if let job = w.job {
        try await compose(&w, job)
        return true
      } else if w.cursor >= w.registration && !w.firstSent {
        w.job = Composition(time: w.registration, first: true, motive: "", cues: [])
      } else {
        guard let target = try target(w), target <= now() else {
          didWork = false
          return false
        }
        try await live(&w, at: target)
        return true
      }
      w.failures = 0
      try db.save(w)
      return true
    } catch is CancellationError { throw CancellationError() } catch {
      try Task.checkCancellation()
      let problem = error as? Problem ?? .network
      if problem == .storage { throw problem }
      guard var original = try db.world() else { throw Problem.storage }
      original.failures += 1
      original.issue = problem.hint
      var pause = min(3600, 30 * pow(2, Double(min(original.failures, 8) - 1)))
      if problem == .budget { pause = 900 }
      if problem == .missingKey || problem == .configuration { pause = 300 }
      original.retry = now() + pause
      try db.save(original)
      return false
    }
  }
  func target(_ w: World) throws -> Tick? {
    if let pending = w.pendingTime { return pending }
    if w.cursor < w.registration { return min(w.next, w.registration) }
    var due = min(w.next, w.planAt ?? .infinity, w.checkAt ?? .infinity)
    if let row = try db.run(
      "SELECT MIN(due) FROM mail WHERE received=0 AND opened IS NULL AND due>?", [w.cursor]
    ).first,
      let arrival = Double(row[0])
    {
      // A delivery creates an opportunity, without itself opening the envelope.
      due = min(due, arrival + 600)
    }
    return max(w.cursor, due)
  }
  func baseline(_ w: World, at t: Tick) throws -> [String: String] {
    let events = try db.run(
      "SELECT time,content FROM history WHERE kind='生活' AND time<=? ORDER BY id DESC LIMIT 3", [t])
    return [
      "初始档案": try json(w.person), "初始职业": w.occupation, "上次": w.dated(w.cursor),
      "截止": w.dated(t),
      "近况": w.state, "关系": w.relationship, "计划": w.plan, "此次安排": w.reason,
      "计划时间": w.planAt.map(w.local) ?? "无",
      "近期亲历": events.reversed().map {
        w.local(Double($0[0]) ?? 0) + " " + ((try? decode([String: String].self, $0[1]))?["经过"] ?? "")
      }.joined(separator: "\n"),
    ]
  }
  func live(_ w: inout World, at t: Tick) async throws {
    let before = w.cursor < w.registration
    let envelopes = try db.run(
      "SELECT id,stamp FROM mail WHERE received=0 AND due<=? AND opened IS NULL ORDER BY id", [t])
    var data = try baseline(w, at: t)
    data["阶段"] = before ? (t == w.registration ? "相识前七天末，产生首信动机" : "相识前，不通信") : "正常生活"
    if before && t == w.registration {
      data["首信动机"] = Instructions.firstMotive + "把具体缘由填入 motive，不代写信件。"
    }
    var choice = w.pendingChoice
    if choice == nil && w.geography?.away != true && !envelopes.isEmpty && w.fresh == nil && !before && (w.checkAt ?? 0) <= t {
      let pick: EnvelopeChoice = try await call(
        .life, Instructions.choose,
        [
          "她": try json(w.person), "当前": w.dated(t), "生活": w.state, "关系": w.relationship,
          "安排": w.plan, "可选编号及邮戳": try json(envelopes),
        ])
      guard pick.open == 0 || envelopes.contains(where: { $0[0] == String(pick.open) }) else {
        throw Problem.malformed
      }
      choice = pick
      w.pendingTime = t
      w.pendingChoice = pick
      // Commit the act of reading before disclosing a single byte to the model.
      if pick.open != 0 {
        w.fresh = pick.open
        w.checkAt = envelopes.count > 1 ? t + 120 : nil
        try db.atomic {
          try db.run(
            "UPDATE mail SET opened=? WHERE id=? AND received=0 AND due<=? AND opened IS NULL",
            [t, pick.open, t])
          guard let m = try known(pick.open, by: t) else { throw Problem.invalid }
          try db.record("对方来信", m.text, at: t, source: m.id)
          try db.save(w)
        }
        return
      }
      try db.save(w)
    }
    if let pick = choice { data["此刻的动作"] = try json(pick) }
    data["未寄的心事"] = w.held
    data["已拆信的记录：编号、拆阅当地时间"] = try json(
      db.run(
        "SELECT id,opened FROM mail WHERE received=0 AND opened<=? ORDER BY opened DESC LIMIT 4",
        [t]
      ).map { [$0[0], w.local(Double($0[1]) ?? 0)] })
    data["最近实际寄出邮戳"] =
      try db.run(
        "SELECT stamp FROM mail WHERE received=1 AND sent<=? ORDER BY id DESC LIMIT 1", [t]
      ).first?.first ?? "尚无"
    if let id = w.fresh {
      guard let m = try known(id, by: t) else { throw Problem.invalid }
      data["刚拆开的信"] = "编号 \(m.id) " + m.stamp + "\n" + m.text
    }
    if let note = w.rejected { data["前次被否决的理由"] = note + "。重新推演一次，可平静度过。" }
    var d: Day
    if let candidate = w.pendingDay {
      d = candidate
    } else {
      d = try await call(.life, Instructions.life, data)
    }
    d.open = w.fresh ?? 0
    if d.open != 0 { d.check = true }
    let validOpen = d.open == 0 || (d.check && !before && d.open == w.fresh)
    let changesPlace = !(d.arrived ?? "").isEmpty || d.moved == true
    let arrival = w.geography?.arrival(d, at: t)
    var verdict = Verdict(ok: false, reason: "拆阅编号、时序、近况或重大变化依据不成立")
    if changesPlace && (before || arrival == nil || d.open != 0) {
      verdict.reason = "到达地点无资料、未实际抵达，或同一刻在家拆信。请保留原地点重新推演。"
    } else if validOpen && !d.state.isEmpty && (!d.major || (!d.cause.isEmpty && !d.effect.isEmpty)) {
      let risk =
        d.major
        || [
          "失业", "离职", "辞职", "升职", "晋升", "关停", "倒闭", "去世", "重病", "搬家", "结婚", "分手", "裁员", "转职", "辞退",
          "车祸", "破产",
        ].contains { (d.event + d.state).contains($0) }
      let sensitive =
        d.open != 0 || w.fresh != nil || t == w.registration
        || ["已寄", "投递", "寄出", "写好", "封好", "拆开", "读了信"].contains {
          (d.event + d.reaction).contains($0)
        }
      let checkPlace = w.geography != nil && ["迁居", "搬到", "搬去", "移居", "定居", "抵达"].contains {
        (d.event + d.state).contains($0)
      }
      if changesPlace || checkPlace || risk || sensitive {
        if let arrival, let destinationZone = arrival.city.zone {
          data["抵达地点"] = arrival.city.fullName + "，当地时间" + promptTime(t, zone: destinationZone)
            + "。" + arrival.city.facts.joined()
        }
        w.pendingTime = t
        w.pendingDay = d
        try db.save(w)
        data["候选"] = try json(d)
        verdict = try await call(.eventReview, Instructions.eventReview, data)
      } else {
        verdict = Verdict(ok: true, reason: "")
      }
    }
    w.pendingDay = nil
    w.pendingTime = nil
    w.failures = 0
    if !verdict.ok {
      if w.rejected == nil {
        w.rejected = verdict.reason
        w.pendingTime = t
      } else {
        w.rejected = nil
        w.pendingChoice = nil
        w.cursor = t
        w.next = t + 6 * 3600
        w.checkAt = nil
        if let p = w.planAt, p <= t { w.planAt = w.next }
        w.fresh = nil
        w.reason = "上次无已确认的新进展，按原安排继续"
      }
      try db.save(w)
      return
    }
    w.rejected = nil
    w.pendingChoice = nil
    if (w.checkAt ?? 0) <= t || envelopes.isEmpty { w.checkAt = nil }
    if let pick = choice, pick.open == 0 {
      w.checkAt = t + min(72, max(1, pick.laterHours > 0 ? pick.laterHours : d.nextHours)) * 3600
    } else if d.open != 0 && envelopes.count > 1 {
      w.checkAt = t + 120
    } else if w.fresh != nil && !envelopes.isEmpty {
      w.checkAt = t + 120
    }
    w.cursor = t
    if let arrival {
      w.geography?.arrivals.append(arrival)
      if w.geography?.away == false && !envelopes.isEmpty { w.checkAt = t + 600 }
    }
    w.state = d.state
    w.relationship = d.relationship
    w.plan = d.plan
    w.reason = d.reason
    w.planAt = d.planHours > 0 && !d.plan.isEmpty ? t + max(0.25, d.planHours) * 3600 : nil
    let hours = min(72, max(before ? 12 : 1, d.nextHours > 0 ? d.nextHours : 24))
    w.next = min(t + hours * 3600, w.planAt ?? .infinity)
    if t < w.registration { w.next = min(w.registration, w.next) }
    let read = w.fresh
    w.fresh = nil
    let association =
      read != nil || (!d.cues.isEmpty && t - (w.lastReflection ?? 0) > 24 * 3600 && !before)
    if before && t == w.registration {
      w.job = Composition(time: t, first: true, motive: d.motive, cues: d.cues)
    } else if !before && (!d.motive.isEmpty || association) {
      if now() - t > 1800 {
        // Never post on the basis of a stale decision made during replay.
        if !d.motive.isEmpty { w.held = d.motive }
        w.next = min(w.next, now())
      } else {
        w.job = Composition(time: t, first: false, motive: d.motive, cues: d.cues, justOpened: read)
      }
    }
    try db.atomic {
      try db.record(
        "生活", try json(["经过": d.event, "反应": d.reaction, "后果": d.effect, "计划": d.plan]), at: t,
        source: read)
      try db.save(w)
    }
  }
  func known(_ id: Int, by t: Tick, justOpened: Bool = false) throws -> Mail? {
    try db.letters(
      "id=? AND received=0 AND opened \(justOpened ? "=" : "<=") ? AND due<=? AND sent<=?",
      [id, t, t, t]
    ).first
  }
}
