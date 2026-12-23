import Foundation

// 吃喝。食物数据来自「饭票」（整理自《中国食物成分表》）；饮品是常见的大概数。
struct Food: Codable, Hashable, Identifiable {
    var id: String, name: String, cat: String, unit: String
    var grams: Double              // 一个单位多少克；食物库里的按克算，单位就是「克」
    var k: Double, p: Double, c: Double, f: Double
    var na: Double = 0, ml: Double = 0, caf: Double = 0
    var byGram: Bool { unit == "克" }          // 营养是每 100 克
    var start: Double { byGram ? 100 : 1 }
    var step: Double { byGram ? 10 : 0.5 }
    func amount(_ n: Double) -> String { byGram ? "\(Engine.num(n)) 克" : ml > 0 ? (n == 1 ? "\(Engine.num(ml)) 毫升" : "\(Engine.num(ml * n)) 毫升") : "\(Engine.num(n)) \(unit)" }
    var per: String { "\(Engine.num(k.rounded())) 千卡 / \(byGram ? "100 克" : ml > 0 ? "\(Engine.num(ml)) 毫升" : unit)" }
}
enum Meal: String, Codable, CaseIterable, Hashable { case morning = "早饭", noon = "午饭", night = "晚饭", snack = "加餐"
    static func at(_ d: Date) -> Meal { let h = Double(Engine.cal.component(.hour, from: d)) + Double(Engine.cal.component(.minute, from: d)) / 60; return h >= 5 && h < 10.5 ? .morning : h >= 10.5 && h < 14.5 ? .noon : h >= 16.5 && h < 21 ? .night : .snack }
}
struct Intake: Codable, Hashable, Identifiable {
    var id = UUID()
    var at: Date
    var meal: Meal
    var name: String
    var amount: String
    var k = 0.0, p = 0.0, c = 0.0, f = 0.0
    var ml = 0.0, caf = 0.0
    var food: String?              // 食物编号和吃了多少，再记一次时用
    var n: Double?
    var supp: String?              // 是哪一种补剂
    var photo: String?
}
struct Supp: Codable, Hashable, Identifiable { var id: String, name: String, dose: String; var k = 0.0, p = 0.0, c = 0.0, f = 0.0, caf = 0.0 }
struct Combo: Codable, Hashable, Identifiable { var id: String, name: String, items: [Intake] }
struct BodyInfo: Codable, Hashable { var male = true; var cm = 172.0; var kg = 65.0; var age = 20; var move = 1; var aim = 0 }   // aim：-1 减脂 0 保持 1 增肌
struct Goals: Codable, Hashable { var k: Double?; var p = 0.0, c = 0.0, f = 0.0; var ml = 1800.0; var caf = 400.0; var sleep = 23 * 60 + 30; var cup = 250.0 }

enum Eat {
    static func load(_ text: String) -> [Food] {
        text.split(separator: "\n").compactMap { l in
            let a = l.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
            guard a.count == 12, !l.hasPrefix("#"), let g = Double(a[4]), let k = Double(a[5]), let p = Double(a[6]), let c = Double(a[7]), let f = Double(a[8]) else { return nil }
            return Food(id: a[0], name: a[1], cat: a[2], unit: a[3], grams: g, k: k, p: p, c: c, f: f, na: Double(a[9]) ?? 0, ml: Double(a[10]) ?? 0, caf: Double(a[11]) ?? 0)
        }
    }
    static func make(_ x: Food, _ n: Double, at: Date, meal: Meal? = nil) -> Intake {
        let r = x.byGram ? n / 100 : n
        return Intake(at: at, meal: meal ?? .at(at), name: x.name, amount: x.amount(n), k: x.k * r, p: x.p * r, c: x.c * r, f: x.f * r, ml: x.ml * r, caf: x.caf * r, food: x.id, n: n)
    }
    // 每天该吃多少（Mifflin-St Jeor 公式）。偏瘦、没满 18 岁的不减
    static func goals(_ b: BodyInfo, keep g: Goals) -> (g: Goals, note: String?) {
        let bmr = 10 * b.kg + 6.25 * b.cm - 5 * Double(b.age) + (b.male ? 5 : -161)
        let all = bmr * [1.3, 1.45, 1.6, 1.75][min(3, max(0, b.move))]
        let bmi = b.kg / pow(b.cm / 100, 2)
        var aim = b.aim, note: String?
        if aim < 0, b.age < 18 { aim = 0; note = "你还在长身体，先不减，吃够最重要。" }
        if aim < 0, bmi < 18.5 { aim = 0; note = "你现在已经偏瘦，不用减，按保持来算。" }
        let k = aim < 0 ? max(bmr, all * 0.85) : aim > 0 ? all + 250 : all
        let p = b.kg * (aim < 0 ? 1.8 : 1.6), f = max(b.kg * 0.8, k * 0.25 / 9), c = max(0, (k - p * 4 - f * 9) / 4)
        var o = g
        o.k = (k / 10).rounded() * 10; o.p = p.rounded(); o.f = f.rounded(); o.c = c.rounded(); o.ml = min(3000, max(1500, (b.kg * 32 / 100).rounded() * 100))
        return (o, note)
    }
    // 咖啡因：大约五个小时少一半
    static func caffeine(_ xs: [Intake], at t: Date) -> Double {
        xs.filter { $0.caf > 0 && $0.at <= t && t.timeIntervalSince($0.at) < 48 * 3600 }.reduce(0) { $0 + $1.caf * pow(0.5, t.timeIntervalSince($1.at) / 18000) }
    }

    // MARK: 说一句话就记下来
    struct Heard: Identifiable, Hashable { var id = UUID(); var food: Food; var n: Double; var meal: Meal? }
    private static let cn: [Character: Double] = ["一": 1, "二": 2, "两": 2, "三": 3, "四": 4, "五": 5, "六": 6, "七": 7, "八": 8, "九": 9, "十": 10, "半": 0.5]
    private static let alias: [(String, String)] = [("白米饭", "米饭"), ("大米饭", "米饭"), ("鸡胸", "鸡胸肉"), ("水煮蛋", "鸡蛋"), ("煮鸡蛋", "鸡蛋"), ("蛋白粉", "乳清蛋白粉"), ("牛奶", "纯牛奶"), ("酸奶", "无糖酸奶"), ("豆浆", "无糖豆浆"), ("西红柿", "番茄"), ("美式", "美式咖啡"), ("咖啡", "美式咖啡"), ("奶茶", "奶茶全糖"), ("茶叶蛋", "卤蛋"), ("方便面", "泡面"), ("牛肉", "瘦牛肉"), ("瘦肉", "猪瘦肉"), ("虾", "虾仁"), ("包子", "肉包子"), ("青菜", "绿叶菜"), ("饭团", "便利店饭团"), ("黄焖鸡", "黄焖鸡米饭"), ("红牛", "功能饮料"), ("可口可乐", "可乐"), ("坚果", "混合坚果"), ("沙拉", "鸡胸轻食沙拉"), ("猕猴桃", "猕猴桃"), ("面包", "全麦面包"), ("豆腐", "北豆腐"), ("燕麦", "燕麦片"), ("饺子", "速冻水饺"), ("水饺", "速冻水饺")]
    static func find(_ name: String, _ all: [Food]) -> Food? {
        let q = name.trimmingCharacters(in: .whitespaces); guard !q.isEmpty else { return nil }
        // 先找按个、按碗算的，再找按克算的
        if let x = all.first(where: { $0.name == q && !$0.byGram }) { return x }
        if let a = alias.first(where: { $0.0 == q }), let x = all.first(where: { $0.name == a.1 }) { return x }
        if let x = all.first(where: { $0.name == q }) { return x }
        // 名字里包含说的词，越短越像；再反过来找
        if q.count >= 2, let x = all.filter({ $0.name.contains(q) }).min(by: { ($0.byGram ? 1 : 0, $0.name.count) < ($1.byGram ? 1 : 0, $1.name.count) }) { return x }
        if let a = alias.filter({ q.contains($0.0) }).max(by: { $0.0.count < $1.0.count }), let x = all.first(where: { $0.name == a.1 }) { return x }
        return all.filter { $0.name.count >= 2 && q.contains($0.name) }.max { $0.name.count < $1.name.count }
    }
    static func hear(_ text: String, _ all: [Food]) -> (found: [Heard], left: [String]) {
        var t = text.applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? text
        for w in ["还有", "以及", "然后", "再加上", "加上", "和", "跟", "再来", "\n", "。", "｡", "，", "、", "､", ";", "；", "+"] { t = t.replacingOccurrences(of: w, with: ",") }
        // 「两个包子一杯豆浆」中间没停顿：数量在前就从下一个数量前面断开，数量在后就从数量后面断开
        let qty = #"(\d+(\.\d+)?|[一二两三四五六七八九十半]+)(个半|碗半|杯半|克|g|毫升|ml|千克|公斤|斤|碗|个|份|杯|只|根|片|勺|盒|袋|瓶|块|罐|包|把|颗|条|串|盘|张|粒)"#
        let front = #"^(今天|早上|中午|晚上|下午|早饭|午饭|晚饭|我|吃了|喝了|吃|喝|了)*"# + qty
        t = t.split(separator: ",").map { s -> String in
            let s = String(s).replacingOccurrences(of: " ", with: "")
            guard let re = try? NSRegularExpression(pattern: qty) else { return s }
            let m = re.matches(in: s, range: NSRange(s.startIndex..., in: s)); guard m.count > 1 else { return s }
            let first = s.range(of: front, options: .regularExpression) != nil
            var o = s; for x in (first ? Array(m.dropFirst()) : Array(m.dropLast())).reversed() { if let r = Range(x.range, in: o) { o.insert(",", at: first ? r.lowerBound : r.upperBound) } }
            return o
        }.joined(separator: ",")
        var out: [Heard] = [], left: [String] = [], meal: Meal?
        for raw in t.split(separator: ",") {
            var s = raw.replacingOccurrences(of: " ", with: "")
            for (w, m) in [("早上", Meal.morning), ("早饭", .morning), ("早餐", .morning), ("中午", .noon), ("午饭", .noon), ("午餐", .noon), ("晚上", .night), ("晚饭", .night), ("晚餐", .night), ("下午", .snack), ("加餐", .snack), ("夜宵", .snack), ("宵夜", .snack)] where s.contains(w) { meal = m; s = s.replacingOccurrences(of: w, with: "") }
            for w in ["今天", "刚才", "刚刚", "我", "吃了", "喝了", "吃的", "喝的", "吃", "喝", "是", "了", "大概", "大约", "差不多"] { s = s.replacingOccurrences(of: w, with: "") }
            guard s.count >= 1 else { continue }
            var n: Double?, unit = ""
            if let r = s.range(of: #"(\d+(\.\d+)?|[一二两三四五六七八九十半]+)(个半|碗半|杯半|克|g|毫升|ml|千克|公斤|斤|碗|个|份|杯|只|根|片|勺|盒|袋|瓶|块|罐|包|把|颗|条|串|盘|张|粒)"#, options: [.regularExpression, .caseInsensitive]) {
                let m = String(s[r]), num = m.prefix { $0.isNumber || $0 == "." || cn[$0] != nil }
                unit = String(m.dropFirst(num.count)); n = Double(num) ?? words(String(num)); if unit.hasSuffix("半") { n = (n ?? 0) + 0.5; unit = String(unit.dropLast()) }
                s.removeSubrange(r)
            }
            s = s.replacingOccurrences(of: "的", with: "")
            guard !s.isEmpty, let x = find(s, all) else { if s.count >= 2 { left.append(String(raw).trimmingCharacters(in: .whitespaces)) }; continue }
            var q = n ?? x.start
            let grams = ["克", "g"].contains(unit.lowercased()) ? q : ["千克", "公斤"].contains(unit) ? q * 1000 : unit == "斤" ? q * 500 : ["毫升", "ml"].contains(unit.lowercased()) ? q : nil
            if let g = grams { q = x.byGram ? g : x.ml > 0 ? g / x.ml : x.grams > 0 ? g / x.grams : 1 } else if x.byGram { q = (n ?? 1) * 100 }
            else if unit == "个", x.unit.contains("个"), let r = x.unit.range(of: #"\d+"#, options: .regularExpression), let each = Double(x.unit[r]) { q /= each }
            if let k = out.firstIndex(where: { $0.food.id == x.id && $0.meal == meal }) { out[k].n += q } else { out.append(Heard(food: x, n: min(5000, max(0.1, (q * 100).rounded() / 100)), meal: meal)) }
        }
        return (out, left)
    }
    private static func words(_ s: String) -> Double? {
        if s == "半" { return 0.5 }
        var t = 0.0, u = 0.0
        for c in s { guard let v = cn[c] else { return nil }; if c == "十" { t += (u == 0 ? 1 : u) * 10; u = 0 } else { u = v } }
        return t + u
    }

    // MARK: 成分表
    struct Label: Equatable { var basis = "每 100 克"; var k = 0.0, p = 0.0, c = 0.0, f = 0.0, na = 0.0 }
    static func label(_ text: String) -> Label? {
        let t = (text.applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? text).replacingOccurrences(of: ",", with: ".").replacingOccurrences(of: "O", with: "0")
        var o = Label(), got = 0
        func num(_ keys: [String]) -> (Double, String)? {
            for l in t.components(separatedBy: "\n") { let s = l.replacingOccurrences(of: " ", with: "")
                guard let k = keys.first(where: { s.contains($0) }), let r = s.range(of: k) else { continue }
                let rest = String(s[r.upperBound...]).replacingOccurrences(of: #"^[^\d]*"#, with: "", options: .regularExpression)
                guard let m = rest.range(of: #"^\d+(\.\d+)?"#, options: .regularExpression), let v = Double(rest[m]) else { continue }
                return (v, String(rest[m.upperBound...].prefix(6)) + s) }
            return nil
        }
        if let (v, u) = num(["能量", "热量"]) { let low = u.lowercased(); let kcal = low.contains("千卡") || low.contains("kcal") || low.contains("大卡"); o.k = kcal && !(low.contains("千焦") || low.contains("kj")) ? v : v / 4.184; got += 1 }
        if let (v, _) = num(["蛋白质"]) { o.p = v; got += 1 }
        if let (v, _) = num(["碳水化合物", "碳水"]) { o.c = v; got += 1 }
        if let (v, _) = num(["脂肪"]) { o.f = v; got += 1 }
        if let (v, _) = num(["钠"]) { o.na = v }
        let flat = t.replacingOccurrences(of: " ", with: "")
        if flat.contains("每份") && !flat.contains("每100") { o.basis = "每份"; if let r = flat.range(of: #"每份\(?\d+(\.\d+)?(克|g|毫升|ml)"#, options: .regularExpression) { o.basis = String(flat[r]).replacingOccurrences(of: "(", with: " ") } } else if flat.contains("100毫升") || flat.lowercased().contains("100ml") { o.basis = "每 100 毫升" }
        return got >= 3 ? o : nil
    }
    // 拿三大营养算一遍热量，差太多就提醒可能认错了
    static func odd(_ l: Label) -> Bool { let s = l.p * 4 + l.c * 4 + l.f * 9; return l.k > 0 && abs(s - l.k) > max(40, l.k * 0.3) }

    // MARK: AI 认菜
    static let askPhoto = """
    看这张吃饭的照片，估一下每样东西。只回一个 JSON，不要别的字：
    {"items":[{"name":"简短的中文名","grams":大概多少克,"k":千卡,"p":蛋白克,"c":碳水克,"f":脂肪克}]}
    只写看得见的，最多 8 样。不确定就按常见的一份来估。没有食物就回 {"items":[]}。
    """
    static func readAI(_ text: String, at: Date) -> [Intake]? {
        struct R: Decodable { struct I: Decodable { var name: String; var grams: Double?; var k: Double; var p: Double?; var c: Double?; var f: Double? }; var items: [I] }
        guard let a = text.firstIndex(of: "{"), let b = text.lastIndex(of: "}"), a < b, let r = try? JSONDecoder().decode(R.self, from: Data(text[a...b].utf8)) else { return nil }
        func ok(_ v: Double?, _ m: Double) -> Double { min(m, max(0, v ?? 0)) }
        return r.items.prefix(8).filter { !$0.name.isEmpty }.map { Intake(at: at, meal: .at(at), name: String($0.name.prefix(16)), amount: $0.grams.map { "大约 \(Engine.num(ok($0, 3000).rounded())) 克" } ?? "一份", k: ok($0.k, 3000), p: ok($0.p, 300), c: ok($0.c, 500), f: ok($0.f, 300)) }
    }
}

extension Store {
    func intakes(on d: Date) -> [Intake] { data.eats.filter { Engine.cal.isDate($0.at, inSameDayAs: d) }.sorted { $0.at < $1.at } }
    var todayEats: [Intake] { intakes(on: clock()) }
    func eat(_ xs: [Intake]) { change { $0.eats.append(contentsOf: xs) } }
    func uneat(_ id: UUID) { change { $0.eats.removeAll { $0.id == id } } }
    func drink(_ ml: Double) {
        let n = clock()
        if ml < 0 {   // 减：先去掉今天最后一杯白水
            change { d in if let k = d.eats.lastIndex(where: { $0.name == "水" && Engine.cal.isDate($0.at, inSameDayAs: n) }) { let l = d.eats[k].ml + ml; if l <= 0 { d.eats.remove(at: k) } else { d.eats[k].ml = l; d.eats[k].amount = "\(Engine.num(l)) 毫升" } } }
        } else { eat([Intake(at: n, meal: .at(n), name: "水", amount: "\(Engine.num(ml)) 毫升", ml: ml)]) }
    }
    func took(_ s: Supp) -> Intake? { todayEats.last { $0.supp == s.id } }
    func take(_ s: Supp) { let n = clock(); if let t = took(s) { uneat(t.id) } else { eat([Intake(at: n, meal: .at(n), name: s.name, amount: s.dose, k: s.k, p: s.p, c: s.c, f: s.f, caf: s.caf, supp: s.id)]) } }
    // 最近吃过的、常吃的（同名的只留一个）
    func recent(often: Bool) -> [Intake] {
        var seen: [String: (n: Int, x: Intake)] = [:], order: [String] = []
        for x in data.eats.sorted(by: { $0.at > $1.at }) where x.name != "水" && x.supp == nil { if seen[x.name] == nil { seen[x.name] = (1, x); order.append(x.name) } else { seen[x.name]!.n += 1 } }
        let l = order.map { seen[$0]! }
        return (often ? l.enumerated().filter { $0.element.n >= 2 }.sorted { ($0.element.n, -$0.offset) > ($1.element.n, -$1.offset) }.map(\.element) : l).prefix(30).map(\.x)
    }
    func again(_ x: Intake) -> Intake { let n = clock(); var y = x; y.id = UUID(); y.at = n; y.meal = .at(n); return y }
    func sum(_ xs: [Intake]) -> (k: Double, p: Double, c: Double, f: Double, ml: Double, caf: Double) { xs.reduce((0, 0, 0, 0, 0, 0)) { ($0.0 + $1.k, $0.1 + $1.p, $0.2 + $1.c, $0.3 + $1.f, $0.4 + $1.ml, $0.5 + $1.caf) } }
    func bed(_ d: Date) -> Date { let t = Engine.cal.date(bySettingHour: data.goals.sleep / 60 % 24, minute: data.goals.sleep % 60, second: 0, of: d) ?? d; return data.goals.sleep < 12 * 60 ? Engine.cal.date(byAdding: .day, value: 1, to: t) ?? t : t }

    // 本月练了几小时
    var monthHours: Double { Double(data.sessions.filter { Engine.cal.isDate($0.end, equalTo: clock(), toGranularity: .month) }.reduce(0) { $0 + $1.minutes }) / 60 }
    // 教练便签：看你最近的记录说一句，按固定规则写的
    var coach: [String] {
        var o: [String] = []
        let now = clock(), h = Engine.cal.component(.hour, from: now), e = sum(todayEats), g = data.goals
        o += bodyCoach
        if let l = data.sessions.map(\.end).max() { let d = Engine.days(l, now)
            if d >= 7 { o.append("隔了 \(d) 天。先用平时六成的重量，把感觉找回来。") } else if d == 0 { o.append("今天练过了。早点睡，肌肉是睡觉的时候长的。") } }
        else { o.append("第一次不用练多。把动作做对，就赢了。") }
        if streak >= 6 { o.append("已经连着动了 \(streak) 天。明天歇一天，不算偷懒。") }
        if let f = fit.t, case .t(let t)? = todayPlan, t.id != f.id, todayDone == nil { o.append("今天排的是\(t.name)，但是身上还没歇好。换成\(f.name)也行。") }
        if g.k != nil, h >= 17, g.p - e.p > 25 { o.append("蛋白还差 \(Int(g.p - e.p)) 克。晚饭多要一份肉，或者两个鸡蛋。") }
        if h >= 14, e.ml < g.ml * 0.4 { o.append("水喝少了，现在去接一杯。") }
        if e.caf > g.caf { o.append("咖啡因已经超过 \(Int(g.caf)) 毫克了，今天别再喝了。") } else if h >= 15, e.caf > 0, caffeineAtBed > 50 { o.append("这个点的咖啡会留到睡觉。想喝就换成无咖啡因的。") }
        if case .c(let c)? = todayPlan, todayDone == nil { o.append("今天是\(c.name)。慢一点没关系，跑完就行。") }
        if case .t(let t)? = todayPlan, todayDone == nil, let i = items(t).first, let x = ex(i.ex) { o.append("今天先做\(x.name)。前两组就当热身，别着急加重量。") }
        o += ["记不住动作要点，就点训练里的问号。", "练不动的时候，做一组也比不做强。", "睡够了，比多练一天有用。", "重量放下去的时候慢一点，效果更好。"]
        return o
    }
    var caffeineAtBed: Double { Eat.caffeine(data.eats, at: bed(clock())) }
}
