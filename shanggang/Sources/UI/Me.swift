import SwiftUI
import UserNotifications

// 我的
struct MePage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    var body: some View {
        let f = store.life, l = Vital.load(store.data.sessions, now: store.clock()), d = store.data
        ScrollView {
            ZStack(alignment: .top) {
                GeometryReader { g in
                    Image("me").resizable().scaledToFill().frame(width: g.size.width, height: g.size.width * 4 / 3)
                        .overlay(LinearGradient(stops: [stop(0.35, 0), stop(0, 0.2), stop(0.1, 0.42), stop(1, 0.88)], startPoint: .top, endPoint: .bottom))
                }.accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Color.clear.frame(height: 286)
                    if !d.person.name.isEmpty { Text(d.person.name).font(.system(size: 19, weight: .bold)).foregroundStyle(Color.soft) }
                    Text(f.count == 0 ? "从今天开始" : "练了 \(f.count) 次").font(.hei(52)).kerning(-1).lineLimit(1).minimumScaleFactor(0.6)
                    Text(f.since.map { let c = Engine.cal.dateComponents([.year, .month, .day], from: $0), y = Engine.cal.component(.year, from: store.clock()); return "从 \(c.year == y ? "" : "\(c.year ?? 0) 年 ")\(c.month ?? 1) 月 \(c.day ?? 1) 日到现在，一共 \(f.hours) 小时" } ?? "练完第一次，这里就会开始数。").font(.system(size: 17)).foregroundStyle(Color.soft).padding(.top, 2)
                    Button { nav.path.append(.load) } label: { LoadCard(l: l) }.buttonStyle(Press()).padding(.top, 22)
                    VStack(spacing: 0) {
                        go("个人情况", person, .person)
                        go("趋势", "体重、睡觉、训练、吃喝，一张一张看", .trend(.train))
                        go("Apple 健康", d.settings.health ? "连上了，步数、心率、睡觉自动进来" : "接上手表和手机记的数", .health)
                        go("AirPods", d.settings.nod ? "点头记组开着" : "点点头就记一组，跑步数步频", .buds)
                        go("Apple Watch", "手表上喝水、记组、跑步", .watch)
                        go("放到桌面", "小组件和灵动岛", .desk)
                        go("提醒", d.remind.any ? remind : "练、喝水、称体重，到点叫你", .remind)
                        go("动作库", "\(store.exercises.count) 个动作", .library)
                        go("肌肉恢复", store.fit.t.map { "今天适合练\($0.name)" } ?? "今天适合歇着", .recovery)
                        go("连 AI", d.settings.aiModel.isEmpty ? "还没连" : "\(d.settings.aiName)，\(d.settings.aiModel)", .ai)
                        go("设置", "声音、备份、清空", .settings)
                    }.padding(.top, 14)
                }.padding(.horizontal, 24).padding(.bottom, 24)
            }
        }.scrollIndicators(.hidden).defaultScrollAnchor(arg("memore") ? .bottom : .top).topFade().ignoresSafeArea(edges: .top).foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
    }
    private var person: String {
        guard let b = store.data.body else { return "身高体重、心率、要避开哪里" }
        return "\(Engine.num(b.cm)) 厘米，\(Engine.num(b.kg)) 公斤，练了\(Vital.years[min(3, max(0, store.data.person.years))].replacingOccurrences(of: "刚开始", with: "不久"))"
    }
    private var remind: String { let r = store.data.remind; return [r.train.map { "训练 \(Vital.clock($0))" }, r.water ? "喝水" : nil, r.supp != nil ? "补剂" : nil, r.weigh != nil ? "称体重" : nil, r.bed ? "睡觉" : nil].compactMap { $0 }.joined(separator: "，") }
    private func go(_ t: String, _ s: String, _ r: Route) -> some View { Button { nav.path.append(r) } label: { MoreRow(title: t, sub: s) }.buttonStyle(Press()) }
}
struct MoreRow: View {
    var title: String, sub: String
    var body: some View {
        HStack { VStack(alignment: .leading, spacing: 2) { Text(title).font(.system(size: 18, weight: .medium)); Text(sub).font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(1) }; Spacer(); Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.mute) }.frame(height: 66).contentShape(Rectangle()).accessibilityElement(children: .combine)
    }
}
struct LoadCard: View {
    var l: Vital.Load
    var body: some View {
        let hi = max(l.days.max() ?? 1, 1)
        Slab {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("这周练得").font(.system(size: 15)).foregroundStyle(Color.mute)
                    Text(l.ratio == nil ? "再练两周能比" : Vital.words(l).0.replacingOccurrences(of: "\n", with: "").replacingOccurrences(of: "这周练得", with: "")).font(.system(size: 20, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
                }
                Spacer(minLength: 4)
                HStack(alignment: .bottom, spacing: 5) { ForEach(l.days.indices, id: \.self) { i in RoundedRectangle(cornerRadius: 3).fill(Color.chalk.opacity(l.days[i] > 0 ? 1 : 0.22)).frame(width: 11, height: max(4, 48 * l.days[i] / hi)) } }.frame(height: 48, alignment: .bottom)
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.mute)
            }.accessibilityElement(children: .combine)
        }
    }
}
// 个人情况：身体、练了多久、避开哪里、心率区间、每个动作用多重
struct PersonPage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var goal = false
    @State private var name = ""
    private let plate: [(c: UInt32, h: CGFloat)] = [(0xE6E9EA, 26), (0x2C9A57, 32), (0xE9B51E, 38), (0x2F6FE4, 44), (0xD2342D, 50)]
    var body: some View {
        let p = store.data.person, z = store.zones, rest = p.rest ?? store.restAverage, top = p.max ?? 208 - 0.7 * Double(store.data.body?.age ?? 20)
        VStack(alignment: .leading, spacing: 0) {
            BackButton().padding(.leading, -12)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("个人情况").font(.hei(42)).padding(.top, 6).padding(.bottom, 14)
                    TextField("怎么称呼你（可以不写）", text: $name).font(.system(size: 18)).padding(.horizontal, 16).frame(height: 52).background(Color.slate, in: RoundedRectangle(cornerRadius: 14)).submitLabel(.done).onChange(of: name) { _, v in store.change { $0.person.name = String(v.prefix(12)) } }
                    Button { goal = true } label: { MoreRow(title: "身高、体重、年龄", sub: store.data.body.map { "\($0.male ? "男" : "女")，\(Engine.num($0.cm)) 厘米，\(Engine.num($0.kg)) 公斤，\($0.age) 岁" } ?? "还没填，填了心率和吃多少才算得准") }.buttonStyle(Press()).padding(.top, 6)
                    Button { nav.path.append(.lifts) } label: { MoreRow(title: "每个动作用多重", sub: "下次训练从这个重量开始") }.buttonStyle(Press())
                    head("练了多久")
                    wrap { ForEach(Vital.years.indices, id: \.self) { i in Chip(title: Vital.years[i], on: p.years == i) { store.change { $0.person.years = i } } } }
                    head("避开哪里")
                    HStack(spacing: 8) { Chip(title: "不用", on: store.data.avoid == nil) { store.change { $0.avoid = nil } }; ForEach(Joint.allCases, id: \.self) { j in Chip(title: j.rawValue, on: store.data.avoid == j) { store.change { $0.avoid = j } } } }
                    Text("会压到那里的动作自动换成别的。一直疼就去看医生。").font(.system(size: 14)).foregroundStyle(Color.mute).padding(.top, 10)
                    head("心率区间")
                    ForEach(z.indices, id: \.self) { i in
                        HStack(spacing: 14) {
                            RoundedRectangle(cornerRadius: 3).fill(Color(hex: plate[i].c)).frame(width: 11, height: plate[i].h).frame(width: 14)
                            VStack(alignment: .leading, spacing: 2) { Text(z[i].name).font(.system(size: 17, weight: .bold)); Text(z[i].about).font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.8) }
                            Spacer(minLength: 4); Text("\(z[i].lo)–\(z[i].hi)").font(.num(26)).fixedSize()
                        }.frame(height: 60).accessibilityElement(children: .combine)
                    }
                    StepRow(title: "安静心率", value: rest.map { Engine.num($0) } ?? "—", minus: { set { $0.rest = max(35, (rest ?? 65) - 1) } }, plus: { set { $0.rest = min(110, (rest ?? 65) + 1) } }).padding(.top, 8)
                    StepRow(title: "最大心率", value: Engine.num(top.rounded()), minus: { set { $0.max = max(140, top.rounded() - 1) } }, plus: { set { $0.max = min(230, top.rounded() + 1) } })
                    if p.rest != nil || p.max != nil { Button("改回自动算的") { set { $0.rest = nil; $0.max = nil } }.font(.system(size: 16)).foregroundStyle(Color.mute).frame(maxWidth: .infinity).frame(height: 44) }
                    Text("最大心率按年龄估算（208 减去年龄的七成），每个人能差十几下。早上醒来躺着数一分钟脉搏，就是安静心率。").font(.system(size: 14)).foregroundStyle(Color.mute).lineSpacing(5).padding(.top, 8)
                }.padding(.bottom, 30)
            }.scrollIndicators(.hidden).scrollDismissesKeyboard(.interactively)
        }.padding(.horizontal, 24).foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea()).sheet(isPresented: $goal) { GoalSheet() }.onAppear { name = store.data.person.name }
    }
    private func set(_ f: (inout Person) -> Void) { store.change { f(&$0.person) } }
    private func head(_ t: String) -> some View { Text(t).font(.system(size: 20, weight: .bold)).padding(.top, 24).padding(.bottom, 12) }
    private func wrap<V: View>(@ViewBuilder _ v: () -> V) -> some View { ScrollView(.horizontal) { HStack(spacing: 8) { v() }.padding(.horizontal, 24) }.scrollIndicators(.hidden).padding(.horizontal, -24) }
}
struct LiftsPage: View {
    @Environment(Store.self) private var store
    var body: some View {
        let used = Set(store.data.templates.flatMap(\.items).map(\.ex)).union(store.data.next.keys), xs = store.exercises.filter { used.contains($0.id) && ($0.gear != .body || $0.step > 0) }
        VStack(alignment: .leading, spacing: 0) {
            BackButton().padding(.leading, -12)
            Text("用多重").font(.hei(42)).padding(.vertical, 6)
            Text("下次训练从这个重量开始。练完会自己往上加，也可以在这里改。").font(.system(size: 16)).foregroundStyle(Color.mute).lineSpacing(4).padding(.bottom, 8)
            ScrollView { LazyVStack(spacing: 0) { ForEach(xs) { e in let k = max(1, e.step); StepRow(title: e.name, value: Engine.num(store.kg(e.id)), minus: { store.setKg(e.id, store.kg(e.id) - k) }, plus: { store.setKg(e.id, store.kg(e.id) + k) }) } }.padding(.bottom, 30) }.scrollIndicators(.hidden)
        }.padding(.horizontal, 24).foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
    }
}

// MARK: 提醒
enum Notices {
    // 每次打开、关掉 App，或者改了提醒，就把以后的重新排一遍
    static func sync(_ s: Store) {
        guard !ProcessInfo.processInfo.arguments.contains("-sgDemo") else { return }
        let c = UNUserNotificationCenter.current(), list = s.alerts
        c.getPendingNotificationRequests { old in
            c.removePendingNotificationRequests(withIdentifiers: old.map(\.identifier).filter { $0.hasPrefix("sg-") })
            for a in list {
                let m = UNMutableNotificationContent(); m.title = a.title; m.body = a.body; m.sound = .default
                let t: UNCalendarNotificationTrigger
                if let d = a.date { t = UNCalendarNotificationTrigger(dateMatching: Engine.cal.dateComponents([.year, .month, .day, .hour, .minute], from: d), repeats: false) }
                else { var x = DateComponents(hour: a.minute / 60, minute: a.minute % 60); if let w = a.weekday { x.weekday = (w + 1) % 7 + 1 }; t = UNCalendarNotificationTrigger(dateMatching: x, repeats: true) }
                c.add(UNNotificationRequest(identifier: "sg-" + a.id, content: m, trigger: t))
            }
        }
    }
}
struct RemindPage: View {
    @Environment(Store.self) private var store
    @State private var denied = false
    var body: some View {
        let r = store.data.remind
        VStack(alignment: .leading, spacing: 0) {
            BackButton().padding(.leading, -12)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("提醒").font(.hei(42)).padding(.top, 6).padding(.bottom, 14)
                    row("训练", "只在排了训练的日子提醒，练过就不叫了", r.train != nil) { on in set { $0.train = on ? 18 * 60 : nil } }
                    if let t = r.train { time(t) { v in set { $0.train = v } } }
                    row("喝水", "十点到晚上八点，两小时一次", r.water) { on in set { $0.water = on } }
                    row("补剂", store.data.supps.isEmpty ? "先去「吃喝」里加一种" : store.data.supps.map(\.name).joined(separator: "、"), r.supp != nil) { on in set { $0.supp = on ? 9 * 60 : nil } }.disabled(store.data.supps.isEmpty).opacity(store.data.supps.isEmpty ? 0.5 : 1)
                    if let t = r.supp { time(t) { v in set { $0.supp = v } } }
                    row("称体重", "每周一早上", r.weigh != nil) { on in set { $0.weigh = on ? 7 * 60 + 30 : nil } }
                    if let t = r.weigh { time(t) { v in set { $0.weigh = v } } }
                    row("睡觉", "\(Vital.clock(store.data.goals.sleep)) 睡，提前半小时说一声", r.bed) { on in set { $0.bed = on } }
                    if denied {
                        Text("手机没让上杠发通知，这些提醒不会响。").font(.system(size: 16)).foregroundStyle(Color.tired).padding(.top, 16)
                        BigButton(title: "去打开通知", main: false, height: 54) { if let u = URL(string: UIApplication.openNotificationSettingsURLString) { UIApplication.shared.open(u) } }.padding(.top, 12)
                    }
                }.padding(.bottom, 30)
            }.scrollIndicators(.hidden)
        }.padding(.horizontal, 24).foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
    }
    private func set(_ f: (inout Remind) -> Void) {
        withAnimation(.snappy) { store.change { f(&$0.remind) } }
        guard store.data.remind.any, !arg("remind") else { Notices.sync(store); return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { ok, _ in DispatchQueue.main.async { denied = !ok; Notices.sync(store) } }
    }
    private func row(_ t: String, _ s: String, _ v: Bool, _ f: @escaping (Bool) -> Void) -> some View {
        Toggle(isOn: Binding(get: { v }, set: f)) { VStack(alignment: .leading, spacing: 2) { Text(t).font(.system(size: 18, weight: .medium)); Text(s).font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.8) } }.tint(Color(hex: 0x2C9A57)).frame(height: 68)
    }
    private func time(_ m: Int, _ f: @escaping (Int) -> Void) -> some View {
        StepRow(title: "几点", value: Vital.clock(m), minus: { f((m + 1425) % 1440) }, plus: { f((m + 15) % 1440) })
    }
}
