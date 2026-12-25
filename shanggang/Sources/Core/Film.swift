import Foundation

// 教程片子：每个动作六段，镜头一路走，讲到哪里哪里亮。镜头、灯、字放在哪里都在 films.json 里，是 Tools/film 算好的
struct FilmTag: Decodable { var a: Int, b: Int?, s: String, d: [Float] }
struct FilmLine: Decodable { var k: String, a: Int, b: Int, s: String?, t: String?, o: Float?, e: Float?, g: [Float]? }
struct FilmMark: Decodable { var u: [Float], l: [FilmLine], tag: FilmTag? }
struct FilmShot: Decodable { var ch: String, title: String, sub: String, dur: Float, cut: Int, rep: Int?, x: [[Float]], cam: [[Float]], foc: [[Float]], heat: [[Float]], marks: [FilmMark] }
struct FilmTape: Decodable { var id: String, shots: [FilmShot] }
struct FilmCase: Decodable {
    var extra: [FigAnchor], films: [FilmTape]
    static let shared: FilmCase? = Bundle.main.url(forResource: "films", withExtension: "json").flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(FilmCase.self, from: $0) }
}
func ease5(_ v: Float) -> Float { let x = min(1, max(0, v)); return x * x * x * (x * (6 * x - 15) + 10) }

final class FilmReel {
    let book: FigBook, words: FigWords, tape: FilmTape, move: FigBook.Move, begins: [Float], total: Float, extra: [FigAnchor]
    private var paths: [String: [V3]] = [:]
    init?(_ id: String, book: FigBook? = .shared, words: FigWords? = .shared, films: FilmCase? = .shared) {
        guard let book, let words, let films, let m = book.moves[id], let t = films.films.first(where: { $0.id == id }), !t.shots.isEmpty else { return nil }
        self.book = book; self.words = words; tape = t; move = m; extra = films.extra; var b: [Float] = [], s: Float = 0; for q in t.shots { b.append(s); s += q.dur }; begins = b; total = s
    }
    func shot(_ s: Float) -> Int { max(0, begins.lastIndex { $0 <= s + 1e-4 } ?? 0) }
    func spot(_ i: Int, _ p: FigPose) -> V3 { i < words.anchors.count ? words.spot(i, book, p) : book.point(extra[min(extra.count - 1, i - words.anchors.count)], p) }
    private func pair(_ k: [[Float]], _ v: Float) -> ([Float], [Float], Float) {
        let u = max(v, k[0][0]); for i in 1..<max(1, k.count) where i < k.count { if u <= k[i][0] { return (k[i - 1], k[i], ease5((u - k[i - 1][0]) / (k[i][0] - k[i - 1][0]))) } }
        return (k[k.count - 1], k[k.count - 1], 0)
    }
    // 慢慢推的地方匀速，滑过去的地方慢进慢出
    private func glide(_ k: [[Float]], _ v: Float) -> [Float] {
        let u = max(v, k[0][0])
        for i in 1..<max(1, k.count) where i < k.count && u <= k[i][0] {
            let a = k[i - 1], b = k[i]; var t = (u - a[0]) / (b[0] - a[0]); let d = V3(a[1] - b[1], a[2] - b[2], a[3] - b[3])
            if abs(a[4] - b[4]) / max(a[4], b[4]) + dot3(d, d).squareRoot() * 0.8 + abs(a[5] - b[5]) / 40 >= 0.35 { t = ease5(t) }
            return (1..<7).map { a[$0] * (1 - t) + b[$0] * t }
        }
        return Array(k[k.count - 1][1...])
    }
    private func again(_ s: Float, _ x0: Float) -> Float {
        if move.loop { let y = x0 + s * 0.75 / max(move.secs, 0.1); return y - y.rounded(.down) }
        return move.at(max(0, s - 0.5))
    }
    struct Frame { var i: Int, u: Float, x: Float, pose: FigPose, cam: FigCam, a: V3, b: V3, r: Float, on: Float, heat: Float, dim: Float, flash: Float, words: Float, sub: Float, up: Float }
    func frame(_ s: Float) -> Frame {
        let i = shot(s), q = tape.shots[i], u = max(0, min(q.dur, s - begins[i])); var x: Float
        if q.rep == 1 { x = again(u, q.x[0][1]) } else { let (a, b, t) = pair(q.x, u); x = min(1, max(0, a[1] + (b[1] - a[1]) * t)) }
        let pose = book.pose(move, x); var c = glide(q.cam, u)
        if q.rep == 1, move.stride > 0 { c[2] += (move.stride * x - 0.12) * soft(u / 1.7) }
        let (a, b, t) = pair(q.foc, u), A = mix3(spot(Int(a[1]), pose), spot(Int(b[1]), pose), t), B = mix3(spot(Int(a[2]), pose), spot(Int(b[2]), pose), t)
        let (h0, h1, ht) = pair(q.heat, u), hard = i + 1 >= tape.shots.count || tape.shots[i + 1].cut == 1, left = q.dur - u
        let dim = (q.cut == 1 ? soft(u / 0.32) : 1) * (hard ? soft(left / 0.22) : 1)
        return Frame(i: i, u: u, x: x, pose: pose, cam: FigCam(at: V3(c[0], c[1], c[2]), dist: c[3], yaw: c[4], pitch: c[5]), a: A, b: B, r: a[3] + (b[3] - a[3]) * t, on: a[4] + (b[4] - a[4]) * t, heat: h0[1] + (h1[1] - h0[1]) * ht, dim: dim, flash: q.cut == 1 && i > 0 ? exp(-u * 5) : 0, words: soft(u / 0.5) * soft(left / 0.28), sub: soft((u - 0.18) / 0.5) * soft(left / 0.28), up: 1 - soft(u / 0.55))
    }
    // 手走过的路，算一次就留着
    func path(_ i: Int, _ l: FilmLine) -> [V3] {
        let k = "\(i)-\(l.a)-\(l.o ?? 0)"; if let p = paths[k] { return p }
        let a = l.o ?? 0, b = l.e ?? 0, p = (0..<28).map { spot(l.a, book.pose(move, a + (b - a) * Float($0) / 27)) }; paths[k] = p; return p
    }
}
// 抹平的肌肉、鞋和袜子
struct FilmBody {
    let data: Data, nv: Int, bare: Int, ns: Int, ni: Int, smooth: Int, shoe: Int, bareAt: Int, shoeAt: Int
    init?(_ d: Data?) {
        guard let d, d.count > 20, d.prefix(4) == Data("SGS1".utf8) else { return nil }
        func u(_ o: Int) -> Int { Int(d.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: o, as: UInt32.self) }) }
        data = d; nv = u(4); bare = u(8); ns = u(12); ni = u(16); smooth = 20; shoe = 20 + nv * 4; bareAt = shoe + ns * 24; shoeAt = bareAt + bare * 2
        guard nv < 65536, ns < 65536, d.count == shoeAt + ni * 2 else { return nil }
    }
    static func open() -> FilmBody? { FilmBody(Bundle.main.url(forResource: "film", withExtension: "bin").flatMap { try? Data(contentsOf: $0) }) }
}
