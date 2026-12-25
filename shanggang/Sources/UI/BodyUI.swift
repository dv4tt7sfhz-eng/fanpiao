import SwiftUI
import PhotosUI
import ImageIO

// 月亮：睡满八小时就是满月，睡得少就缺一块
struct Moon: View {
    var lit: Double
    var off = false
    var body: some View {
        if ThingGPU.shared != nil { Thing(kind: .moon(lit)).aspectRatio(1, contentMode: .fit).opacity(off ? 0.28 : 1).accessibilityHidden(true) } else { flat }
    }
    private var flat: some View {
        Image("moon").resizable().scaledToFit().clipShape(Circle())
            // 明暗交界要软一点：叠七层，一层比一层窄（不用模糊，省电，老机器也画得出来）
            .overlay { ZStack { ForEach(0..<7, id: \.self) { i in Shade(lit: min(1, lit + Double(i) * 0.013)).fill(Color.ink.opacity(0.33)) } } }
            .clipShape(Circle()).overlay { Circle().strokeBorder(Color.chalk.opacity(0.08), lineWidth: 1) }
            .opacity(off ? 0.28 : 1).accessibilityHidden(true)
    }
    private struct Shade: Shape {
        var lit: Double
        var animatableData: Double { get { lit } set { lit = newValue } }
        func path(in r: CGRect) -> Path {
            let R = r.width / 2 + 6, n = 48
            guard lit < 0.995 else { return Path() }
            return Path { p in
                for i in 0...n { let y = -R + 2 * R * CGFloat(i) / CGFloat(n), w = sqrt(max(0, R * R - y * y)); let q = CGPoint(x: r.midX - w, y: r.midY + y); if i == 0 { p.move(to: q) } else { p.addLine(to: q) } }
                for i in (0...n).reversed() { let y = -R + 2 * R * CGFloat(i) / CGFloat(n), w = sqrt(max(0, R * R - y * y)); p.addLine(to: CGPoint(x: r.midX + CGFloat(1 - 2 * lit) * w, y: r.midY + y)) }
                p.closeSubpath()
            }
        }
    }
}

struct MemoRow: View {
    var m: Memo
    var from: String?
    @Environment(Store.self) private var store
    var body: some View {
        VStack(alignment: .leading, spacing: 5) { if let from { Text(from).font(.system(size: 14, weight: .bold)).foregroundStyle(Color.soft) }; Text(m.text).font(.system(size: 17)).lineSpacing(5).multilineTextAlignment(.leading).lineLimit(4); Text(dayText(m.at, now: store.clock())).font(.system(size: 14)).foregroundStyle(Color.mute) }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Color(hex: 0x101417), in: RoundedRectangle(cornerRadius: 18))
    }
}
struct MemoSheet: View {
    var memo: Memo?
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @FocusState private var on: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(memo == nil ? "写一条" : "改这条").font(.hei(30))
            TextEditor(text: $text).font(.system(size: 18)).lineSpacing(6).scrollContentBackground(.hidden).padding(12).background(Color.slate, in: RoundedRectangle(cornerRadius: 16)).focused($on)
                .overlay(alignment: .topLeading) { if text.isEmpty { Text("今天练得怎么样，想起什么写什么").font(.system(size: 18)).foregroundStyle(Color.mute).padding(.horizontal, 17).padding(.vertical, 20).allowsHitTesting(false) } }
            BigButton(title: "存下来", height: 56) { store.memo(text, id: memo?.id); dismiss() }.disabled(memo == nil && text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            if memo != nil { Button("删掉") { store.memo("", id: memo?.id); dismiss() }.font(.system(size: 16)).foregroundStyle(Color(hex: 0xFF7A70)).frame(maxWidth: .infinity).frame(height: 40) }
        }.padding(24).foregroundStyle(Color.chalk).presentationDetents([.medium, .large]).presentationBackground(Color(hex: 0x0E1113)).presentationDragIndicator(.visible)
        .onAppear { text = memo?.text ?? ""; on = true }
    }
}
struct MemosPage: View {
    @Environment(Store.self) private var store
    @State private var memo: Memo?
    @Environment(Nav.self) private var nav
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BackButton().padding(.leading, -12)
            Text("手记").font(.hei(42)).padding(.vertical, 6)
            Text("自己写的，和练的时候给动作写的备注，都在这里。").font(.system(size: 15)).foregroundStyle(Color.mute)
            ScrollView { VStack(spacing: 10) { ForEach(store.said) { x in Button { if let s = x.session { nav.path.append(.session(s)) } else { memo = store.data.memos.first { $0.id == x.id } } } label: { MemoRow(m: Memo(id: x.id, at: x.at, text: x.text), from: x.from) }.buttonStyle(Press()) } }.padding(.vertical, 10) }.scrollIndicators(.hidden)
        }.padding(.horizontal, 24).foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea()).sheet(item: $memo) { MemoSheet(memo: $0) }
    }
}
// 几点睡、几点起
struct SleepSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var bed = 23 * 60 + 30
    @State private var wake = 7 * 60 + 30
    var body: some View {
        let h = DayLog(bed: bed, wake: wake).hours ?? 0
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .center) { VStack(alignment: .leading, spacing: 4) { Text("昨晚睡了").font(.system(size: 17)).foregroundStyle(Color.soft); Text(Vital.hours(h)).font(.hei(34)).lineLimit(1).minimumScaleFactor(0.6) }; Spacer(); Moon(lit: Vital.moon(h)).frame(width: 96).animation(.snappy, value: h) }.padding(.bottom, 10)
            StepRow(title: "几点睡", value: Vital.clock(bed), minus: { bed = (bed + 1425) % 1440 }, plus: { bed = (bed + 15) % 1440 })
            StepRow(title: "几点起", value: Vital.clock(wake), minus: { wake = (wake + 1425) % 1440 }, plus: { wake = (wake + 15) % 1440 })
            Spacer(minLength: 8)
            BigButton(title: "记下来", height: 56) { store.setLog { $0.bed = bed; $0.wake = wake }; dismiss() }.disabled(h == 0)
            if store.todayLog.hours != nil { Button("去掉自己记的") { store.setLog { $0.bed = nil; $0.wake = nil }; dismiss() }.font(.system(size: 16)).foregroundStyle(Color.mute).frame(maxWidth: .infinity).frame(height: 40) }
        }.padding(24).foregroundStyle(Color.chalk).presentationDetents([.height(430)]).presentationBackground(Color(hex: 0x0E1113)).presentationDragIndicator(.visible)
        .onAppear { let s = store.slept(on: store.clock()); bed = ((s?.bed ?? store.data.goals.sleep) / 5) * 5; wake = ((s?.wake ?? 450) / 5) * 5 }
    }
}
struct WeighSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var kg = 65.0
    @State private var day = Date()
    @State private var was: Double?          // 和上次差太多，先问一句
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("记体重").font(.hei(30))
            HStack { round("minus", -0.1); Spacer(); HStack(alignment: .firstTextBaseline, spacing: 6) { Text(String(format: "%.1f", kg)).font(.num(84)).contentTransition(.numericText()).monospacedDigit(); Text("公斤").font(.system(size: 18)) }; Spacer(); round("plus", 0.1) }.frame(height: 104)
            HStack(spacing: 8) { ForEach([-5.0, -1, 1, 5], id: \.self) { d in Button { set(d) } label: { Text((d > 0 ? "+" : "−") + Engine.num(abs(d))).font(.num(22)).frame(maxWidth: .infinity).frame(height: 44).background(Color.slate, in: Capsule()) }.buttonStyle(Press()).accessibilityLabel(d > 0 ? "加 \(Engine.num(d)) 公斤" : "减 \(Engine.num(-d)) 公斤") } }
            DatePicker("哪天", selection: $day, in: ...store.clock(), displayedComponents: [.date]).font(.system(size: 17)).frame(height: 56).environment(\.locale, Locale(identifier: "zh_CN"))
            Spacer(minLength: 4)
            BigButton(title: "记下来", height: 56) { if let o = store.odd(kg, on: day) { was = o } else { keep() } }
        }.padding(24).foregroundStyle(Color.chalk).presentationDetents([.height(430)]).presentationBackground(Color(hex: 0x0E1113)).presentationDragIndicator(.visible)
        .onAppear { kg = store.data.weighs.last?.kg ?? store.data.body?.kg ?? 65; day = store.clock() }
        .confirmationDialog("上次是 \(Engine.num(was ?? 0)) 公斤，这次 \(Engine.num(kg)) 公斤，差得有点多。没写错吧？", isPresented: Binding(get: { was != nil }, set: { if !$0 { was = nil } }), titleVisibility: .visible) { Button("没错，记下来") { keep() }; Button("改一下", role: .cancel) {} }
    }
    private func keep() { store.weigh((kg * 10).rounded() / 10, on: Engine.cal.isDate(day, inSameDayAs: store.clock()) ? store.clock() : day); dismiss() }
    private func set(_ d: Double) { withAnimation(.snappy) { kg = min(250, max(25, ((kg + d) * 10).rounded() / 10)) } }
    private func round(_ i: String, _ d: Double) -> some View { RoundButton(icon: i, label: d > 0 ? "多 0.1 公斤" : "少 0.1 公斤", w: 60, h: 60) { set(d) } }
}

// MARK: 照片
enum Shots {
    static let dir: URL = { let u = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("照片"); try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true); return u }()
    static func add(_ im: UIImage, _ s: Store) {
        let f = UUID().uuidString + ".jpg"
        guard let d = im.small(1600).jpegData(compressionQuality: 0.84), (try? d.write(to: dir.appendingPathComponent(f), options: .atomic)) != nil else { return }
        let n = s.clock(); s.change { $0.shots.append(Shot(at: n, file: f)) }
    }
    static func remove(_ x: Shot, _ s: Store) { try? FileManager.default.removeItem(at: dir.appendingPathComponent(x.file)); s.change { $0.shots.removeAll { $0.id == x.id } } }
    static func load(_ file: String, _ side: CGFloat) -> UIImage? {
        if file.hasPrefix("asset:") { return UIImage(named: String(file.dropFirst(6))) }
        guard let src = CGImageSourceCreateWithURL(dir.appendingPathComponent(file) as CFURL, nil), let c = CGImageSourceCreateThumbnailAtIndex(src, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: side * 2, kCGImageSourceCreateThumbnailWithTransform: true] as CFDictionary) else { return nil }
        return UIImage(cgImage: c)
    }
}
struct ShotImage: View {
    var file: String
    var side: CGFloat
    @State private var im: UIImage?
    var body: some View {
        Color.slate.overlay { if let im { Image(uiImage: im).resizable().scaledToFill() } }.clipped()
            .task(id: file) { let f = file, s = side; im = await Task.detached { Shots.load(f, s) }.value }
    }
}
struct ShotsPage: View {
    @Environment(Store.self) private var store
    @State private var a: UUID?
    @State private var b: UUID?
    @State private var right = true          // 点下面的照片换哪一边
    @State private var drop: Shot?
    var body: some View {
        let xs = store.data.shots.sorted { $0.at < $1.at }, l = xs.first { $0.id == a } ?? xs.first, r = xs.first { $0.id == b } ?? xs.last
        VStack(alignment: .leading, spacing: 0) {
            BackButton().padding(.leading, -12)
            Text(l != nil && r != nil && l != r ? "隔了 \(abs(Engine.days(l!.at, r!.at))) 天" : "照片").font(.hei(42)).padding(.top, 6)
            Text(xs.count > 1 ? "点一边，再从下面挑一张换上去" : "再拍一张就能对比了").font(.system(size: 16)).foregroundStyle(Color.mute).padding(.bottom, 14)
            HStack(spacing: 10) { if let l { side(l, false) }; if let r, r != l { side(r, true) } }
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                    ForEach(xs.reversed()) { x in
                        Button { withAnimation(.snappy) { if right { b = x.id } else { a = x.id } } } label: { ShotImage(file: x.file, side: 220).aspectRatio(3 / 4, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 10)).overlay { if x == l || x == r { RoundedRectangle(cornerRadius: 10).strokeBorder(Color.chalk, lineWidth: 2.5) } } }.buttonStyle(Press())
                            .contextMenu { Button("删掉", systemImage: "trash", role: .destructive) { drop = x } }.accessibilityLabel(dayText(x.at, now: store.clock()))
                    }
                }.padding(.vertical, 16)
                Text("按住一张可以删掉。照片只在这台手机里，备份文件里没有。").font(.system(size: 14)).foregroundStyle(Color.mute).frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 20)
            }.scrollIndicators(.hidden)
        }.padding(.horizontal, 24).foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
            .confirmationDialog("删掉这张照片？删了就找不回来。", isPresented: Binding(get: { drop != nil }, set: { if !$0 { drop = nil } }), titleVisibility: .visible) { Button("删掉", role: .destructive) { if let d = drop { Shots.remove(d, store) }; drop = nil } }
    }
    private func side(_ x: Shot, _ isRight: Bool) -> some View {
        Button { withAnimation(.snappy) { right = isRight } } label: {
            ShotImage(file: x.file, side: 700).frame(maxWidth: .infinity).frame(height: 300).overlay(alignment: .bottomLeading) { Text(dayText(x.at, now: store.clock())).font(.system(size: 16, weight: .bold)).padding(12).shadow(color: .black, radius: 5) }
                .clipShape(RoundedRectangle(cornerRadius: 18)).overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(right == isRight ? Color.chalk : .clear, lineWidth: 2.5) }
        }.buttonStyle(Press()).accessibilityAddTraits(right == isRight ? .isSelected : [])
    }
}

// MARK: 趋势
struct TrendPage: View {
    @State var t: Trend
    @Environment(Store.self) private var store
    @State private var days = 28
    @State private var weigh = false
    @State private var goal = false
    var body: some View {
        let s = store.series(t, days: days), v = s.compactMap(\.v), avg = v.isEmpty ? 0 : v.reduce(0, +) / Double(v.count)
        VStack(alignment: .leading, spacing: 0) {
            BackButton().padding(.leading, -12)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text(words(v, avg)).font(.hei(38)).kerning(-0.5).lineSpacing(2).fixedSize(horizontal: false, vertical: true).padding(.top, 6)
                    ScrollViewReader { p in
                        ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(Trend.allCases, id: \.self) { x in Chip(title: x.rawValue, on: x == t) { withAnimation(.snappy) { t = x } }.id(x) } }.padding(.horizontal, 24) }.scrollIndicators(.hidden).padding(.horizontal, -24).padding(.top, 16).onAppear { p.scrollTo(t, anchor: .center) }
                    }
                    TrendChart(points: s, t: t, avg: avg, weekly: days > 31, now: store.clock(), goal: t == .kg ? store.data.goalKg : nil).id("\(t.rawValue)\(days)").frame(height: 236).padding(.top, 20)
                    HStack(spacing: 8) { ForEach([(28, "四周"), (84, "三个月"), (182, "半年")], id: \.0) { d in Chip(title: d.1, on: days == d.0) { withAnimation(.snappy) { days = d.0 } } } }.padding(.top, 16)
                    if days > 31 { Text(t == .train ? "一格是一周，加起来的分钟。" : "一格是一周，有记录的那几天的平均。").font(.system(size: 14)).foregroundStyle(Color.mute).padding(.top, 12) }
                    if t == .kg {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) { Text(store.data.goalKg.map { "目标 \(Engine.num($0)) 公斤" } ?? "还没有目标").font(.system(size: 17, weight: .bold)); Text(store.goalWords ?? "设一个，图上会画一条线，还能看一周变多少").font(.system(size: 14)).foregroundStyle(Color.mute).lineSpacing(3).fixedSize(horizontal: false, vertical: true) }; Spacer(minLength: 0)
                            Button { goal = true } label: { Text(store.data.goalKg == nil ? "设目标" : "改").font(.system(size: 15, weight: .bold)).padding(.horizontal, 17).frame(height: 42).background(Color.white.opacity(0.13), in: Capsule()) }.buttonStyle(Press()).accessibilityLabel(store.data.goalKg == nil ? "设目标" : "改目标")
                        }.padding(16).background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 20)).padding(.top, 18)
                        HStack { Text("每一次").font(.system(size: 20, weight: .bold)); Spacer(); Button("记体重") { weigh = true }.font(.system(size: 16)).foregroundStyle(Color.mute).frame(height: 44) }.padding(.top, 18)
                        ForEach(store.data.weighs.reversed().prefix(40)) { w in
                            HStack { Text(dayText(w.at, now: store.clock())).font(.system(size: 17)); Spacer(); Text(Engine.num(w.kg)).font(.num(26)); Text("公斤").font(.system(size: 14)).foregroundStyle(Color.mute); Button { withAnimation { store.unweigh(w.id) } } label: { Image(systemName: "xmark").font(.system(size: 13, weight: .bold)).foregroundStyle(Color.mute).frame(width: 40, height: 44) }.accessibilityLabel("删掉这次") }.frame(height: 48)
                        }
                    }
                }.padding(.bottom, 30)
            }.scrollIndicators(.hidden)
        }.padding(.horizontal, 24).foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea()).sheet(isPresented: $weigh) { WeighSheet() }.sheet(isPresented: $goal) { GoalSheet() }.onAppear { if arg("goalset") { goal = true } }
    }
    private func words(_ v: [Double], _ avg: Double) -> String {
        let when = days == 28 ? "这四周" : days == 84 ? "这三个月" : "这半年"
        guard let a = v.first, let b = v.last else { return "\(t.rawValue)\n还没有数据" }
        switch t {
        case .kg: let d = ((b - a) * 10).rounded() / 10; return "\(when)\n" + (v.count < 2 || abs(d) < 0.3 ? "体重很稳" : "\(d > 0 ? "重" : "轻")了 \(Engine.num(abs(d))) 公斤")
        case .mood: return "\(when)大多\n\(Vital.moods[min(4, max(0, Int(avg.rounded()) - 1))])"
        case .train: return "\(when)\n练了 \(Engine.num((v.reduce(0, +) / 60 * 10).rounded() / 10)) 小时"
        case .sleep: return "\(when)平均睡\n\(Vital.hours(avg))"
        case .rest: return "安静心率\n平均 \(t.text(avg)) 次"
        default: return "\(when)平均\n\(t.text(avg)) \(t.unit)"
        }
    }
}
// 一格一天或者一周。点一下看那一格的数
struct TrendChart: View {
    var points: [(date: Date, v: Double?)]
    var t: Trend
    var avg: Double
    var weekly: Bool
    var now: Date
    var goal: Double?
    @State private var pick: Int?
    var body: some View {
        let v = points.compactMap(\.v), hi = max(v.max() ?? 1, goal ?? -1), lo = t.line ? min(v.min() ?? 0, goal ?? .infinity) : 0, span = max(hi - lo, t == .kg ? 1 : t == .mood ? 2 : max(hi * 0.05, 0.1)), base = t.line ? lo - span * 0.2 : 0, top = t.line ? hi + span * 0.15 : hi * 1.04
        let sel = pick ?? points.lastIndex { $0.v != nil }
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if let sel, let x = points[sel].v { Text(t.text(x)).font(.num(40)).contentTransition(.numericText()); Text(t == .mood ? Vital.moods[min(4, max(0, Int(x.rounded()) - 1))] : t.unit).font(.system(size: 15)); Spacer(); Text(label(points[sel].date)).font(.system(size: 15)).foregroundStyle(Color.mute) } else { Text("—").font(.num(40)) }
            }.frame(height: 44)
            GeometryReader { g in
                let n = max(1, points.count), step = g.size.width / CGFloat(n), h = g.size.height
                let y: (Double) -> CGFloat = { h - h * CGFloat(($0 - base) / max(0.0001, top - base)) }
                ZStack(alignment: .topLeading) {
                    Rectangle().fill(Color(hex: 0x343B40)).frame(height: 1).offset(y: h - 1)
                    if !v.isEmpty, t != .train || weekly { Line().stroke(Color.mute.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [4, 4])).frame(height: 1).offset(y: y(avg)) }
                    if let goal, !v.isEmpty { Line().stroke(Color.chalk.opacity(0.85), style: StrokeStyle(lineWidth: 1.5)).frame(height: 1).offset(y: y(goal)); Text("目标 \(Engine.num(goal))").font(.system(size: 13, weight: .bold)).foregroundStyle(Color.chalk).fixedSize().offset(y: y(goal) + (goal < (v.last ?? goal) ? 5 : -21)) }
                    if t.line {
                        Path { p in var first = true; for i in points.indices { guard let x = points[i].v else { continue }; let c = CGPoint(x: (CGFloat(i) + 0.5) * step, y: y(x)); if first { p.move(to: c); first = false } else { p.addLine(to: c) } } }.stroke(Color.chalk, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                        ForEach(points.indices, id: \.self) { i in if let x = points[i].v { Circle().fill(i == sel ? Color.chalk : Color.ink).overlay(Circle().strokeBorder(Color.chalk, lineWidth: 2)).frame(width: i == sel ? 13 : 7, height: i == sel ? 13 : 7).position(x: (CGFloat(i) + 0.5) * step, y: y(x)) } }
                    } else {
                        ForEach(points.indices, id: \.self) { i in if let x = points[i].v, x > 0 { let bh = max(3, h - y(x)); UnevenRoundedRectangle(topLeadingRadius: 3, topTrailingRadius: 3).fill(Color.chalk.opacity(i == sel ? 1 : 0.42)).frame(width: max(3, step * 0.64), height: bh).position(x: (CGFloat(i) + 0.5) * step, y: h - bh / 2) } }
                    }
                }.contentShape(Rectangle()).gesture(DragGesture(minimumDistance: 0).onChanged { d in let i = min(n - 1, max(0, Int(d.location.x / step))); if points[i].v != nil, i != pick { pick = i; UISelectionFeedbackGenerator().selectionChanged() } })
            }
            HStack { if let a = points.first { Text(short(a.date)) }; Spacer(); if points.count > 8 { Text(short(points[points.count / 2].date)); Spacer() }; Text(weekly ? "这周" : "今天") }.font(.system(size: 13)).foregroundStyle(Color.mute)
        }.accessibilityElement(children: .ignore).accessibilityLabel("\(t.rawValue)，平均 \(t.text(avg)) \(t.unit)")
    }
    private func short(_ d: Date) -> String { let c = Engine.cal.dateComponents([.month, .day], from: d); return "\(c.month ?? 1)/\(c.day ?? 1)" }
    private func label(_ d: Date) -> String { weekly ? "到 \(short(d)) 的一周" : dayText(d, now: now) }
}
// 训练负荷
struct LoadPage: View {
    @Environment(Store.self) private var store
    var body: some View {
        let l = Vital.load(store.data.sessions, now: store.clock()), w = Vital.words(l)
        PhotoPage(name: "plates", head: 250, ratio: 16.0 / 9, back: true, bottom: false) {
            Text(w.0).font(.hei(44)).kerning(-0.5).lineSpacing(2)
            Text(w.1).font(.system(size: 17)).foregroundStyle(Color.soft).lineSpacing(5).padding(.top, 10)
            Text("最近七天").font(.system(size: 17, weight: .bold)).padding(.top, 26)
            bars(l.days, (0..<7).map { k in Engine.cal.date(byAdding: .day, value: k - 6, to: store.clock()).map { k == 6 ? "今天" : String(Engine.dayNames[Engine.weekday($0)].dropFirst()) } ?? "" }, last: true).frame(height: 128).padding(.top, 8)
            Text("最近六周").font(.system(size: 17, weight: .bold)).padding(.top, 26)
            bars(l.weeks, ["五周前", "四周前", "三周前", "两周前", "上周", "这周"], last: true, line: l.usual).frame(height: 128).padding(.top, 8)
            Text("练的分钟数乘上累的程度：轻松 3、适中 5、困难 7、竭尽全力 9。没选感觉的按适中算。虚线是你平时的一周。它只说明练得多还是少，不能说明会不会受伤，身上疼就停。").font(.system(size: 14)).foregroundStyle(Color.mute).lineSpacing(5).padding(.top, 24)
        }
    }
    private func bars(_ v: [Double], _ names: [String], last: Bool, line: Double? = nil) -> some View {
        let hi = max(v.max() ?? 1, line ?? 0, 1)
        return HStack(alignment: .bottom, spacing: 8) {
            ForEach(v.indices, id: \.self) { i in
                VStack(spacing: 6) {
                    Text(v[i] > 0 ? whole(v[i]) : "").font(.num(17)).lineLimit(1).fixedSize()
                    RoundedRectangle(cornerRadius: 5).fill(Color.chalk.opacity(i == v.count - 1 ? 1 : 0.42)).frame(height: max(v[i] > 0 ? 4 : 2, 78 * v[i] / hi))
                    Text(names[i]).font(.system(size: 13)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.7)
                }.frame(maxWidth: .infinity)
            }
        }.frame(maxHeight: .infinity, alignment: .bottom)
            .overlay(alignment: .bottom) { if let line { Line().stroke(Color.tired, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])).frame(height: 1).offset(y: -(22 + 78 * line / hi)) } }
    }
}
