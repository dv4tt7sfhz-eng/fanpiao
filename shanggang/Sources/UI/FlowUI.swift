import SwiftUI

// 1.7：会变的课表。改过的地方一律「划掉旧的，写上新的」
struct Cut: View {
    var t: String
    var size: CGFloat = 14.5
    var num = false
    var body: some View { Text(t).font(num ? .num(size) : .system(size: size)).foregroundStyle(Color(hex: 0x8B949A)).strikethrough(true, color: Color.soft).fixedSize().accessibilityLabel("原来 \(t)") }
}

// MARK: 开始前：答四个问题
struct FlowSetup: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @Environment(\.dismiss) private var dismiss
    @State private var days = 4
    @State private var minutes = 45
    @State private var place = Place.gym
    @State private var level = 1
    @State private var stop1 = false
    private var had: Bool { store.flow != nil }
    var body: some View {
        let ls = store.draft(days: days, minutes: minutes, place: place, level: level)
        GeometryReader { g in
            ZStack(alignment: .top) {
                ScrollView {
                    ZStack(alignment: .top) {
                        Image("barbell").resizable().scaledToFill().frame(width: g.size.width, height: 300).clipped().overlay(LinearGradient(stops: [stop(0.35, 0), stop(0.2, 0.4), stop(1, 0.97)], startPoint: .top, endPoint: .bottom)).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 0) {
                            Color.clear.frame(height: g.safeAreaInsets.top + 62)
                            Text("长肌肉的课表").font(.hei(42)).kerning(-1.4).lineLimit(1).minimumScaleFactor(0.7)
                            Text(had ? "改了重新排，练到哪个重量还记得。" : "答四个问题就排好。以后每天自己变。").font(.system(size: 15)).foregroundStyle(Color.soft).padding(.top, 4)
                            ask("一周练几天") { ForEach(3...5, id: \.self) { n in box("\(n) 天", days == n) { days = n } } }
                            ask("一次练多久") { ForEach([30, 45, 60], id: \.self) { n in box("\(n) 分钟", minutes == n) { minutes = n } } }
                            ask("在哪里练") { ForEach(Place.allCases, id: \.self) { p in box(p.rawValue, place == p) { place = p } } }
                            if place == .body { Text("空手练不到多少背。学校有单杠的话，去做几组引体向上。").font(.system(size: 14)).foregroundStyle(Color.mute).padding(.top, 8) }
                            ask("练过多久") { ForEach(Array(["刚开始", "几个月", "一年多"].enumerated()), id: \.offset) { i, t in box(t, level == i) { level = i } } }
                            strip(ls).padding(.top, 22)
                            Text(sum(ls)).font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.8).padding(.top, 13)
                            if had { Button("不用会变的课表了") { stop1 = true }.font(.system(size: 16)).foregroundStyle(Color.mute).frame(maxWidth: .infinity).frame(height: 50).padding(.top, 10) }
                        }.padding(.horizontal, 18).padding(.bottom, 20)
                    }
                }.scrollIndicators(.hidden).ignoresSafeArea(edges: .top)
                HStack { BackButton().glass(Circle()); Spacer() }.padding(.horizontal, 18).padding(.top, 4)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            BigButton(title: "就这样排") { Feel.tap(store.data.settings); store.begin(days: days, minutes: minutes, place: place, level: level); nav.tab = .plan; nav.planTab = .week; dismiss() }
                .padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 8).background(Color.ink.ignoresSafeArea())
        }
        .foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
        .onAppear { if let f = store.flow { days = f.days; minutes = f.minutes; place = f.place; level = f.level } }
        .confirmationDialog("不用了？课还留着，只是不会再自己变。", isPresented: $stop1, titleVisibility: .visible) { Button("不用了") { store.endFlow(); dismiss() } }
    }
    private func ask<V: View>(_ t: String, @ViewBuilder _ c: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 9) { Text(t).font(.system(size: 16, weight: .bold)); HStack(spacing: 8, content: c) }.padding(.top, 19)
    }
    private func box(_ t: String, _ on: Bool, _ f: @escaping () -> Void) -> some View {
        Button { Feel.tick(store.data.settings); withAnimation(.snappy) { f() } } label: {
            Text(t).font(.system(size: 16, weight: on ? .bold : .medium)).foregroundStyle(on ? Color.ink : Color.soft).lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity).frame(height: 48).background(on ? Color.chalk : Color.white.opacity(0.075), in: Capsule())
        }.buttonStyle(Press()).accessibilityAddTraits(on ? .isSelected : [])
    }
    private func strip(_ ls: [Template]) -> some View {
        let at = Flow.slots[days] ?? []
        return HStack(alignment: .top, spacing: 6) {
            ForEach(0..<7, id: \.self) { d in
                let l: Template? = at.firstIndex(of: d).map { ls[$0] }
                VStack(spacing: 6) {
                    Color.white.opacity(0.05).frame(height: 74).overlay {
                        if let l, let e = standing(l) { Image(exPhoto(e)).resizable().scaledToFill() } else { Text("歇").font(.system(size: 13)).foregroundStyle(Color.mute.opacity(0.8)) }
                    }.clipShape(RoundedRectangle(cornerRadius: 12)).overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(.white.opacity(0.1), lineWidth: 0.8) }
                    Text(l?.name ?? Engine.dayNames[d]).font(.system(size: 12)).foregroundStyle(l == nil ? Color.mute : Color.soft).lineLimit(1).minimumScaleFactor(0.65)
                }.frame(maxWidth: .infinity).accessibilityElement(children: .ignore).accessibilityLabel("\(Engine.dayNames[d])，\(l?.name ?? "休息")")
            }
        }
    }
    private func standing(_ l: Template) -> Exercise? { (l.items.first { !Pose.flat.contains($0.ex) } ?? l.items.first).flatMap { store.ex($0.ex) } }
    private func sum(_ ls: [Template]) -> String {
        let n = ls.reduce(0) { $0 + $1.items.reduce(0) { $0 + $1.sets } }, m = ls.map { store.mins($0.items) }
        let a = m.min() ?? 0, b = m.max() ?? 0; return "第一周 \(n) 组，一次 " + (a == b ? "\(a)" : "\(a) 到 \(b)") + " 分钟，练得动再慢慢加"
    }
}

// MARK: 计划页：挪了哪几天、改了什么
// 从哪天挪到哪天：日子上面画几条弧线
struct ArcLines: View {
    var arcs: [(from: Int, to: Int)]
    var xs: [CGFloat]
    @State private var on = false
    var body: some View {
        ZStack {
            ForEach(Array(arcs.enumerated()), id: \.offset) { _, a in
                if xs.indices.contains(a.from), xs.indices.contains(a.to) {
                    let l = xs[a.from] + (starts(a.from) ? 5 : 0), r = xs[a.to] - (ends(a.to) ? 5 : 0), h = min(CGFloat(26), 10 + CGFloat(abs(a.to - a.from)) * 8)
                    Path { p in p.move(to: .init(x: l, y: 28)); p.addCurve(to: .init(x: r, y: 27), control1: .init(x: l, y: 28 - h * 1.3), control2: .init(x: r, y: 28 - h * 1.3)) }.trim(from: 0, to: on ? 1 : 0).stroke(Color.chalk, style: .init(lineWidth: 1.5, lineCap: .round))
                    Path { p in p.move(to: .init(x: r - 4, y: 21.5)); p.addLine(to: .init(x: r, y: 27)); p.addLine(to: .init(x: r + 4, y: 21.5)) }.stroke(Color.chalk, style: .init(lineWidth: 1.5, lineCap: .round, lineJoin: .round)).opacity(on ? 1 : 0)
                    Circle().fill(Color.chalk).frame(width: 5, height: 5).position(x: l, y: 28)
                }
            }
        }.frame(height: 32).accessibilityHidden(true).onAppear { withAnimation(.easeInOut(duration: UIAccessibility.isReduceMotionEnabled ? 0 : 0.7).delay(0.25)) { on = true } }
    }
    // 同一天既有挪来的又有挪走的，两条线错开一点
    private func starts(_ d: Int) -> Bool { arcs.contains { $0.to == d } }
    private func ends(_ d: Int) -> Bool { arcs.contains { $0.from == d } }
}
struct ShiftCard: View {
    @Environment(Store.self) private var store
    var body: some View {
        let xs = store.shifts, plain = store.flow?.before != nil && store.plain
        if plain {
            HStack { Text("今天照原来的练").font(.system(size: 17, weight: .bold)); Spacer(); Button("还是改") { Feel.tap(store.data.settings); withAnimation(.snappy) { store.undoOriginal() } }.font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.soft).frame(height: 44) }
                .padding(.horizontal, 16).padding(.vertical, 4).background(Color.white.opacity(0.075), in: RoundedRectangle(cornerRadius: 22))
        } else if !xs.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("今天改了\(Engine.cn(xs.count).trimmingCharacters(in: .whitespaces))处").font(.system(size: 18, weight: .bold)); Spacer()
                    if store.active == nil, store.todayDone == nil { Button("照原来的") { Feel.tap(store.data.settings); withAnimation(.snappy) { store.keepOriginal() } }.font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.soft).frame(height: 40).contentShape(Rectangle()) }
                }.frame(height: 42)
                ForEach(xs) { x in Hair(); row(x) }
            }.padding(.horizontal, 16).padding(.top, 2).padding(.bottom, 4).background(Color.white.opacity(0.075), in: RoundedRectangle(cornerRadius: 22))
        }
    }
    private func row(_ x: Store.Shift) -> some View {
        HStack(spacing: 8) {
            Text(x.why).font(.system(size: 15)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.75).frame(width: 146, alignment: .leading)
            if let o = x.old { Cut(t: o, size: 15) }
            Text(x.new).font(.system(size: 15.5, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.75)
            Spacer(minLength: 0)
        }.frame(minHeight: 38).accessibilityElement(children: .combine)
    }
}
// 这周练了几组，点进去看每块肉够了没有
struct EnoughRow: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    var body: some View {
        let w = store.weeklySets.last
        Button { nav.path.append(.enough) } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("这周练够了没有").font(.system(size: 17, weight: .bold))
                    Text(w.map { "练了 \($0.done) 组，排了 \($0.plan) 组" } ?? "看每块肉练了几组").font(.system(size: 14)).foregroundStyle(Color.mute)
                }
                Spacer(); Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.mute)
            }.padding(.horizontal, 17).frame(height: 70).glass(RoundedRectangle(cornerRadius: 22)).contentShape(RoundedRectangle(cornerRadius: 22))
        }.buttonStyle(Press()).accessibilityElement(children: .combine)
    }
}
// 还没用会变的课表：请他来排一份
struct FlowInvite: View {
    @Environment(Nav.self) private var nav
    var body: some View {
        Button { nav.path.append(.grow) } label: {
            HStack(spacing: 14) {
                Cover(name: "barbell").frame(width: 62, height: 62).clipShape(RoundedRectangle(cornerRadius: 14))
                VStack(alignment: .leading, spacing: 3) {
                    Text("换成会变的课表").font(.system(size: 17, weight: .bold)); Text("没来就往后挪，练得动就加重").font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0); Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.mute)
            }.padding(10).padding(.trailing, 6).glass(RoundedRectangle(cornerRadius: 22)).contentShape(RoundedRectangle(cornerRadius: 22))
        }.buttonStyle(Press()).accessibilityElement(children: .combine)
    }
}

// MARK: 这周练够了没有：练得越够，那块肉越亮
struct EnoughPage: View {
    @Environment(Store.self) private var store
    @State private var front = FleshStage()
    @State private var rear = FleshStage()
    @State private var sel: Flesh?
    var body: some View {
        let ws = store.weekly, glow = light(ws)
        GeometryReader { g in
            let safe = g.safeAreaInsets, w = g.size.width, tall = min(430, g.size.height * 0.5)
            ZStack(alignment: .top) {
                ScrollView {
                    VStack(spacing: 0) {
                        HStack(spacing: 0) { man(glow, false, front, tall); man(glow, true, rear, tall) }.frame(width: w, height: tall).padding(.top, safe.top + 46)
                        Text(words(ws)).font(.system(size: 15)).foregroundStyle(Color.soft).lineSpacing(3).multilineTextAlignment(.center).padding(.horizontal, 24).padding(.top, 10)
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 22), GridItem(.flexible())], spacing: 0) { ForEach(ws, id: \.name) { row($0) } }.padding(.horizontal, 18).padding(.top, 12)
                        if store.flow != nil { weeks.padding(.horizontal, 18).padding(.top, 14) }
                        Text("顺带练到的算半组。一块肉一周大约 10 组就够长，多了长得慢。").font(.system(size: 13)).foregroundStyle(Color.mute).multilineTextAlignment(.center).padding(.horizontal, 24).padding(.top, 18).padding(.bottom, max(20, safe.bottom))
                    }
                }.scrollIndicators(.hidden).topFade(20)
                HStack(spacing: 13) { BackButton().glass(Circle()); Text("这周练够了没有").font(.hei(24)).lineLimit(1).minimumScaleFactor(0.7); Spacer(minLength: 0) }.padding(.horizontal, 18).padding(.top, safe.top + 4)
            }.ignoresSafeArea()
        }.foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
    }
    private func man(_ t: [Double], _ back: Bool, _ s: FleshStage, _ h: CGFloat) -> some View {
        FleshView(tired: t, sel: sel, top: 14, bottom: h - 6, stage: s, glow: true, back: back) { f in Feel.tick(store.data.settings); withAnimation(.snappy) { sel = f == sel ? nil : f } }
    }
    private func light(_ ws: [(name: String, done: Double, want: Double)]) -> [Double] {
        Flesh.allCases.map { f in
            guard let z = Engine.zones.first(where: { $0.flesh.contains(f) }), let w = ws.first(where: { $0.name == z.name }) else { return 0.05 }
            return min(1, w.done / w.want)
        }
    }
    private func words(_ ws: [(name: String, done: Double, want: Double)]) -> String {
        let head = "练得越够，那块肉越亮。\n", low = ws.filter { $0.done < $0.want * 0.25 }
        if ws.allSatisfy({ $0.done >= $0.want * 0.95 }) { return head + "这周都够了，好好歇着。" }
        if store.todayDone == nil, case .t(let t)? = store.todayPlan, Flow.isLesson(t.id) {
            let leg = low.contains { $0.name.hasPrefix("大腿") }, k = store.kind(t.id)
            if leg, k == .lower { return head + "腿还没练，今天就练它。" }
            if low.contains(where: { $0.name == "胸" || $0.name == "背" }), k == .upper || k == .push || k == .pull { return head + "上半身还没练够，今天就练它。" }
        }
        return low.isEmpty ? head + "都练到了，接着往下练。" : head + low.prefix(3).map(\.name).joined(separator: "、") + "还差得多。"
    }
    private func row(_ x: (name: String, done: Double, want: Double)) -> some View {
        let on = sel.map { f in Engine.zones.contains { $0.name == x.name && $0.flesh.contains(f) } } ?? false
        return HStack(spacing: 6) {
            Text(x.name).font(.system(size: 14, weight: on ? .bold : .regular)).foregroundStyle(x.done > 0 || on ? Color.chalk : Color.mute).lineLimit(1).minimumScaleFactor(0.8).frame(width: 62, alignment: .leading)
            Capsule().fill(Color.white.opacity(0.13)).frame(height: 5).overlay(alignment: .leading) { GeometryReader { g in Capsule().fill(Color.chalk).frame(width: g.size.width * min(1, x.done / x.want)) } }
            HStack(alignment: .firstTextBaseline, spacing: 0) { Text(whole(x.done)).font(.num(18)).foregroundStyle(x.done > 0 ? Color.chalk : Color.mute); Text(" / \(whole(x.want))").font(.num(14)).foregroundStyle(Color.mute) }.frame(width: 50, alignment: .trailing)
        }.frame(height: 32).accessibilityElement(children: .ignore).accessibilityLabel("\(x.name)，练了 \(whole(x.done)) 组，要 \(whole(x.want)) 组")
    }
    // 每一周：一格是排的，白的是做了的
    private var weeks: some View {
        let all = store.weeklySets, xs = Array(all.suffix(8)), n = store.data.flow?.sets.count ?? 1, top = Double(xs.map(\.plan).max() ?? 1)
        return VStack(alignment: .leading, spacing: 11) {
            Hair()
            HStack(alignment: .firstTextBaseline) { Text("第 \(n) 周，排了 \(xs.last?.plan ?? 0) 组").font(.system(size: 17, weight: .bold)); Spacer(); Text("够了就不再加，累了才减").font(.system(size: 14)).foregroundStyle(Color.mute) }.lineLimit(1).minimumScaleFactor(0.8)
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(0..<8, id: \.self) { i in
                    VStack(spacing: 5) {
                        if i < xs.count { bar(xs[i], top); Text("\(xs[i].plan)").font(.num(17)) }
                        else { RoundedRectangle(cornerRadius: 7).strokeBorder(Color.white.opacity(0.24), lineWidth: 1.2).frame(height: 58); Text(" ").font(.num(17)) }
                    }.frame(maxWidth: .infinity)
                }
            }.accessibilityElement(children: .ignore).accessibilityLabel(xs.enumerated().map { "第 \(n - xs.count + $0 + 1) 周排了 \($1.plan) 组，做了 \($1.done) 组" }.joined(separator: "，"))
        }
    }
    private func bar(_ x: (plan: Int, done: Int), _ top: Double) -> some View {
        let h = 58 * Double(x.plan) / max(1, top), f = h * min(1, Double(x.done) / Double(max(1, x.plan)))
        return Color.white.opacity(0.13).overlay(alignment: .bottom) { Color.chalk.frame(height: f) }.frame(height: h).clipShape(RoundedRectangle(cornerRadius: 7))
    }
}

// MARK: 今天的课：划掉旧的，写上新的
struct LessonRow: View {
    var i: PlanItem, e: Exercise, lesson: String
    @Environment(Store.self) private var store
    var body: some View {
        let w = store.was(i, lesson), kg = store.kg(e.id), o = store.data.over[lesson], unit = e.seconds ? "秒" : "次"
        let swapped: Exercise? = o?.was[e.id].flatMap(store.ex), up = w.map { abs($0.kg - kg) > 0.01 } ?? false
        HStack(spacing: 10) {
            Fig(e: e, h: 78)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) { if let swapped { Cut(t: swapped.name, size: 15) }; Text(e.name).font(.system(size: 18, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7) }
                HStack(spacing: 4) {
                    if let s = w?.sets, s != i.sets { Cut(t: "\(s)") }
                    Text("\(i.sets) 组，\(e.perSide ? "每边" : "每组")")
                    if let r = w?.reps, r != i.reps, !up { Cut(t: "\(r)") }
                    Text("\(i.reps) \(unit)")
                }.font(.system(size: 14.5)).foregroundStyle(Color.soft).lineLimit(1).minimumScaleFactor(0.8)
                Text(why(w == nil, o)).font(.system(size: 13)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.75)
            }
            Spacer(minLength: 2)
            HStack(alignment: .firstTextBaseline, spacing: 7) { if up, let k = w?.kg, k > 0 { Cut(t: Engine.num(k), size: 18, num: true) }; Weight(e: e, kg: kg) }
        }.frame(minHeight: 92).contentShape(Rectangle()).accessibilityElement(children: .combine)
    }
    private func why(_ first: Bool, _ o: Over?) -> String {
        if let n = o?.note[e.id] { return n }
        if first { return e.gear == .body ? "第一次做，做到还剩两个就停" : "第一次做，先轻一点，轻松再加" }
        return store.data.note[e.id] ?? "和上次一样"
    }
}
struct AskPills: View {
    var ask: (String?) -> Void
    @Environment(Store.self) private var store
    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                pill("说一句就改", "mic.fill") { ask(nil) }
                pill("只有 30 分钟") { ask("只有 30 分钟") }
                pill("今天有点累") { ask("今天有点累") }
                pill("哪里不舒服") { ask("") }
                pill("今天不练了") { ask("今天不练了") }
            }.padding(.horizontal, 18)
        }.scrollIndicators(.hidden).padding(.horizontal, -18)
    }
    private func pill(_ t: String, _ i: String? = nil, _ f: @escaping () -> Void) -> some View {
        Button { Feel.tick(store.data.settings); f() } label: { HStack(spacing: 6) { if let i { Image(systemName: i).font(.system(size: 13, weight: .semibold)) }; Text(t).font(.system(size: 15, weight: .semibold)) }.padding(.horizontal, 15).frame(height: 42).glass(Capsule()).contentShape(Capsule()) }.buttonStyle(Press())
    }
}

// MARK: 说一句就改
struct SaySheet: View {
    var t: Template
    var first: String?                // nil 打开就听；空的先挑哪里不舒服；有字就直接改
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var ear = Ear()
    @State private var words = ""
    @State private var busy = false
    @State private var trouble = ""
    @State private var got: (ask: Ask, over: Over, swap: (id: String, items: [PlanItem])?)?
    @FocusState private var typing: Bool
    var body: some View {
        VStack(spacing: 0) {
            if let g = got { if g.ask.sick || g.ask.skip { stay(g.ask) } else { result(g) } } else { input }
        }
        .foregroundStyle(Color.chalk).presentationDetents([.large]).presentationBackground(Color(hex: 0x0E1214)).presentationDragIndicator(.visible)
        .onAppear { if let f = first, !f.isEmpty { words = f; go() } else if first == nil { ear.start() } }
        .onDisappear { ear.stop() }
        .onChange(of: ear.text) { _, x in if !x.isEmpty { words = x } }
        .onChange(of: ear.on) { was, on in if was, !on, !words.isEmpty, got == nil, !typing { go() } }
    }
    private var input: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(first == "" ? "哪里不舒服" : "今天怎么样").font(.hei(32)).padding(.top, 34)
            Text(ear.on ? "我在听，说完停一下就行" : "说一句，或者打字。比如「只有半小时，膝盖有点酸」").font(.system(size: 15)).foregroundStyle(Color.mute).padding(.top, 5)
            HStack(alignment: .bottom, spacing: 10) {
                TextField("今天只有……", text: $words, axis: .vertical).font(.system(size: 18)).lineLimit(1...4).focused($typing).submitLabel(.done).padding(.horizontal, 16).padding(.vertical, 14).background(Color.slate, in: RoundedRectangle(cornerRadius: 18))
                Button { typing = false; if ear.on { ear.stop() } else { words = ""; ear.start() } } label: { Image(systemName: ear.on ? "stop.fill" : "mic.fill").font(.system(size: 19, weight: .semibold)).foregroundStyle(ear.on ? Color.ink : Color.chalk).frame(width: 52, height: 52).background(ear.on ? Color.chalk : Color.slate, in: Circle()) }.buttonStyle(Press()).accessibilityLabel(ear.on ? "不听了" : "说话")
            }.padding(.top, 20)
            if !trouble.isEmpty || !ear.trouble.isEmpty { Text(trouble.isEmpty ? ear.trouble : trouble).font(.system(size: 15)).foregroundStyle(Color.tired).lineSpacing(4).padding(.top, 12) }
            FlowChips(xs: first == "" ? ["膝盖不舒服", "腰不舒服", "肩膀不舒服"] : ["只有 20 分钟", "只有 30 分钟", "膝盖不舒服", "腰不舒服", "肩膀不舒服", "没有器械", "只有哑铃", "很累", "今天不练了"]) { w in ear.stop(); typing = false; words = w; go() }.padding(.top, 20)
            Spacer(minLength: 0)
            if busy { HStack(spacing: 10) { ProgressView(); Text("正在想").font(.system(size: 16)) }.frame(maxWidth: .infinity).padding(.bottom, 16) }
            BigButton(title: "改给我看") { ear.stop(); typing = false; go() }.opacity(words.isEmpty || busy ? 0.4 : 1).disabled(words.isEmpty || busy).padding(.bottom, 12)
        }.padding(.horizontal, 20)
    }
    private func go() {
        let x = words.trimmingCharacters(in: .whitespacesAndNewlines); guard !x.isEmpty, !busy else { return }
        trouble = ""
        let mine = Listen.read(x), s = store.data.settings
        // 短句子自己就听得懂；长的、听不懂的才问 AI
        guard AI.ready(s), !mine.some || x.count > 12 else { use(mine, x); return }
        busy = true
        Task { @MainActor in
            let a = await withTaskGroup(of: Ask?.self) { g -> Ask? in
                g.addTask { (try? await AI.ask(s, Listen.prompt(x))).flatMap(Listen.parse) }
                g.addTask { try? await Task.sleep(for: .seconds(12)); return nil }
                let r = await g.next() ?? nil; g.cancelAll(); return r
            }
            busy = false; use(a.map { $0.some ? $0 : mine } ?? mine, x)
        }
    }
    private func use(_ a: Ask, _ x: String) {
        guard a.some else { trouble = Listen.other(x).map { "\($0)不舒服，我还不会避开。会压到它的动作先别做，疼得厉害去看医生。" } ?? "没听懂。说说有多少时间、哪里不舒服、累不累，或者手边有什么器械。"; return }
        var r = store.fit(t, a); r.over.said = x
        withAnimation(.snappy) { got = (a, r.over, r.swap) }
    }
    private func result(_ g: (ask: Ask, over: Over, swap: (id: String, items: [PlanItem])?)) -> some View {
        let old = Engine.avoid(t.items, store.data.avoid, all: store.exercises), m0 = store.mins(old), m1 = store.mins(g.over.items), s0 = old.reduce(0) { $0 + $1.sets }, s1 = g.over.items.reduce(0) { $0 + $1.sets }
        let same = !g.over.loose && g.over.gone.isEmpty && g.over.items.map { [$0.ex, "\($0.sets)"] } == old.map { [$0.ex, "\($0.sets)"] }
        return VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "mic.fill").font(.system(size: 17, weight: .semibold)).foregroundStyle(Color.ink).frame(width: 40, height: 40).background(Color.chalk, in: Circle()).accessibilityHidden(true)
                        Text(broken(g.over.said)).font(.hei(24)).lineSpacing(6).fixedSize(horizontal: false, vertical: true).padding(.top, 4)
                    }.padding(.top, 32)
                    if same { Text("不用改，这样练大约 \(m1) 分钟，算上热身。").font(.system(size: 16)).foregroundStyle(Color.soft).padding(.top, 14).padding(.bottom, 10) }
                    else { HStack(spacing: 7) {
                        if m1 != m0 { Cut(t: "\(m0) 分钟", size: 16) }; Text("\(m1) 分钟").padding(.trailing, 8)
                        if s1 != s0 { Cut(t: "\(s0) 组", size: 16) }; Text("\(s1) 组").padding(.trailing, 8)
                        if let j = g.ask.joint { Text("不压\(j.rawValue)") } else if g.ask.tired { Text("少做一两次也算") }
                    }.font(.system(size: 16, weight: .bold)).lineLimit(1).minimumScaleFactor(0.75).padding(.top, 17).padding(.bottom, 9) }
                    ForEach(g.over.items) { i in if let e = store.ex(i.ex) { Hair(); row(i, e, g.over, old.first { $0.ex == i.ex }) } }
                    ForEach(g.over.gone, id: \.ex) { x in if let e = store.ex(x.ex) { Hair(); lost(e, x.why) } }
                    if let j = g.ask.joint { Text("\(j.rawValue)要是一直疼，这里先别练，去看医生。").font(.system(size: 14)).foregroundStyle(Color.mute).frame(maxWidth: .infinity).padding(.top, 18) }
                }.padding(.horizontal, 20).padding(.bottom, 16)
            }.scrollIndicators(.hidden)
            VStack(spacing: 2) {
                BigButton(title: "就这样练") { Feel.tap(store.data.settings); if same { store.dropOver(t.id) } else { store.use(t, g.over, g.swap) }; dismiss() }
                HStack(spacing: 0) {
                    Button("照原来的") { store.dropOver(t.id); dismiss() }.frame(maxWidth: .infinity).frame(height: 48)
                    Button("再说一句") { withAnimation(.snappy) { got = nil; words = "" } }.frame(maxWidth: .infinity).frame(height: 48)
                }.font(.system(size: 16, weight: .semibold)).foregroundStyle(Color.soft)
            }.padding(.horizontal, 20).padding(.top, 8)
        }
    }
    // 一行放不下就在逗号那里断开
    private func broken(_ s: String) -> String { guard s.count > 11, let i = s.firstIndex(where: { "，,".contains($0) }) else { return s }; return s[...i] + "\n" + s[s.index(after: i)...] }
    private func row(_ i: PlanItem, _ e: Exercise, _ o: Over, _ old: PlanItem?) -> some View {
        let from: Exercise? = o.was[e.id].flatMap(store.ex)
        return HStack(spacing: 10) {
            Fig(e: e, h: 68)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) { if let from { Cut(t: from.name, size: 15) }; Text(e.name).font(.system(size: 17.5, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7) }
                HStack(spacing: 4) { if let n = old?.sets, n != i.sets { Cut(t: "\(n)", size: 14) }; Text("\(i.sets) 组，\(e.perSide ? "每边" : "每组") \(i.reps) \(e.seconds ? "秒" : "次")" + (o.note[e.id].map { "，" + $0 } ?? "")).font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.75) }
            }
            Spacer(minLength: 2); Weight(e: e, kg: store.kg(e.id))
        }.frame(minHeight: 82).accessibilityElement(children: .combine)
    }
    private func lost(_ e: Exercise, _ why: String) -> some View {
        HStack(spacing: 10) {
            Fig(e: e, h: 54).frame(width: 83).opacity(0.4)
            VStack(alignment: .leading, spacing: 4) { Cut(t: e.name, size: 16); Text(why).font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.8) }
            Spacer(minLength: 0)
        }.frame(minHeight: 64).accessibilityElement(children: .combine)
    }
    private func stay(_ a: Ask) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Spacer()
            Text(a.sick ? "今天别练了" : "那今天不练").font(.hei(44))
            Text(a.sick ? "发烧、头晕、胸口疼的时候别练，会出事。先歇着。胸口疼、喘不上气，现在就去看医生。" : "后面的课往后挪，不用补。").font(.system(size: 17)).foregroundStyle(Color.soft).lineSpacing(6)
            Spacer()
            BigButton(title: a.sick ? "今天歇着" : "往后挪") { Feel.tap(store.data.settings); store.skipToday(); dismiss() }
            Button("算了，还是照原来的") { dismiss() }.font(.system(size: 16, weight: .semibold)).foregroundStyle(Color.soft).frame(maxWidth: .infinity).frame(height: 50)
        }.padding(.horizontal, 24).padding(.bottom, 8)
    }
}
// 会自己换行的一排小按钮
struct FlowChips: View {
    var xs: [String]
    var pick: (String) -> Void
    var body: some View { Wrap(gap: 8) { ForEach(xs, id: \.self) { x in Chip(title: x, on: false) { pick(x) } } } }
}
struct Wrap: Layout {
    var gap: CGFloat
    private func place(_ w: CGFloat, _ vs: Subviews) -> (CGSize, [CGPoint]) {
        var x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0, at: [CGPoint] = []
        for v in vs { let s = v.sizeThatFits(.unspecified); if x > 0, x + s.width > w { x = 0; y += line + gap; line = 0 }; at.append(.init(x: x, y: y)); x += s.width + gap; line = max(line, s.height) }
        return (CGSize(width: w, height: y + line), at)
    }
    func sizeThatFits(proposal p: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { place(p.width ?? 320, subviews).0 }
    func placeSubviews(in r: CGRect, proposal p: ProposedViewSize, subviews: Subviews, cache: inout ()) { for (v, a) in zip(subviews, place(r.width, subviews).1) { v.place(at: .init(x: r.minX + a.x, y: r.minY + a.y), proposal: .unspecified) } }
}

// MARK: 练完：下次怎么变
struct NextList: View {
    var s: Session
    @Environment(Store.self) private var store
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) { Text("下次这样练").font(.hei(20)); Spacer(); if let d = s.template.flatMap(store.nextDate) { Text(day(d)).font(.system(size: 14)).foregroundStyle(Color.mute) } }.padding(.bottom, 4)
            ForEach(Array(s.items.enumerated()), id: \.element.id) { k, l in if let e = store.ex(l.ex) { if k > 0 { Hair() }; row(l, e) } }
        }
    }
    private func day(_ d: Date) -> String { let c = Engine.cal.dateComponents([.month, .day], from: d); return "\(c.month ?? 1) 月 \(c.day ?? 1) 日，\(Engine.dayNames[Engine.weekday(d)])" }
    private func row(_ l: ExLog, _ e: Exercise) -> some View {
        let kg = store.kg(e.id), aim = store.data.flow?.aim[e.id] ?? l.reps, lo = Engine.band(e).lowerBound, hi = Engine.peak(e, kg: kg), unit = e.seconds ? "秒" : "次", heavier = abs(kg - l.top) > 0.01
        return HStack(spacing: 9) {
            Fig(e: e, h: s.items.count > 5 ? 50 : 58)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 7) { Text(e.name).font(.system(size: 16.5, weight: .bold)); if !heavier { Text(kg > 0 ? "\(Engine.num(kg)) 公斤" : "自重").font(.system(size: 14)).foregroundStyle(Color.mute) } }.lineLimit(1).minimumScaleFactor(0.7)
                HStack(spacing: 8) { Ladder(lo: lo, hi: hi, at: aim); Text(why(l, e, hi, unit)).font(.system(size: 13)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.75) }
            }
            Spacer(minLength: 2)
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                if heavier { if l.top > 0 { Cut(t: Engine.num(l.top), size: 19, num: true) }; big(Engine.num(kg), "公斤") }
                else { if aim != l.reps { Cut(t: "\(l.reps)", size: 19, num: true) }; big("\(aim)", unit) }
            }
        }.frame(minHeight: s.items.count > 5 ? 56 : 64).accessibilityElement(children: .combine)
    }
    private func big(_ v: String, _ u: String) -> some View { HStack(alignment: .firstTextBaseline, spacing: 4) { Text(v).font(.num(30)).contentTransition(.numericText()); Text(u).font(.system(size: 13)).foregroundStyle(Color.mute) }.fixedSize() }
    private func why(_ l: ExLog, _ e: Exercise, _ hi: Int, _ unit: String) -> String {
        let n = store.data.note[e.id] ?? ""
        if n.contains("没睡够") { return "没睡够，算完成" }
        if n.contains("退到") { return "退步了，先轻一点" }
        if n.contains("轻松") { return "你说轻松，加重" }
        if n.contains("全做满") { return "全做满了，加重" }
        if n.contains("少做了") { return "少做了几组，先一样" }
        if n.contains("吃力") { return "很吃力，先稳一稳" }
        return e.step > 0 ? "到 \(hi) \(unit)就加重" : "慢慢加到 \(hi) \(unit)"
    }
}
// 离加重还差几格
struct Ladder: View {
    var lo: Int, hi: Int, at: Int
    var body: some View {
        let n = hi - lo + 1
        Group {
            if n <= 8 { HStack(spacing: 4) { ForEach(0..<max(1, n), id: \.self) { i in Capsule().fill(Color.chalk.opacity(lo + i <= at ? 1 : 0.17)) } } }
            else { Capsule().fill(Color.chalk.opacity(0.17)).overlay(alignment: .leading) { GeometryReader { g in Capsule().fill(Color.chalk).frame(width: max(5, g.size.width * CGFloat(max(0, at - lo + 1)) / CGFloat(n))) } } }
        }.frame(width: 96, height: 5).accessibilityHidden(true)
    }
}
