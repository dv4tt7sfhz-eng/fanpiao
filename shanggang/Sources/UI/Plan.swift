import SwiftUI

struct PlanPage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var paste = ""
    var body: some View {
        ZStack(alignment: .top) {
            switch nav.planTab {
            case .week: WeekView()
            case .month: MonthView()
            case .market: MarketView()
            }
            HStack {
                HStack(spacing: 0) {
                    ForEach(PlanTab.allCases, id: \.self) { t in
                        Button { Feel.tick(store.data.settings); withAnimation(.snappy) { nav.planTab = t } } label: {
                            Text(t.rawValue).font(.system(size: 16, weight: .medium)).foregroundStyle(nav.planTab == t ? Color.ink : Color.chalk).padding(.horizontal, 15).frame(height: 38).background(nav.planTab == t ? Color.chalk : .clear, in: Capsule()).contentShape(Rectangle())
                        }.buttonStyle(Press()).accessibilityAddTraits(nav.planTab == t ? .isSelected : [])
                    }
                }.padding(3).background(.ultraThinMaterial, in: Capsule())
                Spacer()
                Menu {
                    Section("排一周") {
                        Button("让 AI 排", systemImage: "sparkles") { nav.path.append(.aiPlan) }
                        Button("用豆包或 ChatGPT 排", systemImage: "bubble.left.and.text.bubble.right") { nav.path.append(.askWeek) }
                        Button("自己排", systemImage: "calendar") { nav.planTab = .week; NotificationCenter.default.post(name: .editWeek, object: nil) }
                    }
                    Section("做一套训练") {
                        Button("新建一套", systemImage: "square.and.pencil") { let id = store.add(Template(id: "", name: "新的训练", look: "push", items: [])); nav.path.append(.template(id)) }
                        Button("让 AI 做一套", systemImage: "wand.and.stars") { nav.path.append(.aiOne) }
                    }
                    Section("放进来") {
                        Button("拍照或者手写的计划", systemImage: "camera.viewfinder") { nav.path.append(.scan) }
                        Button("粘贴别人分享的", systemImage: "doc.on.clipboard") { take() }
                    }
                } label: { Image(systemName: "plus").font(.system(size: 20, weight: .bold)).foregroundStyle(Color.ink).frame(width: 44, height: 44).background(Color.chalk, in: Circle()) }.accessibilityLabel("添加")
            }.padding(.horizontal, 20).padding(.top, 4)
        }
        .foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
        .alert(paste, isPresented: Binding(get: { !paste.isEmpty }, set: { if !$0 { paste = "" } })) { Button("知道了") {} }
    }
    private func take() {
        guard let r = ShareCode.read(UIPasteboard.general.string ?? "") else { paste = "没找到分享口令。先把别人发来的整段话复制一下，再点这里。"; return }
        nav.path.append(.template(store.add(r.t, custom: r.custom)))
    }
}
extension Notification.Name { static let editWeek = Notification.Name("editWeek") }

// 选一套训练或者一节课
struct PlanMenu<L: View>: View {
    var pick: (String?) -> Void
    @ViewBuilder var label: L
    @Environment(Store.self) private var store
    var body: some View {
        Menu {
            ForEach(store.data.templates) { x in Button(x.name) { pick(x.id) } }
            Menu("有氧课") { ForEach(Cardio.all) { c in Button("\(c.name)，\(c.minutes) 分钟") { pick(c.id) } } }
            Button("休息") { pick(nil) }
        } label: { label }
    }
}

struct WeekView: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var editing = false
    @State private var off = 0
    @State private var every = true
    @State private var q = ""
    var body: some View {
        let days = store.week(off)
        ScrollView {
            ZStack(alignment: .top) {
                GeometryReader { g in
                    Image("plates").resizable().scaledToFill().frame(width: g.size.width, height: g.size.width * 4 / 3).offset(y: -g.size.width * 0.06)
                        .overlay(LinearGradient(stops: [stop(0.35, 0), stop(0, 0.3), stop(1, 0.88)], startPoint: .top, endPoint: .bottom))
                }.accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Color.clear.frame(height: 250)
                    HStack(spacing: 0) {
                        Text(title(days)).font(.hei(38)).kerning(-0.5).lineLimit(1).minimumScaleFactor(0.6)
                        Spacer(minLength: 6)
                        arrow("chevron.left", "上一周") { off -= 1 }; arrow("chevron.right", "下一周") { off += 1 }
                    }
                    HStack(spacing: 8) {
                        pill("AI 重排") { nav.path.append(.aiPlan) }; pill("有氧") { nav.path.append(.cardio) }; pill("恢复") { nav.path.append(.recovery) }; pill("动作库") { nav.path.append(.library) }
                    }.padding(.top, 12)
                    if let f = store.following { following(f).padding(.top, 14) }
                    HStack {
                        if editing, off == 0 { Chip(title: "每周都这样", on: every) { every = true }; Chip(title: "只改这周", on: !every) { every = false } }
                        else { Text(editing ? "只改这一周" : range(days)).font(.system(size: 15)).foregroundStyle(Color.mute) }
                        Spacer()
                        Button(editing ? "改好了" : "改安排") { withAnimation(.snappy) { editing.toggle() } }.font(.system(size: 16, weight: .medium)).frame(height: 44)
                    }.padding(.top, 10)
                    VStack(spacing: 0) { ForEach(days, id: \.self) { row($0) } }
                    if let a = store.data.avoid {
                        HStack {
                            Text("现在避开会压到\(a.rawValue)的动作").font(.system(size: 15)).foregroundStyle(Color.mute)
                            Spacer()
                            Button("已经好了") { store.change { $0.avoid = nil } }.font(.system(size: 15, weight: .medium)).frame(height: 44)
                        }.padding(.top, 6)
                    }
                    mine.padding(.top, 26)
                }.padding(.horizontal, 24).padding(.bottom, 24)
            }
        }.scrollIndicators(.hidden).ignoresSafeArea(edges: .top)
        .onReceive(NotificationCenter.default.publisher(for: .editWeek)) { _ in off = 0; withAnimation(.snappy) { editing = true } }
    }
    private func arrow(_ i: String, _ l: String, _ f: @escaping () -> Void) -> some View {
        Button { Feel.tick(store.data.settings); withAnimation(.snappy) { f() } } label: { Image(systemName: i).font(.system(size: 18, weight: .semibold)).frame(width: 42, height: 44).contentShape(Rectangle()) }.accessibilityLabel(l)
    }
    private func title(_ d: [Date]) -> String {
        if off < 0 { let n = d.filter { store.finished(on: $0) != nil }.count; return (off == -1 ? "上周" : "那周") + (n == 0 ? "没练" : "练了 \(n) 天") }
        let n = d.filter { store.plan(on: $0) != nil }.count
        return (off == 0 ? "这周" : off == 1 ? "下周" : "那周") + (n == 0 ? "还没排" : "练 \(n) 天")
    }
    private func range(_ d: [Date]) -> String { let a = Engine.cal.dateComponents([.month, .day], from: d[0]), b = Engine.cal.dateComponents([.month, .day], from: d[6]); return "\(a.month ?? 1) 月 \(a.day ?? 1) 日到 \(b.month ?? 1) 月 \(b.day ?? 1) 日" }
    private func pill(_ t: String, _ f: @escaping () -> Void) -> some View {
        Button(action: f) { Text(t).font(.system(size: 15, weight: .medium)).lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity).frame(height: 46).background(Color.slate, in: Capsule()) }.buttonStyle(Press())
    }
    private func following(_ f: (g: Program, week: Int, done: Bool)) -> some View {
        Button { nav.path.append(.program(f.g.id)) } label: {
            HStack(spacing: 12) {
                Cover(name: f.g.photo).frame(width: 48, height: 48).clipShape(RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 2) {
                    Text(f.g.name).font(.system(size: 16, weight: .bold)).lineLimit(1)
                    Text(f.done ? "\(f.g.weeks.count) 周都走完了" : Engine.days(store.clock(), store.data.program!.start) > 0 ? "\(Engine.days(store.clock(), store.data.program!.start)) 天以后开始" : "第 \(f.week) 周，一共 \(f.g.weeks.count) 周").font(.system(size: 14)).foregroundStyle(Color.mute)
                }
                Spacer(); Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.mute)
            }.padding(10).background(Color.ink.opacity(0.55), in: RoundedRectangle(cornerRadius: 16)).overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.slate))
        }.buttonStyle(Press())
    }
    @ViewBuilder private func row(_ d: Date) -> some View {
        let away = Engine.days(store.clock(), d), now = away == 0, p = store.plan(on: d)
        let done = away <= 0 ? store.finished(on: d) : nil
        let dim = (p == nil || done != nil || away < 0) && !now
        let color: Color = now ? .ink : dim ? Color(hex: 0x9AA3AB) : .chalk
        let label = HStack(spacing: 0) {
            Text(Engine.dayNames[Engine.weekday(d)]).frame(width: 62, alignment: .leading)
            Text(editing && away >= 0 ? p?.name ?? "休息" : done?.name ?? (away < 0 ? "没练" : p?.name ?? "休息")).fontWeight(.bold).lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 6)
            if editing, away >= 0 || (off == 0 && every) { Image(systemName: "chevron.up.chevron.down").font(.system(size: 13, weight: .semibold)) }
            else { Text(done != nil ? "练完了" : now ? "今天" : away < 0 ? "" : count(p)).font(.system(size: 15)).foregroundStyle(now ? Color.ink : Color.mute) }
        }.font(.system(size: 17)).foregroundStyle(color).padding(.horizontal, 16).frame(height: 54).background(now ? Color.chalk : .clear, in: RoundedRectangle(cornerRadius: 14)).contentShape(Rectangle())
        Group {
            if editing, away >= 0 || (off == 0 && every) {
                PlanMenu { id in if off == 0, every { store.set(id, every: Engine.weekday(d)) } else { store.set(id, on: d) } } label: { label }
            } else if let done { Button { nav.path.append(.session(done.id)) } label: { label }.buttonStyle(Press())
            } else if away >= 0, let p { Button { nav.path.append(p.route) } label: { label }.buttonStyle(Press()) } else { label }
        }.padding(.horizontal, -16)
    }
    private func count(_ p: Planned?) -> String { switch p { case .t(let t): "\(store.items(t).count) 个动作"; case .c(let c): "\(c.minutes) 分钟"; case nil: "" } }
    private var mine: some View {
        let k = q.trimmingCharacters(in: .whitespacesAndNewlines)
        let list = store.data.templates.filter { t in k.isEmpty || t.name.localizedCaseInsensitiveContains(k) || t.items.contains { store.ex($0.ex)?.name.contains(k) ?? false } }
        return VStack(alignment: .leading, spacing: 4) {
            Text("我的训练").font(.system(size: 20, weight: .bold)).padding(.bottom, 6)
            if store.data.templates.count > 4 {
                HStack(spacing: 10) { Image(systemName: "magnifyingglass").foregroundStyle(Color.mute); TextField("搜名字或者动作", text: $q).font(.system(size: 17)).autocorrectionDisabled() }.padding(.horizontal, 16).frame(height: 48).background(Color.slate, in: RoundedRectangle(cornerRadius: 14)).padding(.bottom, 4)
            }
            if list.isEmpty { Text("没有找到。").font(.system(size: 16)).foregroundStyle(Color.mute).frame(height: 44) }
            ForEach(list) { t in
                Button { nav.path.append(.template(t.id)) } label: {
                    HStack(spacing: 14) {
                        Cover(name: photo(t.look)).brightness(0.05).frame(width: 60, height: 60).clipShape(RoundedRectangle(cornerRadius: 12))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(t.name).font(.system(size: 18, weight: .bold))
                            Text(t.items.isEmpty ? "还没有动作" : "\(store.items(t).count) 个动作，大约 \(store.minutes(t)) 分钟").font(.system(size: 15)).foregroundStyle(Color.mute)
                        }
                        Spacer()
                    }.frame(height: 74).contentShape(Rectangle())
                }.buttonStyle(Press())
            }
        }
    }
}

// 整月日历：颜色越重越累
struct MonthView: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var off = 0
    @State private var sel: Date?
    private var first: Date { let n = Engine.cal.date(byAdding: .month, value: off, to: store.clock()) ?? store.clock(); return Engine.cal.date(from: Engine.cal.dateComponents([.year, .month], from: n)) ?? n }
    var body: some View {
        let f = first, n = Engine.cal.range(of: .day, in: .month, for: f)?.count ?? 30, sun = store.data.settings.sundayFirst
        let lead = (Engine.weekday(f) + (sun ? 1 : 0)) % 7
        let days = (0..<n).compactMap { Engine.cal.date(byAdding: .day, value: $0, to: f) }
        let month = Engine.cal.component(.month, from: f), year = Engine.cal.component(.year, from: f)
        let done = store.data.sessions.filter { Engine.cal.isDate($0.end, equalTo: f, toGranularity: .month) }
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 0) {
                    Text(year == Engine.cal.component(.year, from: store.clock()) ? "\(month) 月" : "\(String(year)) 年 \(month) 月").font(.hei(46)).kerning(-1).lineLimit(1).minimumScaleFactor(0.6)
                    Spacer()
                    Button { withAnimation(.snappy) { off -= 1; sel = nil } } label: { Image(systemName: "chevron.left").font(.system(size: 18, weight: .semibold)).frame(width: 44, height: 44) }.accessibilityLabel("上个月")
                    Button { withAnimation(.snappy) { off += 1; sel = nil } } label: { Image(systemName: "chevron.right").font(.system(size: 18, weight: .semibold)).frame(width: 44, height: 44) }.accessibilityLabel("下个月")
                }.padding(.top, 64)
                Text(summary(done)).font(.system(size: 16)).foregroundStyle(Color.soft).padding(.top, 2)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                    ForEach(0..<7, id: \.self) { i in Text(["一", "二", "三", "四", "五", "六", "日"][(i + (sun ? 6 : 0)) % 7]).font(.system(size: 14)).foregroundStyle(Color.mute).frame(height: 28) }
                    ForEach(0..<lead, id: \.self) { i in Color.clear.frame(height: 50).id("空\(i)") }
                    ForEach(days, id: \.self) { cell($0) }
                }.padding(.top, 16)
                HStack(spacing: 14) { ForEach(1...4, id: \.self) { i in HStack(spacing: 6) { Circle().fill(effortColor(i)).frame(width: 10, height: 10); Text(effortNames[i - 1]).font(.system(size: 14)).foregroundStyle(Color.mute) } } }.padding(.top, 14)
                panel(sel ?? (off == 0 ? store.clock() : f)).padding(.top, 22)
            }.padding(.horizontal, 24).padding(.bottom, 24)
        }.scrollIndicators(.hidden)
    }
    private func summary(_ s: [Session]) -> String {
        if s.isEmpty { return off > 0 ? "点一天，给它排训练" : "这个月还没有记录" }
        let l = s.filter { $0.run == nil }.count, km = s.compactMap { $0.run }.filter { $0.type == .run }.reduce(0) { $0 + $1.km }
        let h = s.reduce(0) { $0 + $1.minutes }
        return "练了 \(l) 次" + (km > 0 ? "，跑了 \(Engine.num((km * 10).rounded() / 10)) 公里" : "") + "，一共 \(Engine.num((Double(h) / 6).rounded() / 10)) 小时"
    }
    private func cell(_ d: Date) -> some View {
        let away = Engine.days(store.clock(), d), s = away <= 0 ? store.finished(on: d) : nil, p = away >= 0 && s == nil ? store.plan(on: d) : nil
        let on = sel.map { Engine.cal.isDate($0, inSameDayAs: d) } ?? (away == 0)
        return Button { Feel.tick(store.data.settings); withAnimation(.snappy) { sel = d } } label: {
            VStack(spacing: 4) {
                Text("\(Engine.cal.component(.day, from: d))").font(.num(21)).foregroundStyle(s != nil ? Color.white : away < 0 ? Color(hex: 0x7C858C) : Color.chalk)
                Circle().fill(p != nil ? Color.chalk : .clear).frame(width: 5, height: 5)
            }.frame(maxWidth: .infinity).frame(height: 50)
                .background(s != nil ? effortColor(s!.effort) : away == 0 ? Color.slate : .clear, in: RoundedRectangle(cornerRadius: 12))
                .overlay { if on { RoundedRectangle(cornerRadius: 12).strokeBorder(Color.chalk, lineWidth: 2) } }.contentShape(Rectangle())
        }.buttonStyle(Press()).accessibilityLabel("\(Engine.cal.component(.day, from: d)) 日" + (s.map { "，\($0.name)" } ?? p.map { "，安排了\($0.name)" } ?? ""))
    }
    @ViewBuilder private func panel(_ d: Date) -> some View {
        let away = Engine.days(store.clock(), d), c = Engine.cal.dateComponents([.month, .day], from: d)
        let ss = store.data.sessions.filter { Engine.cal.isDate($0.end, inSameDayAs: d) }.sorted { $0.end < $1.end }
        VStack(alignment: .leading, spacing: 4) {
            Text(away == 0 ? "今天" : "\(c.month ?? 1) 月 \(c.day ?? 1) 日，\(Engine.dayNames[Engine.weekday(d)])").font(.system(size: 20, weight: .bold))
            ForEach(ss) { s in Button { nav.path.append(.session(s.id)) } label: { SessionRow(s: s) }.buttonStyle(Press()) }
            if away >= 0, ss.isEmpty || away > 0 {
                let p = store.plan(on: d)
                if let p { Button { nav.path.append(p.route) } label: { HStack(spacing: 14) { Cover(name: photo(p.look)).brightness(0.05).frame(width: 60, height: 60).clipShape(RoundedRectangle(cornerRadius: 12)); Text(p.name).font(.system(size: 18, weight: .bold)); Spacer(); Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.mute) }.frame(height: 74).contentShape(Rectangle()) }.buttonStyle(Press()) }
                else { Text("这天休息").font(.system(size: 17)).foregroundStyle(Color.soft).frame(height: 40) }
                PlanMenu { id in store.set(id, on: d) } label: { Text(p == nil ? "给这天排训练" : "换成别的").font(.system(size: 17, weight: .bold)).frame(maxWidth: .infinity).frame(height: 54).background(Color.slate, in: Capsule()) }.padding(.top, 6)
                if store.changed(on: d) { Button("改回每周的安排") { withAnimation(.snappy) { store.unset(on: d) } }.font(.system(size: 16)).foregroundStyle(Color.mute).frame(maxWidth: .infinity).frame(height: 44) }
            } else if ss.isEmpty { Text("这天没有记录").font(.system(size: 17)).foregroundStyle(Color.soft).frame(height: 40) }
        }
    }
}
struct Thumb: View {
    var name: String
    var size: CGFloat
    var top = false
    var body: some View {
        Color.slate.frame(width: size, height: size).overlay(alignment: top ? .top : .center) {
            Image(name).resizable().scaledToFill().frame(width: size * (top ? 1.25 : 1), height: size * (top ? 2.22 : 1)).offset(y: top ? -size * 0.16 : 0).brightness(top ? 0.08 : 0)
        }.clipShape(RoundedRectangle(cornerRadius: 12)).accessibilityHidden(true)
    }
}

// 一套训练里有哪些动作
struct TemplatePage: View {
    var id: String
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var name = ""
    @State private var pick: PlanItem?
    @State private var adding = false
    @State private var remove = false
    @State private var swap = false
    var body: some View {
        if let t = store.template(id) { page(t).onAppear { if ProcessInfo.processInfo.arguments.contains("edit") { name = t.name; editing = true } } } else { Color.ink.ignoresSafeArea().onAppear { dismiss() } }
    }
    // 这套主要练到哪里：组数多的排前面
    private func hits(_ xs: [PlanItem]) -> [String] {
        var c: [Muscle: Int] = [:]; for i in xs { for m in store.ex(i.ex)?.main ?? [] { c[m, default: 0] += i.sets } }
        return c.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key.rawValue < $1.key.rawValue }.prefix(3).map(\.key.rawValue)
    }
    private func page(_ t: Template) -> some View {
        let shown = editing ? t.items.filter { store.ex($0.ex) != nil } : store.items(t)
        return ZStack(alignment: .bottom) {
            Backdrop(name: photo(t.look), video: nav.training ? nil : video(t.look), lift: 60, stops: [stop(0.35, 0), stop(0.1, 0.12), stop(0.95, 0.3), stop(1, 0.36)])
            List {
                VStack(alignment: .leading, spacing: 4) {
                    Color.clear.frame(height: 66)
                    if editing {
                        TextField("名字", text: $name).font(.hei(44)).submitLabel(.done).onSubmit(rename)
                    } else { Text(t.name).font(.hei(t.name.count <= 3 ? 60 : 48)).kerning(-1.5).lineLimit(1).minimumScaleFactor(0.6) }
                    Text(shown.isEmpty ? "还没有动作，点下面加几个" : "\(shown.count) 个动作，大约 \(Engine.minutes(shown, store.ex)) 分钟").font(.system(size: 16)).foregroundStyle(Color.soft)
                    if !editing, !shown.isEmpty { Text("主要练" + hits(shown).joined(separator: "、")).font(.system(size: 16)).foregroundStyle(Color.soft) }
                    if !editing, let a = store.data.avoid, Set(shown.map(\.ex)) != Set(t.items.map(\.ex)) { Text("现在避开\(a.rawValue)，换掉了几个动作").font(.system(size: 15)).foregroundStyle(Color.tired) }
                }.plain()
                ForEach(shown) { i in
                    if let e = store.ex(i.ex) {
                        Button { pick = i } label: { ItemRow(e: e, i: i, kg: store.kg(e.id)) }.buttonStyle(.plain).plain()
                    }
                }
                .onMove(perform: editing ? { a, b in change { $0.items.move(fromOffsets: a, toOffset: b) } } : nil)
                .onDelete(perform: editing ? { a in change { $0.items.remove(atOffsets: a) } } : nil)
                if editing || shown.isEmpty {
                    BigButton(title: "加动作", main: false, height: 54) { adding = true }.padding(.top, 10).plain()
                }
                if editing {
                    VStack(spacing: 0) {
                        Button("换一张照片") { swap = true }.frame(maxWidth: .infinity).frame(height: 50)
                        Button("删掉这套训练") { remove = true }.foregroundStyle(Color(hex: 0xFF7A70)).frame(maxWidth: .infinity).frame(height: 50)
                    }.buttonStyle(.plain).font(.system(size: 16)).plain()
                }
                Color.clear.frame(height: 110).plain()
            }
            .listStyle(.plain).scrollContentBackground(.hidden).scrollIndicators(.hidden).environment(\.editMode, .constant(editing ? .active : .inactive)).environment(\.defaultMinListRowHeight, 1)
            if !editing, !shown.isEmpty {
                BigButton(title: store.active == nil ? "开始训练" : "先接着练刚才那套") {
                    if store.active == nil { store.start(t) }; Feel.tap(store.data.settings); nav.training = true
                }.padding(.horizontal, 24).padding(.bottom, 12).padding(.top, 40)
                    .background(LinearGradient(colors: [Color.ink.opacity(0), Color.ink], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.5)).ignoresSafeArea())
            }
        }
        .overlay(alignment: .top) {
            HStack {
                BackButton(); Spacer()
                if !editing, !t.items.isEmpty { ShareLink(item: ShareCode.make(t, store.ex)) { Image(systemName: "square.and.arrow.up").font(.system(size: 19, weight: .medium)).frame(width: 44, height: 44) }.accessibilityLabel("分享") }
                Button(editing ? "改好了" : "改") { if editing { rename() } else { name = t.name }; withAnimation(.snappy) { editing.toggle() } }.font(.system(size: 17, weight: .medium)).padding(.horizontal, 14).frame(height: 44)
            }.padding(.horizontal, 12)
        }
        .foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
        .sheet(item: $pick) { i in ItemSheet(item: i, saved: t.items.contains { $0.id == i.id && $0.ex == i.ex }, next: t.items.firstIndex { $0.id == i.id }.flatMap { k in t.items.indices.contains(k + 1) ? store.ex(t.items[k + 1].ex)?.name : nil }) { n in change { x in if let k = x.items.firstIndex(where: { $0.id == n.id }) { x.items[k] = n } } } }
        .sheet(isPresented: $adding) { PickSheet { xs in change { x in for e in xs { x.items.append(PlanItem(ex: e.id, sets: 3, reps: e.seconds ? 30 : 10, rest: 60)) } } } }
        .confirmationDialog("删掉「\(t.name)」？练过的记录还在。", isPresented: $remove, titleVisibility: .visible) {
            Button("删掉", role: .destructive) { store.change { d in d.templates.removeAll { $0.id == id }; d.week = d.week.map { $0 == id ? nil : $0 }; d.dates = d.dates.filter { $0.value != id } }; dismiss() }
        }
        .confirmationDialog("用哪张照片", isPresented: $swap, titleVisibility: .visible) {
            ForEach([("扛杠铃", "legs"), ("举哑铃", "push"), ("引体向上", "pull"), ("侧平举", "shoulder"), ("弯举", "arm"), ("俯卧撑", "pushup"), ("拉伸", "stretch"), ("跳绳", "rope")], id: \.1) { n, k in Button(n) { change { $0.look = k } } }
        }
    }
    private func rename() { let n = name.trimmingCharacters(in: .whitespacesAndNewlines); if !n.isEmpty { change { $0.name = String(n.prefix(10)) } } }
    private func change(_ f: (inout Template) -> Void) { store.change { d in if let k = d.templates.firstIndex(where: { $0.id == id }) { f(&d.templates[k]) } } }
}
extension View {
    func plain() -> some View { listRowBackground(Color.clear).listRowSeparator(.hidden).listRowInsets(EdgeInsets(top: 0, leading: 24, bottom: 0, trailing: 24)) }
}
func dose(_ sets: Int, _ reps: Int, _ e: Exercise) -> String { "\(sets) 组，\(e.perSide ? "每边" : "每组") \(reps) \(e.seconds ? "秒" : "次")" }
struct ItemRow: View {
    var e: Exercise, i: PlanItem, kg: Double
    var body: some View {
        HStack(spacing: 14) {
            Thumb(name: "gear-" + e.photo, size: 60)
            VStack(alignment: .leading, spacing: 2) {
                Text(e.name).font(.system(size: 18, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8)
                Text(dose(i.sets, i.reps, e)).font(.system(size: 15)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.75)
            }
            Spacer(minLength: 4)
            Weight(e: e, kg: kg)
        }.frame(height: 76).contentShape(Rectangle())
    }
}
struct Weight: View {
    var e: Exercise, kg: Double
    var body: some View {
        if e.gear == .body, kg == 0 { Text("自重").font(.system(size: 15)).foregroundStyle(Color.mute) }
        else { HStack(alignment: .firstTextBaseline, spacing: 4) { Text(Engine.num(kg)).font(.num(28)); Text("公斤").font(.system(size: 14)).foregroundStyle(Color.mute) }.fixedSize() }
    }
}
struct StepRow: View {
    var title: String, value: String
    var minus: () -> Void
    var plus: () -> Void
    var body: some View {
        HStack(spacing: 10) {
            Text(title).font(.system(size: 17)).lineLimit(1).minimumScaleFactor(0.8); Spacer(minLength: 4)
            RoundButton(icon: "minus", label: "\(title)减少", w: 48, h: 44, action: minus)
            Text(value).font(.num(26)).frame(minWidth: 62).lineLimit(1).minimumScaleFactor(0.7).monospacedDigit()
            RoundButton(icon: "plus", label: "\(title)增加", w: 48, h: 44, action: plus)
        }.frame(height: 60)
    }
}
// 改一个动作的组数、次数、休息、重量
struct ItemSheet: View {
    @State var item: PlanItem
    var saved: Bool
    var next: String?
    var save: (PlanItem) -> Void
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        let e = store.ex(item.ex) ?? Catalog.all[0]
        let r = e.seconds ? 5 : 1, k = max(1, e.step)
        VStack(alignment: .leading, spacing: 4) {
            Text(e.name).font(.hei(32)).padding(.bottom, 2)
            if let n = store.data.note[e.id] { Text(n).font(.system(size: 15)).foregroundStyle(Color.mute).padding(.bottom, 4) }
            if saved {
                StepRow(title: "几组", value: "\(item.sets)", minus: { set { $0.sets = max(1, $0.sets - 1) } }, plus: { set { $0.sets = min(10, $0.sets + 1) } })
                StepRow(title: e.seconds ? "每组几秒" : e.perSide ? "每边几次" : "每组几次", value: "\(item.reps)", minus: { set { $0.reps = max(1, $0.reps - r) } }, plus: { set { $0.reps = min(300, $0.reps + r) } })
                StepRow(title: "组间歇几秒", value: "\(item.rest)", minus: { set { $0.rest = max(15, $0.rest - 15) } }, plus: { set { $0.rest = min(300, $0.rest + 15) } })
                if let next { Toggle(isOn: Binding(get: { item.link == true }, set: { v in set { $0.link = v ? true : nil } })) { VStack(alignment: .leading, spacing: 1) { Text("和\(next)连着做").font(.system(size: 17)).lineLimit(1); Text("一个做完马上做下一个，一轮完了再歇").font(.system(size: 13)).foregroundStyle(Color.mute) } }.tint(Color(hex: 0x2C9A57)).frame(height: 60) }
            } else { Text("这是为了避开不舒服的地方换上来的动作，组数次数跟着原来的走。").font(.system(size: 15)).foregroundStyle(Color.mute) }
            if e.gear != .body || e.step > 0 {
                StepRow(title: e.gear == .body ? "挂多重（公斤）" : e.gear == .dumbbell ? "每只多重（公斤）" : "下次多重（公斤）", value: Engine.num(store.kg(e.id)), minus: { store.setKg(e.id, store.kg(e.id) - k) }, plus: { store.setKg(e.id, store.kg(e.id) + k) })
            }
            Spacer(minLength: 8)
            BigButton(title: "好了", height: 56) { dismiss() }
        }.padding(24).foregroundStyle(Color.chalk).presentationDetents([.height(next == nil ? 470 : 530)]).presentationBackground(Color(hex: 0x0E1113)).presentationDragIndicator(.visible)
    }
    private func set(_ f: (inout PlanItem) -> Void) { f(&item); save(item) }
}
