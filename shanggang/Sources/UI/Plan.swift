import SwiftUI

struct PlanPage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @Namespace private var line
    @State private var paste = ""
    var body: some View {
        ZStack(alignment: .top) {
            switch nav.planTab {
            case .week: WeekView()
            case .month: MonthView()
            case .market: MarketView()
            }
            HStack(spacing: 9) {
                HStack(spacing: 20) {
                    ForEach(PlanTab.allCases, id: \.self) { t in
                        let on = nav.planTab == t
                        Button { Feel.tick(store.data.settings); withAnimation(.snappy) { nav.planTab = t } } label: {
                            Text(t.rawValue).font(.system(size: 18, weight: .bold)).foregroundStyle(on ? Color.chalk : Color.mute).frame(height: 44)
                                .overlay(alignment: .bottom) { if on { Capsule().fill(Color.chalk).matchedGeometryEffect(id: "line", in: line).frame(height: 3).padding(.bottom, 4) } }.contentShape(Rectangle())
                        }.buttonStyle(Press()).accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                Spacer(minLength: 0)
                Button { nav.path.append(.cardio) } label: { Text("有氧").font(.system(size: 16, weight: .semibold)).padding(.horizontal, 17).frame(height: 44).glass(Capsule()) }.door(.cardio, 30).buttonStyle(Press())
                Menu {
                    if store.active == nil { Section("现在就练") { Button("随便练，做什么记什么", systemImage: "figure.strengthtraining.traditional") { Feel.tap(store.data.settings); store.startLoose(); nav.training = true } } }
                    Section("排一周") {
                        Button("会变的课表", systemImage: "arrow.triangle.2.circlepath") { nav.path.append(.grow) }
                        Button("让 AI 排", systemImage: "sparkles") { nav.path.append(.aiPlan) }
                        Button("用豆包或 ChatGPT 排", systemImage: "bubble.left.and.text.bubble.right") { nav.path.append(.askWeek) }
                        Button("轮着练，不看星期几", systemImage: "arrow.right.circle") { nav.path.append(.turn) }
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
                } label: { GlassIcon(icon: "plus") }.accessibilityLabel("添加")
            }.padding(.horizontal, 18).padding(.top, 4)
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
        GeometryReader { g in
            ScrollView {
                ZStack(alignment: .top) {
                    Wall()
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(alignment: .bottom, spacing: 0) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(title(days)).font(.hei(36)).kerning(-1).lineLimit(1).minimumScaleFactor(0.6)
                                Text(sub(days)).font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.8)
                            }
                            Spacer(minLength: 6)
                            arrow("chevron.left", "上一周") { off -= 1 }; arrow("chevron.right", "下一周") { off += 1 }
                        }.padding(.top, g.safeAreaInsets.top + 62)
                        let arcs = off == 0 && !editing ? store.arcs : []
                        if !arcs.isEmpty { ArcLines(arcs: arcs, xs: centers(g.size.width - 36)).padding(.top, 6) }
                        strip(days, g.size.width - 36).padding(.top, arcs.isEmpty ? 14 : 2)
                        if store.flow != nil, off == 0, !editing { ShiftCard().padding(.top, 12).padding(.bottom, 9) } else { HStack(spacing: 8) {
                            if editing, off == 0 { Chip(title: "每周都这样", on: every) { every = true }; Chip(title: "只改这周", on: !every) { every = false } }
                            else { Text(editing ? "点一天，换成别的" : range(days)).font(.system(size: 14)).foregroundStyle(Color.mute) }
                            Spacer(minLength: 0)
                            Button(store.turning ? "改顺序" : editing ? "改好了" : "改安排") { if store.turning { nav.path.append(.turn) } else { withAnimation(.snappy) { editing.toggle() } } }.font(.system(size: 15, weight: .semibold)).frame(height: 44)
                        }.padding(.top, 4) }
                        if let f = store.following { following(f).padding(.top, 4).padding(.bottom, 10) }
                        if off == 0 { today.padding(.top, 2) }
                        if off == 0, store.turning { TurnRow().padding(.top, 11) }
                        else if off == 0 { Group { if store.flow == nil { FlowInvite() } else { EnoughRow() } }.padding(.top, 11) }
                        if let a = store.data.avoid {
                            HStack {
                                Text("现在避开会压到\(a.rawValue)的动作").font(.system(size: 15)).foregroundStyle(Color.mute)
                                Spacer()
                                Button("已经好了") { store.change { $0.avoid = nil } }.font(.system(size: 15, weight: .medium)).frame(height: 44)
                            }.padding(.top, 6)
                        }
                        mine.padding(.top, off == 0 ? 11 : 6)
                        HStack(spacing: 9) { pill(store.flow == nil ? "AI 重排" : "重新排", store.flow == nil ? "sparkles" : "arrow.triangle.2.circlepath") { nav.path.append(store.flow == nil ? .aiPlan : .grow) }; pill("恢复", "figure.arms.open") { nav.path.append(.recovery) }; pill("动作库", "books.vertical") { nav.path.append(.library) } }.padding(.top, 14)
                    }.padding(.horizontal, 18).padding(.bottom, 22)
                }.contentShape(Rectangle()).turns()
            }.scrollIndicators(.hidden).topFade(56).ignoresSafeArea(edges: .top)
        }
        .onReceive(NotificationCenter.default.publisher(for: .editWeek)) { _ in off = 0; withAnimation(.snappy) { editing = true } }
    }
    private func arrow(_ i: String, _ l: String, _ f: @escaping () -> Void) -> some View {
        Button { Feel.tick(store.data.settings); withAnimation(.snappy) { f() } } label: { Image(systemName: i).font(.system(size: 19, weight: .semibold)).foregroundStyle(Color.soft).frame(width: 42, height: 40).contentShape(Rectangle()) }.accessibilityLabel(l)
    }
    private func title(_ d: [Date]) -> String {
        if off < 0 { let n = d.filter { store.finished(on: $0) != nil }.count; return (off == -1 ? "上周" : "那周") + (n == 0 ? "没练" : "练了 \(n) 天") }
        if store.turning { return off == 0 ? "轮着练" : off == 1 ? "下周" : "那周" }
        let n = off == 0 ? store.weekCount : d.filter { store.plan(on: $0) != nil }.count
        return (off == 0 ? "这周" : off == 1 ? "下周" : "那周") + (n == 0 ? "还没排" : "练 \(n) 天")
    }
    private func sub(_ d: [Date]) -> String {
        guard off == 0 else { return range(d) }
        let n = d.filter { store.finished(on: $0) != nil }.count, p = store.plan(on: store.clock())?.name
        return (store.flow.map { "第 \($0.sets.count) 周，" } ?? "") + (n == 0 ? "还没开始" : "练完 \(n) 天") + "，今天" + (store.todayDone != nil ? "练过了" : p.map { "练\($0)" } ?? "休息")
    }
    private func range(_ d: [Date]) -> String { let a = Engine.cal.dateComponents([.month, .day], from: d[0]), b = Engine.cal.dateComponents([.month, .day], from: d[6]); return "\(a.month ?? 1) 月 \(a.day ?? 1) 日到 \(b.month ?? 1) 月 \(b.day ?? 1) 日" }
    private func pill(_ t: String, _ i: String, _ f: @escaping () -> Void) -> some View {
        Button(action: f) { HStack(spacing: 6) { Image(systemName: i).font(.system(size: 14, weight: .semibold)); Text(t).font(.system(size: 15, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8) }.frame(maxWidth: .infinity).frame(height: 48).glass(Capsule()) }.buttonStyle(Press()).accessibilityLabel(t)
    }
    private func following(_ f: (g: Program, week: Int, done: Bool)) -> some View {
        Button { nav.path.append(.program(f.g.id)) } label: {
            HStack(spacing: 12) {
                Cover(name: f.g.photo).frame(width: 48, height: 48).clipShape(RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 2) {
                    Text(f.g.name).font(.system(size: 16, weight: .bold)).lineLimit(1)
                    Text(f.done ? "\(f.g.weeks.count) 周都走完了" : Engine.days(store.clock(), store.data.program!.start) > 0 ? "\(Engine.days(store.clock(), store.data.program!.start)) 天以后开始" : "第 \(f.week) 周，一共 \(f.g.weeks.count) 周").font(.system(size: 14)).foregroundStyle(Color.mute)
                }
                Spacer(); Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.mute)
            }.padding(10).padding(.trailing, 6).glass(RoundedRectangle(cornerRadius: 20))
        }.door(.program(f.g.id), 18).buttonStyle(Press())
    }

    // 每一天的中间在哪里：画箭头用
    private func centers(_ width: CGFloat) -> [CGFloat] {
        let gap: CGFloat = 7, one = (width - gap * 6) / 7.34; var x: CGFloat = 0, out: [CGFloat] = []
        for k in 0..<7 { let w = k == store.today ? one * 1.34 : one; out.append(x + w / 2); x += w + gap }
        return out
    }
    // 七天七张竖的小照片：练完的打勾，今天的大一圈，后面几天暗一点
    private func strip(_ days: [Date], _ width: CGFloat) -> some View {
        let gap: CGFloat = 7, hot = off == 0, one = (width - gap * 6) / (hot ? 6.34 + 1 : 7)
        var seen: [String: Int] = [:]
        let pics: [String?] = days.map { d in
            if let s = Engine.days(store.clock(), d) <= 0 ? store.finished(on: d) : nil {
                let k = seen[s.name, default: 0]; seen[s.name] = k + 1
                let xs = tall(s.items.map(\.ex)); return xs.isEmpty ? photo(s.look) : xs[k % xs.count]
            }
            if Engine.days(store.clock(), d) < 0 { return nil }          // 过去没练的那天只写字
            switch store.plan(on: d) {
            case .t(let t): let xs = tall(store.items(t).map(\.ex)); guard !xs.isEmpty else { return photo(t.look) }; let k = seen[t.name, default: 0]; seen[t.name] = k + 1; return xs[k % xs.count]
            case .c(let c): return photo(c.photo)
            case nil: return nil
            }
        }
        return HStack(alignment: .center, spacing: gap) {
            ForEach(Array(days.enumerated()), id: \.element) { i, d in day(d, pics[i], hot && Engine.days(store.clock(), d) == 0 ? one * 1.34 : one) }
        }.frame(maxWidth: .infinity, alignment: .leading).turns()
    }
    // 竖的小照片只放站着的动作，躺着的裁不全
    private func tall(_ xs: [String]) -> [String] { let s = xs.filter { !Pose.flat.contains($0) && $0 != "dbrow" && Catalog.map[$0] != nil }; return s.isEmpty ? xs : s }
    @ViewBuilder private func day(_ d: Date, _ pic: String?, _ w: CGFloat) -> some View {
        let away = Engine.days(store.clock(), d), now = away == 0, p = store.plan(on: d), done = away <= 0 ? store.finished(on: d) : nil
        let began = store.life.since.map { Engine.days($0, d) > 0 } ?? false, skip = away < 0 && p != nil && began      // 刚开始用的那几天不说「没练」
        let free = store.turning && away > 0 && p == nil       // 轮着练：以后哪天来都行，不写休息
        let name = free ? "" : editing && away >= 0 ? p?.name ?? "休息" : done?.name ?? (away < 0 ? (skip ? "没练" : began ? "休息" : "") : p?.name ?? "休息")
        let r = RoundedRectangle(cornerRadius: now ? 17 : 14)
        let label = VStack(spacing: 0) {
            Text(String(Engine.dayNames[Engine.weekday(d)].dropFirst())).font(.system(size: 13, weight: now ? .bold : .regular)).foregroundStyle(now ? Color.chalk : Color.mute).frame(height: 18)
            ZStack {
                Color.white.opacity(0.05)
                if away < 0 && done == nil || pic == nil { Text(free ? "" : away < 0 ? (skip ? "没练" : began ? "歇" : "") : "歇").font(.system(size: 13)).foregroundStyle(Color.mute.opacity(0.8)) }
                else if let pic {
                    if let e = store.ex(pic) { Pic(exPhoto(e)).scaledToFill().frame(width: w, height: now ? 116 : 104) } else { Cover(name: pic) }
                    if done == nil, !now { Color.ink.opacity(0.4) }
                }
            }.frame(width: w, height: now ? 116 : 104).clipShape(r)
                .overlay(alignment: .bottom) { if done != nil { Image(systemName: "checkmark").font(.system(size: 11, weight: .black)).foregroundStyle(Color.ink).frame(width: 22, height: 22).background(Color.chalk, in: Circle()).padding(.bottom, 8) } }
                .overlay(alignment: .bottom) { if editing, away >= 0 || (off == 0 && every) { Image(systemName: "chevron.up.chevron.down").font(.system(size: 11, weight: .bold)).foregroundStyle(Color.ink).frame(width: 22, height: 22).background(Color.chalk, in: Circle()).padding(.bottom, 8) } }
                .overlay { r.strokeBorder(.white.opacity(0.1), lineWidth: 0.8) }
                .overlay { if now { RoundedRectangle(cornerRadius: 20).strokeBorder(Color.chalk, lineWidth: 1.8).padding(-3.4) } }.padding(.vertical, now ? 4 : 10)
            Text("\(Engine.cal.component(.day, from: d))").font(.num(20)).foregroundStyle(now || done != nil ? Color.chalk : Color.mute)
            Text(name).font(.system(size: 12, weight: now ? .bold : .regular)).foregroundStyle(now ? Color.chalk : Color.mute).lineLimit(1).minimumScaleFactor(0.62).frame(width: w)
        }.contentShape(Rectangle()).accessibilityElement(children: .ignore).accessibilityLabel("\(Engine.dayNames[Engine.weekday(d)])、\(name)\(done != nil ? "、练完了" : now ? "、今天" : "")")
        if editing, away >= 0 || (off == 0 && every) {
            PlanMenu { id in if off == 0, every { store.set(id, every: Engine.weekday(d)) } else { store.set(id, on: d) } } label: { label }.buttonStyle(.plain)
        } else if let done { Button { nav.path.append(.session(done.id)) } label: { label }.door(.session(done.id), 18).buttonStyle(Press())
        } else if away >= 0, let p { Button { nav.path.append(p.route) } label: { label }.door(p.route, 18).buttonStyle(Press()) } else { label }
    }

    // 今天练的那套，大照片
    @ViewBuilder private var today: some View {
        if let a = store.active {
            Button { nav.training = true } label: { PhotoCard(title: a.session.name, sub: "练到一半，做了 \(a.session.setCount) 组", h: 204, fs: 48, fig: a.session.items.isEmpty ? nil : store.ex(a.session.items[min(a.index, a.session.items.count - 1)].ex).map(exPhoto), who: "plan-now") { WhitePill(t: "接着练").glide("plan-now", .button, "接着练") } }.buttonStyle(Press()).turns()
        } else if let s = store.todayDone {
            Button { nav.path.append(.session(s.id)) } label: { PhotoCard(title: "练完了", sub: "\(s.name)，" + (s.setCount > 0 ? "\(s.setCount) 组，" : "") + "用了 \(s.minutes) 分钟", h: 204, fs: 48, cover: "done") { EmptyView() } }.door(.session(s.id), 22).buttonStyle(Press()).turns()
        } else {
            switch store.plan(on: store.clock()) {
            case .t(let t):
                let xs = store.items(t), top = xs.first.flatMap { store.ex($0.ex) }
                Button { Glide.shared.next = "card-" + t.id; nav.path.append(.template(t.id)) } label: {
                    PhotoCard(title: t.name, sub: "\(xs.count) 个动作，大约 \(store.minutes(t)) 分钟" + (top.flatMap { e in Engine.best(e.id, in: store.data.sessions).flatMap { $0.kg > 0 ? "\n\(e.name)最重做过 \(Engine.num($0.kg)) 公斤" : nil } } ?? ""), h: store.shifts.isEmpty ? 204 : 176, fs: store.shifts.isEmpty ? 50 : 44, fig: top.map(exPhoto), cover: top == nil ? photo(t.look) : nil, who: "card-" + t.id) { WhitePill(t: "开始").glide("card-" + t.id, .button, "开始") }
                }.door(.template(t.id), 22).buttonStyle(Press()).accessibilityElement(children: .ignore).accessibilityLabel("今天练\(t.name)，看动作").turns()
            case .c(let c):
                Button { nav.path.append(.course(c.id)) } label: { PhotoCard(title: c.name, sub: "\(c.minutes) 分钟，\(effortNames[max(0, min(3, c.effort - 1))])", h: 204, fs: 42, cover: photo(c.photo)) { WhitePill(t: "开始") } }.door(.course(c.id), 22).buttonStyle(Press()).turns()
            case nil:
                Button { nav.path.append(.cardio) } label: { PhotoCard(title: "今天休息", sub: "想动一动，可以慢跑或者散步", h: 180, fs: 42, cover: "rest") { EmptyView() } }.door(.cardio, 22).buttonStyle(Press()).turns()
            }
        }
    }
    private var mine: some View {
        let k = q.trimmingCharacters(in: .whitespacesAndNewlines)
        var id: String?; if off == 0, store.active == nil, store.todayDone == nil, case .t(let t)? = store.plan(on: store.clock()) { id = t.id }
        let list = store.data.templates.filter { t in k.isEmpty ? t.id != id : t.name.localizedCaseInsensitiveContains(k) || t.items.contains { store.ex($0.ex)?.name.contains(k) ?? false } }
        return VStack(alignment: .leading, spacing: 11) {
            if store.data.templates.count > 4 {
                HStack(spacing: 10) { Image(systemName: "magnifyingglass").foregroundStyle(Color.mute); TextField("搜名字或者动作", text: $q).font(.system(size: 17)).autocorrectionDisabled() }.padding(.horizontal, 17).frame(height: 48).glass(Capsule())
            }
            if list.isEmpty, !k.isEmpty { Text("没有找到。").font(.system(size: 16)).foregroundStyle(Color.mute).frame(height: 44) }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 11), GridItem(.flexible())], spacing: 11) {
                ForEach(list) { t in
                    Button { Glide.shared.next = "card-" + t.id; nav.path.append(.template(t.id)) } label: { PhotoCard(title: t.name, sub: t.items.isEmpty ? "还没有动作" : which(t) + "\(store.items(t).count) 个动作，\(store.minutes(t)) 分钟", h: 166, fs: 27, cover: photo(t.look)) { EmptyView() }.overlay(alignment: .topTrailing) { if !t.items.isEmpty { BodyMap(hits: store.hits(t), h: 62).padding(.top, 9).padding(.trailing, 7).shadow(color: .black, radius: 9) } } }.door(.template(t.id), 22).buttonStyle(Press()).turns().accessibilityElement(children: .combine)
                }
            }
        }
    }
    // 会变的课表里有同名的，写上是哪天的
    private func which(_ t: Template) -> String { guard Flow.isLesson(t.id), let d = store.data.week.firstIndex(of: t.id) else { return "" }; return Engine.dayNames[d] + "，" }
}

// 整月日历：越白越累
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
          ZStack(alignment: .top) {
            Wall().padding(.top, -70)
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
                HStack(spacing: 14) { ForEach(1...4, id: \.self) { i in HStack(spacing: 6) { RoundedRectangle(cornerRadius: 4).fill(effortColor(i)).frame(width: 13, height: 13); Text(effortNames[i - 1]).font(.system(size: 14)).foregroundStyle(Color.mute) } } }.padding(.top, 14)
                panel(sel ?? (off == 0 ? store.clock() : f)).padding(.top, 22)
            }.padding(.horizontal, 18).padding(.bottom, 24)
          }.contentShape(Rectangle()).turns()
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
                Text("\(Engine.cal.component(.day, from: d))").font(.num(21)).foregroundStyle(s != nil ? ((s!.effort ?? 0) >= 3 ? Color.ink : Color.white) : away < 0 ? Color(hex: 0x7C858C) : Color.chalk)
                Circle().fill(p != nil ? Color.chalk : .clear).frame(width: 5, height: 5)
            }.frame(maxWidth: .infinity).frame(height: 50)
                .background(s != nil ? effortColor(s!.effort) : away == 0 ? Color.white.opacity(0.1) : .clear, in: RoundedRectangle(cornerRadius: 12))
                .overlay { if on { RoundedRectangle(cornerRadius: 12).strokeBorder(Color.chalk, lineWidth: 2) } }.contentShape(Rectangle())
        }.buttonStyle(Press()).accessibilityLabel("\(Engine.cal.component(.day, from: d)) 日" + (s.map { "，\($0.name)" } ?? p.map { "，安排了\($0.name)" } ?? ""))
    }
    @ViewBuilder private func panel(_ d: Date) -> some View {
        let away = Engine.days(store.clock(), d), c = Engine.cal.dateComponents([.month, .day], from: d)
        let ss = store.data.sessions.filter { Engine.cal.isDate($0.end, inSameDayAs: d) }.sorted { $0.end < $1.end }
        VStack(alignment: .leading, spacing: 4) {
            Text(away == 0 ? "今天" : "\(c.month ?? 1) 月 \(c.day ?? 1) 日，\(Engine.dayNames[Engine.weekday(d)])").font(.system(size: 20, weight: .bold))
            ForEach(ss) { s in Button { nav.path.append(.session(s.id)) } label: { SessionRow(s: s) }.door(.session(s.id), 18).buttonStyle(Press()) }
            if away >= 0, ss.isEmpty || away > 0 {
                let p = store.plan(on: d)
                if let p { Button { nav.path.append(p.route) } label: { HStack(spacing: 14) { Cover(name: photo(p.look)).brightness(0.05).frame(width: 60, height: 60).clipShape(RoundedRectangle(cornerRadius: 12)); Text(p.name).font(.system(size: 18, weight: .bold)); Spacer(); Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.mute) }.frame(height: 74).contentShape(Rectangle()) }.door(p.route, 18).buttonStyle(Press()) }
                else { Text("这天休息").font(.system(size: 17)).foregroundStyle(Color.soft).frame(height: 40) }
                PlanMenu { id in store.set(id, on: d) } label: { Text(p == nil ? "给这天排训练" : "换成别的").font(.system(size: 17, weight: .bold)).frame(maxWidth: .infinity).frame(height: 54).knob(Capsule()) }.padding(.top, 6)
                if store.changed(on: d) { Button("改回每周的安排") { withAnimation(.snappy) { store.unset(on: d) } }.font(.system(size: 16)).foregroundStyle(Color.mute).frame(maxWidth: .infinity).frame(height: 44) }
            } else if ss.isEmpty { Text("这天没有记录").font(.system(size: 17)).foregroundStyle(Color.soft).frame(height: 40) }
        }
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
                if let next { Toggle(isOn: Binding(get: { item.link == true }, set: { v in set { $0.link = v ? true : nil } })) { VStack(alignment: .leading, spacing: 1) { Text("和\(next)连着做").font(.system(size: 17)).lineLimit(1); Text("一个做完马上做下一个，一轮完了再歇").font(.system(size: 13)).foregroundStyle(Color.mute) } }.tint(Color.on).frame(height: 60) }
            } else { Text("这是为了避开不舒服的地方换上来的动作，组数次数跟着原来的走。").font(.system(size: 15)).foregroundStyle(Color.mute) }
            if e.gear != .body || e.step > 0 {
                StepRow(title: e.gear == .body ? "挂多重（公斤）" : e.gear == .dumbbell ? "每只多重（公斤）" : "下次多重（公斤）", value: Engine.num(store.kg(e.id)), minus: { store.setKg(e.id, store.data.weights(e) == nil ? store.kg(e.id) - k : store.nudge(store.kg(e.id), e, up: false)) }, plus: { store.setKg(e.id, store.data.weights(e) == nil ? store.kg(e.id) + k : store.nudge(store.kg(e.id), e, up: true)) })
            }
            Spacer(minLength: 8)
            BigButton(title: "好了", height: 56) { dismiss() }
        }.padding(24).foregroundStyle(Color.chalk).presentationDetents([.height(next == nil ? 470 : 530)]).presentationBackground(Color(hex: 0x0E1113)).presentationDragIndicator(.visible)
    }
    private func set(_ f: (inout PlanItem) -> Void) { f(&item); save(item) }
}
