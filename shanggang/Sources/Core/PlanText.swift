import Foundation

// 把一段文字（拍照认出来的、别人发的、AI 回的）变成一套训练；还有分享口令。
struct FoundItem: Identifiable, Hashable { var id = UUID(); var ex: String; var sets: Int; var reps: Int; var kg: Double? }

enum PlanText {
    // 别的叫法
    static let alias: [(String, String)] = [("罗马尼亚硬拉", "rdl"), ("罗硬", "rdl"), ("直腿硬拉", "rdl"), ("rdl", "rdl"), ("传统硬拉", "deadlift"), ("杠铃深蹲", "squat"), ("颈后深蹲", "squat"), ("颈前深蹲", "frontsquat"), ("杠铃前蹲", "frontsquat"),
        ("臀冲", "hipthrust"), ("杠铃臀推", "hipthrust"), ("腿伸展", "legext"), ("坐姿腿屈伸", "legext"), ("腿弯曲", "legcurl"), ("坐姿腿弯举", "legcurl"), ("保加利亚蹲", "bulgarian"), ("保加利亚", "bulgarian"), ("弓步走", "lunge"), ("箭步走", "lunge"), ("弓步蹲", "bwlunge"), ("箭步蹲", "bwlunge"), ("相扑蹲", "sumo"), ("提踵", "calf"),
        ("杠铃卧推", "bench"), ("平板卧推", "bench"), ("平板杠铃卧推", "bench"), ("平板哑铃卧推", "dbbench"), ("窄距卧推", "closebench"), ("窄握卧推", "closebench"), ("飞鸟", "fly"), ("引体", "pullup"), ("反手引体向上", "chinup"), ("高位下拉", "pulldown"), ("下拉", "pulldown"), ("划船", "row"), ("俯身划船", "row"), ("单臂划船", "dbrow"), ("单臂哑铃划船", "dbrow"),
        ("推肩", "dbpress"), ("哑铃推肩", "dbpress"), ("哑铃肩推", "dbpress"), ("肩推", "dbpress"), ("杠铃推肩", "ohp"), ("站姿推举", "ohp"), ("侧平举", "lateral"), ("反向飞鸟", "rearfly"), ("哑铃二头弯举", "dbcurl"), ("二头弯举", "dbcurl"), ("锤式", "hammer"), ("颈后臂屈伸", "overhead"), ("三头下压", "pushdown"), ("下压", "pushdown"), ("举腿", "legraise"), ("平板", "plank"), ("侧平板", "sideplank"), ("仰卧举腿", "liftleg"), ("深蹲", "squat"), ("小燕飞", "superman"), ("卷腹", "crunch"), ("俯卧撑", "pushup"), ("跪姿俯卧撑", "pushup"), ("开合跳", "burpee"),
        ("哑铃硬拉", "dbrdl"), ("哑铃直腿硬拉", "dbrdl"), ("哑铃rdl", "dbrdl"), ("腿推", "legpress"), ("倒蹬", "legpress"), ("腿蹬", "legpress"), ("上斜卧推", "incline"), ("上斜推胸", "incline"), ("上斜哑铃推举", "incline"), ("臂屈伸", "dips"), ("双杠", "dips"), ("坐姿绳索划船", "cablerow"), ("绳索划船", "cablerow"), ("反向划船", "invrow"), ("澳式引体", "invrow"), ("澳洲引体", "invrow"), ("斜身引体", "invrow"), ("绳索面拉", "facepull"), ("俯卧下拉", "pronepull"), ("俯卧T字", "pronet"), ("俯卧t字", "pronet"), ("派克俯卧撑", "pike"), ("屈体俯卧撑", "pike"), ("单腿提踵", "onecalf"), ("徒手提踵", "onecalf")] + more
    // 2.6：固定器械和龙门架
    private static let more: [(String, String)] = [("哈克蹲", "hacksquat"), ("哈克机", "hacksquat"), ("哈克", "hacksquat"), ("史密斯蹲", "smithsquat"), ("史密斯机深蹲", "smithsquat"), ("俯卧腿弯举", "pronecurl"), ("俯身腿弯举", "pronecurl"), ("趴姿腿弯举", "pronecurl"), ("髋外展", "hipabd"), ("坐姿髋外展", "hipabd"), ("坐姿外展", "hipabd"), ("腿外展", "hipabd"), ("髋内收", "hipadd"), ("坐姿髋内收", "hipadd"), ("腿内收", "hipadd"), ("夹腿机", "hipadd"), ("器械臀推", "hipthrustm"), ("臀桥机", "hipthrustm"), ("器械后蹬", "kickbackm"), ("臀后踢机", "kickbackm"), ("后踢机", "kickbackm"), ("绳索后踢腿", "cablekick"), ("绳索后踢", "cablekick"), ("绳索臀后踢", "cablekick"), ("绳索髋外展", "cableabd"), ("绳索侧抬腿", "cableabd"), ("绳索外展", "cableabd"), ("绳索硬拉", "pullthrough"), ("胯下拉绳索", "pullthrough"), ("坐姿小腿提踵", "seatcalf"), ("站姿提踵机", "standcalf"), ("器械提踵", "standcalf"), ("器械推胸", "chestpress"), ("推胸机", "chestpress"), ("坐姿器械推胸", "chestpress"), ("坐姿卧推", "chestpress"), ("悍马机推胸", "chestpress"), ("上斜器械推胸", "inclinepress"), ("上斜推胸机", "inclinepress"), ("蝴蝶机", "pecdeck"), ("蝴蝶机飞鸟", "pecdeck"), ("器械夹胸", "pecdeck"), ("坐姿夹胸", "pecdeck"), ("史密斯平板卧推", "smithbench"), ("史密斯上斜", "smithincline"), ("史密斯上斜推胸", "smithincline"), ("高位夹胸", "cablehigh"), ("高位绳索夹胸", "cablehigh"), ("绳索高位夹胸", "cablehigh"), ("龙门架夹胸", "cablemid"), ("绳索夹胸", "cablemid"), ("中位夹胸", "cablemid"), ("绳索飞鸟", "cablemid"), ("低位夹胸", "cablelow"), ("绳索低位夹胸", "cablelow"), ("低位绳索夹胸", "cablelow"), ("辅助引体向上", "assistpull"), ("引体向上辅助", "assistpull"), ("辅助臂屈伸", "assistdip"), ("辅助双杠", "assistdip"), ("悍马机下拉", "isopulldown"), ("器械下拉", "isopulldown"), ("直臂下拉", "straightpull"), ("绳索直臂下压", "straightpull"), ("单手下拉", "kneelpull"), ("单臂下拉", "kneelpull"), ("坐姿划船机", "machinerow"), ("器械划船", "machinerow"), ("悍马机划船", "machinerow"), ("t杠划船", "tbarrow"), ("t杆划船", "tbarrow"), ("t型杠划船", "tbarrow"), ("绳索单手划船", "cablerow1"), ("绳索单臂划船", "cablerow1"), ("单臂绳索划船", "cablerow1"), ("罗马椅", "backext"), ("背屈伸", "backext"), ("背伸", "backext"), ("挺身", "backext"), ("器械推肩", "shoulderpress"), ("坐姿推肩机", "shoulderpress"), ("器械肩推", "shoulderpress"), ("坐姿器械推肩", "shoulderpress"), ("史密斯推肩", "smithpress"), ("史密斯肩推", "smithpress"), ("器械侧平举", "latraisem"), ("绳索侧平举", "cablelat"), ("单臂绳索侧平举", "cablelat"), ("绳索前平举", "cablefront"), ("蝴蝶机反向飞鸟", "reversepec"), ("反向蝴蝶", "reversepec"), ("器械反向飞鸟", "reversepec"), ("反向夹胸", "reversepec"), ("绳索反向飞鸟", "cablerear"), ("绳索后束飞鸟", "cablerear"), ("牧师凳弯举", "curlmachine"), ("牧师椅弯举", "curlmachine"), ("二头弯举机", "curlmachine"), ("器械弯举", "curlmachine"), ("绳索弯举", "cablecurl"), ("绳索二头弯举", "cablecurl"), ("绳索锤式弯举", "ropehammer"), ("绳索锤式", "ropehammer"), ("三头绳下压", "ropepush"), ("绳把下压", "ropepush"), ("单臂下压", "onepush"), ("单手绳索下压", "onepush"), ("单臂绳索下压", "onepush"), ("绳索过顶臂屈伸", "cableover"), ("绳索过头臂屈伸", "cableover"), ("绳索颈后臂屈伸", "cableover"), ("过顶臂屈伸", "cableover"), ("三头下压机", "dipmachine"), ("坐姿臂屈伸机", "dipmachine"), ("器械卷腹", "crunchm"), ("腹肌机", "crunchm"), ("绳索卷腹", "cablecrunch"), ("跪姿绳索卷腹", "cablecrunch"), ("跪姿卷腹", "cablecrunch"), ("器械转体", "rotarym"), ("转体机", "rotarym"), ("绳索转体", "cabletwist"), ("伐木", "cabletwist"), ("绳索伐木", "cabletwist"), ("帕洛夫推", "pallof"), ("帕洛夫", "pallof"), ("绳索抗旋转", "pallof")]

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
