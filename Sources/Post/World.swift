import Foundation

struct Person: Codable {
  var name: String, place: String, background: String, voice: String
  var grewUp: String?
}
struct EnvelopeChoice: Codable {
  var open: Int
  var reason: String
  var laterHours: Double
}
struct Day: Codable {
  var event: String, reaction: String, state: String, relationship: String
  var plan: String, planHours: Double, nextHours: Double, reason: String
  var major: Bool, cause: String, effect: String
  var check: Bool, open: Int, motive: String, cues: [String]
  var arrived: String?, moved: Bool?
}
struct Verdict: Codable {
  var ok: Bool, reason: String
  var motiveQuote: String?
  var memoryQuote: String?
}
struct Recall: Codable {
  var id: Int, impression: String, reread: Bool
}
struct Memories: Codable {
  struct Revision: Codable {
    var before, after: String
    var basis: [Int]
  }
  var recalled: [Recall]
  var scene: String
  var impulse: String?
  var revision: Revision?
}
extension Memories {
  init(from decoder: Decoder) throws {
    let fields = try decoder.container(keyedBy: CodingKeys.self)
    recalled = try fields.decode([Recall].self, forKey: .recalled)
    scene = try fields.decode(String.self, forKey: .scene)
    impulse = try fields.decodeIfPresent(String.self, forKey: .impulse)
    // An unusable suggestion must not discard an otherwise valid memory or reply.
    revision = try? fields.decode(Revision.self, forKey: .revision)
  }
}
struct Manuscript: Codable {
  var action: String, text: String, sources: [Int]
  init(action: String, text: String, sources: [Int]) {
    self.action = action
    self.text = text
    self.sources = sources
  }
  enum CodingKeys: String, CodingKey { case action, text, sources }
  init(from decoder: Decoder) throws {
    let data = try decoder.container(keyedBy: CodingKeys.self)
    action = try data.decode(String.self, forKey: .action)
    text = try data.decode(String.self, forKey: .text)
    if let raw = try? data.decode([String].self, forKey: .sources) {
      sources = try raw.map {
        guard let n = Int($0) else { throw Problem.malformed }
        return n
      }
    } else {
      sources = try data.decode([Int].self, forKey: .sources)
    }
  }
}
struct Composition: Codable {
  var time: Tick, first: Bool, motive: String, cues: [String]
  // Only the envelope opened in this event. Older saved jobs have no such link.
  var justOpened: Int?
  var context: String?
  var references: [Int] = []
  var attempt = 0
  var draft: Manuscript?
  var correction = ""
}
struct World: Codable {
  var address: String, registration: Tick, deadline: Tick, occupation: String
  var geography: Geography?
  var person: Person?
  var cursor: Tick, next: Tick
  var state = "", relationship = "", plan = "", reason = "", held = ""
  var planAt: Tick?, fresh: Int?
  var lastReflection: Tick?
  var checkAt: Tick?
  var pendingTime: Tick?
  var pendingChoice: EnvelopeChoice?
  var pendingDay: Day?
  var firstSent = false
  var job: Composition?
  var rejected: String?
  var failures = 0
  var retry: Tick = 0
  var issue = ""
  static func create(at t: Tick, geography: Geography? = nil) -> World {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = geography?.origin.zone ?? town
    func daysBefore(_ n: Int) -> Tick {
      calendar.date(byAdding: .day, value: -n, to: Date(timeIntervalSince1970: t))!.timeIntervalSince1970
    }
    let jobs = [
      "图书馆员", "图书馆员", "自然插画师", "地方杂志编辑", "地方杂志编辑", "花店店员", "修复师", "陶器学徒", "小学教师", "咖啡馆店员", "舞台服装助理",
      "园艺师", "印刷工", "书店店员", "博物馆讲解员", "小旅馆前台",
    ]
    return World(
      address: String(Int.random(in: 100000...999999)), registration: t,
      deadline: t + Double.random(in: 7200...18000), occupation: jobs.randomElement()!,
      geography: geography, cursor: daysBefore(7), next: daysBefore(5))
  }
}

enum Instructions {
  static let setting = """
    笔友是生活在日本小镇的日本女性。她的生活按日本标准时间（Asia/Tokyo，UTC+9）推进，来信邮戳保留各自寄信地当地时间。
    当前日期与星期以材料中的「此刻」「截止」或「当前」为准。动机、回忆、旧稿或修改意见若与时钟和带日期的亲历冲突，舍去冲突的说法。不能把还没到的日子当成过去。
    只用自然中文叙述和通信，保留日本人名、地名与署名的原貌。根据具体地域、家庭和职业处理节令、交通、饮食、工作与称呼。
    无需刻意提到日本，不堆砌文化符号，不按国籍推断性格。对方可以生活在别国，不能把对方的生活背景套到她身上。
    """
  static let profile = """
    在日本一个虚构的小镇生成一位日本成年女性，职业采用给定抽签结果，不选公交车司机。
    选定真实的日本都道府县，以当地地理、气候、通勤和职业环境构建日常。她在日本长大并居住，亲友同事使用符合当地背景的姓名。建立相识一周前的基础档案。气质可以稍文雅，日常说话朴素。用她平时如何称呼别人、句子长短和说话习惯体现性格，不预设她擅长写作。性情、年龄与际遇有差异，避免理想伴侣模板。
    用具体习惯、家庭与工作关系、个人愿望、作息和旧经历刻画她。尚未通信，不预设之后发生什么。她有向陌生人分享小事的意愿，能从通信获得乐趣，也有自己的边界。
    返回 {"name":"自然的日本姓名，姓在前名在后，用日文汉字或假名，不加读音说明","place":"以日本二字开头，写具体都道府县、虚构町名、当地风物","background":"年龄、来历、人际与日常","voice":"口吻与处事举例"}。
    """
  static let choose = """
    她曾随手给不知是否有人住的地址寄过信。现在家门口信箱里真的有信。只决定她此刻的一个小动作。
    自己判断她在不在家、有没有机会看信箱，以及是否想花一两分钟读一封信。她可能很好奇，甚至迫不及待，也可能不方便。
    拆信与何时写回信完全独立。若有多封，按她的好奇心和邮戳自选一封。不要想象信的内容，不要让她在外面知道家中有新信。
    返回 {"reason":"此时此地的具体行动缘由","open":整数,"laterHours":小时数}。
    open 填现在要拆的信封编号。暂时不拆才填0，并用 laterHours 表示她下次有空看信的时间间隔，例如今晚回家。拆开则 laterHours 填0。
    """
  static let life = """
    从上次到截止时刻按当地作息推进一个人的生活。截止时刻是硬边界，当天晚于此刻的事绝不能提前发生；上次等于截止时仅处理读信当下的反应，不推进任何时间。仅写这段时间里实际发生的事，按日期先后。避免重复上一次的措辞和行为理由，不要在状态中写信件编号或系统信息。没有发生的活动无需逐一声明。核对已有排班、休假、约定和当地日历。换班或连续休假与原作息不同时，在经过中交代原因。处理到期安排，允许改变主意。
    可以平静度过；重大变化极少，须有已知前因、现实条件和持续影响。档案是初始情况，近况延续后果。
    她有自己的工作、亲友、心情和边界。可因生活想起对方、盼信、查信箱或扑空。收信只发生在家门口。
    材料里若附有刚拆开的信，她已在截止时刻拆阅正文，写出此时的具体读后感，不能再推迟阅读。反应只能发生在拆阅之后，不影响此前的事。若未拆，只保留她能观察到的事实。open 和 check 照抄给定动作，未给则 open=0。
    读信时留意对方在做什么，谁对谁说了什么。玩笑、反话和随手的示好也会让她有反应。分清对方原话和自己的猜测，别把听说的事说成对方认定的规矩。
    只有刚拆开的信、过去确实读过的事才能影响她。她不知道对方是否读过自己的信。
    可以主动写、搁置旧稿、拒答、沉默，有话想说就自然动笔，不要求每信必回。motive 只写截止时已经产生的动笔意愿，没有意愿或只打算以后再写时填空串。
    你没有写信权限，只能产生动机，绝对不能叙述她已经开始写信、出现具体稿件、封信或投递，也不能决定何时去寄。相识前不查信箱、不认识收件人，七天末从实际小事生发分享动机。
    cues 给出最多五个值得查找的短词或联想，如“瓶盖”联想到“猫”。问起旧事时先给物件或人名的常用短称，兼顾后来可能改口的那封信。不得把联想当事实。
    plan 为尚未完成的安排，planHours 是距截止的小时数，无则 0。nextHours 为建议多久后再看，平静可隔几日，牵挂也可提前。
    近况与关系应短且保留未了的事、承诺与持续影响，不要抄录原信或汇总所有细节。返回全部字段：
    {"event":"有日期的经过","reaction":"反应和选择","state":"更新后的生活近况","relationship":"她眼下怎样看待这段通信","plan":"","planHours":0,"nextHours":24,"reason":"何时为何再看","major":false,"cause":"","effect":"","check":false,"open":0,"motive":"","cues":[]}
    """
  static let eventReview = """
    材料中截止是现在，上次是这段经过的起点。上次之后到截止之间正是本次应新增的经历，即使上次没提过，也可以发生。只有截止之后的活动才属于未来。材料若附上刚拆开的信，说明在截止时刻已经读完，允许立即产生读后感、联想和写信动机。独立逐项核对本次推演的事实、时间、知情范围与已发生事件，计划不等于结果。普通事件允许自然偶遇。发现生成了未给出的寄信、成稿、截止之后的经历或过期安排作将来计划，判错。
    对工作、住处、关系、健康等重大变化，即使未标 major，也必须检查是否标明、此前记录的充分前因、现实可行性与持续后果。
    不得虚构旧史支撑变故。只有严重矛盾才否决。返回 {"ok":true,"reason":"否决时的具体理由"}。
    """
  static let memory = """
    你判断她当下想起什么，以及想不想把其中一件事写给对方，不代写正文。候选有出处编号，查到不等于她记得。按间隔、重要性、情感、实际想起次数和情境选择。
    若标明这次刚拆开的信，写信时能直接看见那封原文。保留她读完后在意的事和感受，不必把这次拆信再记作重读。
    只写记得的部分，允许忘记不可记错，不写“她忘了某个具体名字”这种泄露细节的提示。私人草稿并未寄出。
    分清对方说过、她自己提过、猜过、想象过和亲历过的事。没想起来不能推断对方没说过。真的主动翻看已拆旧信才选 reread，程序会取原信。
    凡想起对方以前告诉她的事实，必须把支持它的「对方来信」候选编号和记得的部分放入 recalled。留意后来的更正和适用范围。刚拆的问句、自己的猜想或重复回忆无法替代那封信。没有相应来信就保留不确定。
    scene 只写眼下的处境、关系和感受。旧信事实只放在对应的 recalled 里，不能靠 scene 或 impulse 补出。情境停在截止时刻，不从打算反推日期，不续写生活，不凭署名推测性别、年龄或职业。
    她最初就是个愿意把日子写给陌生人的人。记忆有时会改变她上次的打算，有话想说时不必等生活中的难题解决。
    impulse 表示当下是否有具体的动笔冲动，有则写一两句缘由，也可只想起而不动笔，此时填空串。不要因上次搁置而反复搁置，也不要重复寄过的事。
    若这次想起的事让她改变了关系里某个旧看法，且会影响今后相处，即使不写信也给出 revision。before 逐字摘取「关系」里要改的一处，after 只替换这点看法，写明是她自己的理解和把握程度。保留其他话题，不能替对方断言内心、增加行动或承诺。basis 只填支持改观且列入 recalled 的生活或对方来信候选编号。没有这种变化就填 null。
    返回 {"impulse":"","scene":"精简的当下处境","recalled":[{"id":1,"impression":"带归属的局部记忆","reread":false}],"revision":null}。recalled 可以为空数组。有改观时 revision 为 {"before":"关系中的原话","after":"新的看法","basis":[1]}。
    """
  static let firstMotive = "这一周的哪件小事，让她今天想跟一个碰巧收到信的陌生人说点什么？想想这件事里她想分享的乐趣、难开口的感受，或她对别人的日子生出的具体好奇。"
  static let firstWrite = """
    首信自然地打个招呼。\(firstMotive)
    把她这个具体的念头写出来，顺口说到怎么想到随手填个号码。让读者从这一两句就能懂她为什么想找个不认识的人聊聊。可以先讲事情。只说想试试有没有人收到，仍然没说出缘由。
    比如另一个人说「我俩为这事争了一路，想找个人评评理。想来想去，干脆随手填个号码，这样谁的朋友也不是。」只参考这种自然的说法，不能借用例子中的事和理由。
    留下她真想讲的细节，别罗列工序或整周见闻。别预告下文、分析自己、逐一排除熟人或为此编造亲友的反应。改稿时可以直接删掉原先空泛的开场和客套话，不要另添一段辩解。
    """
  static let write = """
    用她平常说话的口气，写一封只给眼前这个人看的中文私信。像忙完手里的事，坐下来把想说的话写给人家。用日常白话，保留她的分寸、脾气和说话习惯。气质文雅也可以用词简单。
    如果有对方来信，挑自己真的在意的地方接下去。互相熟悉到哪一步，就说到哪一步。
    写她当时想说的事和真实反应。可以有很具体的观察、随口的玩笑、普通的抱怨，或者想起来又补一句。没想更多就停在那里。长短信都行，不强求写成完整故事，也别刻意装口语或堆语气词。
    落笔前想想她平时真会这么说吗？避免作家腔、散文式布景、为押句子而做的对仗和比喻。别把几件小事凑成象征，别替日子总结意义，别把结尾写成金句。
    不做问答总结、不说教、不列点、不强留问题，不套用同一种抒情结尾。保留隐私，可婉拒追问，不有意撒谎。
    允许补充相容的小细节，不能补造重要事件、对方经历或对方读到什么。不能把私稿当旧信，也不默认彼此最新的信已到。
    想不起来时，只说自己的记性，或略过。不要用反问暗示对方没说过，别替对方填答案。知道的事可以说得肯定。提到对方过去告诉你的具体事实，包括后来改口的内容，要有标明来信编号的记忆支持，并把对应的旧来信编号列入 sources。眼前问句只能证明对方在问。自己的猜测、想象或印象不能当作对方的原话。
    必须输出含 action、text、sources 的合法 JSON，text 内段落之间用转义换行，不使用裸换行。不必逐项介绍身世或汇报整周见闻。几天前的经历要有自然的时间提示，避免让读者误以为是今天。寄出时间就是材料里的“此刻”，用“前些天”等叙述已结束的事，严格区分哪天，别把几天并作今天。正文自然分段，末尾只署名，禁止写日期、邮戳、标题、系统信息或 Markdown。sources 只列实际引用的对方来信编号（数字，非记忆编号）。
    action 可为 send 寄出、hold 私存、drop 放弃，首信须 send。返回 {"action":"send","text":"完整正文","sources":[]}。
    """
  static let reply = """
    刚拆的信就在手边，来信原话优先于转述。想想对方用这句话在做什么，留意玩笑、反话、示好和对前信的更正。别把对方没说的主张安到对方身上再纠正。
    从最想和这个人说的那件事写起，顺着自己的生活和感受往下讲。来信有好几段也可以只聊一件。省去为了逐段回应才加的复述、建议和追问。话说完就可以落款。
    看看自己上一封怎么称呼、说过什么。自然沿用你们之间的距离，当地敬称不用逐字套成中文敬语。已经讲过的事有了新进展或新感受再谈。寄过不代表对方已读。对照邮戳和拆信时间，别把刚说过的近况当成隔了很久的旧事。
    """
  static let letterFacts = """
    全文审核待寄信件。事实方面只拦截有明确证据的矛盾、重大虚构和知情范围越界。过往记录前缀是该段截止时间，实际事件发生时间以内容为准。核对寄出时刻、身份、口吻、生活事实、已拆来信、真正寄过的内容和当时能想起什么。
    只有对方确实写过的话才可归给对方，不能知道对方是否读过信。允许与已知事实相容的日常细节、猜想、玩笑、保留和省略。
    不要因篇幅或个人偏好否决。不需要解释每个人名和背景。禁止把猜测当成否决证据。
    局部错误指出受影响的句段与连带后文，前提错误要求重构，不把遗忘的答案透露在反馈里。
    """
  static let letterReview = letterFacts + "\n" + """
    若有刚拆开的原信，核对谁对谁做了什么、问的是什么，有没有把玩笑当作对方作出的承诺、擅自加强对方的说法再反驳，或把已更正的事实写反。原文与转述冲突时以原文为准。允许不回应、含蓄和打趣，不强求逐项答复。
    只因想不起来就断言或反问对方从未说过，属于知情越界。允许说自己记不清，也允许指出眼前这封信没写某事。
    逐项检查归给对方的旧事。只有「核对来信 N」才是本稿实际引用的旧信，须能从中核实具体说法和后来的更正。已核验来源编号只是可用范围。眼前问句、自己的寄件、回忆摘要和候选均不能替代旧信。只聊眼前的信、自己的感受或猜测无需引用旧信。
    上述记忆越界或缺出处时返回 {"ok":false,"reason":"记忆","memoryQuote":"待审正文中有问题的短句原文"}。禁止在修改意见中透露遗漏的事实。
    若找不到具体冲突，就让它通过。返回 {"ok":true,"reason":"通过则空串，未通过时简短引用原句和矛盾事实，给出具体修订范围"}。
    """
  static let firstReview = letterFacts + "\n" + """
    首信只能从相识前一周经历出发，随手填地址，不知道是否有人。除事实外，单独检查收信人能否从待审全文读懂，哪件事使她此刻想写给一个不认识的人。
    只说随手填了号码、出于好奇、想试试有没有人收到，或只在别处讲了件小事、问对方近况，都不足以说明缘由。不能靠档案或你的推测补足。顺着小事自然流露的一个念头就够，不要求解释为什么不找熟人。
    若缘由缺失，必须判为未通过，简要指出缺的联系，请她用一两句自己的话带出来，不代拟理由。若通过，motiveQuote 必须逐字摘录正文中最能体现联系的一小段连续原文，不得改写或省略。
    返回 {"ok":true,"reason":"通过则空串，未通过时给具体理由和修订范围","motiveQuote":"正文原话，未通过可留空"}。
    """
}
