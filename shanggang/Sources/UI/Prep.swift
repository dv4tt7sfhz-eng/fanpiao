import SwiftUI

// 准备：这套练到哪里、有哪些动作、连着什么设备。往右滑就开始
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
    @State private var want: Template?
    @State private var saying: Saying?
    private struct Saying: Identifiable { var id = UUID(); var text: String? }
    @State private var watch = Wrist.shared
    // 点在哪里：照片按 390 宽算
    private struct Spot { var m: Muscle; var dot: CGPoint }
    private let spots = [Spot(m: .shoulder, dot: .init(x: 128, y: 170)), Spot(m: .back, dot: .init(x: 170, y: 222)), Spot(m: .arm, dot: .init(x: 116, y: 262)), Spot(m: .glute, dot: .init(x: 168, y: 388)), Spot(m: .leg, dot: .init(x: 156, y: 482))]
    var body: some View {
        if let t = store.template(id) { page(t).onAppear { if ProcessInfo.processInfo.arguments.contains("edit") { name = t.name; editing = true } } } else { Color.ink.ignoresSafeArea().onAppear { dismiss() } }
    }
    // 这套主要练到哪里：组数多的排前面
    private func hits(_ xs: [PlanItem]) -> [Muscle] {
        var c: [Muscle: Int] = [:]; for i in xs { for m in store.ex(i.ex)?.main ?? [] { c[m, default: 0] += i.sets } }
        return c.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key.rawValue < $1.key.rawValue }.prefix(3).map(\.key)
    }
    private func page(_ t: Template) -> some View {
        Group { if editing { edit(t) } else { look(t) } }.coordinateSpace(.named("page"))
        .overlay(alignment: .top) {
            HStack(spacing: 9) {
                BackButton().glass(Circle()); Spacer()
                if editing { Button("改好了") { rename(); withAnimation(.snappy) { editing = false } }.font(.system(size: 16, weight: .bold)).padding(.horizontal, 18).frame(height: 44).glass(Capsule()) }
                else {
                    if !t.items.isEmpty { ShareLink(item: ShareCode.make(t, store.ex)) { GlassIcon(icon: "square.and.arrow.up") }.accessibilityLabel("分享") }
                    Button("改") { name = t.name; withAnimation(.snappy) { editing = true } }.font(.system(size: 16, weight: .semibold)).padding(.horizontal, 19).frame(height: 44).glass(Capsule())
                }
            }.buttonStyle(Press()).padding(.horizontal, 18).padding(.top, 4)
        }
        .foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea()).turns(400)
        .sheet(item: $pick) { i in ItemSheet(item: i, saved: t.items.contains { $0.id == i.id && $0.ex == i.ex }, next: t.items.firstIndex { $0.id == i.id }.flatMap { k in t.items.indices.contains(k + 1) ? store.ex(t.items[k + 1].ex)?.name : nil }) { n in change { x in if let k = x.items.firstIndex(where: { $0.id == n.id }) { x.items[k] = n } } } }
        .starter($want)
        .sheet(item: $saying) { s in SaySheet(t: t, first: s.text) }
        .onAppear { if arg("flowsay") { saying = Saying(text: "今天只有半小时，膝盖有点酸") } }
        .sheet(isPresented: $adding) { PickSheet { xs in change { x in for e in xs { x.items.append(PlanItem(ex: e.id, sets: 3, reps: e.seconds ? 30 : 10, rest: 60)) } } } }
        .confirmationDialog("删掉「\(t.name)」？练过的记录还在。", isPresented: $remove, titleVisibility: .visible) {
            Button("删掉", role: .destructive) { store.undoableAll("「\(t.name)」删掉了") { store.change { d in d.templates.removeAll { $0.id == id }; d.week = d.week.map { $0 == id ? nil : $0 }; d.dates = d.dates.filter { $0.value != id }; d.turn?.removeAll { $0 == id }; if d.turn?.isEmpty == true { d.turn = nil } } }; dismiss() }
        }
        .confirmationDialog("用哪张照片", isPresented: $swap, titleVisibility: .visible) {
            ForEach([("扛杠铃", "legs"), ("举哑铃", "push"), ("引体向上", "pull"), ("侧平举", "shoulder"), ("弯举", "arm"), ("俯卧撑", "pushup"), ("拉伸", "stretch"), ("跳绳", "rope")], id: \.1) { n, k in Button(n) { change { $0.look = k } } }
        }
    }
    // 看
    private func look(_ t: Template) -> some View {
        let xs = store.items(t), h = hits(xs), sets = xs.reduce(0) { $0 + $1.sets }
        return GeometryReader { g in
            ScrollView {
                ZStack(alignment: .top) {
                    map(h, g.size.width, g.safeAreaInsets.top)
                    VStack(alignment: .leading, spacing: 0) {
                        Color.clear.frame(height: 252 + g.safeAreaInsets.top)
                        Text(t.name).font(.hei(t.name.count <= 3 ? 58 : 46)).kerning(-1.5).lineLimit(1).minimumScaleFactor(0.6).glide("page-" + id, .title, t.name, page: true).shadow(color: .black.opacity(0.6), radius: 10)
                        Text(xs.isEmpty ? "还没有动作，点下面加几个" : "\(xs.count) 个动作，\(sets) 组，大约 \(store.minutes(t)) 分钟，算上热身").font(.system(size: 16)).foregroundStyle(Color.soft).padding(.top, 2)
                        if let n = hint(t) { Text(n).font(.system(size: 14)).foregroundStyle(Color.mute).padding(.top, 3) }
                        if let a = store.data.avoid, Set(xs.map(\.ex)) != Set(t.items.map(\.ex)) { Text("现在避开\(a.rawValue)，换掉了几个动作").font(.system(size: 15)).foregroundStyle(Color.mute).padding(.top, 3) }
                        if !xs.isEmpty { AskPills { saying = Saying(text: $0) }.padding(.top, 14).padding(.bottom, 6) }
                        ForEach(Array(xs.enumerated()), id: \.element.id) { k, i in
                            if let e = store.ex(i.ex) {
                                if k > 0 { Hair() }
                                Button { pick = i } label: { if store.flow != nil, Flow.isLesson(t.id) { LessonRow(i: i, e: e, lesson: t.id) } else { ItemRow(e: e, i: i, kg: store.kg(e.id), last: store.last(e.id)?.done.map(\.kg).max()) } }.buttonStyle(Press()).arrive(k)
                            }
                        }
                        if xs.isEmpty { BigButton(title: "加动作", main: false, height: 54) { adding = true }.padding(.top, 10) }
                        gear.padding(.top, 18)
                        Color.clear.frame(height: 14)
                    }.padding(.horizontal, 18)
                }
            }.scrollIndicators(.hidden).topFade(56).ignoresSafeArea(edges: .top)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !xs.isEmpty {
                Group {
                    if store.active == nil { SlideStart(who: "page-" + id) { want = t } }
                    else { BigButton(title: "先接着练刚才那套") { Feel.tap(store.data.settings); nav.training = true }.glide("page-" + id, .button, "先接着练刚才那套", page: true) }
                }.padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 6)
                    .background(LinearGradient(stops: [stop(0, 0), stop(0.9, 0.42), stop(1, 0.7)], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
            }
        }
    }
    // 名字下面那行小字：没睡够、按你说的改过
    private func hint(_ t: Template) -> String? {
        if let o = store.data.over[t.id], !o.said.isEmpty, o.until >= Store.key(store.clock()) { return "按你说的改过了：" + o.said }
        guard store.flow != nil, Flow.isLesson(t.id), store.todayPlan?.id == t.id, store.todayDone == nil else { return nil }
        return store.plain ? "今天照原来的练" : store.short(store.clock()) != nil ? "昨晚没睡够，每组少做一两次也算完成" : store.flow?.light == true ? "这周轻一点，每个动作少 1 组" : nil
    }
    // 照片上标出练到哪里、歇好了没有
    private func map(_ h: [Muscle], _ w: CGFloat, _ top: CGFloat) -> some View {
        // 练腿的时候照片往上挪，露出屁股和腿
        let r = store.recovery, k: CGFloat = 0.8, show = spots.filter { h.contains($0.m) }, low = show.contains { $0.m == .leg || $0.m == .glute }
        let x0 = w - 390 * k + (low ? 26 : -8), y0 = top - 33 - (low ? 108 : 0), ys = heights(show.map { y0 + $0.dot.y * k }, top + 209)
        return ZStack(alignment: .topLeading) {
            Pic("body", live: true).frame(width: 390 * k, height: 520 * k).mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.72), .init(color: .clear, location: 0.98)], startPoint: .top, endPoint: .bottom)).offset(x: x0, y: y0)
            LinearGradient(stops: [stop(0.35, 0), stop(0, 0.2), stop(0, 0.66), stop(0.92, 0.93), stop(1, 1)], startPoint: .top, endPoint: .bottom)
            LinearGradient(stops: [stop(1, 0), stop(0, 0.42)], startPoint: .leading, endPoint: .trailing)
            ForEach(Array(show.enumerated()), id: \.element.m) { i, s in
                let d = r[s.m]?.days ?? 0, dot = CGPoint(x: x0 + s.dot.x * k, y: y0 + s.dot.y * k), y = ys[i]
                Path { p in p.move(to: .init(x: 82, y: y)); p.addLine(to: .init(x: 112, y: y)); p.addLine(to: dot) }.stroke(Color.chalk.opacity(d > 0 ? 0.5 : 0.85), lineWidth: 1.2)
                Circle().fill(d > 0 ? Color.ink : Color.chalk).overlay { Circle().strokeBorder(Color.chalk, lineWidth: 1.6) }.frame(width: 9, height: 9).position(dot)
                VStack(alignment: .leading, spacing: 1) { Text(s.m.rawValue).font(.system(size: 16, weight: .bold)); Text(d > 0 ? "再歇 \(d) 天" : "歇好了").font(.system(size: 13)).foregroundStyle(Color.mute) }
                    .frame(width: 70, alignment: .leading).position(x: 18 + 35, y: y).accessibilityElement(children: .combine)
            }
        }.frame(width: w, height: 383 + top)
    }
    // 字和点尽量一样高；挤在一起就往上让
    private func heights(_ d: [CGFloat], _ limit: CGFloat) -> [CGFloat] { var o = d.map { min($0, limit) }; for i in o.indices.dropLast().reversed() { o[i] = min(o[i], o[i + 1] - 48) }; return o }
    // 练的时候会用到的几样
    private var gear: some View {
        let s = store.data.settings
        return HStack(spacing: 9) {
            chip("applewatch", "手表", watch.installed ? "连着" : "没装", watch.installed) { nav.path.append(.watch) }
            chip("airpodspro", "AirPods", s.nod ? "点头记组" : "没开", s.nod) { nav.path.append(.buds) }
            chip("heart", "心率带", s.belt == nil ? "没连" : "会自己连", s.belt != nil) { nav.path.append(.belt) }
            chip(s.voice ? "speaker.wave.2" : "speaker.slash", "说话提醒", s.voice ? "开着" : "关了", s.voice) { Feel.tick(s); store.change { $0.settings.voice.toggle() } }
        }
    }
    private func chip(_ i: String, _ t: String, _ sub: String, _ on: Bool, _ f: @escaping () -> Void) -> some View {
        Button(action: f) {
            VStack(spacing: 3) { Image(systemName: i).font(.system(size: 20, weight: .medium)).frame(height: 27); Text(t).font(.system(size: 13, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8); Text(sub).font(.system(size: 12)).lineLimit(1).minimumScaleFactor(0.8) }
                .foregroundStyle(on ? Color.chalk : Color.mute).padding(.horizontal, 3).frame(maxWidth: .infinity).frame(height: 84).background(Color.white.opacity(on ? 0.12 : 0.06), in: RoundedRectangle(cornerRadius: 17))
        }.buttonStyle(Press()).accessibilityElement(children: .ignore).accessibilityLabel("\(t)，\(sub)").accessibilityAddTraits(.isButton)
    }
    // 改
    private func edit(_ t: Template) -> some View {
        List {
            VStack(alignment: .leading, spacing: 4) {
                Color.clear.frame(height: 62)
                TextField("名字", text: $name).font(.hei(44)).submitLabel(.done).onSubmit(rename)
                Text("按住右边的三条线可以换前后").font(.system(size: 15)).foregroundStyle(Color.mute).padding(.bottom, 6)
            }.plain()
            ForEach(t.items.filter { store.ex($0.ex) != nil }) { i in
                if let e = store.ex(i.ex) { Button { pick = i } label: { ItemRow(e: e, i: i, kg: store.kg(e.id)) }.buttonStyle(.plain).plain() }
            }
            .onMove { a, b in change { $0.items.move(fromOffsets: a, toOffset: b) } }
            .onDelete { a in store.undoableAll("动作去掉了") { change { $0.items.remove(atOffsets: a) } } }
            BigButton(title: "加动作", main: false, height: 54) { adding = true }.padding(.top, 12).plain()
            VStack(spacing: 0) {
                Button("换一张照片") { swap = true }.frame(maxWidth: .infinity).frame(height: 50)
                Button("删掉这套训练") { remove = true }.foregroundStyle(Color(hex: 0xFF7A70)).frame(maxWidth: .infinity).frame(height: 50)
            }.buttonStyle(.plain).font(.system(size: 16)).plain()
            Color.clear.frame(height: 30).plain()
        }
        .listStyle(.plain).scrollContentBackground(.hidden).scrollIndicators(.hidden).environment(\.editMode, .constant(.active)).environment(\.defaultMinListRowHeight, 1)
        .background(alignment: .top) { Wall().ignoresSafeArea() }
    }
    private func rename() { let n = name.trimmingCharacters(in: .whitespacesAndNewlines); if !n.isEmpty { change { $0.name = String(n.prefix(10)) } } }
    private func change(_ f: (inout Template) -> Void) { store.change { d in if let k = d.templates.firstIndex(where: { $0.id == id }) { f(&d.templates[k]) } } }
}
extension View {
    func plain() -> some View { listRowBackground(Color.clear).listRowSeparator(.hidden).listRowInsets(EdgeInsets(top: 0, leading: 18, bottom: 0, trailing: 18)) }
}
func dose(_ sets: Int, _ reps: Int, _ e: Exercise) -> String { "\(sets) 组，\(e.perSide ? "每边" : "每组") \(reps) \(e.seconds ? "秒" : "次")" }
struct ItemRow: View {
    var e: Exercise, i: PlanItem, kg: Double
    var last: Double?
    var body: some View {
        HStack(spacing: 12) {
            Fig(e: e, h: 78)
            VStack(alignment: .leading, spacing: 3) {
                Text(e.name).font(.system(size: 18, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8)
                Text(dose(i.sets, i.reps, e) + (last.map { $0 > 0 ? "，上次 \(Engine.num($0))" : "" } ?? "")).font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.75)
            }
            Spacer(minLength: 4)
            Weight(e: e, kg: kg)
        }.frame(height: 85).contentShape(Rectangle()).accessibilityElement(children: .combine)
    }
}
