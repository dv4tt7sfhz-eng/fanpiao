import Foundation

// 上杠：数据长什么样。这个文件夹里不碰界面，可以单独测。

enum Part: String, Codable, CaseIterable, Hashable { case leg = "腿", chest = "胸", back = "背", shoulder = "肩", arm = "手臂", core = "腹" }
enum Muscle: String, Codable, CaseIterable, Hashable { case shoulder = "肩", back = "背", arm = "手臂", glute = "臀", leg = "腿", chest = "胸", core = "腹" }
enum Gear: String, Codable, Hashable, CaseIterable {
    case barbell, dumbbell, machine, cable, body
    var name: String { switch self { case .barbell: "杠铃"; case .dumbbell: "哑铃"; case .machine: "固定器械"; case .cable: "龙门架"; case .body: "自重" } }
}
enum Joint: String, Codable, CaseIterable, Hashable { case knee = "膝盖", waist = "腰", shoulder = "肩" }

struct Exercise: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var part: Part
    var what: String
    var main: [Muscle]
    var also: [Muscle] = []
    var gear: Gear
    var seconds = false        // 按秒算（平板支撑）
    var perSide = false        // 左右分开做
    var photo: String
    var start: Double          // 第一次练的重量
    var step: Double           // 一次加多少
    var stress: [Joint] = []   // 会用力压到哪里
    var how: [String] = []
    var custom = false
}

struct PlanItem: Codable, Identifiable, Hashable {
    var id = UUID()
    var ex: String
    var sets: Int
    var reps: Int
    var rest: Int
    var link: Bool?            // 和下一个动作连着做（超级组）
}

struct Template: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var look: String           // legs / push / pull：用哪张照片
    var items: [PlanItem]
}

struct SetLog: Codable, Identifiable, Hashable {
    var id = UUID()
    var kg: Double
    var reps: Int
    var at: Date
    var note: RepNote?         // 手表数的：每一次几秒
    var spare: Int?            // 最多还能做几次：0、1、2，3 是三次以上
    var sides: [Int]?          // 左右做得不一样多：左几次、右几次。reps 是少的那边
    var drops: [SetPlan]?      // 做完马上减重量接着做的
}

struct SetPlan: Codable, Hashable { var kg: Double; var reps: Int }

struct ExLog: Codable, Identifiable, Hashable {
    var id = UUID()
    var ex: String
    var sets: Int              // 打算做几组
    var reps: Int              // 打算做几次
    var rest: Int
    var kg: Double             // 现在选的重量
    var doing: Int             // 现在选的次数
    var done: [SetLog] = []
    var later: [Int: SetPlan]? // 后面哪一组单独改过：第几组 → 多重、几次
    var link: Bool?            // 和下一个动作连着做
    var memo: String?          // 备注
    var warm: [SetPlan]?       // 热身：几组轻的，不算成绩
    var warmed: [Date]?        // 热身做完了几组、什么时候
    var lead: Bool?            // 上次没练到，今天先补上的
    var timed: Bool?           // 这次按时间记：次数那一格是秒
    var fall: Fall?            // 最后一组做完马上减重量接着做
    // 第 i 组（从 0 数）打算做的
    func plan(_ i: Int) -> SetPlan { later?[i] ?? SetPlan(kg: kg, reps: doing) }
    var top: Double { done.map(\.kg).max() ?? 0 }
    var topReps: Int { done.map(\.reps).max() ?? 0 }
    var full: Bool { done.count >= sets }
}

// 有氧：种类、一段一段的课
enum CardioKind: String, Codable, CaseIterable, Hashable {
    case run = "跑步", walk = "走路", bike = "骑车", rope = "跳绳", stairs = "爬楼", other = "别的运动"
    var hasDistance: Bool { self == .run || self == .walk || self == .bike }
}
struct RunLog: Codable, Hashable {
    var km: Double
    var minutes: Double
    var kind: CardioKind?          // 1.0 存的没有这一项，当成跑步
    var splits: [Double]?          // 每公里用了几秒
    var cadence: Double?           // 每分钟几步（耳机数的）
    var hr: Double?                // 平均心率、最高心率
    var top: Double?
    var type: CardioKind { kind ?? .run }
}
struct Phase: Codable, Hashable {
    var name: String
    var seconds: Double = 0
    var km: Double = 0             // 大于 0 就按距离算，不按时间
    var level: Int                 // 1 轻松 2 适中 3 困难 4 竭尽全力
}
struct Course: Identifiable, Hashable {
    var id: String
    var name: String
    var kind: CardioKind
    var photo: String
    var level: String
    var effort: Int
    var about: String
    var phases: [Phase]
    var minutes: Int { Int((phases.reduce(0) { $0 + ($1.km > 0 ? $1.km * 330 : $1.seconds) } / 60).rounded()) }
    var isTest: Bool { phases.contains { $0.km > 0 } }
}
// 正在做的有氧：存下来，App 被关掉也能接着
struct ActiveCardio: Codable, Hashable {
    var course: String?
    var name: String
    var photo: String
    var kind: CardioKind
    var outdoors: Bool
    var start: Date
    var pausedAt: Date?
    var paused: Double = 0
    var km: Double = 0
    var splits: [Double] = []
    var phase = 0
    var phaseAt: Double = 0        // 这一段从第几秒开始
    var phaseKm: Double = 0        // 这一段从第几公里开始
    func elapsed(_ now: Date) -> Double { max(0, (pausedAt ?? now).timeIntervalSince(start) - paused) }
}
struct Joined: Codable, Hashable { var id: String; var start: Date }

struct Session: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var look: String
    var template: String?
    var start: Date
    var end: Date
    var items: [ExLog] = []
    var run: RunLog?
    var records: [String] = [] // 破了纪录的动作
    var effort: Int?           // 感觉：1 轻松 2 适中 3 困难 4 竭尽全力
    var from: String?          // 从哪来的：手表
    var sent: Bool?            // 已经写进 Apple 健康
    var paused: Double?        // 中间暂停了多少秒
    var hr: Double?            // 平均心率
    var left: [PlanItem]?      // 排了但是没练到的动作
    var minutes: Int { max(1, Int(((end.timeIntervalSince(start) - (paused ?? 0)) / 60).rounded())) }
    var setCount: Int { items.reduce(0) { $0 + $1.done.count } }
}

struct Active: Codable, Hashable {
    var session: Session
    var index = 0
    var restUntil: Date?
    var restTotal: Double = 90
    var restAfter = 0          // 刚做完第几组
    var pausedAt: Date?
    var awake: Date?           // 问「还在练吗」的时候点了接着练
    var loose: Bool?           // 随便练：做什么记什么
    var over: Date?            // 歇够了是什么时候：还没开始就接着往上数
    var right: Int?            // 左右分开做的：右边打算做几次，和左边一样就是空的
    var drop: SetPlan?         // 正在做减重的那一段
    var tail: Tail?            // 练完接着做的有氧
    func elapsed(_ now: Date) -> Double { max(0, (pausedAt ?? now).timeIntervalSince(session.start) - (session.paused ?? 0)) }
}

struct Settings: Codable, Hashable {
    var bar: Double = 20
    var sound = true
    var buzz = true
    var opening = true
    var aiRead = true              // 连上的 AI 能不能读
    var aiWrite = true             // 能不能改计划
    var aiNote = true              // 能不能帮忙记训练、记体重
    var aiBody = false             // 能不能看体重、睡觉、心情
    var voice = true               // 有氧课用说话来提醒
    var sundayFirst = false        // 日历从周日开始
    var health = false             // 连了 Apple 健康
    var nod = false                // AirPods 点头记组
    var count = true               // 开始前倒数 3、2、1
    var belt: String?              // 连过的蓝牙心率设备
    var warm = true                // 大重量以前先排热身
    var forget = 45                // 多少分钟没动静就问，0 是不问
    var hand = true                // 手表自动数次数
    var know = true                // 手表自己认动作
    var alive = true               // 练的时候上面那个人会动
    var lb: Set<String> = []       // 哪些动作用磅显示
    var lock = 0                   // 锁屏倒计时用哪一套样子
    init() {}
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self), z = Settings()
        bar = try c.decodeIfPresent(Double.self, forKey: .bar) ?? z.bar
        sound = try c.decodeIfPresent(Bool.self, forKey: .sound) ?? z.sound
        buzz = try c.decodeIfPresent(Bool.self, forKey: .buzz) ?? z.buzz
        opening = try c.decodeIfPresent(Bool.self, forKey: .opening) ?? z.opening
        aiRead = try c.decodeIfPresent(Bool.self, forKey: .aiRead) ?? z.aiRead
        aiWrite = try c.decodeIfPresent(Bool.self, forKey: .aiWrite) ?? z.aiWrite
        aiNote = try c.decodeIfPresent(Bool.self, forKey: .aiNote) ?? z.aiNote
        aiBody = try c.decodeIfPresent(Bool.self, forKey: .aiBody) ?? z.aiBody
        voice = try c.decodeIfPresent(Bool.self, forKey: .voice) ?? z.voice
        sundayFirst = try c.decodeIfPresent(Bool.self, forKey: .sundayFirst) ?? z.sundayFirst
        health = try c.decodeIfPresent(Bool.self, forKey: .health) ?? z.health
        nod = try c.decodeIfPresent(Bool.self, forKey: .nod) ?? z.nod
        count = try c.decodeIfPresent(Bool.self, forKey: .count) ?? z.count
        belt = try c.decodeIfPresent(String.self, forKey: .belt)
        warm = try c.decodeIfPresent(Bool.self, forKey: .warm) ?? z.warm
        forget = try c.decodeIfPresent(Int.self, forKey: .forget) ?? z.forget
        hand = try c.decodeIfPresent(Bool.self, forKey: .hand) ?? z.hand
        know = try c.decodeIfPresent(Bool.self, forKey: .know) ?? z.know
        alive = try c.decodeIfPresent(Bool.self, forKey: .alive) ?? z.alive
        lock = try c.decodeIfPresent(Int.self, forKey: .lock) ?? z.lock
        lb = try c.decodeIfPresent(Set<String>.self, forKey: .lb) ?? z.lb
    }
}

struct AppData: Codable {
    var version = 1
    var entered = false
    var templates: [Template] = Catalog.templates
    var week: [String?] = Catalog.week
    var avoid: Joint?
    var next: [String: Double] = [:]
    var fails: [String: Int] = [:]
    var note: [String: String] = [:]
    var sessions: [Session] = []
    var active: Active?
    var custom: [Exercise] = []
    var linked: [Linked] = []               // 连着的 AI
    var aiLog: [AIEvent] = []               // 它们做过的事，新的在前
    var aiDone: [String] = []               // AI 让做的事，做过的编号，免得做两遍
    var settings = Settings()
    var dates: [String: String] = [:]       // 只改某一天：2026-12-25 → 训练、课的编号，或者 rest
    var liked: [String] = []                // 市场里收藏的
    var program: Joined?                    // 正在跟的多周计划
    var challenges: [Joined] = []
    var cardio: ActiveCardio?
    var eats: [Intake] = []
    var foods: [Food] = []                  // 自己加的食物
    var supps: [Supp] = []
    var combos: [Combo] = []
    var body: BodyInfo?
    var goals = Goals()
    var widgets: [String] = AppData.allWidgets
    var days: [String: DayLog] = [:]        // 每天的睡觉和心情
    var weighs: [Weigh] = []
    var shots: [Shot] = []                  // 照片存在手机的文件夹里，这里只记名字
    var memos: [Memo] = []
    var person = Person()
    var remind = Remind()
    var health: [String: [String: Double]] = [:]   // 从 Apple 健康读来的，每天一份
    var gone: [UUID] = []                   // 删掉过的手表训练，不再加回来
    var link: FromFanpiao?                  // 饭票给的
    var dropped: [String: Double] = [:]     // 删掉的体重、心情，别从饭票那边又回来
    var felt: [String: Date] = [:]          // 哪天找到过这个动作的发力感
    var forgot: Forgot?                     // 忘了点结束，自己收工的那次
    var leftSeen: UUID?                     // 哪次训练剩下的动作已经问过了
    var flow: Flow?                         // 会变的课表
    var over: [String: Over] = [:]          // 只改这一次的：训练编号 → 改成什么样
    var gyms: [Gym] = []                    // 每家有哪些片、哑铃
    var gym: UUID?                          // 现在在哪家，空的就当什么都有
    var turn: [String]?                     // 轮着练：训练的顺序
    var turnAt = 0                          // 轮到第几个
    var goalKg: Double?                     // 目标体重
    static let allWidgets = ["coach", "streak", "muscle", "fanpiao", "sleep", "hours", "load", "rings"]
    init() {}
    // 以后加新东西，老版本存的数据也要读得出来：没有的就用默认值，有但是坏的才报错
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        entered = try c.decodeIfPresent(Bool.self, forKey: .entered) ?? false
        templates = try c.decodeIfPresent([Template].self, forKey: .templates) ?? Catalog.templates
        week = try c.decodeIfPresent([String?].self, forKey: .week) ?? Catalog.week
        avoid = try c.decodeIfPresent(Joint.self, forKey: .avoid)
        next = try c.decodeIfPresent([String: Double].self, forKey: .next) ?? [:]
        fails = try c.decodeIfPresent([String: Int].self, forKey: .fails) ?? [:]
        note = try c.decodeIfPresent([String: String].self, forKey: .note) ?? [:]
        sessions = try c.decodeIfPresent([Session].self, forKey: .sessions) ?? []
        active = try c.decodeIfPresent(Active.self, forKey: .active)
        custom = try c.decodeIfPresent([Exercise].self, forKey: .custom) ?? []
        linked = try c.decodeIfPresent([Linked].self, forKey: .linked) ?? []
        aiLog = try c.decodeIfPresent([AIEvent].self, forKey: .aiLog) ?? []
        aiDone = try c.decodeIfPresent([String].self, forKey: .aiDone) ?? []
        settings = try c.decodeIfPresent(Settings.self, forKey: .settings) ?? Settings()
        dates = try c.decodeIfPresent([String: String].self, forKey: .dates) ?? [:]
        liked = try c.decodeIfPresent([String].self, forKey: .liked) ?? []
        program = try c.decodeIfPresent(Joined.self, forKey: .program)
        challenges = try c.decodeIfPresent([Joined].self, forKey: .challenges) ?? []
        cardio = try c.decodeIfPresent(ActiveCardio.self, forKey: .cardio)
        eats = try c.decodeIfPresent([Intake].self, forKey: .eats) ?? []
        foods = try c.decodeIfPresent([Food].self, forKey: .foods) ?? []
        supps = try c.decodeIfPresent([Supp].self, forKey: .supps) ?? []
        combos = try c.decodeIfPresent([Combo].self, forKey: .combos) ?? []
        body = try c.decodeIfPresent(BodyInfo.self, forKey: .body)
        goals = try c.decodeIfPresent(Goals.self, forKey: .goals) ?? Goals()
        widgets = try c.decodeIfPresent([String].self, forKey: .widgets) ?? AppData.allWidgets
        days = try c.decodeIfPresent([String: DayLog].self, forKey: .days) ?? [:]
        weighs = try c.decodeIfPresent([Weigh].self, forKey: .weighs) ?? []
        shots = try c.decodeIfPresent([Shot].self, forKey: .shots) ?? []
        memos = try c.decodeIfPresent([Memo].self, forKey: .memos) ?? []
        person = try c.decodeIfPresent(Person.self, forKey: .person) ?? Person()
        remind = try c.decodeIfPresent(Remind.self, forKey: .remind) ?? Remind()
        health = try c.decodeIfPresent([String: [String: Double]].self, forKey: .health) ?? [:]
        gone = try c.decodeIfPresent([UUID].self, forKey: .gone) ?? []
        link = try c.decodeIfPresent(FromFanpiao.self, forKey: .link)
        dropped = try c.decodeIfPresent([String: Double].self, forKey: .dropped) ?? [:]
        felt = try c.decodeIfPresent([String: Date].self, forKey: .felt) ?? [:]
        forgot = try c.decodeIfPresent(Forgot.self, forKey: .forgot)
        leftSeen = try c.decodeIfPresent(UUID.self, forKey: .leftSeen)
        flow = try c.decodeIfPresent(Flow.self, forKey: .flow)
        over = try c.decodeIfPresent([String: Over].self, forKey: .over) ?? [:]
        gyms = try c.decodeIfPresent([Gym].self, forKey: .gyms) ?? []
        gym = try c.decodeIfPresent(UUID.self, forKey: .gym)
        turn = try c.decodeIfPresent([String].self, forKey: .turn)
        turnAt = try c.decodeIfPresent(Int.self, forKey: .turnAt) ?? 0
        goalKg = try c.decodeIfPresent(Double.self, forKey: .goalKg)
        // 1.4 拿掉了吃喝的小组件：老数据里有的去掉，原来全是默认的就换成新的默认
        if widgets.contains(where: { ["left", "water", "caffeine", "receipt", "supp"].contains($0) }) {
            let keep = widgets.filter { !["left", "water", "caffeine", "receipt", "supp"].contains($0) }
            widgets = keep + ["fanpiao", "sleep", "load"].filter { !keep.contains($0) }
        }
    }
}
