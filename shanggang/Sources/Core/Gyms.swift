import Foundation

// 1.11 你那里有什么：杠铃片几对、哑铃几公斤的。只推荐凑得出来的重量
struct Gym: Codable, Hashable, Identifiable {
    var id = UUID()
    var name = "健身房"
    var bar = 20.0
    var plates: [String: Int] = ["20": 4, "15": 2, "10": 2, "5": 2, "2.5": 2, "1.25": 1]     // 多重 → 几对
    var bells: [Double] = Gym.rack
    static let rack: [Double] = [2.5, 5, 7.5, 10, 12.5, 15, 17.5, 20, 22.5, 25, 27.5, 30]
    static let allBells: [Double] = [1, 2, 2.5, 3, 4, 5, 6, 7, 7.5, 8, 9, 10, 12, 12.5, 14, 15, 16, 17.5, 18, 20, 22, 22.5, 24, 25, 27.5, 28, 30, 32.5, 35, 37.5, 40, 45, 50]
    func pairs(_ kg: Double) -> Int { plates[Engine.num(kg)] ?? 0 }
    // 每边能凑出多重（一克不差的才算）
    private var sides: Set<Int> {
        var s: Set<Int> = [0]
        for k in Engine.plateKinds { let n = pairs(k), g = Int((k * 100).rounded()); guard n > 0 else { continue }; var t = s; for i in 1...n { for x in s { t.insert(x + g * i) } }; s = t }
        return s
    }
    // 这种器材凑得出来的重量，从轻到重。不受限制的是 nil
    func weights(_ g: Gear) -> [Double]? {
        switch g {
        case .barbell: return sides.map { bar + Double($0) / 50 }.sorted()
        case .dumbbell: return bells.isEmpty ? nil : bells.sorted()
        default: return nil
        }
    }
}
extension Engine {
    // 往轻的凑：不超过 kg 的里面最重的；都比它重就用最轻的
    static func fitDown(_ kg: Double, _ ws: [Double]?) -> Double { guard let ws, let f = ws.first else { return kg }; return ws.last { $0 <= kg + 0.001 } ?? f }
    static func nextUp(_ kg: Double, _ ws: [Double]?) -> Double? { ws?.first { $0 > kg + 0.001 } }
    static func nextDown(_ kg: Double, _ ws: [Double]?) -> Double? { ws?.last { $0 < kg - 0.001 } }
    // 练完算出来的下次重量，换成你那里有的
    struct Landed: Equatable { var kg: Double; var note: String? }
    static func land(_ kg: Double, from w: Double, _ ws: [Double]?) -> Landed {
        guard let ws, !ws.isEmpty, kg > 0 else { return Landed(kg: kg) }
        if kg > w + 0.001 {
            let a = fitDown(kg, ws); if a > w + 0.001 { return Landed(kg: a) }
            guard let b = nextUp(w, ws) else { return Landed(kg: fitDown(w, ws), note: "上次 \(num(w)) 公斤都做满了，你那里没有更重的，每组多做几次") }
            return Landed(kg: b, note: "上次 \(num(w)) 公斤都做满了，你那里再重就是 \(num(b)) 公斤")
        }
        return Landed(kg: fitDown(kg, ws))
    }
    // 每边放哪些片：片不够的时候，换别的片凑
    static func plates(_ kg: Double, bar: Double, stock: Gym?) -> (side: [Plate], left: Double) {
        guard let g = stock else { return plates(kg, bar: bar) }
        let want = Int((max(0, (kg - bar) / 2) * 100).rounded()), ks = plateKinds.filter { g.pairs($0) > 0 }
        var best: [Double] = [], bestSum = -1, steps = 0
        func go(_ i: Int, _ left: Int, _ now: [Double]) {
            steps += 1; let sum = want - left
            if sum > bestSum { bestSum = sum; best = now }
            guard left > 0, i < ks.count, steps < 6000 else { return }
            let w = Int((ks[i] * 100).rounded())
            for n in stride(from: min(g.pairs(ks[i]), left / w), through: 0, by: -1) { go(i + 1, left - w * n, now + Array(repeating: ks[i], count: n)); if bestSum == want { return } }
        }
        go(0, want, [])
        return (best.enumerated().map { Plate(id: $0.offset, kg: $0.element) }, Double(want - bestSum) / 50)
    }
}
extension AppData {
    var here: Gym? { gym.flatMap { i in gyms.first { $0.id == i } } }
    func weights(_ e: Exercise) -> [Double]? { e.gear == .body ? nil : here?.weights(e.gear) }
}
extension Store {
    var here: Gym? { data.here }
    // 在哪家练：换了以后，每个动作的重量都按那家有的来
    func go(gym id: UUID?) { change { d in d.gym = id; if let g = d.here { d.settings.bar = g.bar } } }
    func save(_ g: Gym) { change { d in if let k = d.gyms.firstIndex(where: { $0.id == g.id }) { d.gyms[k] = g } else { d.gyms.append(g) }; if d.gym == nil || d.gym == g.id { d.gym = g.id; d.settings.bar = g.bar } } }
    func remove(gym id: UUID) { change { d in d.gyms.removeAll { $0.id == id }; if d.gym == id { d.gym = d.gyms.first?.id; if let g = d.here { d.settings.bar = g.bar } } } }
    // 重量加一点、少一点：有器材表就跳到下一个有的
    func nudge(_ kg: Double, _ e: Exercise, up: Bool) -> Double {
        if pound(e.id) { return nudgePound(kg, up: up) }
        let ws = data.weights(e), s = e.gear == .barbell ? 2.5 : max(0.5, e.step), low = e.gear == .body ? 0 : e.gear == .barbell ? data.settings.bar : 0.5
        if let ws { return (up ? Engine.nextUp(kg, ws) : Engine.nextDown(kg, ws)) ?? kg }
        return up ? min(500, kg + s) : max(min(low, kg), kg - s)
    }
}
