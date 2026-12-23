import SwiftUI
import PhotosUI
import ImageIO

// 月亮：睡满八小时就是满月，睡得少就缺一块
struct Moon: View {
    var lit: Double
    var off = false
    var body: some View {
        Image("moon").resizable().scaledToFit().clipShape(Circle())
            .overlay { Shade(lit: lit).fill(Color.ink.opacity(0.94)).blur(radius: 5) }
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

// 记录里的「身体」
struct BodyPage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var sleep = false
    @State private var weigh = false
    @State private var memo: Memo?
    @State private var newMemo = false
    @State private var pick: PhotosPickerItem?
    @State private var camera = false
    @State private var library = false
    var body: some View {
        let s = store.slept(on: store.clock())
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                head(s)
                mood.padding(.top, 26)
                weight.padding(.top, 26)
                highs.padding(.top, 28)
                shots.padding(.top, 28)
                memos.padding(.top, 28)
            }.padding(.horizontal, 24).padding(.bottom, 28)
        }.scrollIndicators(.hidden).defaultScrollAnchor(arg("bodymore") ? .bottom : .top).topFade().ignoresSafeArea(edges: .top).foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
        .sheet(isPresented: $sleep) { SleepSheet() }.sheet(isPresented: $weigh) { WeighSheet() }
        .sheet(item: $memo) { MemoSheet(memo: $0) }.sheet(isPresented: $newMemo) { MemoSheet(memo: nil) }
        .photosPicker(isPresented: $library, selection: $pick, matching: .images)
        .fullScreenCover(isPresented: $camera) { Camera { im in camera = false; if let im { Shots.add(im, store) } }.ignoresSafeArea() }
        .onChange(of: pick) { _, x in Task { if let d = try? await x?.loadTransferable(type: Data.self), let im = UIImage(data: d) { Shots.add(im, store) }; pick = nil } }
        .onAppear { if arg("sleep") { sleep = true } }
    }
    // 昨晚睡得怎么样
    private func head(_ s: (hours: Double, bed: Int?, wake: Int?, mine: Bool)?) -> some View {
        ZStack(alignment: .bottomLeading) {
            GeometryReader { g in Moon(lit: Vital.moon(s?.hours ?? 8), off: s == nil).frame(width: g.size.width * 0.74).position(x: g.size.width * 0.72, y: 196) }
            VStack(alignment: .leading, spacing: 0) {
                Text(s == nil ? "昨晚睡得\n怎么样" : "昨晚睡了\n\(Vital.hours(s!.hours))").font(.hei(38)).kerning(-0.5).lineSpacing(2).fixedSize(horizontal: false, vertical: true).shadow(color: .black.opacity(0.7), radius: 12)
                if let s {
                    Text([s.bed.flatMap { b in s.wake.map { "\(Vital.clock(b)) 睡，\(Vital.clock($0)) 起" } }, store.sleepWords(s.hours)].compactMap { $0 }.joined(separator: "。")).font(.system(size: 16)).foregroundStyle(Color.soft).padding(.top, 8)
                    HStack(spacing: 8) { pill(s.mine ? "改" : "自己记") { sleep = true }; pill("看趋势") { nav.path.append(.trend(.sleep)) } }.padding(.top, 14)
                } else {
                    BigButton(title: "记一下睡觉", height: 54) { sleep = true }.padding(.top, 16)
                }
            }
        }.frame(height: 372, alignment: .bottom)
    }
    private func pill(_ t: String, _ f: @escaping () -> Void) -> some View { Button(action: f) { Text(t).font(.system(size: 15, weight: .medium)).padding(.horizontal, 18).frame(height: 40).background(Color.slate, in: Capsule()) }.buttonStyle(Press()) }
    private func title(_ t: String, _ b: String? = nil, _ f: (() -> Void)? = nil) -> some View {
        HStack { Text(t).font(.system(size: 20, weight: .bold)); Spacer(); if let b, let f { Button(b, action: f).font(.system(size: 16)).foregroundStyle(Color.mute).frame(minWidth: 60, minHeight: 44, alignment: .trailing) } }.frame(height: 44)
    }
    private var mood: some View {
        let l = store.todayLog
        return VStack(alignment: .leading, spacing: 0) {
            title("今天感觉", "趋势") { nav.path.append(.trend(.mood)) }
            HStack(spacing: 6) {
                ForEach(1...5, id: \.self) { i in
                    Button { Feel.tick(store.data.settings); withAnimation(.snappy) { store.setLog { $0.mood = $0.mood == i ? nil : i } } } label: {
                        Text(Vital.moods[i - 1]).font(.system(size: 15, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(l.mood == i ? Color.ink : Color.chalk).frame(maxWidth: .infinity).frame(height: 48).background(l.mood == i ? Color.chalk : Color.slate, in: RoundedRectangle(cornerRadius: 14))
                    }.buttonStyle(Press()).accessibilityAddTraits(l.mood == i ? .isSelected : [])
                }
            }
            ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(Vital.tags.filter { $0 != "经期" || store.data.body?.male != true }, id: \.self) { t in let on = l.tags.contains(t); Chip(title: t, on: on) { withAnimation(.snappy) { store.setLog { x in if on { x.tags.removeAll { $0 == t } } else { x.tags.append(t) } } } } } }.padding(.horizontal, 24) }.scrollIndicators(.hidden).padding(.horizontal, -24).padding(.top, 10)
        }
    }
    private var weight: some View {
        let l = store.data.weighs.last
        return Slab(pad: 0) {
            HStack(spacing: 0) {
                Cover(name: "scale").frame(width: 96, height: 104)
                Button { nav.path.append(.trend(.kg)) } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        if let l { HStack(alignment: .firstTextBaseline, spacing: 5) { Text(Engine.num(l.kg)).font(.num(42)).contentTransition(.numericText()); Text("公斤").font(.system(size: 15)).foregroundStyle(Color.mute) } } else { Text("还没称过体重").font(.system(size: 18, weight: .bold)) }
                        Text(store.weighWords).font(.system(size: 15)).foregroundStyle(Color.soft).lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.leading)
                    }.padding(.leading, 14).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                }.buttonStyle(Press())
                Button { weigh = true } label: { Image(systemName: "plus").font(.system(size: 18, weight: .bold)).frame(width: 44, height: 44).background(Color.slate, in: Circle()) }.buttonStyle(Press()).padding(.horizontal, 14).accessibilityLabel("记体重")
            }
        }.clipShape(RoundedRectangle(cornerRadius: 20))
    }
    private var highs: some View {
        let h = store.highs
        return VStack(alignment: .leading, spacing: 0) {
            title("今天和平时比", "全部趋势") { nav.path.append(.trend(.steps)) }
            if h.isEmpty { Text("再记三天，这里会告诉你今天和平时差多少。").font(.system(size: 16)).foregroundStyle(Color.mute).lineSpacing(5) }
            ForEach(h) { x in
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) { Text(x.title).font(.system(size: 17, weight: .medium)); Text(x.text).font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.75) }
                    Spacer(minLength: 6); number(x.value)
                }.frame(height: 60).accessibilityElement(children: .combine)
            }
        }
    }
    private func number(_ s: String) -> some View { let p = s.split(separator: " ", maxSplits: 1).map(String.init); return HStack(alignment: .firstTextBaseline, spacing: 4) { Text(p[0]).font(.num(28)); Text(p.count > 1 ? p[1] : "").font(.system(size: 13)).foregroundStyle(Color.mute) }.fixedSize() }
    private var shots: some View {
        let xs = store.data.shots.sorted { $0.at > $1.at }
        return VStack(alignment: .leading, spacing: 6) {
            title("照片", xs.count >= 2 ? "对比" : nil) { nav.path.append(.shots) }
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    Menu { Button("拍一张", systemImage: "camera") { if UIImagePickerController.isSourceTypeAvailable(.camera) { camera = true } else { library = true } }; Button("从相册选", systemImage: "photo") { library = true } } label: {
                        VStack(spacing: 8) { Image(systemName: "camera.fill").font(.system(size: 22)); Text("加一张").font(.system(size: 14)) }.frame(width: 96, height: 128).background(Color.slate, in: RoundedRectangle(cornerRadius: 14))
                    }
                    ForEach(xs.prefix(12)) { x in
                        Button { nav.path.append(.shots) } label: { ShotImage(file: x.file, side: 300).frame(width: 96, height: 128).overlay(alignment: .bottomLeading) { Text(dayText(x.at, now: store.clock())).font(.system(size: 13, weight: .bold)).padding(8).shadow(color: .black, radius: 4) }.clipShape(RoundedRectangle(cornerRadius: 14)) }.buttonStyle(Press())
                    }
                }.padding(.horizontal, 24)
            }.scrollIndicators(.hidden).padding(.horizontal, -24)
            if xs.isEmpty { Text("每个月同一个地方、同一个姿势拍一张，变化看得最清楚。只存在这台手机里。").font(.system(size: 15)).foregroundStyle(Color.mute).lineSpacing(5).padding(.top, 4) }
        }
    }
    private var memos: some View {
        let xs = store.data.memos.sorted { $0.at > $1.at }
        return VStack(alignment: .leading, spacing: 8) {
            title("手记", xs.count > 3 ? "全部" : nil) { nav.path.append(.memos) }
            Button { newMemo = true } label: {
                ZStack(alignment: .leading) {
                    Cover(name: "memo", y: 0.42).frame(height: 96); LinearGradient(colors: [Color.ink.opacity(0.9), Color.ink.opacity(0.35)], startPoint: .leading, endPoint: .trailing)
                    Text("写一条").font(.system(size: 18, weight: .bold)).padding(.leading, 18)
                }.frame(height: 96).clipShape(RoundedRectangle(cornerRadius: 20))
            }.buttonStyle(Press())
            ForEach(xs.prefix(3)) { m in Button { memo = m } label: { MemoRow(m: m) }.buttonStyle(Press()) }
        }
    }
}
struct MemoRow: View {
    var m: Memo
    @Environment(Store.self) private var store
    var body: some View {
        VStack(alignment: .leading, spacing: 5) { Text(m.text).font(.system(size: 17)).lineSpacing(5).multilineTextAlignment(.leading).lineLimit(4); Text(dayText(m.at, now: store.clock())).font(.system(size: 14)).foregroundStyle(Color.mute) }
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
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BackButton().padding(.leading, -12)
            Text("手记").font(.hei(42)).padding(.vertical, 6)
            ScrollView { VStack(spacing: 10) { ForEach(store.data.memos.sorted { $0.at > $1.at }) { m in Button { memo = m } label: { MemoRow(m: m) }.buttonStyle(Press()) } }.padding(.vertical, 10) }.scrollIndicators(.hidden)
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
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("记体重").font(.hei(30))
            HStack { round("minus", -0.1); Spacer(); HStack(alignment: .firstTextBaseline, spacing: 6) { Text(String(format: "%.1f", kg)).font(.num(84)).contentTransition(.numericText()).monospacedDigit(); Text("公斤").font(.system(size: 18)) }; Spacer(); round("plus", 0.1) }.frame(height: 104)
            HStack(spacing: 8) { ForEach([-5.0, -1, 1, 5], id: \.self) { d in Button { set(d) } label: { Text((d > 0 ? "+" : "−") + Engine.num(abs(d))).font(.num(22)).frame(maxWidth: .infinity).frame(height: 44).background(Color.slate, in: Capsule()) }.buttonStyle(Press()).accessibilityLabel(d > 0 ? "加 \(Engine.num(d)) 公斤" : "减 \(Engine.num(-d)) 公斤") } }
            DatePicker("哪天", selection: $day, in: ...store.clock(), displayedComponents: [.date]).font(.system(size: 17)).frame(height: 56).environment(\.locale, Locale(identifier: "zh_CN"))
            Spacer(minLength: 4)
            BigButton(title: "记下来", height: 56) { store.weigh((kg * 10).rounded() / 10, on: Engine.cal.isDate(day, inSameDayAs: store.clock()) ? store.clock() : day); dismiss() }
        }.padding(24).foregroundStyle(Color.chalk).presentationDetents([.height(430)]).presentationBackground(Color(hex: 0x0E1113)).presentationDragIndicator(.visible)
        .onAppear { kg = store.data.weighs.last?.kg ?? store.data.body?.kg ?? 65; day = store.clock() }
    }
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
                Text("按住一张可以删掉。照片只在这台手机里，备份文件里没有。").font(.system(size: 14)).foregroundStyle(Color.mute).padding(.bottom, 20)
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
                    TrendChart(points: s, t: t, avg: avg, weekly: days > 31, now: store.clock()).id("\(t.rawValue)\(days)").frame(height: 236).padding(.top, 20)
                    HStack(spacing: 8) { ForEach([(28, "四周"), (84, "三个月"), (182, "半年")], id: \.0) { d in Chip(title: d.1, on: days == d.0) { withAnimation(.snappy) { days = d.0 } } } }.padding(.top, 16)
                    if days > 31 { Text(t == .train ? "一格是一周，加起来的分钟。" : "一格是一周，有记录的那几天的平均。").font(.system(size: 14)).foregroundStyle(Color.mute).padding(.top, 12) }
                    if t == .kg {
                        HStack { Text("每一次").font(.system(size: 20, weight: .bold)); Spacer(); Button("记体重") { weigh = true }.font(.system(size: 16)).foregroundStyle(Color.mute).frame(height: 44) }.padding(.top, 18)
                        ForEach(store.data.weighs.reversed().prefix(40)) { w in
                            HStack { Text(dayText(w.at, now: store.clock())).font(.system(size: 17)); Spacer(); Text(Engine.num(w.kg)).font(.num(26)); Text("公斤").font(.system(size: 14)).foregroundStyle(Color.mute); Button { withAnimation { store.unweigh(w.id) } } label: { Image(systemName: "xmark").font(.system(size: 13, weight: .bold)).foregroundStyle(Color.mute).frame(width: 40, height: 44) }.accessibilityLabel("删掉这次") }.frame(height: 48)
                        }
                    }
                }.padding(.bottom, 30)
            }.scrollIndicators(.hidden)
        }.padding(.horizontal, 24).foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea()).sheet(isPresented: $weigh) { WeighSheet() }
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
    @State private var pick: Int?
    var body: some View {
        let v = points.compactMap(\.v), hi = v.max() ?? 1, lo = t.line ? (v.min() ?? 0) : 0, span = max(hi - lo, t == .kg ? 1 : t == .mood ? 2 : max(hi * 0.05, 0.1)), base = t.line ? lo - span * 0.2 : 0, top = t.line ? hi + span * 0.15 : hi * 1.04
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
        ZStack(alignment: .top) {
            Backdrop(name: "plates", lift: 40, stops: [stop(0.35, 0), stop(0.05, 0.14), stop(0.2, 0.26), stop(1, 0.46)])
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Color.clear.frame(height: 190)
                    Text(w.0).font(.hei(44)).kerning(-0.5).lineSpacing(2)
                    Text(w.1).font(.system(size: 17)).foregroundStyle(Color.soft).lineSpacing(5).padding(.top, 10)
                    Text("最近七天").font(.system(size: 17, weight: .bold)).padding(.top, 26)
                    bars(l.days, (0..<7).map { k in Engine.cal.date(byAdding: .day, value: k - 6, to: store.clock()).map { k == 6 ? "今天" : String(Engine.dayNames[Engine.weekday($0)].dropFirst()) } ?? "" }, last: true).frame(height: 128).padding(.top, 8)
                    Text("最近六周").font(.system(size: 17, weight: .bold)).padding(.top, 26)
                    bars(l.weeks, ["五周前", "四周前", "三周前", "两周前", "上周", "这周"], last: true, line: l.usual).frame(height: 128).padding(.top, 8)
                    Text("练的分钟数乘上累的程度：轻松 3、适中 5、困难 7、竭尽全力 9。没选感觉的按适中算。虚线是你平时的一周。它只说明练得多还是少，不能说明会不会受伤，身上疼就停。").font(.system(size: 14)).foregroundStyle(Color.mute).lineSpacing(5).padding(.top, 24)
                }.padding(.horizontal, 24).padding(.bottom, 30)
            }.scrollIndicators(.hidden)
            HStack { BackButton(); Spacer() }.padding(.horizontal, 12)
        }.foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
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
