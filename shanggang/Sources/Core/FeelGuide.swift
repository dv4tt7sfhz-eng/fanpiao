import Foundation

// 2.6：找发力感。每个动作 7 步：摸 → 空手试 → 调好 → 轻重量试 5 次 → 每一段的感觉 → 感觉跑偏了 → 做完自查
// 字都在 Resources/feel.json 里，一个动作一份
struct FeelGuide: Decodable, Identifiable, Hashable {
    var id: String
    var empty: String          // 不拿重量，先让这块肉自己收紧
    var set: [String]          // 座椅、垫子、手放哪里，三条
    var hold: String           // 试的时候停在哪里
    var long: String, work: String, peak: String     // 放下去、用力、最紧的那一下
    var off: [[String]]        // 酸在哪里、为什么、怎么改
    var ask: [String]          // 做完问自己的三句
    var x: Float               // 停的地方是动作的几分之几：0 起点，1 做到头
    var wrongs: [(place: String, why: String, fix: String)] { off.filter { $0.count == 3 }.map { ($0[0], $0[1], $0[2]) } }

    static func read(_ d: Data) -> [String: FeelGuide] { ((try? JSONDecoder().decode([FeelGuide].self, from: d)) ?? []).reduce(into: [:]) { $0[$1.id] = $1 } }
    static let map: [String: FeelGuide] = Bundle.main.url(forResource: "feel", withExtension: "json").flatMap { try? Data(contentsOf: $0) }.map(read) ?? [:]

    // 画面上的人停在第几秒：先往下放的动作停在最低处，先用力的停在 x
    func stop(_ m: FigBook.Move) -> Float {
        if m.downFirst { return 2.2 }
        return x >= 1 ? 1.35 : x <= 0 ? 3.7 : 1.1 * Self.back(x)
    }
    // soft 倒过来算：做到 x 要走几成时间
    private static func back(_ x: Float) -> Float { var a: Float = 0, b: Float = 1; for _ in 0..<20 { let m = (a + b) / 2; if soft(m) < x { a = m } else { b = m } }; return (a + b) / 2 }

    // 试的时候用多重：平时的一半，没有更轻的就用最轻的
    static func light(_ e: Exercise, kg: Double, bar: Double, _ ws: [Double]?) -> String {
        if Catalog.helped.contains(e.id) { return "比平时多放两片，让机器多帮一点" }
        if e.gear == .body || kg <= 0 { return "不加重量，慢慢做" }
        if e.gear == .barbell { return kg * 0.5 <= bar ? "用空杆，\(Engine.num(bar)) 公斤" : "用 \(Engine.num(max(bar, Engine.fitDown((kg * 0.5 / 2.5).rounded(.down) * 2.5, ws)))) 公斤，平时的一半" }
        let g = max(0.5, e.step), k = Engine.fitDown(max(g, (kg * 0.5 / g).rounded(.down) * g), ws)
        return k >= kg ? "就用最轻的 \(Engine.num(k)) 公斤" : "用 \(Engine.num(k)) 公斤，差不多是平时的一半"
    }
}
