import Foundation

// WebKit sees only these public paths, never a resolved random draw or a character sheet.
struct LocationPath: Codable {
  let country: String, region: String, id: String
  let labels: [String]
  var keys: [String] { [country, region, id] }
}

struct City: Codable {
  let path: LocationPath
  let zoneID: String
  let facts: [String]
  var name: String { path.labels.last ?? "" }
  var fullName: String { path.labels.joined(separator: " · ") }
  var zone: TimeZone? { TimeZone(identifier: zoneID) }
  var valid: Bool { zone != nil && path.labels.count == 3 && !name.isEmpty && facts.count >= 3 }

  // Sources checked 2026-12-26. Save these bounded facts in the world, not URLs in model prompts.
  static let catalog = [
    City(
      path: LocationPath(country: "cn", region: "gd", id: "guangzhou", labels: ["中国", "广东", "广州"]),
      zoneID: "Asia/Shanghai",
      facts: [
        // https://jtj.gz.gov.cn/gkmlpt/content/9/9744/post_9744152.html
        "有地铁与公交，住处和工作地要能合理往返。",
        // https://cg.gz.gov.cn/zhzx/sjyw/content/post_10101331.html
        "春节前有迎春花市，可买年花。具体日期、地点每年各区有别。",
        // https://zfcj.gz.gov.cn/zjyw/csgx/ywgz/content/mpost_7226611.html
        "六榕街旧南海县社区曾有照相馆、理发店与咖啡馆相邻的老街生活。",
      ]),
    City(
      path: LocationPath(country: "cn", region: "gd", id: "zhuhai", labels: ["中国", "广东", "珠海"]),
      zoneID: "Asia/Shanghai",
      facts: [
        // https://www.zhuhai.gov.cn/xw/ztjj/zhszdlyxxgkzl/gyqyxxgk/jbxx/content/post_3872518.html
        "市内可乘公交，也有长途客运。",
        // https://www.zhuhai.gov.cn/xw/xwzx/gqdt/content/post_3914814.html
        "斗门黄杨河有办龙舟赛的先例，不能固定为每年同日。",
        // https://www.zhuhai.gov.cn/sjb/xw/yw/content/post_3969143.html
        "前山河有市民散步的步道，和海边的情侣路是不同的地方。",
      ]),
    City(
      path: LocationPath(country: "cn", region: "yn", id: "dali", labels: ["中国", "云南", "大理市"]),
      zoneID: "Asia/Shanghai",
      facts: [
        // https://tyj.yn.gov.cn/tyzx/zsty/202505/t20250514_3418495.html
        "洱海生态廊道部分路段有骑行和跑步活动。并非家家临湖。",
        // https://www.yn.gov.cn/yngk/lyyn/lytj/202305/t20230509_258765.html
        "当地有三月街集会和赛马传统，不能直接套用公历三月。",
        // https://www.yndali.gov.cn/dlsrmzf/c106679/1983705117042511872/8rFEpYX7.pdf#page=43
        "市内有菜市场和商贸物流，工作生活可以远离景点。",
      ]),
    City(
      path: LocationPath(
        country: "jp", region: "hokkaido", id: "hakodate", labels: ["日本", "北海道", "函馆"]),
      zoneID: "Asia/Tokyo",
      facts: [
        // https://www.city.hakodate.hokkaido.jp/docs/2014012100946/
        "市电下车付费，票价与距离有关。",
        // https://www.city.hakodate.hokkaido.jp/docs/2018122800024/
        "冬季除雪后住宅附近小路可能仍有积雪。",
        // https://hakodate-lib.jp/infomation/tomoshibi
        "中央图书馆的流动图书车「ともしび号」巡回部分学校和公共设施，可借还书。",
      ]),
    City(
      path: LocationPath(
        country: "jp", region: "hokkaido", id: "sapporo", labels: ["日本", "北海道", "札幌"]),
      zoneID: "Asia/Tokyo",
      facts: [
        // https://www.city.sapporo.jp/st/s109/23577.html
        "可搭地铁和巴士换乘，也有市电和定期票。",
        // https://www.city.sapporo.jp/s084/164336.html
        "冬季清雪车把雪推到道路两边，门前可能留雪。",
        // https://www.city.sapporo.jp/toshokan/s340/29444.html
        "部分图书服务柜台能预约和还书，现场却没有藏书。",
      ]),
    City(
      path: LocationPath(
        country: "jp", region: "kyoto", id: "kyoto-city", labels: ["日本", "京都府", "京都市"]),
      zoneID: "Asia/Tokyo",
      facts: [
        // https://www.city.kyoto.lg.jp/kotsu/page/0000324695.html
        "市巴士用线路编号，可与地铁搭配通勤。",
        // https://kyo-tsunagu.city.kyoto.lg.jp/oyako/spot/detail/?spot=26
        "部分街区夏季有地藏盆，邻里和孩子参与，做法因街区而异。",
        // https://www.sumunaramiyako.city.kyoto.lg.jp/topics/20260413-01/
        "社区钱汤也能遇到邻居，不代表人人常去。",
      ]),
    City(
      path: LocationPath(
        country: "fr", region: "idf", id: "paris", labels: ["法国", "法兰西岛大区", "巴黎"]),
      zoneID: "Europe/Paris",
      facts: [
        // https://www.paris.fr/pages/balade-a-velo-avec-cette-carte-decouvrez-les-zones-les-plus-populaires-chez-les-cyclistes-31852
        "市内有多条骑行路线。",
        // https://www.paris.fr/pages/profitez-des-parcs-et-jardins-en-nocturne-3594
        "一些花园夏季延长开放，并非所有公园都能夜间进入。",
        // https://mairie10.paris.fr/pages/la-lecture-en-libre-service-zoom-sur-les-boites-a-livres-du-10e-34035
        "第十区有协会管理的共享书箱，有的用回收木料制作。",
      ]),
    City(
      path: LocationPath(
        country: "fr", region: "ara", id: "lyon", labels: ["法国", "奥弗涅-罗讷-阿尔卑斯大区", "里昂"]),
      zoneID: "Europe/Paris",
      facts: [
        // https://www.lyon.fr/vie-pratique/mobilites/velo-en-ville
        "骑车通勤或休闲都是可行的选择。",
        // https://www.fetedeslumieres.lyon.fr/fr/faq/foire-aux-questions
        "冬季灯节有居民在窗前点小灯的传统，不能推断她的宗教信仰。",
        // https://www.lyon.fr/lieu/marches-art-et-loisirs/marche-des-bouquinistes
        "索恩河岸的旧书摊也卖旧明信片和版画。",
      ]),
    City(
      path: LocationPath(country: "us", region: "ny", id: "new-york", labels: ["美国", "纽约州", "纽约"]),
      zoneID: "America/New_York",
      facts: [
        // https://www.nyc.gov/html/dot/html/ferrybus/sif-traveler-info.shtml
        "下曼哈顿和斯塔滕岛之间有免费渡轮，是否顺路取决于住处和工作地。",
        // https://nycgovparks.org/events/summer_on_the_hudson
        "夏天河滨公园有 Summer on the Hudson 户外文艺活动。",
        // https://libanswers.nypl.org/faq/364154
        "纽约公共图书馆可为部分藏书预约指定分馆取书。",
      ]),
    City(
      path: LocationPath(
        country: "us", region: "ca", id: "los-angeles", labels: ["美国", "加利福尼亚州", "洛杉矶"]),
      zoneID: "America/Los_Angeles",
      facts: [
        // https://www.metro.net/riding/biking-on-metro/
        "Metro 公交车前有自行车架，可以骑一段再搭公交。",
        // https://www.laparks.org/sites/default/files/events/2024/Citywide-%20SNL%20FLYERS.pdf#page=1
        "部分社区曾在夏夜举办 Summer Night Lights 免费家庭活动，年份和地点不能照搬。",
        // https://www.lapl.org/neighborhood-science/resources
        "市公共图书馆有过发放适合南加州种植的种子的项目。",
      ]),
    City(
      path: LocationPath(
        country: "us", region: "ca", id: "san-francisco", labels: ["美国", "加利福尼亚州", "旧金山"]),
      zoneID: "America/Los_Angeles",
      facts: [
        // https://www.sfmta.com/getting-around/muni/muni-history
        "Muni 既有公交、轻轨，也有传统有轨电车和缆车。",
        // https://www.nps.gov/safr/planyourvisit/basicinfo.htm
        "春夏雾气可能从金门海峡飘进来，海边的夏天也会有风和凉意。",
        // https://sfpl.org/locations/treasure-island
        "金银岛（Treasure Island）有市图书馆的流动图书车服务。",
      ]),
    City(
      path: LocationPath(
        country: "us", region: "il", id: "chicago", labels: ["美国", "伊利诺伊州", "芝加哥"]),
      zoneID: "America/Chicago",
      facts: [
        // https://lapi.transitchicago.com/howto/riding-the-train/
        "当地称轨道列车为「L」，有高架也有地下和地面路段。",
        // https://www.chicagoparkdistrict.com/movies-parks
        "夏天一些公园会放露天电影，片单与场地每季不同。",
        // https://www.chipublib.org/maker-lab/
        "哈罗德·华盛顿图书馆中心设有向公众开放的制作工坊 Maker Lab。",
      ]),
    City(
      path: LocationPath(
        country: "us", region: "wa", id: "seattle", labels: ["美国", "华盛顿州", "西雅图"]),
      zoneID: "America/Los_Angeles",
      facts: [
        // https://kingcounty.gov/depts/transportation/metro/travel-options/water-taxi.aspx
        "西雅图市中心与西西雅图之间有水上巴士，通勤也能坐船。",
        // https://sdotblog.seattle.gov/2015/08/27/savor-summer-with-a-play-street/
        "部分街区曾在夏日傍晚办 Play Street，给邻居和孩子留出活动空间。",
        // https://www.spl.org/programs-and-services/arts-and-culture/museum-pass
        "西雅图公共图书馆的读者可预约部分博物馆的免费参观名额。",
      ]),
    City(
      path: LocationPath(country: "gb", region: "eng", id: "london", labels: ["英国", "英格兰", "伦敦"]),
      zoneID: "Europe/London",
      facts: [
        // https://tfl.gov.uk/help-with-travel/ways-to-travel/about-river-bus
        "泰晤士河上有 River Bus，沿线可从码头搭船。",
        // https://www.cityoflondon.gov.uk/things-to-do/green-spaces/hampstead-heath/activities-at-hampstead-heath/swimming-at-hampstead-heath
        "汉普斯特德荒野有露天浴池，部分水域冬季也开放，具体开放要看当期安排。",
        // https://www.london.gov.uk/who-we-are/what-london-assembly-does/questions-mayor/find-an-answer/food-growing-gla-land
        "有些街区有居民分块耕种的社区菜园，不能假定家家都有地。",
      ]),
    City(
      path: LocationPath(
        country: "gb", region: "sct", id: "edinburgh", labels: ["英国", "苏格兰", "爱丁堡"]),
      zoneID: "Europe/London",
      facts: [
        // https://edinburghtrams.com/plan-journey/trams-newhaven
        "有轨电车经过市中心和利斯一带，线路延伸至纽黑文。",
        // https://www.edinburghfestivalcity.com/plan-your-trip/faqs
        "八月节庆演出密集，是否去看和日常安排有关。",
        // https://www.edinburgh.gov.uk/directory-record/1812916/mobile-libraries-
        "市议会提供流动图书馆服务，停靠点和时间需另核实。",
      ]),
    City(
      path: LocationPath(country: "it", region: "lazio", id: "rome", labels: ["意大利", "拉齐奥", "罗马"]),
      zoneID: "Europe/Rome",
      facts: [
        // https://www.atac.roma.it/en/tickets-and-passes/bit
        "市内公共交通有公交、有轨电车与地铁，换乘要区分票种。",
        // https://www.turismoroma.it/it/luoghi/il-cinema-piazza-arena-cervelletta
        "夏季有在公园里放露天电影的传统，例如 Il Cinema in Piazza。",
        // https://www.turismoroma.it/it/page/mercati-rionali
        "街区市场可买蔬果和其他食材，摊位和街区各有不同。",
      ]),
    City(
      path: LocationPath(
        country: "it", region: "lombardy", id: "milan", labels: ["意大利", "伦巴第", "米兰"]),
      zoneID: "Europe/Rome",
      facts: [
        // https://www.atm.it/it/ViaggiaConNoi/Pagine/Bikesharing%2Cbici%2Cmicromobilit%C3%A0.aspx
        "BikeMi 共享单车有普通和电助力等车型。",
        // https://www.comune.milano.it/web/fabbrica-del-vapore/w/arianteo-2026
        "夏天 Fabbrica del Vapore 办过露天电影放映。",
        // https://servizicrm.comune.milano.it/centro-supporto/KA-02416/Bibliobus-cose
        "市图书馆的 Bibliobus 把借阅服务送到不同街区。",
      ]),
    City(
      path: LocationPath(country: "jp", region: "tokyo", id: "tokyo", labels: ["日本", "东京都", "东京"]),
      zoneID: "Asia/Tokyo",
      facts: [
        // https://www.kotsu.metro.tokyo.jp/about/service/toden.html
        "都电荒川线是仍在运行的路面电车线路。",
        // https://www.city.sumida.lg.jp/iken_yobo/ask/goikennosyoukai/2026_07/reiwa8-7.html
        "夏季有隅田川花火大会，具体举办日期和情况按当年核实。",
        // https://www.city.setagaya.lg.jp/02261/3595.html
        "世田谷区有图书馆办亲子故事会和人偶剧，也有活动把退出馆藏的图书分给读者。",
      ]),
    City(
      path: LocationPath(country: "cn", region: "bj", id: "beijing", labels: ["中国", "北京市", "北京"]),
      zoneID: "Asia/Shanghai",
      facts: [
        // https://www.beijing.gov.cn/fuwu/bmfw/sy/jrts/202606/t20260629_4733396.html
        "六里桥等地铁站附近有非机动车停放区，可以骑车接驳地铁。",
        // https://whlyj.beijing.gov.cn/zwgk/xwzx/gzdt/202611/t20261126_4958584.html
        "冬天什刹海有滑冰传统，是否开冰要看当年冰况和公告。",
        // https://www.beijing.gov.cn/fuwu/bmfw/sy/jrts/202604/t20260422_4602968.html
        "海淀田村路一带有把蔬果、熟食和日用杂货放在一起卖的社区市集。",
      ]),
    City(
      path: LocationPath(country: "cn", region: "sh", id: "shanghai", labels: ["中国", "上海市", "上海"]),
      zoneID: "Asia/Shanghai",
      facts: [
        // https://english.shanghai.gov.cn/en-Individuals-Transportation-PublicTransport/20260813/474fc35ff5a54d51aeeb68b2cb981088.html
        "黄浦江两岸有市内轮渡，沿线居民可以乘船过江。",
        // https://www.shanghai.gov.cn/nw17239/20251126/7f9ae1fae2244d07b7f17ef0b6445de2.html
        "初冬部分街道有一段保留落叶的观赏期，具体路段每年有变化。",
        // https://www.shanghai.gov.cn/nw17239/20260929/f2b5b9820c1749199a457325612d550c.html
        "有面向市民的健身夜校，晚上可以去上运动课。",
      ]),
  ]

  static func candidates(_ scope: [String]) -> [City] {
    catalog.filter { $0.valid && $0.path.keys.starts(with: scope) }
  }
}

// Snapshot at registration so catalog changes cannot silently relocate a person.
struct Geography: Codable {
  let scope: [String]
  let origin: City
  let version: Int
  struct Arrival: Codable {
    let at: Tick, city: City, moved: Bool
  }
  var arrivals: [Arrival] = []
  var residence: City { arrivals.last(where: { $0.moved })?.city ?? origin }
  var here: City { arrivals.last?.city ?? origin }
  var away: Bool { here.path.id != residence.path.id }
  func location(at time: Tick) -> City {
    arrivals.last(where: { $0.at <= time })?.city ?? origin
  }

  init(scope: [String]) throws {
    guard let city = City.candidates(scope).randomElement() else { throw Problem.location }
    self.scope = scope
    origin = city
    version = 2
  }
  func arrival(_ d: Day, at t: Tick) -> Arrival? {
    guard let name = d.arrived, !name.isEmpty,
      let city = ([residence, origin] + City.catalog).first(where: { $0.valid && $0.name == name }),
      d.event.contains(name), t > (arrivals.last?.at ?? -.infinity)
    else { return nil }
    let moved = d.moved == true
    guard moved ? (d.major && name != residence.name) : (name != here.name) else { return nil }
    return Arrival(at: t, city: city, moved: moved)
  }
  var setting: String {
    """
    她是在\(origin.fullName)长大的成年女性，现在定居\(residence.fullName)，此刻在\(here.fullName)，按\(here.zoneID)当地作息。给出的历史时间按当时所在地。用材料中的当前、截止或此刻核对日期、星期与先后，计划不能当作已发生。
    用自然中文呈现通信，保留她本人的署名、习惯称呼和原有昵称，不必编造中文学习经历。允许想念对方，不催回、不要求为迟回道歉。不得从来信推断彼此同城。
    当地背景（仅供参考，不是已发生的经历）：\(here.facts.joined())
    住处与单位虚构。只在贴合个人经历时选用当地背景，不把它当成写作题目。从具体家庭、住处和工作安排写她的选择，不按地名推断性格、民族或信仰。无需介绍城市、堆方言或每封提到习俗。没依据的交通班次、店名门牌、活动日期、实时天气和公共事件不要编造。
    """
  }
  var profilePrompt: String {
    let n = origin.name
    return """
      建立她在相识一周前的档案。主要成长地与此时的住处都必须在\(origin.fullName)。家庭、同事和单位虚构，姓名与当地语言和家庭相符。按给定职业，不选公交车司机。写清年龄、通勤、作息、关系、愿望、缺点和一件影响她今天选择的当地旧事。经历因人而异，稍文雅也可以说话朴素。她有自己的边界，愿意偶尔给陌生人写信，尚不认识收信人。不要预设首信情节。
      返回 {"name":"她惯用的当地姓名，保留原文字形","grewUp":"\(n)","place":"\(n)","background":"个人经历与生活安排","voice":"口吻和处事举例"}。grewUp 和 place 两项逐字照填城市名。
      """
  }
  func guidance(_ role: Role, before: Bool) -> String {
    switch role {
    case .life where !before:
      return """
        一般不改变所在地。只有确实抵达异地或回到常住城市，才在 event 明写抵达的城市名，另加 arrived 字段，填中文城市名。只是计划、回忆或短暂路过不能填。只有完成迁居才另填 moved=true，且必须是有充分前因和后果的重大事件。到达当次只写到抵达为止。在外期间不可在家拆信。
        """
    case .eventReview:
      return
        "核对当地生活和时间。候选如果实际跨城必须有抵达地点资料并明确到达，迁居必须有 moved=true、重大事件的依据和后果。不能把出差、看房、想搬家或回忆当作已迁居。不得让她同时在异地和家中。"
    case .letterReview:
      return "核实个人来历、现居地、时序和当地事实。否决没有依据的跨城变化、虚构实时公共信息和催回。城市资料不证明她做过某件事。没有地方词、与其他家庭做法不同都不是错误。"
    default: return ""
    }
  }
}

extension World {
  var zone: TimeZone { geography?.here.zone ?? town }
  var quotaZone: TimeZone { geography?.origin.zone ?? town }
  func local(_ time: Tick) -> String {
    stamp(time, zone: geography?.location(at: time).zone ?? town)
  }
  func dated(_ time: Tick) -> String {
    promptTime(time, zone: geography?.location(at: time).zone ?? town)
  }
}
