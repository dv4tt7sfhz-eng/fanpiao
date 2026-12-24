import Foundation

// 肌肉人身上的 16 块肉。顺序和模型文件 flesh.bin 里的一样，不能改
enum Flesh: Int, CaseIterable, Hashable, Identifiable {
    case trap, shoulder, chest, lat, upback, lowback, abs, side, biceps, triceps, forearm, glute, quad, ham, inner, calf
    var id: Int { rawValue }
    var name: String { ["斜方肌", "肩膀", "胸", "背阔肌", "上背", "下背", "肚子", "侧腰", "二头", "三头", "小臂", "屁股", "大腿前面", "大腿后面", "大腿内侧", "小腿"][rawValue] }
    var about: String { ["脖子两边到肩膀", "手臂最上面那一圈", "胸口两大块", "腋下到腰，拉东西用", "两块肩胛骨中间", "腰后面两条", "肚子正面", "腰的两边", "上臂前面", "上臂后面", "手肘到手腕", "屁股", "膝盖上面，正面", "膝盖上面，背面", "两腿中间", "膝盖下面"][rawValue] }
    var big: Bool { [.chest, .lat, .glute, .quad, .ham].contains(self) }          // 大块的，练多了要歇得更久
    var back: Bool { [.trap, .lat, .upback, .lowback, .triceps, .glute, .ham, .calf].contains(self) }   // 从背面看得清楚
}

extension Catalog {
    // 每个动作：主要练到的，顺带练到的
    static let flesh: [String: (main: [Flesh], also: [Flesh])] = [
        "squat": ([.quad, .glute], [.ham, .inner, .lowback]), "frontsquat": ([.quad], [.glute, .abs, .upback]), "rdl": ([.ham, .glute], [.lowback, .forearm]), "deadlift": ([.glute, .ham, .lowback], [.trap, .lat, .quad, .forearm]),
        "hipthrust": ([.glute], [.ham, .quad]), "legext": ([.quad], []), "legcurl": ([.ham], [.calf]), "bulgarian": ([.quad, .glute], [.ham, .inner]), "lunge": ([.quad, .glute], [.ham, .inner, .forearm]), "sumo": ([.inner, .glute, .quad], [.ham]), "calf": ([.calf], []), "bridge": ([.glute], [.ham]),
        "bench": ([.chest], [.triceps, .shoulder]), "closebench": ([.triceps, .chest], [.shoulder]), "dbbench": ([.chest], [.triceps, .shoulder]), "fly": ([.chest], [.shoulder]), "pushup": ([.chest], [.triceps, .shoulder, .abs]),
        "pullup": ([.lat], [.biceps, .upback, .forearm]), "chinup": ([.lat, .biceps], [.upback, .forearm]), "pulldown": ([.lat], [.biceps, .upback]), "closepull": ([.lat], [.biceps, .upback]), "row": ([.lat, .upback], [.biceps, .lowback, .forearm]), "dbrow": ([.lat, .upback], [.biceps, .forearm]),
        "dbpress": ([.shoulder], [.triceps, .trap]), "ohp": ([.shoulder], [.triceps, .trap, .abs]), "lateral": ([.shoulder], [.trap]), "rearfly": ([.upback, .shoulder], [.trap]),
        "bbcurl": ([.biceps], [.forearm]), "dbcurl": ([.biceps], [.forearm]), "hammer": ([.biceps, .forearm], []), "overhead": ([.triceps], []), "pushdown": ([.triceps], [.forearm]),
        "legraise": ([.abs], [.forearm, .side]), "crunch": ([.abs], []), "plank": ([.abs], [.side, .lowback]),
        "airsquat": ([.quad, .glute], [.inner]), "bwlunge": ([.quad, .glute], [.ham, .inner]), "narrowpush": ([.triceps, .chest], [.shoulder, .abs]), "superman": ([.lowback], [.glute, .upback]), "climber": ([.abs], [.quad, .shoulder]), "burpee": ([.quad, .abs], [.chest, .shoulder]), "sideplank": ([.side], [.abs, .shoulder]), "liftleg": ([.abs], [.side])
    ]
    // 自己加的动作没有写到这么细，按部位来
    static func flesh(_ e: Exercise) -> (main: [Flesh], also: [Flesh]) {
        if let f = flesh[e.id] { return f }
        switch e.part {
        case .leg: return ([.quad, .glute], [.ham])
        case .chest: return ([.chest], [.triceps, .shoulder])
        case .back: return ([.lat, .upback], [.biceps])
        case .shoulder: return ([.shoulder], [.triceps, .trap])
        case .arm: return ([.biceps, .triceps], [.forearm])
        case .core: return ([.abs], [.side])
        }
    }
    static func flesh(_ k: CardioKind) -> [Flesh] {
        switch k { case .run: [.calf, .quad, .ham]; case .walk: [.calf]; case .bike: [.quad, .glute]; case .rope: [.calf, .shoulder]; case .stairs: [.quad, .glute, .calf]; case .other: [.quad] }
    }
}

extension Engine {
    struct Heal: Equatable {
        var flesh: Flesh
        var percent: Int            // 恢复了百分之几
        var days: Int               // 还要歇几天，和别的页一样按日子算
        var hours: Int              // 还要歇几小时
        var last: Int?              // 几天前练过
        var by: [String]            // 最近一次是哪几个动作练到的（动作的 id，跑步这些写名字）
        var tired: Double { Double(100 - percent) / 100 }
    }
    // 练得越多，刚练完掉得越多、要歇得越久；然后随着时间一点一点回来
    static func heal(_ sessions: [Session], now: Date, _ find: (String) -> Exercise?) -> [Heal] {
        Flesh.allCases.map { f in
            var tired = 0.0, until = Date.distantPast, last: Session?, by: [(String, Double)] = []
            for s in sessions where s.end <= now && now.timeIntervalSince(s.end) < 8 * 86400 {
                var load = 0.0, from: [(String, Double)] = []
                for l in s.items {
                    guard let e = find(l.ex), !l.done.isEmpty else { continue }
                    let m = Catalog.flesh(e), k = m.main.contains(f) ? 1 : m.also.contains(f) ? 0.5 : 0
                    guard k > 0 else { continue }
                    let v = Double(l.done.count) * k; load += v
                    if let i = from.firstIndex(where: { $0.0 == l.ex }) { from[i].1 += v } else { from.append((l.ex, v)) }
                }
                if let r = s.run, Catalog.flesh(r.type).contains(f) { let v: Double = r.type == .walk ? 1 : r.km >= 10 || r.minutes >= 75 ? 8 : r.km >= 5 || r.minutes >= 40 ? 3 : 1.5; load += v; from.append((s.name, v)) }
                guard load >= 1 else { continue }
                let h: Double = load >= 12 && f.big ? 72 : load >= 3 ? 48 : 24, drop = min(0.95, 0.25 + load * 0.07), left = 1 - now.timeIntervalSince(s.end) / (h * 3600)
                if left > 0 { tired = 1 - (1 - tired) * (1 - drop * left) }
                until = max(until, s.end.addingTimeInterval(h * 3600))
                if last == nil || s.end > last!.end { last = s; by = from }
            }
            let p = until > now ? min(99, Int(((1 - tired) * 100).rounded())) : 100
            return Heal(flesh: f, percent: p, days: until > now ? days(now, until) : 0, hours: until > now ? max(1, Int((until.timeIntervalSince(now) / 3600).rounded(.up))) : 0, last: last.map { days($0.end, now) }, by: by.sorted { $0.1 > $1.1 }.map(\.0))
        }
    }
}
extension Store { var heal: [Engine.Heal] { Engine.heal(data.sessions, now: clock(), ex) } }
