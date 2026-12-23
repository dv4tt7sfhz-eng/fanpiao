import Foundation

// 有氧课。时间按段走；写了公里的段按距离走。
enum Cardio {
    private static func p(_ n: String, _ min: Double, _ l: Int) -> Phase { Phase(name: n, seconds: min * 60, level: l) }
    private static func loop(_ n: Int, _ xs: [Phase]) -> [Phase] { (0..<n).flatMap { i in xs.map { x in var y = x; if x.level >= 3 { y.name = "\(x.name)，第 \(i + 1) 个" }; return y } } }
    private static func easy(_ id: String, _ name: String, _ min: Double, _ photo: String, _ about: String, effort: Int = 1, level: String = "入门") -> Course {
        Course(id: id, name: name, kind: .run, photo: photo, level: level, effort: effort, about: about, phases: [p("快走热身", 3, 1), p("慢跑", min - 6, effort), p("走一走", 3, 1)])
    }
    static let all: [Course] = [
        easy("r-wake", "晨跑醒一醒", 20, "morning", "刚起床身体还是硬的，跑到能一边跑一边说话就行。"),
        easy("r-night", "夜跑放松", 25, "night", "白天累了，慢慢跑一圈。走亮的地方，最好叫个人一起。"),
        Course(id: "r-first", name: "跑一会走一会", kind: .run, photo: "run", level: "入门", effort: 1, about: "没跑过步的人从这个开始。跑一分钟，走两分钟，轮着来。", phases: [p("快走热身", 3, 1)] + (0..<8).flatMap { _ in [p("慢跑", 1, 2), p("走", 2, 1)] } + [p("走一走", 3, 1)]),
        Course(id: "r-second", name: "跑三分走一分半", kind: .run, photo: "run", level: "入门", effort: 2, about: "跑一会走一会已经不累了，就换这个。", phases: [p("快走热身", 3, 1)] + (0..<5).flatMap { _ in [p("慢跑", 3, 2), p("走", 1.5, 1)] } + [p("走一走", 3, 1)]),
        easy("r-30", "慢跑半小时", 30, "run", "一直慢慢跑，不停。喘得说不出话就再慢一点。"),
        easy("r-40", "慢跑四十分钟", 40, "run", "速度不重要，时间够就行。", effort: 2),
        easy("r-60", "长慢跑一小时", 60, "longroad", "练的是心肺底子，心率越低越好。带水。", effort: 2, level: "进阶"),
        easy("r-90", "长慢跑一个半小时", 90, "longroad", "中间喝水，觉得饿就吃一点。", effort: 2, level: "进阶"),
        easy("r-120", "长慢跑两小时", 120, "longroad", "平时一周能跑三次以上再做这个。带水和吃的。", effort: 3, level: "进阶"),
        Course(id: "r-tempo", name: "节奏跑", kind: .run, photo: "interval", level: "进阶", effort: 3, about: "中间二十分钟要跑得有点吃力，一次只能说出几个字。", phases: [p("慢跑热身", 8, 1), p("节奏跑", 20, 3), p("慢跑放松", 7, 1)]),
        Course(id: "r-fartlek", name: "变速跑", kind: .run, photo: "night", level: "进阶", effort: 3, about: "快一分钟，慢两分钟，一共八个来回。", phases: [p("慢跑热身", 6, 1)] + loop(8, [p("快跑", 1, 3), p("慢跑", 2, 1)]) + [p("走一走", 3, 1)]),
        Course(id: "r-8x400", name: "八个四百米", kind: .run, photo: "interval", level: "进阶", effort: 4, about: "在操场跑，一圈四百米。跑完一圈走一分半，再跑下一圈。", phases: [p("慢跑热身", 10, 1)] + loop(8, [Phase(name: "快跑四百米", km: 0.4, level: 4), p("走着歇", 1.5, 1)]) + [p("慢跑放松", 5, 1)]),
        Course(id: "r-hill", name: "上坡跑", kind: .run, photo: "stairs", level: "进阶", effort: 4, about: "找一段缓坡。往上跑四十五秒，走下来，一共八个。", phases: [p("慢跑热身", 8, 1)] + loop(8, [p("往上跑", 0.75, 4), p("走下来", 1.5, 1)]) + [p("走一走", 4, 1)]),
        Course(id: "r-5k", name: "五公里测试", kind: .run, photo: "morning", level: "测试", effort: 4, about: "看看你现在五公里要多久。前面一公里不要冲。", phases: [p("慢跑热身", 8, 1), Phase(name: "五公里", km: 5, level: 4), p("走一走", 5, 1)]),
        Course(id: "w-40", name: "快走四十分钟", kind: .walk, photo: "longroad", level: "入门", effort: 1, about: "走到微微出汗。膝盖不好、体重比较大的人先从走路开始。", phases: [p("慢慢走", 4, 1), p("快走", 32, 2), p("慢慢走", 4, 1)]),
        Course(id: "b-30", name: "轻松骑半小时", kind: .bike, photo: "bike", level: "入门", effort: 1, about: "阻力小一点，脚踩得轻快。", phases: [p("热身", 5, 1), p("匀速骑", 20, 2), p("慢慢停", 5, 1)]),
        Course(id: "b-int", name: "骑车冲十次", kind: .bike, photo: "bike", level: "进阶", effort: 4, about: "使劲踩一分钟，轻轻踩一分钟，十个来回。", phases: [p("热身", 5, 1)] + loop(10, [p("使劲踩", 1, 4), p("轻轻踩", 1, 1)]) + [p("慢慢停", 4, 1)]),
        Course(id: "p-10", name: "跳绳十组", kind: .rope, photo: "rope", level: "入门", effort: 3, about: "跳一分钟，歇半分钟。脚离地一点点就行，落地要轻。", phases: [p("原地走热身", 2, 1)] + loop(10, [p("跳", 1, 3), p("歇", 0.5, 1)]) + [p("走一走", 2, 1)]),
        Course(id: "s-20", name: "爬楼二十分钟", kind: .stairs, photo: "stairs", level: "入门", effort: 3, about: "往上爬，下来坐电梯，膝盖会轻松一点。", phases: [p("慢慢爬", 4, 1), p("匀速爬", 13, 3), p("慢慢爬", 3, 1)])
    ]
    static let map = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
}

extension ActiveCardio {
    // 时间或距离到了就进下一段。返回走了几段；最后一段走完，phase 会等于段数
    mutating func advance(_ phases: [Phase], now: Date) -> Int {
        guard pausedAt == nil else { return 0 }
        let t = elapsed(now); var n = 0
        while phase < phases.count {
            let p = phases[phase]
            if p.km > 0 { guard km - phaseKm >= p.km - 0.0001 else { break }; phaseAt = t; phaseKm += p.km }
            else { guard t - phaseAt >= p.seconds else { break }; phaseAt += p.seconds; phaseKm = km }
            phase += 1; n += 1
        }
        return n
    }
    mutating func skip(_ count: Int, now: Date) { guard phase < count else { return }; phase += 1; phaseAt = elapsed(now); phaseKm = km }
    // 这一段还剩：秒，或者公里
    func left(_ p: Phase, now: Date) -> Double { p.km > 0 ? max(0, p.km - (km - phaseKm)) : max(0, p.seconds - (elapsed(now) - phaseAt)) }
    // 跑满一公里就记一次用时
    mutating func split(now: Date) -> Double? {
        guard Int(km) > splits.count else { return nil }
        let s = elapsed(now) - splits.reduce(0, +); splits.append(s); return s
    }
}
func clockText(_ s: Double) -> String { let n = Int(s.rounded(.down)); return n >= 3600 ? String(format: "%d:%02d:%02d", n / 3600, n / 60 % 60, n % 60) : String(format: "%d:%02d", n / 60, n % 60) }
func spoken(_ s: Double) -> String { let n = Int(s.rounded()); let m = n / 60, r = n % 60; return m == 0 ? "\(r) 秒" : r == 0 ? "\(m) 分钟" : "\(m) 分 \(r) 秒" }
