import Foundation
import NaturalLanguage

extension Engine {
  // Catch explicit same-day completed actions that contradict the postal clock.
  // Storytelling about yesterday and future plans must remain possible.
  static func timeConflict(_ body: String, at time: Tick, zone: TimeZone = town) -> String? {
    func local(_ t: Tick) -> String { stamp(t, zone: zone) }
    let hour = Int(local(time).dropFirst(11).prefix(2)) ?? 24
    let periods = [
      ("早上", 5), ("上午", 8), ("中午", 11), ("下午", 13), ("傍晚", 16), ("晚上", 18), ("今晚", 18), ("夜里", 20),
    ]
    for line in body.components(separatedBy: CharacterSet(charactersIn: "。！？\n")) {
      let clause = line.trimmingCharacters(in: .whitespaces)
      for (label, start) in periods where hour < start {
        let begins =
          clause.hasPrefix(label) || clause.hasPrefix("今天" + label)
          || clause.hasPrefix("我今天" + label)
        guard begins,
          ![
            "打算", "准备", "要是", "或许", "希望", "可能", "计划", "如果", "想去", "明天", "昨天", "往常", "通常", "以前",
            "每天", "等到", "就要", "要去", "会去", "要等", "上周", "前天",
          ].contains(where: clause.contains)
        else { continue }
        if clause.range(of: "(了|过了|完了|回来后|回到家后|刚刚|刚从)", options: .regularExpression) != nil {
          return "现在是" + local(time) + "。‘" + String(clause.prefix(45)) + "’疑似提前叙述今天" + label
            + "的经历。明确真实的过去日期、改成计划，或删去并修订后文。"
        }
      }
    }
    return nil
  }

  // Use word boundaries, not substring chopping. Only expand phrases the reader
  // actually used in the letter on the desk, never a guess from the model.
  static func shortCue(_ cue: String) -> String? {
    guard (3...12).contains(cue.count),
      cue.range(of: #"^\p{Han}+$"#, options: .regularExpression) != nil else { return nil }
    let words = NLTokenizer(unit: .word)
    words.setLanguage(.simplifiedChinese)
    words.string = cue
    let parts = words.tokens(for: cue.startIndex..<cue.endIndex)
    guard parts.count == 2, cue[parts[1]].count >= 2 else { return nil }
    return String(cue[parts[1]])
  }

  // Retrieval is constrained to committed experiences. A source number is checked
  // again before quoting a letter or passing it to a separate task.
  func candidates(_ j: Composition) throws -> [[String]] {
    guard let w = try db.world() else { throw Problem.invalid }
    let fields =
      "SELECT id,time,kind,substr(content,1,3000),recalls,lastRecall,source FROM history WHERE time<=?"
    var rows = try db.run(
      fields + " AND kind IN ('对方来信','自己寄出','私稿') ORDER BY id DESC LIMIT 8", [j.time])
    rows += try db.run(fields + " AND kind='生活' ORDER BY id DESC LIMIT 5", [j.time])
    let opened = try onDesk(j)
    var expanded = Set<String>()
    for cue in j.cues.prefix(5) where !cue.isEmpty {
      rows += try db.run(
        fields + " AND instr(content,?)>0 ORDER BY id DESC LIMIT 4",
        [j.time, String(cue.prefix(32))])
      if let opened, expanded.count < 2, opened.text.contains(cue),
        let word = Self.shortCue(cue), expanded.insert(word).inserted
      {
        rows += try db.run(
          fields + " AND kind='对方来信' AND source<>? AND instr(content,?)>0 ORDER BY id DESC LIMIT 2",
          [j.time, opened.id, word])
      }
    }
    var seen = Set<String>()
    return try rows.filter { r in
      if r[2] == "对方来信" {
        guard let id = Int(r[6]), try known(id, by: j.time) != nil else { return false }
      }
      return seen.insert(r[0]).inserted
    }.prefix(22).map { r in
      [r[0], w.local(Double(r[1]) ?? 0), r[2], r[3], r[4], Double(r[5]).map(w.local) ?? "无", r[6]]
    }
  }

  // Match one existing passage. A stale proposal or an invalid reference has
  // no effect on the other memories, the decision to write, or the rest of the relationship.
  private func revise(
    _ w: inout World, _ change: Memories.Revision?, basedOn evidence: Set<Int>, at time: Tick
  ) throws -> String? {
    guard let change, !change.basis.isEmpty, Set(change.basis).isSubset(of: evidence),
      Set(change.basis).count == change.basis.count
    else { return nil }
    let old = change.before.trimmingCharacters(in: .whitespacesAndNewlines)
    let new = change.after.trimmingCharacters(in: .whitespacesAndNewlines)
    let ends = CharacterSet(charactersIn: "。！？；!?;").union(.newlines)
    guard old != new, old.count >= 2, (2...120).contains(new.count),
      old.dropLast().rangeOfCharacter(from: ends) == nil,
      new.dropLast().rangeOfCharacter(from: ends) == nil,
      w.relationship.components(separatedBy: old).count == 2
    else { return nil }
    w.relationship = w.relationship.replacingOccurrences(of: old, with: new)
    try db.record("改观", "依据经历 \(try json(change.basis)) 她现在的看法是\(new)", at: time)
    return new
  }

  func remember(_ w: inout World, _ job: Composition) async throws {
    var j = job
    let rows = try candidates(j)
    var data = try baseline(w, at: j.time)
    data["打算"] = j.motive
    if let id = j.justOpened { data["这次刚拆开的信"] = "来信编号 \(id)" }
    data["候选：编号、时间、出处、内容、回忆次数、上次回忆、关联信号"] = try json(rows)
    let memory: Memories = try await call(.memory, Instructions.memory, data)
    guard !memory.scene.isEmpty else { throw Problem.malformed }
    var fragments = [memory.scene]
    var used = Set<Int>(), evidence = Set<Int>()
    try db.atomic {
      for item in memory.recalled {
        guard let row = rows.first(where: { $0[0] == String(item.id) }),
          !item.impression.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
          used.insert(item.id).inserted
        else { continue }
        if row[2] == "生活" { evidence.insert(item.id) }
        var fragment = row[2] + "（" + row[1] + "）" + item.impression
        if row[2] == "对方来信" {
          guard let id = Int(row[6]), let m = try known(id, by: j.time) else { throw Problem.invalid }
          evidence.insert(item.id)
          // The letter on the desk is supplied separately, even if omitted here.
          // Neither consulting it nor a review is another memory or reread.
          if id == j.justOpened { continue }
          fragment += " 来信编号 \(id)，邮戳 " + m.stamp
          j.references.append(id)
          if item.reread {
            fragment += " 主动重读原文：" + m.text
            try db.record("重读", item.impression, at: j.time, source: id)
          }
        }
        fragments.append(fragment)
        try db.run(
          "UPDATE history SET recalls=recalls+1,lastRecall=? WHERE id=?", [j.time, item.id])
        try db.record("想起", "出处 \(item.id) " + item.impression, at: j.time)
      }
      if let view = try revise(&w, memory.revision, basedOn: evidence, at: j.time) {
        fragments.append("她自己刚有的看法（不能充当对方原话）：" + view)
      }
      w.lastReflection = j.time
      if let impulse = memory.impulse, !impulse.isEmpty {
        if j.motive.isEmpty { j.motive = impulse }
        fragments.append("此刻想写：" + impulse)
      } else if j.motive.isEmpty {
        w.job = nil
        try db.save(w)
        return
      }
      j.context = fragments.joined(separator: "\n")
      w.job = j
      try db.save(w)
    }
  }
  // Rebuild from immutable mail, not "latest received". The reader may have
  // opened a later envelope first. Revisions use the same event cutoff.
  private func onDesk(_ j: Composition) throws -> Mail? {
    guard !j.first, let id = j.justOpened else { return nil }
    guard let m = try known(id, by: j.time, justOpened: true) else { throw Problem.invalid }
    return m
  }
  func includeExchange(
    _ j: inout Composition, in data: inout [String: String]
  ) throws {
    guard let m = try onDesk(j) else { return }
    let id = m.id
    if !j.references.contains(id) { j.references.append(id) }
    data["刚刚拆开的来信原文（编号 \(id)）"] = m.text
    guard let w = try db.world() else { throw Problem.invalid }
    let city = w.geography?.location(at: j.time)
    let atReader = stamp(m.sent, zone: city?.zone ?? town)
    data["这封来信的时间"] =
      "对方邮戳 \(m.stamp)，换算到\(city?.name ?? "日本")是 \(atReader)。你在当地时间 \(w.local(j.time)) 拆开。"
    // Review already receives the last three actual postings, including this one.
    if j.draft == nil, let previous = try db.letters(
      "received=1 AND sent<=? ORDER BY sent DESC,id DESC LIMIT 1", [j.time]
    ).first {
      data["自己上一封寄出的信（\(previous.stamp)）"] = previous.text
      if previous.sent >= m.sent {
        data["邮路交错"] = "对方寄出这封信时还没见到你的上一封。"
      }
    }
  }
  func compose(_ w: inout World, _ job: Composition) async throws {
    var j = job
    let t = now()
    if !j.first && (t - j.time > 1800 || w.local(t).prefix(10) != w.local(j.time).prefix(10)) {
      w.held = j.motive
      w.job = nil
      w.next = min(w.next, t)
      try db.save(w)
      return
    }
    if j.context == nil {
      if !j.first {
        try await remember(&w, j)
        return
      }
      let week = try db.run(
        "SELECT time,content FROM history WHERE kind='生活' AND time<=? ORDER BY id", [j.time])
      guard !week.isEmpty else { throw Problem.exhausted }
      j.context = week.map { w.local(Double($0[0]) ?? 0) + " " + $0[1] }.joined(separator: "\n")
    }
    var data = [
      "初始档案": try json(w.person), "初始职业": w.occupation, "此刻": w.dated(t), "所知": j.context ?? "",
      "通信": j.first
        ? "首信：号码随手填在信封上，正文不用抄号码。不知是否有人收到，完全不认识对方。从所给七天经历取材，注意当前日期。" : "相识后，依据当时所知，自己决定写多少。",
    ]
    try includeExchange(&j, in: &data)
    if j.draft == nil {
      // The reader cannot see her private impulse. Do not offer it as evidence to the reviewer.
      if j.first && j.attempt < 3 && !j.motive.isEmpty { data["她想写的缘由"] = j.motive }
      if j.attempt == 3 {
        data["换题"] = "避开上一稿的题材，改写同一周另一件已经发生的小事，按新题材重新找出写给陌生人的缘由。只能写一次。"
      } else if j.first && j.attempt == 2 {
        data["简化"] = "仅保留一件确定的小事，简短、朴素，避免争议的因果和引语。"
      }
      if j.attempt > 0 { data["修订要求"] = j.correction }
      if j.attempt == 3 {
        data.removeValue(forKey: "修订要求")
        data["上一题（避开此题材，勿继承文字）"] = String(
          j.correction.components(separatedBy: "上次未寄的稿件（不是事实来源）：").last?.prefix(160) ?? "")
      }
      var prompt = j.first ? Instructions.firstWrite + "\n" + Instructions.write : Instructions.write
      if !j.first && j.justOpened != nil { prompt += "\n" + Instructions.reply }
      let draft: Manuscript = try await call(.write, prompt, data)
      guard ["send", "hold", "drop"].contains(draft.action), !j.first || draft.action == "send"
      else { throw Problem.malformed }
      if draft.action != "send" {
        w.job = nil
        w.held = draft.action == "hold" ? j.motive : ""
        try db.atomic {
          if draft.action == "hold" { try db.record("私稿", draft.text, at: j.time) }
          try db.save(w)
        }
        return
      }
      j.draft = draft
      w.job = j
      try db.save(w)
      return
    }
    guard let draft = j.draft else { throw Problem.invalid }
    var valid = !draft.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && t >= j.time
    for id in draft.sources {
      if !j.references.contains(id) || j.first {
        valid = false
        break
      }
      if id == j.justOpened { continue }
      guard let m = try known(id, by: j.time) else {
        valid = false
        break
      }
      data["核对来信 \(id)"] = m.text
    }
    data["待审全文"] = draft.text
    data["已核验来源编号"] = try json(j.references)
    data["寄信人眼下能见的拆信记录"] = try json(
      db.run(
        "SELECT id,stamp,opened FROM mail WHERE received=0 AND opened<=? ORDER BY opened DESC LIMIT 8",
        [j.time]
      ).map { [$0[0], $0[1], w.local(Double($0[2]) ?? 0)] })
    data["核对近期真实寄出"] = try json(
      db.run(
        "SELECT stamp,text FROM mail WHERE received=1 AND sent<=? ORDER BY sent DESC,id DESC LIMIT 3",
        [j.time]))
    if !j.first { data["候选出处仅供核查，不代表记得"] = try json(candidates(j)) }
    let result: Verdict
    if !valid {
      result = Verdict(ok: false, reason: "正文空白或引用了当时不可见的信件。")
    } else if let conflict = Self.timeConflict(draft.text, at: t, zone: w.zone) {
      result = Verdict(ok: false, reason: conflict)
    } else {
      let prompt = j.first ? Instructions.firstReview : Instructions.letterReview
      let review: Verdict = try await call(.letterReview, prompt, data)
      let quote = review.motiveQuote?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      if j.first && review.ok && (quote.isEmpty || !draft.text.contains(quote)) {
        result = Verdict(ok: false, reason: "正文里没找到可核实的缘由。请顺着这件事说说，怎么想起写给一个不认识的人。")
      } else if !j.first && (review.reason == "记忆" || !(review.memoryQuote ?? "").isEmpty) {
        // The reviewer sees evidence the writer may have forgotten. Only a quote
        // verified against this draft may return from a memory rejection.
        let line = review.memoryQuote ?? ""
        let whereToEdit = !line.isEmpty && draft.text.contains(line) ? "检查「\(line)」。" : ""
        result = Verdict(ok: false, reason: whereToEdit
          + "记不清只谈自己，别断定对方没提过。转述对方旧事要在所知中找到对应来信并列入 sources，找不到就删去相关断言及连带后文。")
      } else {
        result = review
      }
    }
    if result.ok {
      let sent = now()
      guard sent >= j.time else { throw Problem.invalid }
      if w.local(t).prefix(10) != w.local(sent).prefix(10) || sent - t > 1800 {
        j.draft = nil
        w.job = j
        try db.save(w)
        return
      }
      w.job = nil
      w.held = ""
      w.failures = 0
      w.firstSent = true
      try db.atomic {
        try db.insert(
          draft.text, received: true, at: sent,
          delay: j.first ? max(0, w.deadline - sent) : Double.random(in: Mail.transit))
        try db.record("自己寄出", draft.text, at: sent, source: db.lastID)
        try db.save(w)
      }
    } else {
      j.attempt += 1
      j.correction = result.reason + "\n上次未寄的稿件（不是事实来源）：" + draft.text
      j.draft = nil
      if j.attempt < (j.first ? 4 : 3) {
        w.job = j
      } else if j.first {
        w.job = j
        w.issue = Problem.exhausted.hint
        w.retry = Double.greatestFiniteMagnitude
      } else {
        w.job = nil
        w.held = j.motive
        w.next = min(w.next, t + 12 * 3600)
      }
      try db.save(w)
    }
  }
}
