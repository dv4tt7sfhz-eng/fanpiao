import Foundation

// 把一段文字（拍照认出来的、别人发的、AI 回的）变成一套训练；还有分享口令。
struct FoundItem: Identifiable, Hashable { var id = UUID(); var ex: String; var sets: Int; var reps: Int; var kg: Double? }

enum PlanText {
    // 别的叫法
    static let alias: [(String, String)] = [("罗马尼亚硬拉", "rdl"), ("罗硬", "rdl"), ("直腿硬拉", "rdl"), ("rdl", "rdl"), ("传统硬拉", "deadlift"), ("杠铃深蹲", "squat"), ("颈后深蹲", "squat"), ("颈前深蹲", "frontsquat"), ("杠铃前蹲", "frontsquat"),
        ("臀冲", "hipthrust"), ("杠铃臀推", "hipthrust"), ("腿伸展", "legext"), ("坐姿腿屈伸", "legext"), ("腿弯曲", "legcurl"), ("俯卧腿弯举", "legcurl"), ("保加利亚蹲", "bulgarian"), ("保加利亚", "bulgarian"), ("弓步走", "lunge"), ("箭步走", "lunge"), ("弓步蹲", "bwlunge"), ("箭步蹲", "bwlunge"), ("相扑蹲", "sumo"), ("提踵", "calf"),
        ("杠铃卧推", "bench"), ("平板卧推", "bench"), ("平板杠铃卧推", "bench"), ("平板哑铃卧推", "dbbench"), ("窄距卧推", "closebench"), ("窄握卧推", "closebench"), ("飞鸟", "fly"), ("引体", "pullup"), ("反手引体向上", "chinup"), ("高位下拉", "pulldown"), ("下拉", "pulldown"), ("划船", "row"), ("俯身划船", "row"), ("单臂划船", "dbrow"), ("单臂哑铃划船", "dbrow"),
        ("推肩", "dbpress"), ("哑铃推肩", "dbpress"), ("哑铃肩推", "dbpress"), ("肩推", "dbpress"), ("杠铃推肩", "ohp"), ("站姿推举", "ohp"), ("侧平举", "lateral"), ("反向飞鸟", "rearfly"), ("哑铃二头弯举", "dbcurl"), ("二头弯举", "dbcurl"), ("锤式", "hammer"), ("颈后臂屈伸", "overhead"), ("三头下压", "pushdown"), ("下压", "pushdown"), ("举腿", "legraise"), ("平板", "plank"), ("侧平板", "sideplank"), ("仰卧举腿", "liftleg"), ("深蹲", "squat"), ("小燕飞", "superman"), ("卷腹", "crunch"), ("俯卧撑", "pushup"), ("跪姿俯卧撑", "pushup"), ("开合跳", "burpee"),
        ("哑铃硬拉", "dbrdl"), ("哑铃直腿硬拉", "dbrdl"), ("哑铃rdl", "dbrdl"), ("腿推", "legpress"), ("倒蹬", "legpress"), ("腿蹬", "legpress"), ("上斜卧推", "incline"), ("上斜推胸", "incline"), ("上斜哑铃推举", "incline"), ("臂屈伸", "dips"), ("双杠", "dips"), ("坐姿绳索划船", "cablerow"), ("绳索划船", "cablerow"), ("反向划船", "invrow"), ("澳式引体", "invrow"), ("澳洲引体", "invrow"), ("斜身引体", "invrow"), ("绳索面拉", "facepull"), ("俯卧下拉", "pronepull"), ("俯卧T字", "pronet"), ("俯卧t字", "pronet"), ("派克俯卧撑", "pike"), ("屈体俯卧撑", "pike"), ("单腿提踵", "onecalf"), ("徒手提踵", "onecalf")]

    static func clean(_ s: String) -> String {
        var t = s.applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? s
        t = t.lowercased()
        for c in ["×", "*", "✕", "✖", "╳", "乘"] { t = t.replacingOccurrences(of: c, with: "x") }
        return t.replacingOccurrences(of: "千克", with: "公斤").replacingOccurrences(of: "kg", with: "公斤").replacingOccurrences(of: "sets", with: "组").replacingOccurrences(of: "reps", with: "次")
    }
    private static func nums(_ p: String, _ s: String) -> [Double]? {
        guard let r = try? NSRegularExpression(pattern: p), let m = r.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) else { return nil }
        return (1..<m.numberOfRanges).compactMap { i in Range(m.range(at: i), in: s).flatMap { Double(s[$0]) } }
    }
    static func find(_ line: String, _ all: [Exercise]) -> Exercise? {
        let t = clean(line).replacingOccurrences(of: " ", with: "")
        var best: (Int, Exercise)?
        for e in all { let n = clean(e.name).replacingOccurrences(of: " ", with: ""); if !n.isEmpty, t.contains(n), n.count > (best?.0 ?? 0) { best = (n.count, e) } }
        for (n, id) in alias where t.contains(n) && n.count > (best?.0 ?? 0) { if let e = all.first(where: { $0.id == id }) { best = (n.count, e) } }
        return best?.1
    }
    static func parse(_ text: String, _ all: [Exercise]) -> (found: [FoundItem], left: [String]) {
        var out: [FoundItem] = [], left: [String] = []
        let lines = text.components(separatedBy: CharacterSet(charactersIn: "\n;；")).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        for l in lines {
            let t = clean(l)   // 先拿掉重量再去空格，不然「8 60公斤」会连成 860
            let kg = nums(#"(\d+(?:\.\d+)?)\s*公斤"#, t)?.first
            let bare = t.replacingOccurrences(of: #"\d+(\.\d+)?\s*公斤"#, with: " ", options: .regularExpression).replacingOccurrences(of: " ", with: "")
            var sr = nums(#"(\d+)组[^\d]{0,4}(\d+)"#, bare).map { ($0[0], $0[1]) }
                ?? nums(#"(\d+)(?:次|秒)[^\d]{0,3}(\d+)组"#, bare).map { ($0[1], $0[0]) }
                ?? nums(#"(\d+)x(\d+)"#, bare).map { $0[0] > 10 && $0[1] <= 10 ? ($0[1], $0[0]) : ($0[0], $0[1]) }
            if let e = find(l, all) {
                if sr == nil, let r = nums(#"(\d+)(?:次|秒)"#, bare)?.first { sr = (3, r) }
                if out.contains(where: { $0.ex == e.id }) { continue }
                out.append(FoundItem(ex: e.id, sets: min(10, max(1, Int(sr?.0 ?? 3))), reps: min(300, max(1, Int(sr?.1 ?? (e.seconds ? 30 : 10)))), kg: kg.flatMap { $0 > 0 && $0 <= 500 ? $0 : nil }))
            } else if sr != nil { left.append(l) }   // 有组数次数，但是不认识这个动作
        }
        return (out, left)
    }
    static func items(_ f: [FoundItem], _ all: [Exercise]) -> [PlanItem] {
        f.map { x in let e = all.first { $0.id == x.ex }; return PlanItem(ex: x.ex, sets: x.sets, reps: x.reps, rest: e?.gear == .barbell && e?.part != .arm ? 90 : 60) }
    }
}

// 分享：一段看得懂的字，后面带一串口令，对方在上杠里粘贴就能用
enum ShareCode {
    private struct Pack: Codable { var n: String; var l: String; var i: [[String]]; var c: [Exercise]? }
    static func make(_ t: Template, _ find: (String) -> Exercise?) -> String {
        let its = t.items.filter { find($0.ex) != nil }
        let mine = its.compactMap { find($0.ex) }.filter(\.custom)
        let p = Pack(n: t.name, l: t.look, i: its.map { [$0.ex, "\($0.sets)", "\($0.reps)", "\($0.rest)"] }, c: mine.isEmpty ? nil : mine)
        let d = (try? JSONEncoder().encode(p)) ?? Data()
        let code = d.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
        let lines = its.map { i -> String in let e = find(i.ex)!; return "\(e.name) \(i.sets) 组，每\(e.perSide ? "边" : "组") \(i.reps) \(e.seconds ? "秒" : "次")" }
        return "「\(t.name)」\n" + lines.joined(separator: "\n") + "\n\n在「上杠」里点计划右上角的加号，选「粘贴别人分享的」：\nSG1-\(code)"
    }
    static func read(_ text: String) -> (t: Template, custom: [Exercise])? {
        guard let r = text.range(of: #"SG1-[A-Za-z0-9_\-]+"#, options: .regularExpression) else { return nil }
        var b = String(text[r].dropFirst(4)).replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while b.count % 4 != 0 { b += "=" }
        guard let d = Data(base64Encoded: b), let p = try? JSONDecoder().decode(Pack.self, from: d) else { return nil }
        let mine = (p.c ?? []).prefix(20).map { e -> Exercise in var x = e; x.custom = true; x.name = String(x.name.prefix(12)); return x }
        let ok = Set(Catalog.map.keys).union(mine.map(\.id))
        let its = p.i.prefix(20).compactMap { a -> PlanItem? in
            guard a.count == 4, ok.contains(a[0]), let s = Int(a[1]), let r = Int(a[2]), let k = Int(a[3]) else { return nil }
            return PlanItem(ex: a[0], sets: min(10, max(1, s)), reps: min(300, max(1, r)), rest: min(300, max(15, k)))
        }
        guard !its.isEmpty else { return nil }
        return (Template(id: "", name: String(p.n.prefix(10)), look: p.l, items: its), mine)
    }
}
