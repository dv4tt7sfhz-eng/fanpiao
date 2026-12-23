import SwiftUI

// 今天页往下滑的小组件：能加、能删、能换位置
struct WidgetBoard: View {
    @Environment(Store.self) private var store
    @State private var edit = false
    @State private var add = false
    static let names: [(id: String, name: String)] = [("coach", "教练便签"), ("streak", "日历"), ("muscle", "肌肉恢复"), ("fanpiao", "饭票"), ("sleep", "睡觉"), ("hours", "本月训练"), ("load", "这周练得多不多"), ("rings", "三个圆环"), ("weight", "体重")]
    var body: some View {
        let ws = store.data.widgets.filter { w in Self.names.contains { $0.id == w } }
        VStack(alignment: .leading, spacing: 12) {
            HStack { Text("我的小组件").font(.system(size: 20, weight: .bold)); Spacer(); Button(edit ? "好了" : "改") { withAnimation(.snappy) { edit.toggle() } }.font(.system(size: 16)).foregroundStyle(Color.mute).frame(width: 60, height: 44, alignment: .trailing) }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(ws, id: \.self) { w in
                    tile(w).frame(height: 176).clipShape(RoundedRectangle(cornerRadius: 20)).allowsHitTesting(!edit).overlay { if edit { tools(w, ws) } }
                        .contextMenu { if !edit { Button("改小组件", systemImage: "square.grid.2x2") { withAnimation(.snappy) { edit = true } }; Button("拿掉这个", systemImage: "minus.circle", role: .destructive) { drop(w) } } }
                }
            }
            if ws.count < Self.names.count { BigButton(title: "加小组件", main: false, height: 54) { add = true } }
        }.foregroundStyle(Color.chalk)
        .confirmationDialog("加哪一个", isPresented: $add, titleVisibility: .visible) { ForEach(Self.names.filter { !ws.contains($0.id) }, id: \.id) { n in Button(n.name) { withAnimation(.snappy) { store.change { $0.widgets.append(n.id) } } } } }
    }
    private func drop(_ w: String) { withAnimation(.snappy) { store.change { $0.widgets.removeAll { $0 == w } } } }
    private func move(_ w: String, _ by: Int) { withAnimation(.snappy) { store.change { d in if let i = d.widgets.firstIndex(of: w), d.widgets.indices.contains(i + by) { d.widgets.swapAt(i, i + by) } } } }
    private func tools(_ w: String, _ ws: [String]) -> some View {
        ZStack { Color.ink.opacity(0.72)
            VStack(spacing: 12) { Text(Self.names.first { $0.id == w }?.name ?? "").font(.system(size: 17, weight: .bold))
                HStack(spacing: 10) { round("chevron.left", "往前") { move(w, -1) }.opacity(w == ws.first ? 0.3 : 1); round("minus", "拿掉") { drop(w) }; round("chevron.right", "往后") { move(w, 1) }.opacity(w == ws.last ? 0.3 : 1) } }
        }.clipShape(RoundedRectangle(cornerRadius: 20))
    }
    private func round(_ i: String, _ l: String, _ f: @escaping () -> Void) -> some View { Button(action: f) { Image(systemName: i).font(.system(size: 16, weight: .bold)).foregroundStyle(i == "minus" ? Color.white : Color.ink).frame(width: 44, height: 44).background(i == "minus" ? Color(hex: 0xD2342D) : Color.chalk, in: Circle()) }.buttonStyle(Press()).accessibilityLabel(l) }
    @ViewBuilder private func tile(_ w: String) -> some View {
        switch w {
        case "coach": CoachTile(); case "streak": StreakTile(); case "muscle": MuscleTile(); case "fanpiao": FanpiaoTile(); case "sleep": SleepTile(); case "weight": WeightTile(); case "load": LoadTile(); case "rings": RingsTile(); default: HoursTile()
        }
    }
}
private struct Tile<V: View>: View {
    var title: String
    @ViewBuilder var content: V
    var body: some View { VStack(alignment: .leading, spacing: 0) { Text(title).font(.system(size: 15, weight: .medium)).foregroundStyle(Color.mute); content }.padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(Color(hex: 0x101417)) }
}
// 一张撕下来的纸，用胶带贴着
struct CoachTile: View {
    @Environment(Store.self) private var store
    @State private var k = 0
    var body: some View {
        let xs = store.coach
        Button { Feel.tick(store.data.settings); withAnimation(.snappy) { k += 1 } } label: {
            ZStack {
                Color(hex: 0x101417)
                VStack(alignment: .leading, spacing: 0) {
                    Text(xs[k % xs.count]).font(.system(size: 16, weight: .bold)).lineSpacing(5).foregroundStyle(Color(hex: 0x1A1D1F)).multilineTextAlignment(.leading).lineLimit(5).minimumScaleFactor(0.8).id(k)
                    Spacer(minLength: 0)
                    HStack { Text("教练便签"); Spacer(); Text("换一条") }.font(.system(size: 13)).foregroundStyle(Color(hex: 0x5C6266))
                }.padding(.horizontal, 14).padding(.top, 20).padding(.bottom, 12).frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(LinearGradient(colors: [Color(hex: 0xEDEEE9), Color(hex: 0xD9DBD6)], startPoint: .topLeading, endPoint: .bottomTrailing)).padding(.horizontal, 12).padding(.vertical, 13).rotationEffect(.degrees(-1.6)).shadow(color: .black.opacity(0.5), radius: 8, y: 5)
                    .overlay(alignment: .top) { Rectangle().fill(Color(hex: 0xAEB6BC).opacity(0.62)).frame(width: 54, height: 17).rotationEffect(.degrees(2)).offset(y: 5) }
            }
        }.buttonStyle(Press()).accessibilityLabel("教练便签：" + xs[k % xs.count]).accessibilityHint("点一下换一条")
    }
}
struct StreakTile: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    var body: some View {
        let d = store.clock(), n = store.streak
        Button { nav.tab = .plan; nav.planTab = .month } label: {
            VStack(spacing: 0) {
                Text("\(Engine.cal.component(.month, from: d)) 月，\(Engine.dayNames[store.today])").font(.system(size: 14, weight: .bold)).foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 36).background(Color(hex: 0xD2342D))
                Text("\(Engine.cal.component(.day, from: d))").font(.num(72)).foregroundStyle(Color(hex: 0x15181A)).frame(maxHeight: .infinity)
                HStack(spacing: 5) { ForEach(store.week(0), id: \.self) { x in let on = store.finished(on: x) != nil; Circle().fill(on ? Color(hex: 0x15181A) : .clear).overlay(Circle().strokeBorder(Color(hex: 0x8B9297), lineWidth: 1)).frame(width: 9, height: 9) } }
                Text(n == 0 ? "今天动一动吧" : "连着动了 \(n) 天").font(.system(size: 13, weight: .medium)).foregroundStyle(Color(hex: 0x4A5054)).padding(.vertical, 9)
            }.background(LinearGradient(colors: [Color(hex: 0xEFF0EC), Color(hex: 0xDADCD7)], startPoint: .top, endPoint: .bottom))
        }.buttonStyle(Press()).accessibilityElement(children: .combine)
    }
}
struct MuscleTile: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    var body: some View {
        let r = store.recovery, ms: [Muscle] = [.chest, .shoulder, .back, .leg]
        Button { nav.path.append(.recovery) } label: {
            Tile(title: "肌肉恢复") {
                Text(store.fit.t.map { "适合练\($0.name)" } ?? "今天歇着").font(.system(size: 16, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7).padding(.top, 3)
                Spacer(minLength: 6)
                HStack(alignment: .bottom, spacing: 8) { ForEach(ms, id: \.self) { m in let d = r[m]?.days ?? 0
                    VStack(spacing: 5) { ZStack(alignment: .bottom) { RoundedRectangle(cornerRadius: 6).fill(Color.slate); RoundedRectangle(cornerRadius: 6).fill(d > 0 ? Color.tired : Color.chalk).frame(height: 62 * (d == 0 ? 1 : d == 1 ? 0.62 : 0.3)) }.frame(height: 62); Text(m.rawValue).font(.system(size: 13)) } } }
            }
        }.buttonStyle(Press()).accessibilityElement(children: .combine)
    }
}
struct RingsTile: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    var body: some View {
        let e = store.eaten, h = store.slept(on: store.clock())?.hours ?? 0
        let min = store.data.sessions.filter { Engine.days($0.end, store.clock()) == 0 }.reduce(0) { $0 + $1.minutes }
        let v: [(String, Double, UInt32)] = [("动", Double(min) / 30, 0xD2342D), ("蛋白", (e?.pGoal ?? 0) > 0 && e?.nonum != true ? e!.p / e!.pGoal : 0, 0x2C9A57), ("睡觉", h / 8, 0x2F6FE4)]
        Button { nav.tab = .records; nav.recTab = .body } label: {
            VStack(spacing: 8) {
                ZStack { ForEach(0..<3, id: \.self) { i in ring(v[i].1, Color(hex: v[i].2)).padding(CGFloat(i) * 17) } }.frame(width: 112, height: 112)
                HStack(spacing: 9) { ForEach(0..<3, id: \.self) { i in HStack(spacing: 4) { Circle().fill(Color(hex: v[i].2)).frame(width: 8, height: 8); Text(v[i].0).font(.system(size: 13)) } } }
            }.frame(maxWidth: .infinity, maxHeight: .infinity).background(Color(hex: 0x101417))
        }.buttonStyle(Press()).accessibilityElement(children: .ignore).accessibilityLabel(v.map { "\($0.0)完成了 \(Int(Swift.min($0.1, 9) * 100))%" }.joined(separator: "，"))
    }
    private func ring(_ p: Double, _ c: Color) -> some View { ZStack { Circle().stroke(c.opacity(0.22), lineWidth: 13); Circle().trim(from: 0, to: Swift.min(1, p)).stroke(c, style: StrokeStyle(lineWidth: 13, lineCap: .round)).rotationEffect(.degrees(-90)) }.padding(6.5) }
}
// 本月练了几小时：一把钢尺，红线指着现在
struct HoursTile: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    var body: some View {
        let h = store.monthHours
        Button { nav.tab = .plan; nav.planTab = .month } label: {
            Tile(title: "本月训练") {
                HStack(alignment: .firstTextBaseline, spacing: 4) { Text(Engine.num((h * 10).rounded() / 10)).font(.num(48)); Text("小时").font(.system(size: 14)).foregroundStyle(Color.mute) }
                Spacer(minLength: 0)
                GeometryReader { g in
                    let step: CGFloat = 15   // 一小时一格，窗口跟着走
                    ZStack(alignment: .topLeading) {
                        LinearGradient(colors: [Color(hex: 0xDDE1E4), Color(hex: 0x8D969D)], startPoint: .top, endPoint: .bottom)
                        ForEach(0..<40, id: \.self) { i in
                            let x = g.size.width / 2 + (CGFloat(i) - CGFloat(h)) * step
                            if x > -20, x < g.size.width + 20 { Rectangle().fill(Color(hex: 0x15181A)).frame(width: 1.5, height: i % 5 == 0 ? 22 : 12).position(x: x, y: i % 5 == 0 ? 11 : 6); if i % 5 == 0 { Text("\(i)").font(.num(15)).foregroundStyle(Color(hex: 0x15181A)).position(x: x, y: 33) } }
                        }
                        Rectangle().fill(Color(hex: 0xD2342D)).frame(width: 2.5).position(x: g.size.width / 2, y: g.size.height / 2)
                    }
                }.frame(height: 46).clipShape(RoundedRectangle(cornerRadius: 6)).padding(.horizontal, -6)
            }
        }.buttonStyle(Press()).accessibilityElement(children: .combine)
    }
}

// 昨晚睡了多久：月亮缺多少就是差多少
struct SleepTile: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    var body: some View {
        let s = store.slept(on: store.clock())
        Button { nav.tab = .records; nav.recTab = .body } label: {
            ZStack(alignment: .bottomLeading) {
                Color(hex: 0x090B0D)
                Moon(lit: Vital.moon(s?.hours ?? 8), off: s == nil).frame(width: 128).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing).offset(x: 22, y: -14)
                VStack(alignment: .leading, spacing: 2) { Text("昨晚睡了").font(.system(size: 14)).foregroundStyle(Color.soft); Text(s.map { Vital.hours($0.hours) } ?? "还没记").font(.system(size: 19, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7) }.padding(14).shadow(color: .black, radius: 6)
            }
        }.buttonStyle(Press()).accessibilityElement(children: .combine)
    }
}
struct WeightTile: View {
    @Environment(Store.self) private var store
    @State private var add = false
    var body: some View {
        Button { add = true } label: {
            ZStack(alignment: .topLeading) {
                Cover(name: "scale"); LinearGradient(colors: [Color.ink.opacity(0.75), Color.ink.opacity(0.15), Color.ink.opacity(0.85)], startPoint: .top, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 0) {
                    if let l = store.data.weighs.last { HStack(alignment: .firstTextBaseline, spacing: 4) { Text(Engine.num(l.kg)).font(.num(40)); Text("公斤").font(.system(size: 13)).foregroundStyle(Color.soft) } } else { Text("体重").font(.system(size: 18, weight: .bold)) }
                    Spacer(minLength: 0); Text(store.weighWords).font(.system(size: 14, weight: .medium)).lineLimit(2).multilineTextAlignment(.leading)
                }.padding(14)
            }
        }.buttonStyle(Press()).sheet(isPresented: $add) { WeighSheet() }.accessibilityElement(children: .combine)
    }
}
struct LoadTile: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    var body: some View {
        let l = Vital.load(store.data.sessions, now: store.clock()), hi = max(l.days.max() ?? 1, 1)
        Button { nav.path.append(.load) } label: {
            Tile(title: "这周练得") {
                Text(l.ratio == nil ? "再练两周能比" : Vital.words(l).0.replacingOccurrences(of: "\n", with: "").replacingOccurrences(of: "这周练得", with: "")).font(.system(size: 18, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7).padding(.top, 3)
                Spacer(minLength: 6)
                HStack(alignment: .bottom, spacing: 7) { ForEach(l.days.indices, id: \.self) { i in RoundedRectangle(cornerRadius: 4).fill(Color.chalk.opacity(l.days[i] > 0 ? 1 : 0.2)).frame(maxWidth: .infinity).frame(height: max(5, 74 * l.days[i] / hi)) } }
            }
        }.buttonStyle(Press()).accessibilityElement(children: .combine)
    }
}

// 饭票：今天吃了多少，点一下过去记
struct FanpiaoTile: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    var body: some View {
        let e = store.eaten, ink = Color(hex: 0x1A1D1F)
        Button { if e == nil { nav.path.append(.fanpiao) } else { Bridge.open() } } label: {
            ZStack(alignment: .top) {
                Color(hex: 0x101417)
                VStack(alignment: .leading, spacing: 3) {
                    HStack { Text("饭票").font(.system(size: 15, weight: .bold)); Spacer(); if e != nil { Text("去记").font(.system(size: 13)) } }
                    Line().stroke(Color(hex: 0x8B9297), style: StrokeStyle(lineWidth: 1, dash: [3, 3])).frame(height: 1).padding(.vertical, 3)
                    if let e {
                        if e.nonum { Text(e.next.map { "下一顿\n\($0)" } ?? "今天的都吃好了").font(.system(size: 15, weight: .medium)).lineLimit(4) }
                        else {
                            HStack(alignment: .firstTextBaseline, spacing: 3) { Text(whole(e.kcal)).font(.num(34)).lineLimit(1).minimumScaleFactor(0.6); Text("/ \(whole(e.kcalGoal)) 千卡").font(.system(size: 12)).lineLimit(1).minimumScaleFactor(0.7) }
                            row("蛋白", "\(whole(e.p)) / \(whole(e.pGoal)) 克"); row("喝水", "\(whole(e.ml)) 毫升")
                        }
                    } else { Text("吃喝都在饭票里记。连上以后，这里能看今天吃了多少。").font(.system(size: 14, weight: .medium)).lineSpacing(3) }
                    Spacer(minLength: 0)
                }.foregroundStyle(ink).padding(.horizontal, 12).padding(.top, 12).padding(.bottom, 13).frame(maxHeight: .infinity).background(Color(hex: 0xECEDE8)).clipShape(Torn()).padding(.horizontal, 14).padding(.vertical, 9)
            }
        }.buttonStyle(Press()).accessibilityElement(children: .combine)
    }
    private func row(_ a: String, _ b: String) -> some View { HStack { Text(a); Spacer(minLength: 2); Text(b).font(.num(15)) }.font(.system(size: 13)).lineLimit(1) }
}
