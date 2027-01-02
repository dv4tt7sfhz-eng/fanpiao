import SwiftUI
import PhotosUI

// 记录：体重、照片、睡觉、吃喝、心情、动作进步、最近练的，一页往下滑
struct RecordsHome: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    enum Sheet: String, Identifiable { case sleep, weigh, memo, run, past; var id: String { rawValue } }
    @State private var sheet: Sheet?
    @State private var memo: Memo?
    @State private var past: Session?
    @State private var days = 28
    @State private var pick: String?
    @State private var photoPick: PhotosPickerItem?
    @State private var camera = false
    @State private var library = false
    var body: some View {
        GeometryReader { g in
            ScrollView {
                ZStack(alignment: .top) {
                    Wall()
                    VStack(alignment: .leading, spacing: 0) {
                        Color.clear.frame(height: g.safeAreaInsets.top + 2)
                        HStack(spacing: 18) {
                            Text("记录").font(.hei(36)).kerning(-1); Spacer(minLength: 4)
                            ForEach([(28, "四周"), (84, "三个月"), (365, "一年")], id: \.0) { d in
                                Button { Feel.tick(store.data.settings); withAnimation(.snappy) { days = d.0 } } label: { Text(d.1).font(.system(size: 15, weight: days == d.0 ? .bold : .medium)).foregroundStyle(days == d.0 ? Color.chalk : Color.mute).frame(height: 44).contentShape(Rectangle()) }.buttonStyle(Press()).accessibilityAddTraits(days == d.0 ? .isSelected : [])
                            }
                        }.padding(.horizontal, 18)
                        if arg("photo") { lifts.padding(.top, 14).onAppear { let a = ProcessInfo.processInfo.arguments; if let i = a.firstIndex(of: "-sgMove"), i + 1 < a.count { pick = a[i + 1] } } }      // 截图用
                        weight.padding(.top, 6)
                        shots.padding(.top, 18)
                        HStack(spacing: 11) { sleep; eat }.padding(.horizontal, 18).padding(.top, 16)
                        mood.padding(.top, 20)
                        lifts.padding(.top, 24)
                        recent.padding(.horizontal, 18).padding(.top, 22)
                        highs.padding(.horizontal, 18).padding(.top, 22)
                        memos.padding(.horizontal, 18).padding(.top, 22)
                        Color.clear.frame(height: 84)
                    }
                }.contentShape(Rectangle()).turns()
            }.scrollIndicators(.hidden).defaultScrollAnchor(arg("bodymore") ? .bottom : .top).topFade().ignoresSafeArea(edges: .top)
        }
        .overlay(alignment: .bottomTrailing) {
            Menu {
                Button("记体重", systemImage: "scalemass") { sheet = .weigh }
                Button("记睡觉", systemImage: "moon") { sheet = .sleep }
                Button("拍照片", systemImage: "camera") { if UIImagePickerController.isSourceTypeAvailable(.camera) { camera = true } else { library = true } }
                Button("从相册选照片", systemImage: "photo") { library = true }
                Button("写手记", systemImage: "square.and.pencil") { sheet = .memo }
                Button("补记力量训练", systemImage: "dumbbell") { sheet = .past }
                Button("补记有氧", systemImage: "figure.run") { sheet = .run }
            } label: { Image(systemName: "plus").font(.system(size: 23, weight: .semibold)).foregroundStyle(Color.ink).frame(width: 58, height: 58).background(Color.chalk, in: Circle()).shadow(color: .black.opacity(0.5), radius: 12, y: 4) }
                .accessibilityLabel("记一笔").padding(.trailing, 20).padding(.bottom, 10)
        }
        .foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
        .sheet(item: $sheet) { s in switch s { case .sleep: SleepSheet(); case .weigh: WeighSheet(); case .memo: MemoSheet(memo: nil); case .run: RunSheet(); case .past: PastSheet { x in Task { try? await Task.sleep(for: .seconds(0.4)); past = x } } } }
        .fullScreenCover(item: $past) { EditSession(fresh: true, s: $0) }
        .sheet(item: $memo) { MemoSheet(memo: $0) }
        .photosPicker(isPresented: $library, selection: $photoPick, matching: .images)
        .fullScreenCover(isPresented: $camera) { Camera { im in camera = false; if let im { Shots.add(im, store) } }.ignoresSafeArea() }
        .onChange(of: photoPick) { _, x in Task { if let d = try? await x?.loadTransferable(type: Data.self), let im = UIImage(data: d) { Shots.add(im, store) }; photoPick = nil } }
        .onAppear { if arg("sleep") { sheet = .sleep } }
    }
    private func head(_ t: String, _ b: String? = nil, _ f: (() -> Void)? = nil) -> some View {
        HStack { Text(t).font(.system(size: 20, weight: .bold)); Spacer(); if let b, let f { Button(b, action: f).font(.system(size: 15)).foregroundStyle(Color.mute).frame(minWidth: 56, minHeight: 44, alignment: .trailing) } }.frame(height: 44)
    }

    // 体重：大数字和一条顺滑的线
    private var span: [Weigh] { let n = store.clock(); return store.data.weighs.filter { Engine.days($0.at, n) <= days } }
    @ViewBuilder private var weight: some View {
        let xs = span
        if let l = store.data.weighs.last {
            Button { nav.path.append(.trend(.kg)) } label: {
                VStack(spacing: 0) {
                    HStack(alignment: .top) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) { Text(Engine.num(l.kg)).font(.num(86)).contentTransition(.numericText()); Text("公斤").font(.system(size: 15)).foregroundStyle(Color.mute) }.frame(height: 82)
                        Spacer(minLength: 4)
                        if xs.count > 1 {
                            let d = ((xs[xs.count - 1].kg - xs[0].kg) * 10).rounded() / 10
                            VStack(alignment: .trailing, spacing: 3) { Text((days == 28 ? "四周" : days == 84 ? "三个月" : "一年") + (abs(d) < 0.1 ? "" : d > 0 ? "多了" : "少了")).font(.system(size: 14)).foregroundStyle(Color.mute); Text(abs(d) < 0.1 ? "没变" : "\(Engine.num(abs(d))) 公斤").font(.system(size: 17, weight: .bold)) }.padding(.top, 13)
                        }
                    }.padding(.horizontal, 18)
                    if xs.count > 1 { Slope(points: xs.map { ($0.at, $0.kg) }, now: store.clock()).frame(height: 138) }
                    if let g = store.goalWords { Text(g).font(.system(size: 15)).foregroundStyle(Color.soft).multilineTextAlignment(.leading).lineSpacing(3).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 18).padding(.top, 10) }
                    if xs.count <= 1 { Text("再称一次，这里就会连成一条线。").font(.system(size: 15)).foregroundStyle(Color.mute).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 18).padding(.top, 8) }
                }.contentShape(Rectangle())
            }.door(.trend(.kg), 18).buttonStyle(Press()).accessibilityElement(children: .ignore).accessibilityLabel("体重 \(Engine.num(l.kg)) 公斤，\(store.weighWords)").accessibilityAddTraits(.isButton)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Text("先称一次体重").font(.hei(30)); Text("每周称一两次就够了，这里会画出变化。").font(.system(size: 16)).foregroundStyle(Color.soft)
                BigButton(title: "记体重", height: 54) { sheet = .weigh }.padding(.top, 8)
            }.padding(.horizontal, 18).padding(.top, 14)
        }
    }
    // 身材照片，下面写着那几天的体重
    private var shots: some View {
        let xs = store.data.shots.sorted { $0.at < $1.at }
        return ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 11) {
                ForEach(xs.suffix(16)) { x in
                    let c = Engine.cal.dateComponents([.month, .day], from: x.at), w = store.data.weighs.min { abs($0.at.timeIntervalSince(x.at)) < abs($1.at.timeIntervalSince(x.at)) }.flatMap { abs(Engine.days($0.at, x.at)) <= 5 ? $0.kg : nil }
                    Button { nav.path.append(.shots) } label: {
                        VStack(spacing: 6) {
                            ShotImage(file: x.file, side: 330).frame(width: 112, height: 146).clipShape(RoundedRectangle(cornerRadius: 16)).overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(.white.opacity(0.1), lineWidth: 0.8) }
                            HStack { Text("\(c.month ?? 1)/\(c.day ?? 1)").font(.system(size: 13)).foregroundStyle(Color.mute); Spacer(); if let w { Text(Engine.num(w)).font(.num(18)) } }.frame(width: 110)
                        }
                    }.door(.shots, 18).buttonStyle(Press()).accessibilityElement(children: .ignore).accessibilityLabel("\(dayText(x.at, now: store.clock()))拍的照片").accessibilityAddTraits(.isButton)
                }
                Menu { Button("拍一张", systemImage: "camera") { if UIImagePickerController.isSourceTypeAvailable(.camera) { camera = true } else { library = true } }; Button("从相册选", systemImage: "photo") { library = true } } label: {
                    VStack(spacing: 8) { Image(systemName: "camera").font(.system(size: 22, weight: .medium)); Text(xs.isEmpty ? "每个月拍一张\n变化看得清楚" : "加一张").font(.system(size: 14)).multilineTextAlignment(.center) }.foregroundStyle(Color.soft).frame(width: xs.isEmpty ? 168 : 112, height: 146).grouped(RoundedRectangle(cornerRadius: 16))
                }.accessibilityLabel("加一张照片")
            }.padding(.horizontal, 18)
        }.scrollIndicators(.hidden).defaultScrollAnchor(xs.count > 3 ? .trailing : .leading)
    }
    private var sleep: some View {
        let s = store.slept(on: store.clock())
        return Button { if s == nil || s!.mine { sheet = .sleep } else { nav.path.append(.trend(.sleep)) } } label: {
            ZStack(alignment: .bottomLeading) {
                Color.white.opacity(0.055)
                Moon(lit: Vital.moon(s?.hours ?? 8), off: s == nil).frame(width: 122).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing).offset(x: 20, y: -30)
                VStack(alignment: .leading, spacing: 4) {
                    Text(s == nil ? "昨晚睡得" : "昨晚睡了").font(.system(size: 14)).foregroundStyle(Color.soft)
                    Text(s.map { Vital.hours($0.hours) } ?? "怎么样").font(.hei(23)).lineLimit(1).minimumScaleFactor(0.6)
                    Text(s == nil ? "点一下记下来" : s!.bed.flatMap { b in s!.wake.map { "\(Vital.clock(b)) 睡，\(Vital.clock($0)) 起" } } ?? store.sleepWords(s!.hours)).font(.system(size: 13)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.7)
                }.padding(15).shadow(color: .black, radius: 7)
            }.frame(height: 166).clipShape(RoundedRectangle(cornerRadius: 22)).contentShape(RoundedRectangle(cornerRadius: 22))
        }.buttonStyle(Press()).accessibilityElement(children: .combine)
    }
    private var eat: some View { FanpiaoTile().frame(height: 166).clipShape(RoundedRectangle(cornerRadius: 22)) }
    private var mood: some View {
        let l = store.todayLog
        return VStack(alignment: .leading, spacing: 0) {
            head("今天感觉", "趋势") { nav.path.append(.trend(.mood)) }.padding(.horizontal, 18)
            HStack(spacing: 6) {
                ForEach(1...5, id: \.self) { i in
                    Button { Feel.tick(store.data.settings); withAnimation(.snappy) { store.setMood(l.mood == i ? nil : i) } } label: {
                        Text(Vital.moods[i - 1]).font(.system(size: 15, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(l.mood == i ? Color.ink : Color.chalk).frame(maxWidth: .infinity).frame(height: 48).background(l.mood == i ? Color.chalk : Color.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 15))
                    }.buttonStyle(Press()).accessibilityAddTraits(l.mood == i ? .isSelected : [])
                }
            }.padding(.horizontal, 18)
            ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(Vital.tags.filter { $0 != "经期" || store.data.body?.male != true }, id: \.self) { t in let on = l.tags.contains(t); Chip(title: t, on: on) { withAnimation(.snappy) { store.setLog { x in if on { x.tags.removeAll { $0 == t } } else { x.tags.append(t) } } } } } }.padding(.horizontal, 18) }.scrollIndicators(.hidden).padding(.top, 10)
        }
    }

    // 每个动作的进步。练得最多的动作排前面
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
    @ViewBuilder private var lifts: some View {
        let list = often
        if let e = pick.flatMap({ p in list.first { $0.id == p } }) ?? list.first {
            let c = Engine.curve(e, store.data.sessions), p = Array(c.points.suffix(6)), h = Engine.headline(e.name, p, c.kind)
            VStack(alignment: .leading, spacing: 0) {
                ZStack(alignment: .bottomLeading) {
                    GeometryReader { g in Pic(exPhoto(e)).scaledToFill().frame(width: 252, height: 168).clipped().mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.3)], startPoint: .leading, endPoint: .trailing)).offset(x: g.size.width - 236) }
                    LinearGradient(stops: [stop(0, 0.4), stop(1, 1)], startPoint: .top, endPoint: .bottom)
                    Text(h.0 + "\n" + h.1).font(.hei(30)).kerning(-0.5).lineSpacing(2).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 18).shadow(color: .black.opacity(0.7), radius: 8)
                }.frame(height: 168).id(e.id).transition(.opacity).turns()
                ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(list) { x in Chip(title: x.name, on: x.id == e.id) { withAnimation(.snappy) { pick = x.id } } } }.padding(.horizontal, 18) }.scrollIndicators(.hidden).padding(.top, 14)
                CurveView(points: p, now: store.clock()).frame(height: 168).padding(.horizontal, 18).padding(.top, 10)
            }
        }
    }
    private var recent: some View {
        let xs = store.data.sessions.sorted { $0.end > $1.end }
        return VStack(alignment: .leading, spacing: 0) {
            head("最近练的")
            if xs.isEmpty { Text("练完一次，这里就有记录了。").font(.system(size: 16)).foregroundStyle(Color.mute) }
            ForEach(Array(xs.prefix(12).enumerated()), id: \.element.id) { i, s in
                if i > 0 { Hair() }
                Button { nav.path.append(.session(s.id)) } label: { SessionRow(s: s) }.door(.session(s.id), 18).buttonStyle(Press())
            }
        }
    }
    @ViewBuilder private var highs: some View {
        let h = store.highs
        VStack(alignment: .leading, spacing: 0) {
            head("今天和平时比", "全部趋势") { nav.path.append(.trend(.steps)) }
            if h.isEmpty { Text("再记三天，这里会告诉你今天和平时差多少。").font(.system(size: 16)).foregroundStyle(Color.mute).lineSpacing(5) }
            ForEach(h) { x in
                if x.id != h.first?.id { Hair() }
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) { Text(x.title).font(.system(size: 17, weight: .medium)); Text(x.text).font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.75) }
                    Spacer(minLength: 6); number(x.value)
                }.frame(height: 62).accessibilityElement(children: .combine)
            }
        }
    }
    private func number(_ s: String) -> some View { let p = s.split(separator: " ", maxSplits: 1).map(String.init); return HStack(alignment: .firstTextBaseline, spacing: 4) { Text(p[0]).font(.num(28)); Text(p.count > 1 ? p[1] : "").font(.system(size: 13)).foregroundStyle(Color.mute) }.fixedSize() }
    private var memos: some View {
        let xs = store.data.memos.sorted { $0.at > $1.at }
        return VStack(alignment: .leading, spacing: 9) {
            head("手记", store.said.count > min(3, xs.count) ? "全部" : nil) { nav.path.append(.memos) }
            Button { sheet = .memo } label: {
                ZStack(alignment: .leading) {
                    Cover(name: "memo", y: 0.42).frame(height: 96); LinearGradient(colors: [Color.ink.opacity(0.9), Color.ink.opacity(0.35)], startPoint: .leading, endPoint: .trailing)
                    Text("写一条").font(.system(size: 18, weight: .bold)).padding(.leading, 18)
                }.frame(height: 96).clipShape(RoundedRectangle(cornerRadius: 22))
            }.buttonStyle(Press()).turns()
            ForEach(xs.prefix(3)) { m in Button { memo = m } label: { MemoRow(m: m) }.buttonStyle(Press()) }
        }
    }
}
// 一条顺滑的线，从左边一直连到今天
struct Slope: View {
    var points: [(at: Date, v: Double)]
    var now: Date
    var body: some View {
        GeometryReader { g in
            let a = points[0].at, sp = max(1, points[points.count - 1].at.timeIntervalSince(a)), lo = points.map(\.v).min() ?? 0, hi = points.map(\.v).max() ?? 1, top: CGFloat = 20, base = g.size.height - 34
            let c = points.map { p in CGPoint(x: -4 + (g.size.width - 40) * CGFloat(p.at.timeIntervalSince(a) / sp), y: hi - lo < 0.05 ? (top + base) / 2 : base - CGFloat((p.v - lo) / (hi - lo)) * (base - top)) }
            ZStack(alignment: .topLeading) {
                curve(c, close: g.size.height - 24).fill(LinearGradient(stops: [.init(color: Color.chalk.opacity(0.17), location: 0), .init(color: Color.chalk.opacity(0.03), location: 0.7), .init(color: Color.chalk.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom)).mask(LinearGradient(stops: [.init(color: .black, location: 0.7), .init(color: .clear, location: 0.93)], startPoint: .leading, endPoint: .trailing))
                curve(c, close: nil).stroke(Color.chalk, style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))
                if let e = c.last { Circle().fill(Color.chalk).frame(width: 11, height: 11).background { Circle().fill(Color.ink).padding(-4) }.position(e) }
                HStack { Text(word(a)); Spacer(); if points.count > 4 { Text(word(a.addingTimeInterval(sp / 2))); Spacer() }; Text(word(points[points.count - 1].at)) }.font(.system(size: 13)).foregroundStyle(Color.mute).padding(.horizontal, 18).offset(y: g.size.height - 18)
            }
        }
    }
    private func curve(_ p: [CGPoint], close: CGFloat?) -> Path {
        Path { d in
            guard let f = p.first, let e = p.last else { return }
            d.move(to: f)
            for i in 1..<max(1, p.count) { let a = p[max(0, i - 2)], b = p[i - 1], c = p[i], n = p[min(p.count - 1, i + 1)]; d.addCurve(to: c, control1: CGPoint(x: b.x + (c.x - a.x) / 6, y: b.y + (c.y - a.y) / 6), control2: CGPoint(x: c.x - (n.x - b.x) / 6, y: c.y - (n.y - b.y) / 6)) }
            if let close { d.addLine(to: CGPoint(x: e.x, y: close)); d.addLine(to: CGPoint(x: f.x, y: close)); d.closeSubpath() }
        }
    }
    private func word(_ d: Date) -> String { if Engine.days(d, now) == 0 { return "今天" }; let c = Engine.cal.dateComponents([.month, .day], from: d); return "\(c.month ?? 1) 月 \(c.day ?? 1) 日" }
}
// 这次练到哪里：大一点的身体图，旁边写名字
struct HitCard: View {
    var hits: [Flesh: Double]
    var body: some View {
        let xs = hits.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key.rawValue < $1.key.rawValue }, most = xs.filter { $0.value >= 0.64 }.map(\.key.name), few = xs.filter { $0.value < 0.64 }.map(\.key.name)
        HStack(spacing: 14) {
            BodyMap(hits: hits, h: 150)
            VStack(alignment: .leading, spacing: 4) {
                Text("练到哪里").font(.system(size: 17, weight: .bold)).padding(.bottom, 4)
                if !most.isEmpty { Text(most.prefix(5).joined(separator: "、")).font(.system(size: 16)).lineSpacing(3) }
                if !few.isEmpty { Text((most.isEmpty ? "" : "顺带：") + few.prefix(5).joined(separator: "、")).font(.system(size: 14)).foregroundStyle(Color.mute).lineSpacing(3) }
            }.fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }.padding(.horizontal, 10).padding(.vertical, 12).grouped(RoundedRectangle(cornerRadius: 22)).contentShape(Rectangle()).turns().accessibilityElement(children: .combine)
    }
}
struct SessionRow: View {
    var s: Session
    @Environment(Store.self) private var store
    var body: some View {
        HStack(spacing: 14) {
            if !s.items.isEmpty { BodyMap(hits: store.hits(s), h: 74).frame(width: 88) } else { Cover(name: photo(s.look)).brightness(0.05).frame(width: 72, height: 58).clipShape(RoundedRectangle(cornerRadius: 14)).frame(width: 88, height: 72) }
            VStack(alignment: .leading, spacing: 3) {
                Text(s.name).font(.system(size: 18, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8)
                Text("\(dayText(s.end, now: store.clock()))，\(s.run == nil ? "练" : s.run!.type == .run ? "跑" : "动")了 \(s.minutes) 分钟" + (s.records.isEmpty ? "" : "，破了纪录")).font(.system(size: 15)).foregroundStyle(Color.mute)
            }
            Spacer(minLength: 4)
            if let k = s.effort { EffortBars(level: k) }
        }.frame(height: 82).contentShape(Rectangle())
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
    @State private var fix: Session?
    @State private var seen: ExLog?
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
                        if s.run == nil, !s.items.isEmpty { HitCard(hits: store.hits(s)).padding(.bottom, 14) }
                        ForEach(s.items) { l in
                            if let e = store.ex(l.ex) {
                                HStack(alignment: .center, spacing: 12) {
                                    Fig(e: e, h: 68)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(e.name + (s.records.contains(e.id) ? "，新纪录" : "")).font(.system(size: 18, weight: .bold))
                                        Text(brief(l.done, e)).font(.system(size: 15)).foregroundStyle(Color.mute).lineSpacing(4)
                                        if let m = l.memo { Text(m).font(.system(size: 14)).foregroundStyle(Color.soft) }
                                    }
                                    Spacer(minLength: 0)
                                    if l.done.contains(where: { $0.note != nil }) { Button { seen = l } label: { Text("每一次多快").font(.system(size: 14, weight: .semibold)).padding(.horizontal, 12).frame(height: 36).knob(Capsule()) }.buttonStyle(Press()) }
                                }.padding(.vertical, 9)
                            }
                        }
                        Button("删掉这次记录") { remove = true }.font(.system(size: 16)).foregroundStyle(Color(hex: 0xFF7A70)).frame(maxWidth: .infinity).frame(height: 60).padding(.top, 14)
                    }.padding(.horizontal, 24)
                }.scrollIndicators(.hidden)
            }
            HStack { BackButton(); Spacer(); if let s = store.data.sessions.first(where: { $0.id == id }), s.run == nil { Button("改") { fix = s }.font(.system(size: 16, weight: .semibold)).padding(.horizontal, 19).frame(height: 44).glass(Capsule()).buttonStyle(Press()).accessibilityLabel("改这次训练") } }.padding(.horizontal, 12)
        }.foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea()).turns(330)
            .fullScreenCover(item: $fix) { EditSession(fresh: false, s: $0) }.onAppear { if arg("pastedit") || arg("editpick") { fix = store.data.sessions.first { $0.id == id } } }
            .sheet(item: $seen) { l in RepsPage(l: l, i: l.done.lastIndex { $0.note != nil } ?? 0) }
            .confirmationDialog("删掉这次记录？", isPresented: $remove, titleVisibility: .visible) { Button("删掉", role: .destructive) { dismiss(); store.undoableAll("记录删掉了") { store.removeSession(id) } } }
    }
}
// 57.5 公斤：8、8、8、8 次
func brief(_ d: [SetLog], _ e: Exercise) -> String {
    var g: [(Double, [String])] = []
    for s in d { let r = s.sides.map { "左 \($0[0]) 右 \($0[1])" } ?? "\(s.reps)"; if let k = g.last?.0, k == s.kg { g[g.count - 1].1.append(r) } else { g.append((s.kg, [r])) } }
    let drops = d.compactMap(\.drops).flatMap { $0 }
    return g.map { ($0.0 == 0 ? "" : "\(Engine.num($0.0)) 公斤：") + $0.1.joined(separator: "、") + (e.seconds ? " 秒" : " 次") }.joined(separator: "\n") + (drops.isEmpty ? "" : "\n减重接着做：" + drops.map { "\(Engine.num($0.kg)) 公斤 \($0.reps) 次" }.joined(separator: "，"))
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
        }.padding(24).foregroundStyle(Color.chalk).presentationDetents([.height(460)]).presentationBackground(Color.sheet).presentationDragIndicator(.visible).onAppear { day = store.clock() }
    }
}
