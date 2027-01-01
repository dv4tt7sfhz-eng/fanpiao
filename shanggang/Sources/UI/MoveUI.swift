import SwiftUI

// 动作库里的一格：3D 人自己在动
struct MoveCard: View {
    var e: Exercise
    @State private var stage: FigStage
    init(e: Exercise) { self.e = e; _stage = State(initialValue: FigStage(e.id, .card)) }
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color(hex: 0x050607).aspectRatio(0.88, contentMode: .fit)
                .overlay { if FigStage.has(e.id) { FigView(stage: stage, fps: 30, high: 0.5) } else { Pic(exPhoto(e)).scaledToFill() } }
                .clipShape(RoundedRectangle(cornerRadius: 20)).overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(.white.opacity(0.10), lineWidth: 0.8) }
            Text(e.name).font(.system(size: 17, weight: .bold)).lineLimit(1).minimumScaleFactor(0.75).padding(.top, 9)
            Text(e.what).font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.8).padding(.top, 1)
        }.contentShape(Rectangle()).accessibilityElement(children: .ignore).accessibilityLabel("\(e.name)，练\(e.what)").accessibilityAddTraits(.isButton)
    }
}

// 部位、器材：小图是同一个 3D 人和器械
struct PickRow: View {
    var title: String, all: String, items: [(id: String, name: String, pic: String)], on: String?
    var tap: (String?) -> Void
    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                chip(nil, all, nil)
                ForEach(items, id: \.id) { x in chip(x.id, x.name, x.pic) }
            }.padding(.horizontal, 20)
        }.scrollIndicators(.hidden).accessibilityLabel(title)
    }
    private func chip(_ id: String?, _ t: String, _ pic: String?) -> some View {
        let me = on == id
        return Button { tap(id) } label: {
            HStack(spacing: 8) {
                if let pic { Pic(pic).scaledToFill().frame(width: 36, height: 36).clipShape(Circle()) }
                Text(t).font(.system(size: 15, weight: .semibold)).fixedSize()
            }.padding(.leading, pic == nil ? 17 : 5).padding(.trailing, pic == nil ? 17 : 15).frame(height: 46)
                .foregroundStyle(me ? Color.ink : Color.chalk).background(me ? Color.chalk : Color.white.opacity(0.09), in: Capsule())
        }.buttonStyle(Press()).accessibilityAddTraits(me ? .isSelected : [])
    }
}
let partPics: [(id: String, name: String, pic: String)] = [("腿", "腿", "part-leg"), ("胸", "胸", "part-chest"), ("背", "背", "part-back"), ("肩", "肩", "part-shoulder"), ("手臂", "手臂", "part-arm"), ("腹", "腹", "part-core")]
let gearPics: [(id: String, name: String, pic: String)] = [("machine", "固定器械", "kit-machine"), ("cable", "龙门架", "kit-cable"), ("barbell", "杠铃", "kit-barbell"), ("dumbbell", "哑铃", "kit-dumbbell"), ("body", "自重", "kit-body")]

struct LibraryPage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var q = ""
    @State private var part: Part?
    @State private var gear: Gear?
    @State private var making = false
    var body: some View {
        let list = Finder.hits(store.exercises, q, part).filter { gear == nil || $0.shelf == gear }
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) { Text("动作库").font(.hei(42)); Spacer(); Text("\(list.count) 个").font(.system(size: 15)).foregroundStyle(Color.mute).contentTransition(.numericText()) }.padding(.horizontal, 20).padding(.top, 2).padding(.bottom, 14)
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Color.mute)
                    TextField("搜动作，比如 深蹲", text: $q).font(.system(size: 17)).submitLabel(.search).autocorrectionDisabled()
                    if !q.isEmpty { Button { q = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Color.mute).frame(width: 30, height: 44) }.accessibilityLabel("清空") }
                }.padding(.horizontal, 16).frame(height: 48).background(Color.white.opacity(0.08), in: Capsule()).padding(.horizontal, 20).padding(.bottom, 12)
                PickRow(title: "练哪里", all: "全身", items: partPics, on: part?.rawValue) { k in withAnimation(.snappy) { part = k.flatMap(Part.init) } }.padding(.bottom, 8)
                PickRow(title: "用什么", all: "都行", items: gearPics, on: gear?.rawValue) { k in withAnimation(.snappy) { gear = k.flatMap(Gear.init) } }.padding(.bottom, 18)
                if list.isEmpty { Text("没有找到。换个名字，或者点「全身」「都行」。").font(.system(size: 17)).foregroundStyle(Color.soft).lineSpacing(6).padding(.horizontal, 20) }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], alignment: .leading, spacing: 20) {
                    ForEach(list) { e in Button { nav.path.append(.exercise(e.id)) } label: { MoveCard(e: e) }.door(.exercise(e.id), 18).buttonStyle(Press()) }
                }.padding(.horizontal, 20).padding(.bottom, 40)
            }
        }.scrollIndicators(.hidden).scrollDismissesKeyboard(.immediately)
            .safeAreaInset(edge: .top, spacing: 0) { HStack { BackButton(); Spacer(); Button("自己加一个") { making = true }.font(.system(size: 16, weight: .medium)).padding(.horizontal, 12).frame(height: 44) }.padding(.horizontal, 8).background(Color.ink.opacity(0.94).ignoresSafeArea()) }
            .foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea()).sheet(isPresented: $making) { MakeSheet() }
    }
}

// 一个动作：上面是 3D 人在做，下面是做法、练过什么
struct ExercisePage: View {
    var id: String
    enum Tab: String, CaseIterable { case how = "怎么做", past = "练过", up = "进步", best = "最好" }
    enum Big: String, Identifiable { case full, film, lesson, feel; var id: String { rawValue } }
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var stage: FigStage
    @State private var tab = Tab.how
    @State private var big: Big?
    @Namespace private var grow
    @State private var added: String?
    @State private var choose = false
    @State private var remove = false
    @State private var under = false
    init(id: String) { self.id = id; _stage = State(initialValue: FigStage(id, .page)) }
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, top = g.safeAreaInsets.top, hero = min(470, g.size.height * 0.56) + top
            ZStack(alignment: .top) {
                if let e = store.ex(id) {
                    let live = FigStage.has(id)
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            ZStack(alignment: .bottom) {
                                if live { FigView(stage: stage, high: 0.52).frame(width: w, height: hero) } else { Pose(e: e, w: w, h: hero, top: top) }
                                LinearGradient(stops: [stop(0, 0), stop(1, 1)], startPoint: .top, endPoint: .bottom).frame(height: 90).allowsHitTesting(false)
                                if live {
                                    HStack(spacing: 10) {
                                        Button { big = .film } label: { Label("教程", systemImage: "play.fill").font(.system(size: 17, weight: .bold)).foregroundStyle(Color.ink).padding(.horizontal, 22).frame(height: 50).background(Color.chalk, in: Capsule()) }.matchedTransitionSource(id: "film", in: grow) { $0.clipShape(RoundedRectangle(cornerRadius: 25)) }.buttonStyle(Press()).accessibilityHint("半分钟的片子，教你怎么用上力")
                                        if FigWords.map[e.id] != nil { Button { big = .lesson } label: { Text("一步一步").font(.system(size: 16, weight: .semibold)).padding(.horizontal, 18).frame(height: 50).glass(Capsule()).contentShape(Capsule()) }.matchedTransitionSource(id: "lesson", in: grow) { $0.clipShape(RoundedRectangle(cornerRadius: 25)) }.buttonStyle(Press()).accessibilityLabel("一步一步慢慢看") }
                                        Spacer()
                                        GlassButton(icon: "arrow.up.left.and.arrow.down.right", label: "放大看", size: 50) { big = .full }.matchedTransitionSource(id: "full", in: grow) { $0.clipShape(RoundedRectangle(cornerRadius: 25)) }
                                    }.padding(.horizontal, 20).padding(.bottom, 14)
                                }
                            }.frame(width: w, height: hero)
                            Text(e.name).font(.hei(38)).kerning(-0.5).lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 20).padding(.top, 8)
                            Text("练\(e.what)，用\(e.tool)").font(.system(size: 16)).foregroundStyle(Color.soft).padding(.horizontal, 20).padding(.top, 5)
                            HStack(spacing: 0) { ForEach(Tab.allCases, id: \.self) { t in Button { withAnimation(.snappy) { tab = t } } label: { Text(t.rawValue).font(.system(size: 16, weight: .semibold)).foregroundStyle(tab == t ? Color.ink : Color.chalk).frame(maxWidth: .infinity).frame(height: 42).background(tab == t ? Color.chalk : .clear, in: Capsule()).contentShape(Capsule()) }.buttonStyle(Press()).accessibilityAddTraits(tab == t ? .isSelected : []) } }
                                .padding(4).background(Color.white.opacity(0.08), in: Capsule()).padding(.horizontal, 20).padding(.top, 20).padding(.bottom, 20)
                            Group { switch tab { case .how: how(e, w); case .past: past(e); case .up: up(e); case .best: best(e) } }.padding(.horizontal, 20)
                            BigButton(title: added.map { "加进「\($0)」了" } ?? "加进一套训练", main: false, height: 56) { choose = true }.padding(.horizontal, 20).padding(.top, 30)
                            if e.custom { Button("删掉这个动作") { remove = true }.font(.system(size: 16)).foregroundStyle(Color(hex: 0xFF7A70)).frame(maxWidth: .infinity).frame(height: 56) }
                            Color.clear.frame(height: 34)
                        }
                    }.scrollIndicators(.hidden).defaultScrollAnchor(arg("movebest") || arg("moveup") ? .bottom : .top).ignoresSafeArea(edges: .top).onScrollGeometryChange(for: Bool.self, of: { $0.contentOffset.y > hero - top - 70 }) { _, on in withAnimation(.easeOut(duration: 0.2)) { under = on } }
                    .confirmationDialog("加进哪一套", isPresented: $choose, titleVisibility: .visible) {
                        ForEach(store.data.templates.filter { t in !t.items.contains { $0.ex == id } }) { t in
                            Button(t.name) {
                                store.change { d in if let k = d.templates.firstIndex(where: { $0.id == t.id }) { d.templates[k].items.append(PlanItem(ex: id, sets: 3, reps: e.seconds ? 30 : 10, rest: 60)) } }
                                added = t.name
                            }
                        }
                    } message: { if store.data.templates.allSatisfy({ t in t.items.contains { $0.ex == id } }) { Text("每一套里都已经有它了") } }
                    .confirmationDialog("删掉「\(e.name)」？以前练它的记录也看不到了。", isPresented: $remove, titleVisibility: .visible) {
                        Button("删掉", role: .destructive) { dismiss(); store.undoableAll("「\(e.name)」删掉了") { store.change { d in d.custom.removeAll { $0.id == id }; for k in d.templates.indices { d.templates[k].items.removeAll { $0.ex == id } } } } }
                    }
                }
                // 往下翻的时候，字不要钻到时间和返回键底下
                LinearGradient(stops: [stop(1, 0), stop(1, 0.62), stop(0, 1)], startPoint: .top, endPoint: .bottom).frame(height: top + 78).offset(y: -top).opacity(under ? 1 : 0).allowsHitTesting(false)
                HStack { BackButton().glass(Circle()); Spacer() }.padding(.horizontal, 14).padding(.top, 2)
            }
        }.foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
            .fullScreenCover(item: $big) { b in Group { if let e = store.ex(id) { switch b { case .full: MoveFull(e: e); case .film: FilmPage(e: e); case .lesson: LessonPage(e: e); case .feel: FeelPage(e: e) } } }.navigationTransition(.zoom(sourceID: b.id, in: grow)) }
            .onAppear {
                if arg("movefull") { big = .full }; if arg("lesson") { big = .lesson }; if arg("film") { big = .film }; if arg("feel") { big = .feel }
                if arg("movemaps") || arg("movepast") || arg("moveup") || arg("movebest") { tab = arg("movepast") ? .past : arg("moveup") ? .up : arg("movebest") ? .best : .how }
            }
    }
    // 怎么做
    @ViewBuilder private func how(_ e: Exercise, _ w: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            if FeelGuide.map[id] != nil { FeelCard(e: e, done: store.data.felt[id], now: store.clock()) { big = .feel }.matchedTransitionSource(id: "feel", in: grow) { $0.clipShape(RoundedRectangle(cornerRadius: 20)) }.padding(.bottom, 4) }
            if e.how.isEmpty { Text("这是你自己加的动作，还没写做法。").font(.system(size: 17)).foregroundStyle(Color.soft) }
            ForEach(Array(e.how.enumerated()), id: \.offset) { i, s in
                HStack(alignment: .firstTextBaseline, spacing: 14) { Text("\(i + 1)").font(.num(26)).frame(width: 16); Text(s).font(.system(size: 17)).lineSpacing(6) }
            }
            if let c = FigWords.map[id]?.steps.first(where: { $0.k == "cue" }) {
                VStack(alignment: .leading, spacing: 6) { Text(c.title).font(.hei(22)); Text(c.line).font(.system(size: 16)).foregroundStyle(Color.soft).lineSpacing(5) }.padding(18).frame(maxWidth: .infinity, alignment: .leading).grouped(RoundedRectangle(cornerRadius: 20)).padding(.top, 4)
            }
            if !e.stress.isEmpty { Text("\(e.stress.map(\.rawValue).joined(separator: "、"))不舒服的时候别做这个。").font(.system(size: 16)).foregroundStyle(Color.tired) }
            if FigStage.has(id) { MuscleMap(id: id).padding(.top, 14) }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    private var logs: [(s: Session, l: ExLog)] { store.data.sessions.sorted { $0.end > $1.end }.compactMap { s in s.items.first { $0.ex == id && !$0.done.isEmpty }.map { (s, $0) } } }
    private func none(_ t: String) -> some View { Text(t).font(.system(size: 17)).foregroundStyle(Color.soft).lineSpacing(6).frame(maxWidth: .infinity, minHeight: 120, alignment: .topLeading) }
    @ViewBuilder private func past(_ e: Exercise) -> some View {
        if logs.isEmpty { none("还没练过。练完一次，每一组都会写在这里。") } else {
            VStack(spacing: 0) {
                ForEach(logs.prefix(12), id: \.l.id) { x in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack { Text(dayText(x.s.end, now: store.clock())).font(.system(size: 17, weight: .bold)); Spacer(); if x.s.records.contains(id) { Text("新纪录").font(.system(size: 14, weight: .semibold)) } }
                        Text(brief(x.l.done, e)).font(.system(size: 16)).foregroundStyle(Color.soft).lineSpacing(4)
                        if let m = x.l.memo { Text(m).font(.system(size: 14)).foregroundStyle(Color.mute) }
                    }.padding(.vertical, 13).frame(maxWidth: .infinity, alignment: .leading)
                    Hair()
                }
            }
        }
    }
    @ViewBuilder private func up(_ e: Exercise) -> some View {
        let heavy = logs.contains { $0.l.top > 0 }, ps: [Engine.Point] = logs.prefix(8).reversed().map { .init(date: $0.s.end, v: heavy ? $0.l.top : Double($0.l.topReps)) }
        if ps.count < 2 { none("练过两次以后，这里会画出你每次" + (heavy || e.gear != .body ? "最重多少公斤。" : e.seconds ? "最多撑多少秒。" : "最多做几次。")) } else {
            let d = ps[ps.count - 1].v - ps[0].v, u = heavy ? "公斤" : e.seconds ? "秒" : "次"
            VStack(alignment: .leading, spacing: 10) {
                Text(d > 0 ? "比 \(ps.count) 次以前多了 \(Engine.num(d)) \(u)" : d < 0 ? "比 \(ps.count) 次以前少了 \(Engine.num(-d)) \(u)" : "最近 \(ps.count) 次都一样").font(.hei(24))
                Text(heavy ? "每次最重的一组，公斤" : e.seconds ? "每次最久的一组，秒" : "每次做得最多的一组，次").font(.system(size: 15)).foregroundStyle(Color.mute)
                CurveView(points: ps, now: store.clock()).frame(height: 190)
                let m = Array(Engine.mosts(e, store.data.sessions).suffix(8)).map { Engine.Point(date: $0.date, v: ($0.v * 2).rounded() / 2) }
                if m.count > 1 { Text("大约最多能举多重，公斤").font(.system(size: 15)).foregroundStyle(Color.mute).padding(.top, 18); CurveView(points: m, now: store.clock()).frame(height: 190) }
            }
        }
    }
    @ViewBuilder private func best(_ e: Exercise) -> some View {
        if logs.isEmpty { none("还没有成绩。练完一次就有了。") } else {
            let sets = logs.flatMap { x in x.l.done.map { (x.s.end, $0) } }, kg = sets.max { $0.1.kg < $1.1.kg }, reps = sets.max { $0.1.reps < $1.1.reps }, sum = logs.map { x in (x.s.end, x.l.done.reduce(0) { $0 + $1.kg * Double($1.reps) }) }.max { $0.1 < $1.1 }
            let top = e.gear == .body || e.seconds ? nil : sets.compactMap { x in Engine.most(x.1).map { (x.0, x.1, $0) } }.max { $0.2 < $1.2 }
            VStack(spacing: 0) {
                if let top, StrongRow.names.contains(e.id) { StrongRow(e: e, most: top.2) }
                if let top { one("大约最多能举", Engine.num((top.2 * 2).rounded() / 2), "公斤", "按 \(Engine.num(top.1.kg)) 公斤做 \(top.1.reps) 次估的", top.0) }
                if let w = store.weak(e.id) { one(w.side == 0 ? "左边弱一点" : "右边弱一点", Engine.num((w.gap * 10).rounded() / 10), "次", "平均比另一边少做，下次先做这边", nil) }
                if let kg, kg.1.kg > 0 { one("最重的一组", Engine.num(kg.1.kg), "公斤", "做了 \(kg.1.reps) \(e.seconds ? "秒" : "次")", kg.0) }
                if let reps { one(e.seconds ? "最久的一组" : "做得最多的一组", "\(reps.1.reps)", e.seconds ? "秒" : "次", reps.1.kg > 0 ? "\(Engine.num(reps.1.kg)) 公斤" : "", reps.0) }
                if let sum, sum.1 > 0 { one("一天加起来最多", Engine.num(sum.1.rounded()), "公斤", "每组的重量乘次数，加在一起", sum.0) }
                one("一共练过", "\(logs.count)", "次", "", nil)
            }
        }
    }
    private func one(_ t: String, _ n: String, _ u: String, _ more: String, _ d: Date?) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) { Text(t).font(.system(size: 17, weight: .bold)); let s = [more, d.map { dayText($0, now: store.clock()) } ?? ""].filter { !$0.isEmpty }.joined(separator: "，"); if !s.isEmpty { Text(s).font(.system(size: 14)).foregroundStyle(Color.mute) } }
                Spacer(minLength: 8)
                HStack(alignment: .firstTextBaseline, spacing: 4) { Text(n).font(.num(40)); Text(u).font(.system(size: 15)).foregroundStyle(Color.soft) }
            }.frame(minHeight: 76)
            Hair()
        }.accessibilityElement(children: .combine)
    }
}

// 练到哪些肉：正面、背面各站一个人
struct MuscleMap: View {
    var id: String
    @State private var front: FigStage
    @State private var rear: FigStage
    init(id: String) {
        self.id = id; let hot = FigBook.shared?.moves[id]?.main ?? []
        let a = FigStage("stand", .map, hot: hot), b = FigStage("stand", .map, hot: hot); a.back = -28; b.back = 152; for s in [a, b] { s.playing = false; s.speed = 1; s.zoom = 1.42 }
        _front = State(initialValue: a); _rear = State(initialValue: b)
    }
    var body: some View {
        let hot = (FigBook.shared?.moves[id]?.main ?? []).sorted { $0.v > $1.v }, names = FigWords.shared?.names ?? []
        let main = hot.filter { $0.v > 0.75 }.compactMap { names.indices.contains($0.g) ? names[$0.g] : nil }, help = hot.filter { $0.v <= 0.75 }.compactMap { names.indices.contains($0.g) ? names[$0.g] : nil }
        VStack(alignment: .leading, spacing: 12) {
            Text("练到哪些肉").font(.hei(24))
            HStack(spacing: 0) { FigView(stage: front, fps: 10, high: 0.5).frame(height: 350); FigView(stage: rear, fps: 10, high: 0.5).frame(height: 350) }.accessibilityHidden(true)
            line("主练", main, 1); if !help.isEmpty { line("帮忙", help, 0.42) }
        }
    }
    private func line(_ t: String, _ xs: [String], _ v: Double) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Circle().fill(Color(hex: 0xE8372F).opacity(v)).frame(width: 11, height: 11)
            Text(t).font(.system(size: 16, weight: .bold)); Text(xs.joined(separator: "、")).font(.system(size: 16)).foregroundStyle(Color.soft).lineSpacing(4)
        }.accessibilityElement(children: .combine)
    }
}

// 放大看：转、放大、走近看那块肉
struct MoveFull: View {
    var e: Exercise
    @Environment(\.dismiss) private var dismiss
    @State private var stage: FigStage
    @State private var teach = false
    init(e: Exercise) { self.e = e; _stage = State(initialValue: FigStage(e.id, .full)) }
    var body: some View {
        ZStack {
            FigView(stage: stage, high: 0.47).ignoresSafeArea()
            FigNotes(stage: stage, bottom: 150).ignoresSafeArea()
            VStack(spacing: 0) {
                HStack(alignment: .top) {
                    GlassButton(icon: "xmark", label: "关掉") { dismiss() }
                    Spacer()
                    Button { teach = true } label: { Label("教程", systemImage: "play.fill").font(.system(size: 16, weight: .bold)).foregroundStyle(Color.ink).padding(.horizontal, 18).frame(height: 44).background(Color.chalk, in: Capsule()) }.buttonStyle(Press())
                }
                Spacer()
                Text(e.name).font(.hei(34)).frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 14) { dot("主练", 1); dot("帮忙", 0.42); Spacer() }.padding(.top, 5).padding(.bottom, 16)
                HStack(spacing: 10) {
                    tool(stage.playing ? "pause.fill" : "play.fill", stage.playing ? "停一下" : "接着动", false) { stage.playing.toggle(); stage.wake() }
                    tool("arrow.triangle.2.circlepath", "自己转", stage.auto) { stage.auto.toggle(); stage.wake() }
                    tool("scope", "看那块肉", stage.near) { let on = !stage.near; stage.home(); stage.near = on; stage.wake() }
                    tool("viewfinder", "回到中间", false) { stage.home() }
                }
            }.padding(.horizontal, 18).padding(.top, 6).padding(.bottom, 14)
        }.foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea()).preferredColorScheme(.dark).statusBarHidden()
            .fullScreenCover(isPresented: $teach) { FilmPage(e: e) }
            .onAppear { if arg("movenear") { stage.near = true } }
    }
    private func dot(_ t: String, _ v: Double) -> some View { HStack(spacing: 7) { Circle().fill(Color(hex: 0xE8372F).opacity(v)).frame(width: 11, height: 11); Text(t).font(.system(size: 15)).foregroundStyle(Color.soft) } }
    private func tool(_ i: String, _ t: String, _ on: Bool, _ f: @escaping () -> Void) -> some View {
        Button(action: f) {
            VStack(spacing: 5) { Image(systemName: i).font(.system(size: 19, weight: .semibold)).frame(height: 24); Text(t).font(.system(size: 12, weight: .medium)).lineLimit(1).minimumScaleFactor(0.8) }
                .foregroundStyle(on ? Color.ink : Color.chalk).frame(maxWidth: .infinity).frame(height: 62).background(on ? Color.chalk : .clear, in: RoundedRectangle(cornerRadius: 18)).glass(RoundedRectangle(cornerRadius: 18))
        }.buttonStyle(Press()).accessibilityAddTraits(on ? .isSelected : [])
    }
}

// 一步一段，拖到哪里看到哪里
struct LessonBar: View {
    var stage: FigStage, r: FigReel
    @State private var was = true
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, gap: CGFloat = 4, room = w - gap * CGFloat(r.steps.count - 1)
            HStack(spacing: gap) {
                ForEach(r.steps.indices, id: \.self) { i in
                    let k = CGFloat(min(1, max(0, (stage.time - r.begins[i]) / r.steps[i].dur))), sw = room * CGFloat(r.steps[i].dur / r.total)
                    Capsule().fill(Color.white.opacity(0.22)).overlay(alignment: .leading) { Capsule().fill(Color.chalk).frame(width: sw * k) }.frame(width: sw, height: 5)
                }
            }.frame(height: 30).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { v in if stage.playing { was = true; stage.playing = false }; stage.seek(Float(min(1, max(0, v.location.x / w))) * r.total) }.onEnded { _ in stage.playing = was; stage.wake() })
        }.frame(height: 30).accessibilityElement().accessibilityLabel("放到第 \(stage.step + 1) 步，一共 \(r.steps.count) 步").accessibilityAdjustableAction { d in stage.go(d == .increment ? min(r.steps.count - 1, stage.step + 1) : max(0, stage.step - 1)) }
    }
}

// 教程：镜头自己走，一步一步找到用力的感觉
struct LessonPage: View {
    var e: Exercise
    @Environment(\.dismiss) private var dismiss
    @Environment(Store.self) private var store
    @State private var stage: FigStage
    @State private var listing = false
    @State private var was = true
    @AppStorage("lesson.talk") private var talk = false       // 边做边听，不用看屏幕
    init(e: Exercise) { self.e = e; _stage = State(initialValue: FigStage(e.id, .lesson)) }
    var body: some View {
        ZStack {
            FigView(stage: stage, high: 0.40).ignoresSafeArea()
            FigNotes(stage: stage, bottom: 300).ignoresSafeArea()
            VStack(spacing: 0) { LinearGradient(stops: [stop(0.72, 0), stop(0.5, 0.5), stop(0, 1)], startPoint: .top, endPoint: .bottom).frame(height: 170); Spacer() }.ignoresSafeArea().allowsHitTesting(false)      // 上面的字压着人也看得清
            VStack(spacing: 0) { Spacer(); LinearGradient(stops: [stop(0, 0), stop(0.82, 0.42), stop(1, 0.75)], startPoint: .top, endPoint: .bottom).frame(height: 400) }.ignoresSafeArea().allowsHitTesting(false)
            VStack(spacing: 0) {
                HStack {
                    GlassButton(icon: "xmark", label: "关掉") { dismiss() }
                    Color.clear.frame(width: 44, height: 44); Spacer(minLength: 0); Text(e.name).font(.system(size: 17, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7).shadow(color: .black, radius: 6); Spacer(minLength: 0)
                    GlassButton(icon: talk ? "speaker.wave.2.fill" : "speaker.slash.fill", label: talk ? "别念了" : "念给我听") { talk.toggle(); if talk { say() } else { Voice.hush() } }
                    GlassButton(icon: "list.bullet", label: "有哪些步") { was = stage.playing; stage.playing = false; listing = true }
                }
                Spacer()
                if let r = stage.reel {
                    let s = r.steps[min(stage.step, r.steps.count - 1)]
                    words(s).id(stage.step).transition(.opacity.combined(with: .offset(y: 10))).animation(.easeOut(duration: 0.35), value: stage.step).frame(maxWidth: .infinity, alignment: .leading)
                    LessonBar(stage: stage, r: r).padding(.top, 18)
                    HStack {
                        Button { let v: [Float] = [1, 1.5, 0.5]; stage.speed = v[((v.firstIndex(of: stage.speed) ?? 0) + 1) % 3] } label: { Text(stage.speed == 1 ? "1×" : stage.speed > 1 ? "1.5×" : "0.5×").font(.num(20)).frame(width: 60, height: 56).contentShape(Rectangle()) }.accessibilityLabel("快慢，现在 \(stage.speed == 1 ? "正常" : stage.speed > 1 ? "快一点" : "慢一半")")
                        Spacer(); step("backward.end.fill", "上一步") { stage.go(stage.playing && stage.time - r.begins[stage.step] > 1.5 ? stage.step : max(0, stage.step - 1)) }
                        Spacer(); Button { stage.playing.toggle(); stage.wake() } label: { Image(systemName: stage.playing ? "pause.fill" : "play.fill").font(.system(size: 26, weight: .bold)).foregroundStyle(Color.ink).frame(width: 68, height: 68).background(Color.chalk, in: Circle()) }.buttonStyle(Press()).accessibilityLabel(stage.playing ? "停一下" : "接着放")
                        Spacer(); step("forward.end.fill", "下一步") { stage.go((stage.step + 1) % r.steps.count) }
                        Spacer(); Button { stage.loop.toggle() } label: { Image(systemName: "repeat").font(.system(size: 19, weight: .semibold)).foregroundStyle(stage.loop ? Color.chalk : Color.mute.opacity(0.6)).frame(width: 60, height: 56).contentShape(Rectangle()) }.accessibilityLabel("放完从头再放").accessibilityAddTraits(stage.loop ? .isSelected : [])
                    }.padding(.top, 8)
                } else { Text("这个动作还没有教程").font(.system(size: 17)).padding(.bottom, 60) }
            }.padding(.horizontal, 18).padding(.top, 6).padding(.bottom, 4)
        }.foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea()).preferredColorScheme(.dark).statusBarHidden()
            .onAppear {
                UIApplication.shared.isIdleTimerDisabled = true
                let a = ProcessInfo.processInfo.arguments; if let i = a.firstIndex(of: "-sgAt"), i + 1 < a.count, let t = Float(a[i + 1]) { stage.playing = false; stage.time = t < 0 ? 0 : t; if let r = stage.reel { stage.step = r.step(stage.time) } }
                if let i = a.firstIndex(of: "-sgStep"), i + 1 < a.count, let k = Int(a[i + 1]), let r = stage.reel, r.steps.indices.contains(k) { stage.playing = false; stage.time = r.begins[k] + 2.9; stage.step = k }
                if arg("lessonlist") { listing = true }
            }
            .onChange(of: stage.step) { _, _ in if talk, stage.playing { say() } }
            .onDisappear { UIApplication.shared.isIdleTimerDisabled = store.active != nil; Voice.hush() }
            .sheet(isPresented: $listing, onDismiss: { stage.playing = was; stage.wake() }) { steps }
    }
    private func say() {
        guard let r = stage.reel, r.steps.indices.contains(stage.step) else { return }
        let s = r.steps[stage.step]; Voice.hush(); Voice.say(s.fix.map { $0.map { "如果" + $0[0] + "。" + $0[1] }.joined(separator: " ") } ?? s.title + "。" + s.line)
    }
    @ViewBuilder private func words(_ s: FigStep) -> some View {
        if let fix = s.fix {
            VStack(alignment: .leading, spacing: 11) {
                Text(s.title).font(.hei(32))
                ForEach(fix.indices, id: \.self) { i in
                    VStack(alignment: .leading, spacing: 2) { Text(fix[i][0]).font(.system(size: 17, weight: .bold)); Text(fix[i][1]).font(.system(size: 16)).foregroundStyle(Color.soft).lineSpacing(3) }.fixedSize(horizontal: false, vertical: true)
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 6) { Text(s.title).font(.hei(34)).lineLimit(1).minimumScaleFactor(0.62); Text(s.line).font(.system(size: 17)).foregroundStyle(Color.soft).lineSpacing(4).fixedSize(horizontal: false, vertical: true) }.frame(minHeight: 96, alignment: .bottomLeading)
        }
    }
    private func step(_ i: String, _ t: String, _ f: @escaping () -> Void) -> some View { Button(action: f) { Image(systemName: i).font(.system(size: 21, weight: .semibold)).frame(width: 56, height: 56).contentShape(Rectangle()) }.buttonStyle(Press()).accessibilityLabel(t) }
    private var steps: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("\(e.name)教程").font(.hei(30)).padding(.bottom, 10)
                if let r = stage.reel { ForEach(r.steps.indices, id: \.self) { i in
                    Button { listing = false; was = true; stage.playing = true; stage.go(i) } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 14) {
                            Text("\(i + 1)").font(.num(24)).frame(width: 18)
                            VStack(alignment: .leading, spacing: 3) { Text(r.steps[i].title).font(.system(size: 18, weight: .bold)); Text(r.steps[i].fix.map { $0.map { $0[0] }.joined(separator: "、") } ?? r.steps[i].line).font(.system(size: 15)).foregroundStyle(Color.mute).lineLimit(2) }
                            Spacer(minLength: 0); if i == stage.step { Image(systemName: "speaker.wave.2.fill").hidden(); Circle().fill(Color.chalk).frame(width: 8, height: 8) }
                        }.padding(.vertical, 13).contentShape(Rectangle())
                    }.buttonStyle(Press()); Hair()
                } }
            }.padding(24)
        }.foregroundStyle(Color.chalk).presentationDetents([.medium, .large]).presentationBackground(Color.sheet).presentationDragIndicator(.visible)
    }
}
