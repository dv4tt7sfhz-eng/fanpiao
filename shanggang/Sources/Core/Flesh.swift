import Foundation

// 肌肉人身上的 16 块肉。顺序和模型文件 flesh.bin 里的一样，不能改
enum Flesh: Int, CaseIterable, Hashable, Identifiable {
    case trap, shoulder, chest, lat, upback, lowback, abs, side, biceps, triceps, forearm, glute, quad, ham, inner, calf
    var id: Int { rawValue }
    var key: String { ["trap", "shoulder", "chest", "lat", "upback", "lowback", "abs", "side", "biceps", "triceps", "forearm", "glute", "quad", "ham", "inner", "calf"][rawValue] }   // 图片的名字
    var name: String { ["斜方肌", "肩膀", "胸", "背阔肌", "上背", "下背", "肚子", "侧腰", "二头", "三头", "小臂", "屁股", "大腿前面", "大腿后面", "大腿内侧", "小腿"][rawValue] }
    var about: String { ["脖子两边到肩膀", "手臂最上面那一圈", "胸口两大块", "腋下到腰，拉东西用", "两块肩胛骨中间", "腰后面两条", "肚子正面", "腰的两边", "上臂前面", "上臂后面", "手肘到手腕", "屁股", "膝盖上面，正面", "膝盖上面，背面", "两腿中间", "膝盖下面"][rawValue] }
    var back: Bool { [.trap, .lat, .upback, .lowback, .triceps, .glute, .ham, .calf].contains(self) }   // 从背面看得清楚
}

extension Catalog {
    // 每个动作：主要练到的，顺带练到的
    static let flesh = baseFlesh.merging(moreFlesh) { a, _ in a }
    static let baseFlesh: [String: (main: [Flesh], also: [Flesh])] = [
        "squat": ([.quad, .glute], [.ham, .inner, .lowback]), "frontsquat": ([.quad], [.glute, .abs, .upback]), "rdl": ([.ham, .glute], [.lowback, .forearm]), "deadlift": ([.glute, .ham, .lowback], [.trap, .lat, .quad, .forearm]),
        "hipthrust": ([.glute], [.ham, .quad]), "legext": ([.quad], []), "legcurl": ([.ham], [.calf]), "bulgarian": ([.quad, .glute], [.ham, .inner]), "lunge": ([.quad, .glute], [.ham, .inner, .forearm]), "sumo": ([.inner, .glute, .quad], [.ham]), "calf": ([.calf], []), "bridge": ([.glute], [.ham]),
        "bench": ([.chest], [.triceps, .shoulder]), "closebench": ([.triceps, .chest], [.shoulder]), "dbbench": ([.chest], [.triceps, .shoulder]), "fly": ([.chest], [.shoulder]), "pushup": ([.chest], [.triceps, .shoulder, .abs]),
        "pullup": ([.lat], [.biceps, .upback, .forearm]), "chinup": ([.lat, .biceps], [.upback, .forearm]), "pulldown": ([.lat], [.biceps, .upback]), "closepull": ([.lat], [.biceps, .upback]), "row": ([.lat, .upback], [.biceps, .lowback, .forearm]), "dbrow": ([.lat, .upback], [.biceps, .forearm]),
        "dbpress": ([.shoulder], [.triceps, .trap]), "ohp": ([.shoulder], [.triceps, .trap, .abs]), "lateral": ([.shoulder], [.trap]), "rearfly": ([.upback, .shoulder], [.trap]),
        "bbcurl": ([.biceps], [.forearm]), "dbcurl": ([.biceps], [.forearm]), "hammer": ([.biceps, .forearm], []), "overhead": ([.triceps], []), "pushdown": ([.triceps], [.forearm]),
        "legraise": ([.abs], [.forearm, .side]), "crunch": ([.abs], []), "plank": ([.abs], [.side, .lowback]),
        "airsquat": ([.quad, .glute], [.inner]), "bwlunge": ([.quad, .glute], [.ham, .inner]), "narrowpush": ([.triceps, .chest], [.shoulder, .abs]), "superman": ([.lowback], [.glute, .upback]), "climber": ([.abs], [.quad, .shoulder]), "burpee": ([.quad, .abs], [.chest, .shoulder]), "sideplank": ([.side], [.abs, .shoulder]), "liftleg": ([.abs], [.side]),
        "dbrdl": ([.ham, .glute], [.lowback, .forearm]), "legpress": ([.quad, .glute], [.inner, .ham]), "dbcalf": ([.calf], [.forearm]), "onecalf": ([.calf], []), "incline": ([.chest, .shoulder], [.triceps]), "dips": ([.chest, .triceps], [.shoulder]),
        "cablerow": ([.lat, .upback], [.biceps, .forearm]), "invrow": ([.lat, .upback], [.biceps, .abs]), "pronepull": ([.lat, .upback], [.lowback, .trap]), "facepull": ([.upback, .shoulder], [.trap]), "pronet": ([.upback, .shoulder], [.trap]), "pike": ([.shoulder], [.triceps, .chest])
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
        var pace = 1.0              // 照用户自己的记录，比一般人好得快（小于 1）还是慢（大于 1）
        var tired: Double { Double(100 - percent) / 100 }
    }
    // 累是会慢慢变少的：过一段时间少一半。
    // 1.7 改过：研究里没看到手臂比腿好得快，差别在动作——几个关节一起动的大动作慢，大多两天；小动作快。做到没力的更慢。
    // 练了几组就有多累，一次超过 12 组不再往上加；顺带练到的算四成。剩不到 2 组半就算歇好了
    static let fresh = 2.5
    static func half(big: Double, all: Double, effort: Int?) -> Double {
        let e: [Int: Double] = [1: 0.85, 3: 1.1, 4: 1.35]
        return (18 + 6 * (all > 0 ? big / all : 1)) * (e[effort ?? 2] ?? 1)
    }
    // 隔一到四天又做同一个动作，还能做一样多，说明这块肉好得快；少了就是慢。看最近两个月，四次以上才算数
    static func pace(_ sessions: [Session], now: Date, _ find: (String) -> Exercise?) -> [Flesh: Double] {
        var last: [String: (Date, ExLog)] = [:], good: [Flesh: Int] = [:], all: [Flesh: Int] = [:]
        for s in sessions where s.end <= now && s.run == nil && days(s.end, now) <= 60 {
            for l in s.items where !l.done.isEmpty {
                if let (d, o) = last[l.ex], let m = find(l.ex).flatMap({ Catalog.flesh($0).main.first }) {
                    let h = s.end.timeIntervalSince(d) / 3600
                    if h >= 18, h <= 100 {
                        func avg(_ x: ExLog) -> Double { Double(x.done.reduce(0) { $0 + $1.reps }) / Double(x.done.count) }
                        all[m, default: 0] += 1; if l.top > o.top + 0.01 || (abs(l.top - o.top) <= 0.01 && avg(l) >= avg(o) - 0.5) { good[m, default: 0] += 1 }
                    }
                }
                last[l.ex] = (s.end, l)
            }
        }
        return all.filter { $0.value >= 4 }.reduce(into: [:]) { r, x in let k = Double(good[x.key] ?? 0) / Double(x.value); if k >= 0.8 { r[x.key] = 0.85 } else if k <= 0.4 { r[x.key] = 1.2 } }
    }
    static func heal(_ sessions: [Session], now: Date, _ find: (String) -> Exercise?) -> [Heal] {
        let n = Flesh.allCases.count, own = pace(sessions, now: now, find)
        var parts = [[(load: Double, half: Double, ago: Double)]](repeating: [], count: n), last = [Session?](repeating: nil, count: n), by = [[(String, Double)]](repeating: [], count: n)
        for s in sessions where s.end <= now {
            var from = [[(String, Double)]](repeating: [], count: n), big = [Double](repeating: 0, count: n)
            func add(_ f: Flesh, _ id: String, _ v: Double, _ heavy: Bool) { if let i = from[f.rawValue].firstIndex(where: { $0.0 == id }) { from[f.rawValue][i].1 += v } else { from[f.rawValue].append((id, v)) }; if heavy { big[f.rawValue] += v } }
            for l in s.items where !l.done.isEmpty {
                guard let e = find(l.ex) else { continue }
                let m = Catalog.flesh(e), k = Double(l.done.count), heavy = isBig(e) || (e.gear == .body && m.main.count + m.also.count >= 3)
                for f in m.main { add(f, l.ex, k, heavy) }; for f in m.also where !m.main.contains(f) { add(f, l.ex, k * 0.4, heavy) }
            }
            if let r = s.run { let v: Double = r.type == .walk ? 1 : r.km >= 10 || r.minutes >= 75 ? 8 : r.km >= 5 || r.minutes >= 40 ? 4 : 2; for f in Catalog.flesh(r.type) { add(f, r.type.rawValue, v, true) } }
            let hard: [Int: Double] = [1: 0.8, 3: 1.1, 4: 1.25], ago = now.timeIntervalSince(s.end) / 3600
            for f in Flesh.allCases {
                let k = f.rawValue, load = from[k].reduce(0) { $0 + $1.1 }; guard load >= 1 else { continue }
                if ago < 24 * 10 { parts[k].append((min(load, 12) * (hard[s.effort ?? 2] ?? 1), half(big: big[k], all: load, effort: s.effort) * (own[f] ?? 1), ago)) }
                if last[k] == nil || s.end > last[k]!.end { last[k] = s; by[k] = from[k] }
            }
        }
        return Flesh.allCases.map { f in
            let k = f.rawValue
            func left(_ h: Double) -> Double { parts[k].reduce(0) { $0 + $1.load * pow(0.5, ($1.ago + h) / $1.half) } }
            let over = max(0, left(0) - fresh)
            var hours = 0.0
            if over > 0 { var a = 0.0, b = 240.0; for _ in 0..<24 { let m = (a + b) / 2; if left(m) > fresh { a = m } else { b = m } }; hours = b }
            let until = now.addingTimeInterval(hours * 3600)
            return Heal(flesh: f, percent: over > 0 ? min(99, Int(((1 - over / (over + 3)) * 100).rounded())) : 100, days: over > 0 ? days(now, until) : 0, hours: over > 0 ? max(1, Int(hours.rounded(.up))) : 0,
                        last: last[k].map { days($0.end, now) }, by: by[k].sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0 < $1.0 }.map(\.0), pace: own[f] ?? 1)
        }
    }
    // 别的页只分七个部位：一个部位里最累的那块说了算
    static func recovery(_ hs: [Heal]) -> [Muscle: Rest] {
        let map: [Muscle: [Flesh]] = [.shoulder: [.shoulder], .back: [.lat, .upback], .arm: [.biceps, .triceps], .glute: [.glute], .leg: [.quad, .ham], .chest: [.chest], .core: [.abs]]
        return Dictionary(uniqueKeysWithValues: map.map { m, fs in let xs = fs.map { hs[$0.rawValue] }; return (m, Rest(muscle: m, days: xs.map(\.days).max() ?? 0, last: xs.compactMap(\.last).min())) })
    }
}
extension Store {
    var heal: [Engine.Heal] { Engine.heal(data.sessions, now: clock(), ex) }
    var stale: [Engine.Heal] { Engine.stale(heal, data.sessions, now: clock()) }
}
