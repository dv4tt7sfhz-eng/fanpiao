import Foundation

// 肌肉人身上的 16 块肉。顺序和模型文件 flesh.bin 里的一样，不能改
enum Flesh: Int, CaseIterable, Hashable, Identifiable {
    case trap, shoulder, chest, lat, upback, lowback, abs, side, biceps, triceps, forearm, glute, quad, ham, inner, calf
    var id: Int { rawValue }
    var name: String { ["斜方肌", "肩膀", "胸", "背阔肌", "上背", "下背", "肚子", "侧腰", "二头", "三头", "小臂", "屁股", "大腿前面", "大腿后面", "大腿内侧", "小腿"][rawValue] }
    var about: String { ["脖子两边到肩膀", "手臂最上面那一圈", "胸口两大块", "腋下到腰，拉东西用", "两块肩胛骨中间", "腰后面两条", "肚子正面", "腰的两边", "上臂前面", "上臂后面", "手肘到手腕", "屁股", "膝盖上面，正面", "膝盖上面，背面", "两腿中间", "膝盖下面"][rawValue] }
    // 累的感觉少一半要几个小时：手臂、肩、肚子快，胸和背中等，腿、屁股、下背慢
    var half: Double {
        switch self { case .biceps, .triceps, .forearm, .shoulder, .abs, .side: 20; case .chest, .lat, .upback, .trap, .calf: 26; case .lowback, .glute, .quad, .ham, .inner: 31 }
    }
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
    // 累是会慢慢变少的：每块肉过一段时间少一半，小块的快，大块的慢。
    // 练了几组就有多累，一次超过 12 组不再往上加；顺带练到的算四成；感觉越拼命越累。剩不到 2 组半就算歇好了
    static let fresh = 2.5
    static func heal(_ sessions: [Session], now: Date, _ find: (String) -> Exercise?) -> [Heal] {
        var tired = [Double](repeating: 0, count: Flesh.allCases.count), last = [Session?](repeating: nil, count: tired.count), by = [[(String, Double)]](repeating: [], count: tired.count)
        for s in sessions where s.end <= now {
            var from = [[(String, Double)]](repeating: [], count: tired.count)
            func add(_ f: Flesh, _ id: String, _ v: Double) { if let i = from[f.rawValue].firstIndex(where: { $0.0 == id }) { from[f.rawValue][i].1 += v } else { from[f.rawValue].append((id, v)) } }
            for l in s.items where !l.done.isEmpty {
                guard let e = find(l.ex) else { continue }
                let m = Catalog.flesh(e), n = Double(l.done.count)
                for f in m.main { add(f, l.ex, n) }; for f in m.also where !m.main.contains(f) { add(f, l.ex, n * 0.4) }
            }
            if let r = s.run { let v: Double = r.type == .walk ? 1 : r.km >= 10 || r.minutes >= 75 ? 8 : r.km >= 5 || r.minutes >= 40 ? 4 : 2; for f in Catalog.flesh(r.type) { add(f, r.type.rawValue, v) } }
            let effort: [Int: Double] = [1: 0.8, 3: 1.1, 4: 1.25], hard = effort[s.effort ?? 2] ?? 1, ago = now.timeIntervalSince(s.end) / 3600
            for f in Flesh.allCases {
                let k = f.rawValue, load = from[k].reduce(0) { $0 + $1.1 }; guard load >= 1 else { continue }
                if ago < 24 * 10 { tired[k] += min(load, 12) * hard * pow(0.5, ago / f.half) }
                if last[k] == nil || s.end > last[k]!.end { last[k] = s; by[k] = from[k] }
            }
        }
        return Flesh.allCases.map { f in
            let k = f.rawValue, over = max(0, tired[k] - fresh), hours = over > 0 ? f.half * log2(tired[k] / fresh) : 0, until = now.addingTimeInterval(hours * 3600)
            return Heal(flesh: f, percent: over > 0 ? min(99, Int(((1 - over / (over + 3)) * 100).rounded())) : 100, days: over > 0 ? days(now, until) : 0, hours: over > 0 ? max(1, Int(hours.rounded(.up))) : 0,
                        last: last[k].map { days($0.end, now) }, by: by[k].sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0 < $1.0 }.map(\.0))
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
