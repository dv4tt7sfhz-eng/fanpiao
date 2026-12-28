import SwiftUI
import UserNotifications

// 我的
struct MePage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var watch = Wrist.shared
    var body: some View {
        let f = store.life, l = Vital.load(store.data.sessions, now: store.clock()), d = store.data, pr = d.sessions.reduce(0) { $0 + $1.records.count }
        GeometryReader { g in
            ScrollView {
                ZStack(alignment: .top) {
                    Pic("me", live: true).frame(width: g.size.width, height: g.size.width * 4 / 3).offset(y: g.safeAreaInsets.top - 59 - 104)
                        .overlay(LinearGradient(stops: [stop(0.45, 0), stop(0.08, 0.2), stop(0.2, 0.36), stop(1, 0.74)], startPoint: .top, endPoint: .bottom)).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 0) {
                        Color.clear.frame(height: 158 + g.safeAreaInsets.top)
                        Button { nav.path.append(.person) } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(d.person.name.isEmpty ? "你的名字" : d.person.name).font(.hei(44)).kerning(-1).lineLimit(1).minimumScaleFactor(0.5).shadow(color: .black.opacity(0.6), radius: 10)
                                Text(f.since.map { let c = Engine.cal.dateComponents([.year, .month, .day], from: $0), y = Engine.cal.component(.year, from: store.clock()); return "从 \(c.year == y ? "" : "\(c.year ?? 0) 年 ")\(c.month ?? 1) 月 \(c.day ?? 1) 日练到现在" } ?? "练完第一次，这里就会开始数").font(.system(size: 15)).foregroundStyle(Color.soft)
                            }.contentShape(Rectangle())
                        }.door(.person, 18).buttonStyle(Press()).accessibilityElement(children: .combine)
                        HStack(alignment: .top, spacing: 0) { big("\(f.count)", "次训练"); big("\(f.hours)", "小时"); big("\(pr)", "个纪录"); Color.clear.frame(height: 1) }.padding(.top, 18)
                        HStack(spacing: 11) {
                            tile("food", 0.55, "饭票", d.link == nil ? "没连" : "连着", d.link != nil, .fanpiao)
                            tile("pulse", 0.62, "Apple Watch", watch.installed ? "连着" : "没装", watch.installed, .watch)
                            tile("buds", 0.3, "AirPods", d.settings.nod ? "点头记组" : "没开", d.settings.nod, .buds)
                        }.padding(.top, 20)
                        Sheaf(title: "我的身体") {
                            go("person", "个人情况", d.body.map { "\(Engine.num($0.cm)) 厘米" } ?? "没填", .person)
                            go("figure.arms.open", "肌肉恢复", store.fit.t.map { "适合练\($0.name)" } ?? "今天歇着", .recovery)
                            go("chart.bar", "这周练得多不多", l.ratio == nil ? "再练两周" : Vital.words(l).0.replacingOccurrences(of: "\n", with: "").replacingOccurrences(of: "这周练得", with: ""), .load)
                            go("chart.xyaxis.line", "趋势", "", .trend(.train))
                        }
                        Sheaf(title: "训练") {
                            go("books.vertical", "动作库", "\(store.exercises.count) 个", .library)
                            go("bell", "提醒", d.remind.any ? remind : "没开", .remind)
                        }
                        Sheaf(title: "连着的东西") {
                            go("sparkles", "AI 连接", d.linked.isEmpty ? "没连" : "连了 \(d.linked.count) 个", .ai)
                            go("heart.text.square", "Apple 健康", d.settings.health ? "连着" : "没连", .health)
                            go("heart", "蓝牙心率", d.settings.belt == nil ? "没连" : "会自己连", .belt)
                            go("square.grid.2x2", "放到桌面", "小组件", .desk)
                        }
                        Sheaf {
                            go("gearshape", "设置", "", .settings)
                        }.padding(.top, 14)
                    }.padding(.horizontal, 18).padding(.bottom, 26)
                }
            }.scrollIndicators(.hidden).defaultScrollAnchor(arg("memore") ? .bottom : .top).topFade().ignoresSafeArea(edges: .top)
        }
        .overlay(alignment: .topTrailing) {
            HStack(spacing: 0) {
                Button { nav.path.append(.person) } label: { Image(systemName: "pencil").font(.system(size: 18, weight: .semibold)).frame(width: 50, height: 44).contentShape(Rectangle()) }.door(.person, 18).accessibilityLabel("改名字")
                Button { nav.path.append(.settings) } label: { Image(systemName: "gearshape").font(.system(size: 18, weight: .semibold)).frame(width: 50, height: 44).contentShape(Rectangle()) }.door(.settings, 18).accessibilityLabel("打开设置")
            }.buttonStyle(Press()).glass(Capsule()).padding(.trailing, 18).padding(.top, 4)
        }
        .foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea()).turns(420)
    }
    private var remind: String { let r = store.data.remind; return [r.train.map { "训练 \(Vital.clock($0))" }, r.weigh != nil ? "称体重" : nil, r.bed ? "睡觉" : nil].compactMap { $0 }.joined(separator: "，") }
    private func big(_ v: String, _ u: String) -> some View { VStack(alignment: .leading, spacing: 0) { Text(v).font(.num(44)).lineLimit(1).minimumScaleFactor(0.6); Text(u).font(.system(size: 14)).foregroundStyle(Color.mute) }.frame(width: 88, alignment: .leading).accessibilityElement(children: .combine) }
    private func tile(_ p: String, _ y: CGFloat, _ t: String, _ s: String, _ on: Bool, _ r: Route) -> some View {
        Button { nav.path.append(r) } label: {
            ZStack(alignment: .bottomLeading) {
                Cover(name: p, y: y).frame(height: 150); LinearGradient(stops: [stop(0, 0.35), stop(0.9, 1)], startPoint: .top, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 3) { Text(t).font(.system(size: 15, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7); HStack(spacing: 5) { Circle().fill(Color.chalk.opacity(on ? 1 : 0.35)).frame(width: 6, height: 6); Text(s).font(.system(size: 13)).foregroundStyle(on ? Color.chalk : Color.mute).lineLimit(1).minimumScaleFactor(0.7) } }.padding(11)
            }.frame(height: 150).clipShape(RoundedRectangle(cornerRadius: 18)).overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(.white.opacity(0.09), lineWidth: 0.8) }.contentShape(RoundedRectangle(cornerRadius: 18))
        }.door(r, 18).buttonStyle(Press()).turns().accessibilityElement(children: .ignore).accessibilityLabel("\(t)，\(s)").accessibilityAddTraits(.isButton)
    }
    private func go(_ i: String, _ t: String, _ s: String, _ r: Route) -> some View {
        Button { nav.path.append(r) } label: {
            HStack(spacing: 14) { Image(systemName: i).font(.system(size: 18, weight: .regular)).foregroundStyle(Color.soft).frame(width: 26); Text(t).font(.system(size: 17, weight: .medium)).fixedSize(); Spacer(minLength: 8); Text(s).font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.8); Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.mute) }.frame(height: 57).contentShape(Rectangle())
        }.door(r, 18).buttonStyle(Press()).accessibilityElement(children: .combine)
    }
}
struct MoreRow: View {
    var title: String, sub: String
    var body: some View {
        HStack { VStack(alignment: .leading, spacing: 2) { Text(title).font(.system(size: 18, weight: .medium)); Text(sub).font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(1) }; Spacer(); Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.mute) }.frame(height: 66).contentShape(Rectangle()).accessibilityElement(children: .combine)
    }
}
// 个人情况：身体、练了多久、避开哪里、心率区间、每个动作用多重
struct PersonPage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var goal = false
    @State private var name = ""
    var body: some View {
        let p = store.data.person, z = store.zones, rest = p.rest ?? store.restAverage, top = p.max ?? 208 - 0.7 * Double(store.data.body?.age ?? 20)
        VStack(alignment: .leading, spacing: 0) {
            BackButton().padding(.leading, -12)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("个人情况").font(.hei(42)).padding(.top, 6).padding(.bottom, 14)
                    TextField("怎么称呼你（可以不写）", text: $name).font(.system(size: 18)).padding(.horizontal, 16).frame(height: 52).sunk(RoundedRectangle(cornerRadius: 14)).submitLabel(.done).onChange(of: name) { _, v in store.change { $0.person.name = String(v.prefix(12)) } }
                    Button { goal = true } label: { MoreRow(title: "身高、体重、年龄", sub: store.data.body.map { "\($0.male ? "男" : "女")，\(Engine.num($0.cm)) 厘米，\(Engine.num($0.kg)) 公斤，\($0.age) 岁" } ?? "还没填，填了心率区间才算得准") }.buttonStyle(Press()).padding(.top, 6)
                    Button { nav.path.append(.lifts) } label: { MoreRow(title: "每个动作用多重", sub: "下次训练从这个重量开始") }.door(.lifts, 18).buttonStyle(Press())
                    head("练了多久")
                    wrap { ForEach(Vital.years.indices, id: \.self) { i in Chip(title: Vital.years[i], on: p.years == i) { store.change { $0.person.years = i } } } }
                    head("避开哪里")
                    HStack(spacing: 8) { Chip(title: "不用", on: store.data.avoid == nil) { store.change { $0.avoid = nil } }; ForEach(Joint.allCases, id: \.self) { j in Chip(title: j.rawValue, on: store.data.avoid == j) { store.change { $0.avoid = j } } } }
                    Text("会压到那里的动作自动换成别的。一直疼就去看医生。").font(.system(size: 14)).foregroundStyle(Color.mute).padding(.top, 10)
                    head("心率区间")
                    ForEach(z.indices, id: \.self) { i in
                        HStack(spacing: 14) {
                            HStack(alignment: .bottom, spacing: 2.5) { ForEach(0..<5, id: \.self) { k in Capsule().fill(Color.chalk.opacity(k <= i ? 1 : 0.2)).frame(width: 4, height: 9 + CGFloat(k) * 4.5) } }.frame(width: 32, alignment: .leading)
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
        }.padding(.horizontal, 24).foregroundStyle(Color.chalk).background(Floor()).sheet(isPresented: $goal) { BodySheet() }.onAppear { name = store.data.person.name }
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
        }.padding(.horizontal, 24).foregroundStyle(Color.chalk).background(Floor())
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
                    row("称体重", "每周一早上", r.weigh != nil) { on in set { $0.weigh = on ? 7 * 60 + 30 : nil } }
                    if let t = r.weigh { time(t) { v in set { $0.weigh = v } } }
                    row("睡觉", "\(Vital.clock(store.data.goals.sleep)) 睡，提前半小时说一声", r.bed) { on in set { $0.bed = on } }
                    if denied {
                        Text("手机没让上杠发通知，这些提醒不会响。").font(.system(size: 16)).foregroundStyle(Color.tired).padding(.top, 16)
                        BigButton(title: "去打开通知", main: false, height: 54) { if let u = URL(string: UIApplication.openNotificationSettingsURLString) { UIApplication.shared.open(u) } }.padding(.top, 12)
                    }
                }.padding(.bottom, 30)
            }.scrollIndicators(.hidden)
        }.padding(.horizontal, 24).foregroundStyle(Color.chalk).background(Floor())
    }
    private func set(_ f: (inout Remind) -> Void) {
        withAnimation(.snappy) { store.change { f(&$0.remind) } }
        guard store.data.remind.any, !arg("remind") else { Notices.sync(store); return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { ok, _ in DispatchQueue.main.async { denied = !ok; Notices.sync(store) } }
    }
    private func row(_ t: String, _ s: String, _ v: Bool, _ f: @escaping (Bool) -> Void) -> some View {
        Toggle(isOn: Binding(get: { v }, set: f)) { VStack(alignment: .leading, spacing: 2) { Text(t).font(.system(size: 18, weight: .medium)); Text(s).font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.8) } }.tint(Color.on).frame(height: 68)
    }
    private func time(_ m: Int, _ f: @escaping (Int) -> Void) -> some View {
        StepRow(title: "几点", value: Vital.clock(m), minus: { f((m + 1425) % 1440) }, plus: { f((m + 15) % 1440) })
    }
}
