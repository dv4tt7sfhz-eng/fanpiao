import SwiftUI
import PhotosUI
import Speech
import AVFoundation

// 食物库：打开 App 后读一次
@Observable final class Foods {
    static let shared = Foods()
    private(set) var all: [Food] = []
    @ObservationIgnored private var tried = false
    func load() {
        guard !tried, let u = Bundle.main.url(forResource: "foods", withExtension: "txt"), let t = try? String(contentsOf: u, encoding: .utf8) else { return }
        tried = true; all = Eat.load(t)
    }
    func list(_ s: Store) -> [Food] { s.data.foods + all }
    static let cats = ["食堂", "主食", "肉蛋鱼", "蔬菜", "水果", "奶和豆", "速食", "坚果", "食物库"]
}
func whole(_ v: Double) -> String { Engine.num(v.rounded()) }

// 吃喝
struct EatPage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var add: AddTab?
    @State private var goal = false
    var body: some View {
        let e = store.todayEats, s = store.sum(e), g = store.data.goals
        ScrollView {
            ZStack(alignment: .top) {
                GeometryReader { p in
                    Image("food").resizable().scaledToFill().frame(width: p.size.width, height: p.size.width * 4 / 3)
                        .overlay(LinearGradient(stops: [stop(0.45, 0), stop(0, 0.2), stop(0.15, 0.4), stop(1, 0.86)], startPoint: .top, endPoint: .bottom))
                }.accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Color.clear.frame(height: 262)
                    if let k = g.k {
                        let left = k - s.k
                        Text(left >= 0 ? "还能吃" : "多吃了").font(.system(size: 17, weight: .medium))
                        HStack(alignment: .firstTextBaseline, spacing: 8) { Text(whole(abs(left))).font(.num(104)).contentTransition(.numericText()); Text("千卡").font(.system(size: 20, weight: .medium)) }.frame(height: 104)
                        Text("吃了 \(whole(s.k))，一天大约 \(whole(k))").font(.system(size: 16)).foregroundStyle(Color.soft)
                    } else {
                        Text("今天吃了").font(.system(size: 17, weight: .medium))
                        HStack(alignment: .firstTextBaseline, spacing: 8) { Text(whole(s.k)).font(.num(104)).contentTransition(.numericText()); Text("千卡").font(.system(size: 20, weight: .medium)) }.frame(height: 104)
                        Button { goal = true } label: { Text("还没算过一天该吃多少，点这里算").font(.system(size: 16)).foregroundStyle(Color.tired) }.frame(height: 32)
                    }
                    if g.k != nil {
                        HStack(spacing: 18) { macro("蛋白", s.p, g.p); macro("碳水", s.c, g.c); macro("脂肪", s.f, g.f) }.padding(.top, 18)
                    }
                    HStack(spacing: 8) {
                        BigButton(title: "记一笔", height: 56) { add = .often }
                        quick("camera.fill", "拍照认菜") { nav.path.append(.snap) }
                        quick("mic.fill", "说一句") { nav.path.append(.talk) }
                    }.padding(.top, 22)
                    WaterCard().padding(.top, 12)
                    CaffeineCard { add = .drink }.padding(.top, 12)
                    SuppCard().padding(.top, 12)
                    meals(e).padding(.top, 24)
                    Button { goal = true } label: { Text("改目标").font(.system(size: 16)).foregroundStyle(Color.mute).frame(maxWidth: .infinity).frame(height: 48) }.padding(.top, 8)
                }.padding(.horizontal, 24).padding(.bottom, 24)
            }
        }.scrollIndicators(.hidden).defaultScrollAnchor(arg("eatmore") ? .bottom : .top).topFade().ignoresSafeArea(edges: .top).foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
        .sheet(item: $add) { AddSheet(tab: $0) }.sheet(isPresented: $goal) { GoalSheet() }
        .onAppear { Foods.shared.load(); if arg("add") { add = .lib }; if arg("goal") { goal = true } }
    }
    private func macro(_ t: String, _ v: Double, _ m: Double) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 3) { Text(whole(v)).font(.num(26)); Text("/ \(whole(m)) 克").font(.system(size: 13)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.7) }
            GeometryReader { g in Capsule().fill(Color.slate).overlay(alignment: .leading) { Capsule().fill(Color.chalk).frame(width: g.size.width * min(1, v / max(1, m))) } }.frame(height: 6)
            Text(t).font(.system(size: 14)).foregroundStyle(Color.mute)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    private func quick(_ i: String, _ l: String, _ f: @escaping () -> Void) -> some View {
        Button(action: f) { Image(systemName: i).font(.system(size: 20, weight: .semibold)).frame(width: 62, height: 56).background(Color.slate, in: Capsule()) }.buttonStyle(Press()).accessibilityLabel(l)
    }
    @ViewBuilder private func meals(_ e: [Intake]) -> some View {
        let eat = e.filter { $0.supp == nil && $0.name != "水" }
        if eat.isEmpty { Text("今天还没记吃的。点「记一笔」，或者对着饭拍一张。").font(.system(size: 17)).foregroundStyle(Color.soft).lineSpacing(6) }
        ForEach(Meal.allCases, id: \.self) { m in
            let xs = eat.filter { $0.meal == m }
            if !xs.isEmpty {
                HStack(alignment: .firstTextBaseline) { Text(m.rawValue).font(.system(size: 20, weight: .bold)); Spacer(); Text("\(whole(xs.reduce(0) { $0 + $1.k })) 千卡").font(.system(size: 15)).foregroundStyle(Color.mute) }.padding(.top, 10).padding(.bottom, 2)
                ForEach(xs) { EatRow(x: $0) }
            }
        }
    }
}
struct EatRow: View {
    var x: Intake
    @Environment(Store.self) private var store
    var body: some View {
        Menu {
            Button("再记一份") { store.eat([store.again(x)]) }
            Menu("换到") { ForEach(Meal.allCases, id: \.self) { m in Button(m.rawValue) { store.change { d in if let k = d.eats.firstIndex(where: { $0.id == x.id }) { d.eats[k].meal = m } } } } }
            Button("删掉", role: .destructive) { store.uneat(x.id) }
        } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) { Text(x.name).font(.system(size: 17, weight: .medium)).lineLimit(1); Text(x.amount + (x.p >= 1 ? "，蛋白 \(whole(x.p)) 克" : "")).font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(1) }
                Spacer(); Text(whole(x.k)).font(.num(24)); Image(systemName: "ellipsis").font(.system(size: 14, weight: .bold)).foregroundStyle(Color.mute).frame(width: 24)
            }.frame(height: 56).contentShape(Rectangle())
        }.accessibilityLabel("\(x.name)，\(x.amount)，\(whole(x.k)) 千卡")
    }
}
struct Slab<V: View>: View {   // 深色卡片
    var pad: CGFloat = 16
    @ViewBuilder var content: V
    var body: some View { content.padding(pad).frame(maxWidth: .infinity, alignment: .leading).background(Color(hex: 0x101417), in: RoundedRectangle(cornerRadius: 20)).foregroundStyle(Color.chalk) }
}
struct WaterCard: View {
    @Environment(Store.self) private var store
    var body: some View {
        let g = store.data.goals, ml = store.sum(store.todayEats).ml
        Slab(pad: 0) {
            HStack(spacing: 0) {
                Cover(name: "water").frame(width: 96, height: 116)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 5) { Text(whole(ml)).font(.num(38)).contentTransition(.numericText()); Text("/ \(whole(g.ml)) 毫升").font(.system(size: 15)).foregroundStyle(Color.mute) }
                    GeometryReader { p in Capsule().fill(Color.slate).overlay(alignment: .leading) { Capsule().fill(Color(hex: 0x2F6FE4)).frame(width: p.size.width * min(1, ml / max(1, g.ml))) } }.frame(height: 6)
                    HStack(spacing: 8) {
                        Button { Feel.tick(store.data.settings); withAnimation(.snappy) { store.drink(-g.cup) } } label: { Image(systemName: "minus").font(.system(size: 17, weight: .bold)).frame(width: 46, height: 40).background(Color.slate, in: Capsule()) }.accessibilityLabel("少一杯水")
                        Button { Feel.tap(store.data.settings); withAnimation(.snappy) { store.drink(g.cup) } } label: { Text("喝一杯，\(whole(g.cup))").font(.system(size: 16, weight: .bold)).foregroundStyle(Color.ink).frame(maxWidth: .infinity).frame(height: 40).background(Color.chalk, in: Capsule()) }
                    }.buttonStyle(Press()).padding(.top, 2)
                }.padding(.horizontal, 14)
            }
        }.clipShape(RoundedRectangle(cornerRadius: 20))
    }
}
struct CaffeineCard: View {
    var add: () -> Void
    @Environment(Store.self) private var store
    var body: some View {
        let mg = store.sum(store.todayEats).caf, g = store.data.goals, bed = store.bed(store.clock()), last = bed.addingTimeInterval(-8 * 3600), at = store.caffeineAtBed
        Slab(pad: 0) {
            HStack(spacing: 0) {
                Cover(name: "coffee").frame(width: 96, height: 104)
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline, spacing: 5) { Text(whole(mg)).font(.num(34)); Text("/ \(whole(g.caf)) 毫克咖啡因").font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.7) }
                    Text(mg > g.caf ? "今天喝多了，别再喝了" : store.clock() < last ? "\(hm(last)) 以前喝不太影响睡觉" : "现在喝会影响睡觉").font(.system(size: 15)).foregroundStyle(mg > g.caf || store.clock() >= last ? Color.tired : Color.soft).lineLimit(1).minimumScaleFactor(0.8)
                    if mg > 0 { Text("\(hm(bed)) 睡的时候大约还剩 \(whole(at)) 毫克").font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.8) }
                }.padding(.leading, 14)
                Spacer(minLength: 4)
                Button(action: add) { Image(systemName: "plus").font(.system(size: 18, weight: .bold)).frame(width: 44, height: 44).background(Color.slate, in: Circle()) }.buttonStyle(Press()).padding(.trailing, 14).accessibilityLabel("记一杯咖啡或茶")
            }
        }.clipShape(RoundedRectangle(cornerRadius: 20))
    }
}
func hm(_ d: Date) -> String { let c = Engine.cal.dateComponents([.hour, .minute], from: d); return String(format: "%d:%02d", c.hour ?? 0, c.minute ?? 0) }
struct SuppCard: View {
    @Environment(Store.self) private var store
    @State private var edit = false
    var body: some View {
        Slab {
            VStack(alignment: .leading, spacing: 6) {
                HStack { Text("补剂").font(.system(size: 17, weight: .bold)); Spacer(); Button(store.data.supps.isEmpty ? "加一种" : "改") { edit = true }.font(.system(size: 15)).foregroundStyle(Color.mute).frame(width: 60, height: 32, alignment: .trailing) }
                if store.data.supps.isEmpty { Text("每天要吃的放这里，吃了点一下就行。").font(.system(size: 15)).foregroundStyle(Color.mute) }
                ForEach(store.data.supps) { s in
                    let on = store.took(s) != nil
                    Button { Feel.tap(store.data.settings); withAnimation(.snappy) { store.take(s) } } label: {
                        HStack(spacing: 12) { Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 24)).foregroundStyle(on ? Color(hex: 0x2C9A57) : Color.mute); Text(s.name).font(.system(size: 17, weight: .medium)); Spacer(); Text(on ? "吃了" : s.dose).font(.system(size: 15)).foregroundStyle(Color.mute) }.frame(height: 44).contentShape(Rectangle())
                    }.buttonStyle(Press()).accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }.sheet(isPresented: $edit) { SuppSheet() }
    }
}
struct SuppSheet: View {
    @Environment(Store.self) private var store
    @State private var name = ""
    @State private var dose = ""
    static let ready = [Supp(id: "", name: "乳清蛋白粉", dose: "1 勺（30 克）", k: 120, p: 23, c: 3, f: 1.5), Supp(id: "", name: "肌酸", dose: "3 到 5 克"), Supp(id: "", name: "鱼油", dose: "1 粒", k: 9, f: 1), Supp(id: "", name: "维生素 D", dose: "1 粒"), Supp(id: "", name: "复合维生素", dose: "1 片"), Supp(id: "", name: "镁", dose: "1 粒")]
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("我的补剂").font(.hei(30)).padding(.bottom, 8)
                ForEach(store.data.supps) { s in HStack { VStack(alignment: .leading, spacing: 2) { Text(s.name).font(.system(size: 18, weight: .bold)); Text(s.dose).font(.system(size: 15)).foregroundStyle(Color.mute) }; Spacer(); Button { store.change { $0.supps.removeAll { $0.id == s.id } } } label: { Image(systemName: "xmark").foregroundStyle(Color.mute).frame(width: 44, height: 44) }.accessibilityLabel("去掉\(s.name)") }.frame(height: 60) }
                Text("常见的").font(.system(size: 17, weight: .bold)).padding(.top, 16).padding(.bottom, 4)
                ForEach(Self.ready.filter { r in !store.data.supps.contains { $0.name == r.name } }, id: \.name) { r in Button { add(r) } label: { HStack { Text(r.name).font(.system(size: 17)); Spacer(); Text(r.dose).font(.system(size: 15)).foregroundStyle(Color.mute); Image(systemName: "plus") }.frame(height: 48).contentShape(Rectangle()) }.buttonStyle(Press()) }
                Text("自己写一种").font(.system(size: 17, weight: .bold)).padding(.top, 16).padding(.bottom, 8)
                HStack(spacing: 8) { box(TextField("名字", text: $name)); box(TextField("一次多少", text: $dose)).frame(width: 130); Button { add(Supp(id: "", name: String(name.prefix(12)), dose: dose.isEmpty ? "1 份" : String(dose.prefix(10)))); name = ""; dose = "" } label: { Image(systemName: "plus").font(.system(size: 18, weight: .bold)).foregroundStyle(Color.ink).frame(width: 50, height: 50).background(Color.chalk, in: Circle()) }.disabled(name.isEmpty).accessibilityLabel("加上") }
                Text("按包装上写的量吃，不要多吃。有慢性病或者在吃药的，先问医生。").font(.system(size: 15)).foregroundStyle(Color.mute).lineSpacing(5).padding(.top, 18)
            }.padding(24).padding(.top, 6)
        }.foregroundStyle(Color.chalk).presentationBackground(Color(hex: 0x0E1113)).presentationDragIndicator(.visible).presentationDetents([.large])
    }
    private func box<V: View>(_ v: V) -> some View { v.font(.system(size: 17)).padding(.horizontal, 14).frame(height: 50).background(Color.slate, in: RoundedRectangle(cornerRadius: 14)) }
    private func add(_ s: Supp) { var x = s; x.id = String(UUID().uuidString.prefix(8)); withAnimation(.snappy) { store.change { $0.supps.append(x) } } }
}
// 一天该吃多少
struct GoalSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var b = BodyInfo()
    @State private var g = Goals()
    @State private var hand = false
    var body: some View {
        let r = Eat.goals(b, keep: g)
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                Text("一天该吃多少").font(.hei(30)).padding(.bottom, 6)
                if !hand {
                    HStack(spacing: 8) { Chip(title: "男", on: b.male) { b.male = true }; Chip(title: "女", on: !b.male) { b.male = false } }
                    StepRow(title: "身高（厘米）", value: Engine.num(b.cm), minus: { b.cm = max(120, b.cm - 1) }, plus: { b.cm = min(220, b.cm + 1) })
                    StepRow(title: "体重（公斤）", value: Engine.num(b.kg), minus: { b.kg = max(30, b.kg - 0.5) }, plus: { b.kg = min(200, b.kg + 0.5) })
                    StepRow(title: "几岁", value: "\(b.age)", minus: { b.age = max(12, b.age - 1) }, plus: { b.age = min(90, b.age + 1) })
                    pick("平时动得多吗", ["很少动", "一周三次", "一周五次", "每天都累"], b.move) { b.move = $0 }
                    pick("想怎么样", ["减脂", "保持", "长肌肉"], b.aim + 1) { b.aim = $0 - 1 }
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) { Text(whole(r.g.k ?? 0)).font(.num(56)); Text("千卡").font(.system(size: 18, weight: .medium)) }
                        Text("蛋白 \(whole(r.g.p)) 克，碳水 \(whole(r.g.c)) 克，脂肪 \(whole(r.g.f)) 克，水 \(whole(r.g.ml)) 毫升").font(.system(size: 16)).foregroundStyle(Color.soft).lineSpacing(4)
                        if let n = r.note { Text(n).font(.system(size: 16)).foregroundStyle(Color.tired) }
                        Text("这是公式估出来的，每个人不一样。照着吃两周，看体重和状态再调。").font(.system(size: 14)).foregroundStyle(Color.mute).lineSpacing(4)
                    }.padding(.vertical, 12)
                } else {
                    StepRow(title: "千卡", value: whole(g.k ?? 2000), minus: { g.k = max(1200, (g.k ?? 2000) - 50) }, plus: { g.k = min(6000, (g.k ?? 2000) + 50) })
                    StepRow(title: "蛋白（克）", value: whole(g.p), minus: { g.p = max(0, g.p - 5) }, plus: { g.p += 5 })
                    StepRow(title: "碳水（克）", value: whole(g.c), minus: { g.c = max(0, g.c - 10) }, plus: { g.c += 10 })
                    StepRow(title: "脂肪（克）", value: whole(g.f), minus: { g.f = max(0, g.f - 5) }, plus: { g.f += 5 })
                    StepRow(title: "水（毫升）", value: whole(g.ml), minus: { g.ml = max(500, g.ml - 100) }, plus: { g.ml = min(5000, g.ml + 100) })
                }
                StepRow(title: "一杯水多少毫升", value: whole(g.cup), minus: { g.cup = max(50, g.cup - 50) }, plus: { g.cup = min(1000, g.cup + 50) })
                StepRow(title: "几点睡", value: String(format: "%d:%02d", g.sleep / 60 % 24, g.sleep % 60), minus: { g.sleep = (g.sleep + 1410) % 1440 }, plus: { g.sleep = (g.sleep + 30) % 1440 })
                BigButton(title: "就用这个", height: 58) { store.change { d in if hand { if g.k == nil { g.k = 2000 }; d.goals = g } else { d.body = b; d.goals = r.g } }; dismiss() }.padding(.top, 10)
                Button(hand ? "帮我算" : "自己填数字") { if !hand { g = r.g }; withAnimation(.snappy) { hand.toggle() } }.font(.system(size: 16)).foregroundStyle(Color.mute).frame(maxWidth: .infinity).frame(height: 46)
            }.padding(24).padding(.top, 6)
        }.foregroundStyle(Color.chalk).presentationBackground(Color(hex: 0x0E1113)).presentationDragIndicator(.visible).presentationDetents([.large])
        .onAppear { b = store.data.body ?? BodyInfo(); g = store.data.goals }
    }
    private func pick(_ t: String, _ xs: [String], _ on: Int, _ f: @escaping (Int) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 8) { Text(t).font(.system(size: 17)); HStack(spacing: 8) { ForEach(xs.indices, id: \.self) { i in Button { f(i) } label: { Text(xs[i]).font(.system(size: 15, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(on == i ? Color.ink : Color.chalk).frame(maxWidth: .infinity).frame(height: 46).background(on == i ? Color.chalk : Color.slate, in: RoundedRectangle(cornerRadius: 12)) }.buttonStyle(Press()).accessibilityAddTraits(on == i ? .isSelected : []) } } }.padding(.vertical, 8)
    }
}

enum AddTab: String, CaseIterable, Identifiable { case recent = "最近", often = "常吃", lib = "食物库", mine = "我的", drink = "饮品", combo = "组合"; var id: String { rawValue } }
// 记一笔
struct AddSheet: View {
    @State var tab: AddTab
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @Environment(\.dismiss) private var dismiss
    @State private var q = ""
    @State private var cat = "食堂"
    @State private var pick: Food?
    @State private var making = false
    @State private var combo = false
    @State private var done: String?
    var body: some View {
        let all = Foods.shared.list(store), k = q.trimmingCharacters(in: .whitespaces)
        VStack(alignment: .leading, spacing: 0) {
            HStack { Text("记一笔").font(.hei(30)); Spacer(); if let done { Text(done).font(.system(size: 15)).foregroundStyle(Color(hex: 0x2C9A57)) } }.padding(.top, 26)
            HStack(spacing: 0) {
                tool("camera.fill", "拍照") { go(.snap) }; tool("doc.text.viewfinder", "成分表") { go(.label) }; tool("mic.fill", "说一句") { go(.talk) }; tool("drop.fill", "喝水") { store.drink(store.data.goals.cup); flash("水") }; tool("square.and.pencil", "自己写") { making = true }
            }.padding(.top, 14)
            HStack(spacing: 10) { Image(systemName: "magnifyingglass").foregroundStyle(Color.mute); TextField("搜 \(all.count) 种吃的喝的", text: $q).font(.system(size: 17)).autocorrectionDisabled(); if !q.isEmpty { Button { q = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Color.mute).frame(width: 30, height: 44) }.accessibilityLabel("清空") } }.padding(.horizontal, 16).frame(height: 48).background(Color.slate, in: RoundedRectangle(cornerRadius: 14)).padding(.top, 14)
            if k.isEmpty { ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(AddTab.allCases) { t in Chip(title: t.rawValue, on: tab == t) { withAnimation(.snappy) { tab = t } } } }.padding(.horizontal, 24) }.scrollIndicators(.hidden).padding(.horizontal, -24).padding(.top, 12) }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if !k.isEmpty {
                        let hit = all.filter { $0.name.localizedCaseInsensitiveContains(k) }.sorted { ($0.byGram ? 1 : 0, $0.name.count) < ($1.byGram ? 1 : 0, $1.name.count) }.prefix(60)
                        if hit.isEmpty { empty("没有「\(k)」。可以点「自己写」加一个。") }
                        ForEach(Array(hit)) { row($0) }
                    } else {
                        switch tab {
                        case .recent, .often:
                            let xs = store.recent(often: tab == .often)
                            if xs.isEmpty { empty(tab == .often ? "记过两次以上的会出现在这里。" : "记过的会出现在这里。"); if tab == .often { ForEach(all.filter { $0.cat == "食堂" }) { row($0) } } }
                            ForEach(xs) { x in Button { store.eat([store.again(x)]); flash(x.name) } label: { line(x.name, x.amount + "，\(whole(x.k)) 千卡") }.buttonStyle(Press()) }
                        case .lib:
                            ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(Foods.cats, id: \.self) { c in Button { cat = c } label: { Text(c == "食物库" ? "全部按克" : c).font(.system(size: 15, weight: cat == c ? .bold : .regular)).foregroundStyle(cat == c ? Color.chalk : Color.mute).padding(.horizontal, 8).frame(height: 40) } } } }.scrollIndicators(.hidden)
                            ForEach(all.filter { $0.cat == cat }.prefix(300)) { row($0) }
                        case .mine:
                            if store.data.foods.isEmpty { empty("自己写的、扫成分表存下来的会在这里。") }
                            ForEach(store.data.foods) { row($0) }
                        case .drink: ForEach(all.filter { $0.cat == "饮品" }) { row($0) }
                        case .combo:
                            ForEach(store.data.combos) { c in Button { store.eat(c.items.map(store.again)); flash(c.name) } label: { line(c.name, c.items.map(\.name).joined(separator: "、") + "，\(whole(c.items.reduce(0) { $0 + $1.k })) 千卡") }.buttonStyle(Press()).contextMenu { Button("删掉", role: .destructive) { store.change { $0.combos.removeAll { $0.id == c.id } } } } }
                            if store.data.combos.isEmpty { empty("经常一起吃的，存成一个组合，点一下全记上。") }
                            BigButton(title: "把今天吃的存成组合", main: false, height: 52) { combo = true }.padding(.top, 10).disabled(store.todayEats.filter { $0.supp == nil && $0.name != "水" }.isEmpty)
                        }
                    }
                }.padding(.top, 8).padding(.bottom, 30)
            }.scrollIndicators(.hidden).scrollDismissesKeyboard(.immediately)
        }.padding(.horizontal, 24).foregroundStyle(Color.chalk).presentationBackground(Color(hex: 0x0E1113)).presentationDragIndicator(.visible).presentationDetents([.large])
        .sheet(item: $pick) { f in AmountSheet(x: f) { flash(f.name) } }.sheet(isPresented: $making) { WriteSheet { flash($0) } }.sheet(isPresented: $combo) { ComboSheet() }.onAppear { Foods.shared.load() }
    }
    private func go(_ r: Route) { dismiss(); nav.path.append(r) }
    private func flash(_ s: String) { Feel.tap(store.data.settings); withAnimation(.snappy) { done = "\(s) 记好了" }; Task { try? await Task.sleep(for: .seconds(1.8)); withAnimation { if done == "\(s) 记好了" { done = nil } } } }
    private func tool(_ i: String, _ t: String, _ f: @escaping () -> Void) -> some View { Button(action: f) { VStack(spacing: 6) { Image(systemName: i).font(.system(size: 20)).frame(width: 52, height: 52).background(Color.slate, in: Circle()); Text(t).font(.system(size: 14)) }.frame(maxWidth: .infinity) }.buttonStyle(Press()) }
    private func row(_ f: Food) -> some View { Button { pick = f } label: { line(f.name, f.per + (f.caf > 0 ? "，咖啡因 \(whole(f.caf)) 毫克" : "")) }.buttonStyle(Press()) }
    private func line(_ a: String, _ b: String) -> some View { HStack(spacing: 10) { VStack(alignment: .leading, spacing: 2) { Text(a).font(.system(size: 17, weight: .medium)).lineLimit(1); Text(b).font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(1) }; Spacer(); Image(systemName: "plus").font(.system(size: 16, weight: .semibold)) }.frame(height: 58).contentShape(Rectangle()) }
    private func empty(_ s: String) -> some View { Text(s).font(.system(size: 16)).foregroundStyle(Color.mute).lineSpacing(5).padding(.vertical, 14) }
}
struct AmountSheet: View {
    var x: Food
    var done: () -> Void
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var n = 1.0
    @State private var meal = Meal.noon
    var body: some View {
        let e = Eat.make(x, n, at: store.clock(), meal: meal)
        VStack(alignment: .leading, spacing: 10) {
            Text(x.name).font(.hei(30)).lineLimit(1).minimumScaleFactor(0.6)
            HStack { RoundButton(icon: "minus", label: "少一点") { n = max(x.step, n - x.step) }; Spacer(); Text(x.amount(n)).font(.num(44)).contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.5); Spacer(); RoundButton(icon: "plus", label: "多一点") { n = min(x.byGram ? 3000 : 30, n + x.step) } }.padding(.vertical, 8)
            Text("\(whole(e.k)) 千卡，蛋白 \(Engine.num((e.p * 10).rounded() / 10))，碳水 \(Engine.num((e.c * 10).rounded() / 10))，脂肪 \(Engine.num((e.f * 10).rounded() / 10)) 克" + (e.caf > 0 ? "，咖啡因 \(whole(e.caf)) 毫克" : "")).font(.system(size: 16)).foregroundStyle(Color.soft).lineSpacing(4)
            HStack(spacing: 8) { ForEach(Meal.allCases, id: \.self) { m in Chip(title: m.rawValue, on: meal == m) { meal = m } } }
            Spacer(minLength: 4)
            BigButton(title: "记下来", height: 58) { store.eat([e]); dismiss(); done() }
        }.padding(24).foregroundStyle(Color.chalk).presentationDetents([.height(370)]).presentationBackground(Color(hex: 0x15191C)).presentationDragIndicator(.visible).onAppear { n = x.start; meal = .at(store.clock()) }
    }
}
// 自己写一个，或者从成分表来
struct WriteSheet: View {
    var from: Eat.Label?
    var done: (String) -> Void
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var v = ["", "", "", ""]
    @State private var gram = false
    @State private var keep = true
    var body: some View {
        let ks = ["千卡", "蛋白（克）", "碳水（克）", "脂肪（克）"]
        VStack(alignment: .leading, spacing: 12) {
            Text(from == nil ? "自己写" : "看看对不对").font(.hei(30))
            box(TextField("名字，比如 妈妈做的排骨", text: $name))
            HStack(spacing: 8) { Chip(title: "一份", on: !gram) { gram = false }; Chip(title: "每 100 克", on: gram) { gram = true } }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) { ForEach(0..<4, id: \.self) { i in VStack(alignment: .leading, spacing: 4) { Text(ks[i]).font(.system(size: 14)).foregroundStyle(Color.mute); box(TextField("0", text: $v[i]).keyboardType(.decimalPad)) } } }
            if let l = from, Eat.odd(l) { Text("热量和三样营养对不上，可能有数字认错了，对着包装看一下。").font(.system(size: 15)).foregroundStyle(Color.tired) }
            Toggle("存到「我的」，下次直接点", isOn: $keep).font(.system(size: 16)).tint(Color(hex: 0x2C9A57))
            Spacer(minLength: 0)
            BigButton(title: gram ? "下一步，选吃了多少" : "记下来", height: 56) { save() }.disabled(name.isEmpty || num(0) <= 0).opacity(name.isEmpty || num(0) <= 0 ? 0.4 : 1)
        }.padding(24).foregroundStyle(Color.chalk).presentationDetents([.height(560)]).presentationBackground(Color(hex: 0x15191C)).presentationDragIndicator(.visible)
        .sheet(item: $pick) { f in AmountSheet(x: f) { dismiss(); done(f.name) } }
        .onAppear { if let l = from { v = [whole(l.k), Engine.num(l.p), Engine.num(l.c), Engine.num(l.f)]; gram = l.basis.contains("100") } }
    }
    @State private var pick: Food?
    private func num(_ i: Int) -> Double { min(9000, max(0, Double(v[i].replacingOccurrences(of: ",", with: ".")) ?? 0)) }
    private func box<V: View>(_ x: V) -> some View { x.font(.system(size: 18)).padding(.horizontal, 14).frame(height: 50).background(Color.slate, in: RoundedRectangle(cornerRadius: 14)) }
    private func save() {
        let f = Food(id: "my-\(UUID().uuidString.prefix(8))", name: String(name.prefix(16)), cat: "我的", unit: gram ? "克" : "份", grams: gram ? 1 : 0, k: num(0), p: num(1), c: num(2), f: num(3))
        if keep { store.change { $0.foods.insert(f, at: 0) } }
        if gram { pick = f } else { store.eat([Eat.make(f, 1, at: store.clock())]); dismiss(); done(f.name) }
    }
}
struct ComboSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var on: Set<UUID> = []
    var body: some View {
        let xs = store.todayEats.filter { $0.supp == nil && $0.name != "水" }
        VStack(alignment: .leading, spacing: 10) {
            Text("存成组合").font(.hei(30))
            TextField("名字，比如 食堂老三样", text: $name).font(.system(size: 18)).padding(.horizontal, 14).frame(height: 50).background(Color.slate, in: RoundedRectangle(cornerRadius: 14))
            ScrollView { ForEach(xs) { x in Button { if on.contains(x.id) { on.remove(x.id) } else { on.insert(x.id) } } label: { HStack(spacing: 12) { Image(systemName: on.contains(x.id) ? "checkmark.circle.fill" : "circle").font(.system(size: 22)); Text(x.name).font(.system(size: 17)); Spacer(); Text(x.amount).font(.system(size: 15)).foregroundStyle(Color.mute) }.frame(height: 46).contentShape(Rectangle()) }.buttonStyle(Press()) } }
            BigButton(title: "存下来", height: 56) { store.change { $0.combos.append(Combo(id: String(UUID().uuidString.prefix(8)), name: name.isEmpty ? "我的组合" : String(name.prefix(12)), items: xs.filter { on.contains($0.id) })) }; dismiss() }.disabled(on.isEmpty).opacity(on.isEmpty ? 0.4 : 1)
        }.padding(24).foregroundStyle(Color.chalk).presentationDetents([.medium, .large]).presentationBackground(Color(hex: 0x15191C)).presentationDragIndicator(.visible).onAppear { on = Set(xs.map(\.id)) }
    }
}

// 拍照认菜 / 拍成分表
struct SnapPage: View {
    var label = false
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var item: PhotosPickerItem?
    @State private var camera = false
    @State private var image: UIImage?
    @State private var busy = false
    @State private var say = ""
    @State private var got: [Intake] = []
    @State private var info: LabelBox?
    @State private var outside = false
    struct LabelBox: Identifiable { var id = UUID(); var l: Eat.Label }
    private var ai: Bool { AI.ready(store.data.settings) }
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BackButton().padding(.leading, -12)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(label ? "拍成分表" : got.isEmpty ? "拍一下这顿饭" : "看到了 \(got.count) 样").font(.hei(40)).kerning(-0.5).lineLimit(1).minimumScaleFactor(0.6)
                    if let image { Image(uiImage: image).resizable().scaledToFill().frame(height: got.isEmpty ? 300 : 180).frame(maxWidth: .infinity).clipShape(RoundedRectangle(cornerRadius: 18)) }
                    else { Cover(name: label ? "supp" : "food", y: 0.45).frame(height: 230).clipShape(RoundedRectangle(cornerRadius: 18)); Text(label ? "把包装背面的营养成分表拍清楚，字要正、要亮。在手机里认，不用联网。" : ai ? "\(store.data.settings.aiName) 会看照片，估出有什么、多少热量。只是估的，能改能删。" : "认菜要用 AI 看照片。先连一个会看图的 AI，或者把照片拿去问豆包，再把回答粘贴回来。").font(.system(size: 17)).foregroundStyle(Color.soft).lineSpacing(6) }
                    if busy { HStack(spacing: 10) { ProgressView(); Text(label ? "正在认字" : "正在看照片").font(.system(size: 16)) } }
                    ForEach(got) { x in HStack { VStack(alignment: .leading, spacing: 2) { Text(x.name).font(.system(size: 18, weight: .bold)); Text(x.amount + "，蛋白 \(whole(x.p)) 克").font(.system(size: 15)).foregroundStyle(Color.mute) }; Spacer(); Text(whole(x.k)).font(.num(28)); Text("千卡").font(.system(size: 14)).foregroundStyle(Color.mute); Button { withAnimation(.snappy) { got.removeAll { $0.id == x.id } } } label: { Image(systemName: "xmark").foregroundStyle(Color.mute).frame(width: 40, height: 44) }.accessibilityLabel("去掉\(x.name)") }.frame(height: 58) }
                    if !say.isEmpty { Text(say).font(.system(size: 16)).foregroundStyle(Color.tired).lineSpacing(5) }
                    if outside, !label { Text("在豆包里先选这张照片，再粘贴下面这段话。").font(.system(size: 16)).foregroundStyle(Color.soft); OutsideSteps(prompt: Eat.askPhoto) { t in take(t) } }
                }.padding(.bottom, 24)
            }.scrollIndicators(.hidden)
            VStack(spacing: 10) {
                if !got.isEmpty { BigButton(title: "全部记下来") { store.eat(got); nav.path.removeLast() } }
                HStack(spacing: 10) {
                    if UIImagePickerController.isSourceTypeAvailable(.camera) { BigButton(title: "拍照", main: got.isEmpty, height: 56) { camera = true } }
                    PhotosPicker(selection: $item, matching: .images) { Text("选照片").font(.system(size: 19, weight: .bold)).foregroundStyle(Color.chalk).frame(maxWidth: .infinity).frame(height: 56).background(Color.slate, in: Capsule()) }
                }
                if !label, !ai { HStack { Button("拿去问豆包") { withAnimation(.snappy) { outside.toggle() } }; Spacer(); Button("连一个 AI") { nav.path.append(.ai) } }.font(.system(size: 16)).foregroundStyle(Color.mute).frame(height: 40).padding(.horizontal, 20) }
            }.padding(.bottom, 12)
        }.padding(.horizontal, 24).foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
        .fullScreenCover(isPresented: $camera) { Camera { im in camera = false; if let im { read(im) } }.ignoresSafeArea() }
        .onChange(of: item) { _, i in guard let i else { return }; Task { if let d = try? await i.loadTransferable(type: Data.self), let im = UIImage(data: d) { read(im) } else { say = "这张照片打不开" }; item = nil } }
        .sheet(item: $info) { b in WriteSheet(from: b.l) { _ in nav.path.removeLast() } }
    }
    private func read(_ im: UIImage) {
        image = im.small(1400); say = ""; got = []
        if label { busy = true; Task { let t = await Reader.text(im); busy = false; if let l = Eat.label(t) { info = LabelBox(l: l) } else { say = "没认出成分表。拍近一点，别反光，让字是正的。" } }; return }
        guard ai else { withAnimation(.snappy) { outside = true }; return }
        guard let j = im.small(1024).jpegData(compressionQuality: 0.7) else { return }
        busy = true; let s = store.data.settings
        Task { @MainActor in do { take(try await AI.look(s, Eat.askPhoto, jpeg: j)) } catch { say = error.localizedDescription }; busy = false }
    }
    private func take(_ t: String) { if let r = Eat.readAI(t, at: store.clock()) { withAnimation(.snappy) { got = r; outside = false }; say = r.isEmpty ? "没看到吃的" : "是估出来的，差两三成很正常。" } else { say = "看不懂它的回答，再试一次" } }
}

// 说一句就记下来
@Observable final class Ear: NSObject {
    private(set) var text = ""
    private(set) var on = false
    private(set) var say = ""
    @ObservationIgnored private let rec = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN"))
    @ObservationIgnored private let engine = AVAudioEngine()
    @ObservationIgnored private var req: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var task: SFSpeechRecognitionTask?
    func start() {
        text = ""; say = ""
        SFSpeechRecognizer.requestAuthorization { a in AVAudioApplication.requestRecordPermission { ok in DispatchQueue.main.async { a == .authorized && ok ? self.go() : (self.say = "没有允许用麦克风。去手机的设置里打开，或者直接打字。") } } }
    }
    private func go() {
        guard let rec, rec.isAvailable else { say = "现在用不了语音，先打字吧"; return }
        do {
            let s = AVAudioSession.sharedInstance(); try s.setCategory(.record, mode: .measurement, options: .duckOthers); try s.setActive(true, options: .notifyOthersOnDeactivation)
            let r = SFSpeechAudioBufferRecognitionRequest(); r.shouldReportPartialResults = true; req = r
            let n = engine.inputNode, f = n.outputFormat(forBus: 0); guard f.sampleRate > 0 else { say = "找不到麦克风"; return }
            n.removeTap(onBus: 0); n.installTap(onBus: 0, bufferSize: 1024, format: f) { b, _ in r.append(b) }
            engine.prepare(); try engine.start(); on = true
            task = rec.recognitionTask(with: r) { [weak self] x, e in DispatchQueue.main.async { guard let self else { return }; if let x { self.text = x.bestTranscription.formattedString }; if e != nil || (x?.isFinal ?? false) { self.stop() } } }
        } catch { say = "麦克风打不开，先打字吧"; stop() }
    }
    func stop() { guard on || engine.isRunning else { return }; engine.stop(); engine.inputNode.removeTap(onBus: 0); req?.endAudio(); on = false; try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation); Feel.prepare() }
}
struct TalkPage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var ear = Ear()
    @State private var words = ""
    @FocusState private var typing: Bool
    var body: some View {
        let r = Eat.hear(words, Foods.shared.list(store))
        VStack(alignment: .leading, spacing: 0) {
            BackButton().padding(.leading, -12)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("说一句").font(.hei(44)).kerning(-0.5)
                    Text("像平时说话那样，比如：中午吃了一碗米饭，两个鸡蛋，喝了一杯拿铁。").font(.system(size: 17)).foregroundStyle(Color.soft).lineSpacing(6)
                    TextField("也可以打字", text: $words, axis: .vertical).focused($typing).font(.system(size: 20, weight: .medium)).lineLimit(3...6).padding(16).background(Color.slate, in: RoundedRectangle(cornerRadius: 16))
                    if !ear.say.isEmpty { Text(ear.say).font(.system(size: 16)).foregroundStyle(Color.tired) }
                    ForEach(r.found) { h in let e = Eat.make(h.food, h.n, at: store.clock(), meal: h.meal); HStack { VStack(alignment: .leading, spacing: 2) { Text(h.food.name).font(.system(size: 18, weight: .bold)); Text("\(e.meal.rawValue)，\(h.food.amount(h.n))").font(.system(size: 15)).foregroundStyle(Color.mute) }; Spacer(); Text(whole(e.k)).font(.num(28)); Text("千卡").font(.system(size: 14)).foregroundStyle(Color.mute) }.frame(height: 56) }
                    if !r.left.isEmpty { Text("没听懂：" + r.left.joined(separator: "、")).font(.system(size: 16)).foregroundStyle(Color.tired) }
                }.padding(.bottom, 24)
            }.scrollIndicators(.hidden).scrollDismissesKeyboard(.immediately)
            VStack(spacing: 10) {
                if !r.found.isEmpty { BigButton(title: "记下来") { ear.stop(); store.eat(r.found.map { Eat.make($0.food, $0.n, at: store.clock(), meal: $0.meal) }); nav.path.removeLast() } }
                if !typing || ear.on { BigButton(title: ear.on ? "说完了" : "按一下，开始说", main: r.found.isEmpty, height: 60) { Feel.tap(store.data.settings); ear.on ? ear.stop() : ear.start() } }
            }.padding(.bottom, 12)
        }.padding(.horizontal, 24).foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
        .onChange(of: ear.text) { _, t in words = t }.onDisappear { ear.stop() }
        .onAppear { Foods.shared.load(); if ProcessInfo.processInfo.arguments.contains("talk") { words = "中午吃了一碗米饭，两个鸡蛋，喝了一杯拿铁" } }
    }
}
