import Foundation

extension Engine {
  // Catch explicit same-day completed actions that contradict the postal clock.
  // Storytelling about yesterday and future plans must remain possible.
  static func timeConflict(_ body: String, at time: Tick) -> String? {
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

  // Retrieval is constrained to committed experiences. A source number is checked
  // again before quoting a letter or passing it to a separate task.
  func candidates(_ j: Composition) throws -> [[String]] {
    let fields =
      "SELECT id,time,kind,substr(content,1,3000),recalls,lastRecall,source FROM history WHERE time<=?"
    var rows = try db.run(
      fields + " AND kind IN ('对方来信','自己寄出','私稿') ORDER BY id DESC LIMIT 8", [j.time])
    rows += try db.run(fields + " AND kind='生活' ORDER BY id DESC LIMIT 5", [j.time])
    for cue in j.cues.prefix(5) where !cue.isEmpty {
      rows += try db.run(
        fields + " AND instr(content,?)>0 ORDER BY id DESC LIMIT 4",
        [j.time, String(cue.prefix(32))])
    }
    var seen = Set<String>()
    return try rows.filter { r in
      if r[2] == "对方来信" {
        guard let id = Int(r[6]), try known(id, by: j.time) != nil else { return false }
      }
      return seen.insert(r[0]).inserted
    }.prefix(22).map { r in
      [r[0], local(Double(r[1]) ?? 0), r[2], r[3], r[4], Double(r[5]).map(local) ?? "无", r[6]]
    }
  }
  func remember(_ w: inout World, _ job: Composition) async throws {
    var j = job
    let rows = try candidates(j)
    var data = try baseline(w, at: j.time)
    data["打算"] = j.motive
    data["候选：编号、时间、出处、内容、回忆次数、上次回忆、关联信号"] = try json(rows)
    let memory: Memories = try await call(.memory, Instructions.memory, data)
    guard !memory.scene.isEmpty else { throw Problem.malformed }
    var fragments = [memory.scene]
    var used = Set<Int>()
    try db.atomic {
      for item in memory.recalled {
        guard let row = rows.first(where: { $0[0] == String(item.id) }),
          used.insert(item.id).inserted
        else { continue }
        var fragment = row[2] + "（" + row[1] + "）" + item.impression
        if row[2] == "对方来信", let id = Int(row[6]), let m = try known(id, by: j.time) {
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
  func compose(_ w: inout World, _ job: Composition) async throws {
    var j = job
    let t = now()
    if !j.first && (t - j.time > 1800 || local(t).prefix(10) != local(j.time).prefix(10)) {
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
      j.context = week.map { local(Double($0[0]) ?? 0) + " " + $0[1] }.joined(separator: "\n")
    }
    var data = [
      "初始档案": try json(w.person), "初始职业": w.occupation, "此刻": local(t), "所知": j.context ?? "",
      "通信": j.first
        ? "首信：号码随手填在信封上，正文不用抄号码。不知是否有人收到，完全不认识对方。从所给七天经历取材，注意当前日期。" : "相识后，依据当时所知，自己决定写多少。",
    ]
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
      let prompt = j.first ? Instructions.firstWrite + "\n" + Instructions.write : Instructions.write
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
      ).map { [$0[0], $0[1], local(Double($0[2]) ?? 0)] })
    data["核对近期真实寄出"] = try json(
      db.run(
        "SELECT stamp,text FROM mail WHERE received=1 AND sent<=? ORDER BY id DESC LIMIT 3",
        [j.time]))
    if !j.first { data["候选出处仅供核查，不代表记得"] = try json(candidates(j)) }
    let result: Verdict
    if !valid {
      result = Verdict(ok: false, reason: "正文空白或引用了当时不可见的信件。")
    } else if let conflict = Self.timeConflict(draft.text, at: t) {
      result = Verdict(ok: false, reason: conflict)
    } else {
      let prompt = j.first ? Instructions.firstReview : Instructions.letterReview
      let review: Verdict = try await call(.letterReview, prompt, data)
      let quote = review.motiveQuote?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      if j.first && review.ok && (quote.isEmpty || !draft.text.contains(quote)) {
        result = Verdict(ok: false, reason: "正文里没找到可核实的缘由。请顺着这件事说说，怎么想起写给一个不认识的人。")
      } else {
        result = review
      }
    }
    if result.ok {
      let sent = now()
      guard sent >= j.time else { throw Problem.invalid }
      if local(t).prefix(10) != local(sent).prefix(10) || sent - t > 1800 {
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
          delay: j.first ? max(0, w.deadline - sent) : Double.random(in: 3600...10800))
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
