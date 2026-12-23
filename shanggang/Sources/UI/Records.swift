import SwiftUI

// 记录：左边看训练，右边看身体
struct RecordsHome: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    var body: some View {
        ZStack(alignment: .top) {
            switch nav.recTab { case .train: RecordsPage(); case .body: BodyPage() }
            HStack {
                HStack(spacing: 0) {
                    ForEach(RecTab.allCases, id: \.self) { t in
                        Button { Feel.tick(store.data.settings); withAnimation(.snappy) { nav.recTab = t } } label: {
                            Text(t.rawValue).font(.system(size: 16, weight: .medium)).foregroundStyle(nav.recTab == t ? Color.ink : Color.chalk).padding(.horizontal, 18).frame(height: 38).background(nav.recTab == t ? Color.chalk : .clear, in: Capsule()).contentShape(Rectangle())
                        }.buttonStyle(Press()).accessibilityAddTraits(nav.recTab == t ? .isSelected : [])
                    }
                }.padding(3).background(.ultraThinMaterial, in: Capsule())
                Spacer()
            }.padding(.horizontal, 20).padding(.top, 4)
        }
    }
}

struct RecordsPage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var pick: String?
    @State private var running = false
    // 练得最多的动作排前面
    private var often: [Exercise] {
        var c: [String: Int] = [:]
        for s in store.data.sessions { for l in s.items where !l.done.isEmpty { c[l.ex, default: 0] += 1 } }
        let order = Dictionary(uniqueKeysWithValues: store.exercises.enumerated().map { ($1.id, $0) })
        let big = ["squat", "bench", "deadlift", "row"]
        return c.keys.compactMap(store.ex).sorted { a, b in
            let x = (c[a.id]! + (big.contains(a.id) ? 100 : 0)), y = (c[b.id]! + (big.contains(b.id) ? 100 : 0))
            return x != y ? x > y : (order[a.id] ?? 0) < (order[b.id] ?? 0)
        }
    }
    var body: some View {
        let list = often, cur = pick.flatMap { p in list.first { $0.id == p } } ?? list.first
        ScrollView {
            ZStack(alignment: .top) {
                GeometryReader { g in
                    Image("gym").resizable().scaledToFill().frame(width: g.size.width, height: g.size.width * 1.777).offset(y: -g.size.width * 0.3)
                        .overlay(LinearGradient(stops: [stop(0.15, 0), stop(0, 0.18), stop(0.78, 0.31), stop(1, 0.46)], startPoint: .top, endPoint: .bottom))
                }.accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Color.clear.frame(height: 224)
                    if let e = cur {
                        let c = Engine.curve(e, store.data.sessions), p = Array(c.points.suffix(6)), h = Engine.headline(e.name, p, c.kind)
                        Text(h.0 + "\n" + h.1).font(.hei(38)).kerning(-0.5).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                        ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(list) { x in Chip(title: x.name, on: x.id == e.id) { withAnimation(.snappy) { pick = x.id } } } }.padding(.horizontal, 24) }.scrollIndicators(.hidden).padding(.horizontal, -24).padding(.top, 14)
                        CurveView(points: p, now: store.clock()).frame(height: 176).padding(.top, 14)
                    } else {
                        Text("练一次\n就有记录了").font(.hei(38)).kerning(-0.5)
                        Text("每练完一次，这里会画出你每个动作的进步。").font(.system(size: 17)).foregroundStyle(Color.soft).padding(.top, 12).lineSpacing(5)
                    }
                    HStack {
                        Text("最近练的").font(.system(size: 15, weight: .medium)).foregroundStyle(Color(hex: 0xB4BBC0))
                        Spacer()
                        Button("补记有氧") { running = true }.font(.system(size: 15, weight: .medium)).frame(height: 44)
                    }.padding(.top, 16)
                    ForEach(store.data.sessions.sorted { $0.end > $1.end }.prefix(30)) { s in
                        Button { nav.path.append(.session(s.id)) } label: { SessionRow(s: s) }.buttonStyle(Press())
                    }
                }.padding(.horizontal, 24).padding(.bottom, 24)
            }
        }.scrollIndicators(.hidden).topFade(48).ignoresSafeArea(edges: .top).foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea()).sheet(isPresented: $running) { RunSheet() }
    }
}
struct SessionRow: View {
    var s: Session
    @Environment(Store.self) private var store
    var body: some View {
        HStack(spacing: 14) {
            Cover(name: photo(s.look)).brightness(0.05).frame(width: 68, height: 68).clipShape(RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 3) {
                Text(s.name).font(.system(size: 18, weight: .bold))
                Text("\(dayText(s.end, now: store.clock()))，\(s.run == nil ? "练" : s.run!.type == .run ? "跑" : "动")了 \(s.minutes) 分钟" + (s.records.isEmpty ? "" : "，破了纪录")).font(.system(size: 15)).foregroundStyle(Color.mute)
            }
            Spacer()
        }.frame(height: 80).contentShape(Rectangle())
    }
}
struct CurveView: View {
    var points: [Engine.Point]
    var now: Date
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, base = g.size.height - 30, lo = points.map(\.v).min() ?? 0, hi = points.map(\.v).max() ?? 1
            let at: (Int) -> CGPoint = { i in
                let x = points.count < 2 ? w / 2 : 22 + CGFloat(i) * (w - 48) / CGFloat(points.count - 1)
                let y = hi - lo < 0.001 ? base * 0.5 : base - 26 - CGFloat((points[i].v - lo) / (hi - lo)) * (base - 74)
                return CGPoint(x: x, y: y)
            }
            ZStack(alignment: .topLeading) {
                Rectangle().fill(Color(hex: 0x343B40)).frame(width: w, height: 1).offset(y: base)
                Path { p in for i in points.indices { if i == 0 { p.move(to: at(i)) } else { p.addLine(to: at(i)) } } }.stroke(Color.chalk, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                ForEach(points.indices, id: \.self) { i in
                    let last = i == points.count - 1, c = at(i)
                    Circle().fill(Color.chalk).frame(width: last ? 14 : 8, height: last ? 14 : 8).position(c)
                    Text(Engine.num(points[i].v)).font(.num(last ? 34 : 20)).fixedSize().position(x: c.x, y: c.y - (last ? 28 : 18))
                    Text(short(points[i].date)).font(.system(size: 13)).foregroundStyle(Color.mute).fixedSize().position(x: c.x, y: base + 16)
                }
            }
        }.accessibilityElement().accessibilityLabel(points.isEmpty ? "还没有数据" : "从 \(Engine.num(points[0].v)) 到 \(Engine.num(points[points.count - 1].v))")
    }
    private func short(_ d: Date) -> String {
        if Engine.days(d, now) == 0 { return "今天" }
        let c = Engine.cal.dateComponents([.month, .day], from: d); return "\(c.month ?? 1)/\(c.day ?? 1)"
    }
}
struct SessionPage: View {
    var id: UUID
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var remove = false
    var body: some View {
        ZStack(alignment: .top) {
            if let s = store.data.sessions.first(where: { $0.id == id }) {
                Backdrop(name: photo(s.look), lift: 60, stops: [stop(0.35, 0), stop(0.1, 0.12), stop(0.95, 0.3), stop(1, 0.36)])
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Color.clear.frame(height: 110)
                        Text(s.name).font(.hei(s.name.count > 5 ? 42 : 56)).kerning(-1.5).lineLimit(1).minimumScaleFactor(0.6)
                        Text("\(dayText(s.end, now: store.clock()))，用了 \(s.minutes) 分钟" + (s.setCount > 0 ? "，\(s.setCount) 组" : "") + (s.from.map { "，\($0)记的" } ?? "")).font(.system(size: 16)).foregroundStyle(Color.soft).padding(.bottom, 18)
                        if let r = s.run {
                            if r.km > 0 {
                                HStack(alignment: .firstTextBaseline, spacing: 8) { Text(Engine.num((r.km * 100).rounded() / 100)).font(.num(88)); Text("公里").font(.system(size: 20, weight: .medium)) }
                                Text("每公里 \(spoken(r.minutes * 60 / r.km))").font(.system(size: 18)).foregroundStyle(Color.soft)
                            }
                            let more = [r.hr.map { "平均心率 \(whole($0))" }, r.top.map { "最高 \(whole($0))" }, r.cadence.map { "一分钟 \(whole($0)) 步" }].compactMap { $0 }
                            if !more.isEmpty { Text(more.joined(separator: "，")).font(.system(size: 17)).foregroundStyle(Color.soft).padding(.top, 4) }
                            if let sp = r.splits, !sp.isEmpty {
                                let slow = sp.max() ?? 1
                                VStack(spacing: 0) { ForEach(sp.indices, id: \.self) { i in
                                    HStack(spacing: 12) { Text("第 \(i + 1) 公里").font(.system(size: 16)).frame(width: 92, alignment: .leading); GeometryReader { g in Capsule().fill(Color.chalk.opacity(0.85)).frame(width: max(6, g.size.width * sp[i] / slow)).frame(maxHeight: .infinity) }.frame(height: 8); Text(clockText(sp[i])).font(.num(22)).frame(width: 56, alignment: .trailing) }.frame(height: 38)
                                } }.padding(.top, 14)
                            }
                        }
                        Text("感觉怎么样").font(.system(size: 17, weight: .bold)).padding(.top, s.run == nil ? 0 : 18).padding(.bottom, 10)
                        EffortPick(value: Binding(get: { s.effort }, set: { store.setEffort(s.id, $0) })).padding(.bottom, 14)
                        ForEach(s.items) { l in
                            if let e = store.ex(l.ex) {
                                HStack(alignment: .top, spacing: 14) {
                                    Thumb(name: "gear-" + e.photo, size: 60)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(e.name + (s.records.contains(e.id) ? "，新纪录" : "")).font(.system(size: 18, weight: .bold))
                                        Text(brief(l.done, e)).font(.system(size: 15)).foregroundStyle(Color.mute).lineSpacing(4)
                                    }
                                    Spacer(minLength: 0)
                                }.padding(.vertical, 9)
                            }
                        }
                        Button("删掉这次记录") { remove = true }.font(.system(size: 16)).foregroundStyle(Color(hex: 0xFF7A70)).frame(maxWidth: .infinity).frame(height: 60).padding(.top, 14)
                    }.padding(.horizontal, 24)
                }.scrollIndicators(.hidden)
            }
            HStack { BackButton(); Spacer() }.padding(.horizontal, 12)
        }.foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
            .confirmationDialog("删掉这次记录？删了就找不回来。", isPresented: $remove, titleVisibility: .visible) { Button("删掉", role: .destructive) { dismiss(); store.removeSession(id) } }
    }
}
// 57.5 公斤：8、8、8、8 次
func brief(_ d: [SetLog], _ e: Exercise) -> String {
    var g: [(Double, [Int])] = []
    for s in d { if let k = g.last?.0, k == s.kg { g[g.count - 1].1.append(s.reps) } else { g.append((s.kg, [s.reps])) } }
    return g.map { ($0.0 == 0 ? "" : "\(Engine.num($0.0)) 公斤：") + $0.1.map(String.init).joined(separator: "、") + (e.seconds ? " 秒" : " 次") }.joined(separator: "\n")
}
struct RunSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var km = 5.0
    @State private var min = 30.0
    @State private var day = Date()
    @State private var kind = CardioKind.run
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("补记有氧").font(.hei(30))
            ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(CardioKind.allCases, id: \.self) { k in Chip(title: k.rawValue, on: kind == k) { kind = k } } }.padding(.horizontal, 24) }.scrollIndicators(.hidden).padding(.horizontal, -24).padding(.vertical, 6)
            if kind.hasDistance { StepRow(title: "几公里", value: Engine.num(km), minus: { km = max(0, km - 0.5) }, plus: { km = Swift.min(200, km + 0.5) }) }
            StepRow(title: "用了几分钟", value: Engine.num(min), minus: { min = max(1, min - 1) }, plus: { min = Swift.min(900, min + 1) })
            DatePicker("哪天", selection: $day, in: ...store.clock(), displayedComponents: [.date]).font(.system(size: 17)).frame(height: 56).environment(\.locale, Locale(identifier: "zh_CN"))
            Spacer(minLength: 8)
            BigButton(title: "记下来", height: 56) { store.addRun(km: kind.hasDistance ? km : 0, minutes: min, on: day, kind: kind); dismiss() }
        }.padding(24).foregroundStyle(Color.chalk).presentationDetents([.height(460)]).presentationBackground(Color(hex: 0x0E1113)).presentationDragIndicator(.visible).onAppear { day = store.clock() }
    }
}
