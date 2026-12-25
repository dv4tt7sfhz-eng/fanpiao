import SwiftUI
import WatchKit

private func arg(_ s: String) -> Bool { let a = ProcessInfo.processInfo.arguments; return a.contains("-sgDemo") && a.contains(s) }
// 截图用的样子
extension Hand {
    static let wave: [Float] = (0..<110).map { i in let x = Float(i) / 11 * 2 * .pi - .pi / 2; return 0.46 + 0.46 * sin(x) * (0.94 + 0.06 * sin(Float(i))) }
    func pose() {
        let k = ["wait", "count", "slow", "ask", "after", "still", "sides", "warm", "pick", "loose", "hint", "moved"].first(where: arg); guard let k else { return }
        d.train = true; d.lifts = [.init(id: "lateral", name: "哑铃侧平举", sets: 4, reps: 10, kg: 5, done: 2, way: "whole", rest: 60), .init(id: "legext", name: "腿屈伸", sets: 3, reps: 12, kg: 30, done: 0, way: "no"), .init(id: "bulgarian", name: "保加利亚分腿蹲", sets: 3, reps: 10, kg: 10, done: 1, way: "sides"), .init(id: "squat", name: "深蹲", sets: 3, reps: 8, kg: 60, done: 0, way: "whole", heat: [[20, 10], [40, 5]])]
        switch k {
        case "count": Arm.shared.pose(6)
        case "slow": d.limit = 0.15; Arm.shared.pose(9)
        case "ask", "after": d.lifts[0].done = 3; d.until = Date().addingTimeInterval(k == "ask" ? 58 : 48); d.total = 60; last = Last(id: "lateral", name: "哑铃侧平举", nth: 3, raw: 10, n: 10, line: Self.wave, slow: 0.26, asked: k == "after")
        case "still": d.index = 1
        case "sides": d.index = 2; poseHalf()
        case "warm": d.index = 3
        case "pick", "loose", "hint": poseKnow(k); if k == "hint" { Arm.shared.pose(5) }
        case "moved": Arm.shared.pose(5); poseKnow(k)
        default: break
        }
    }
}

// 练的时候，一共这几个样子：等你拿起来 → 数着 → 记好了 → 歇着；数不了的点一下
struct LiftFace: View {
    @Environment(Hand.self) private var hand
    @State private var arm = Arm.shared
    @State private var ask = false
    var body: some View {
        GeometryReader { g in
            let k = g.size.width / 208
            Group {
                if let a = hand.asked { PickFace(ids: a.ids, more: a.more, n: a.r.n, k: k) }
                else if let x = hand.last, !x.asked { AskFace(x: x, k: k) } else if let u = hand.d.until { RestFace(until: u, k: k) }
                else if let l = hand.lift { if arm.n > 0, hand.auto(l) { CountFace(l: l, n: hand.shown(arm.n), k: k) } else { WaitFace(l: l, k: k, more: { ask = true }) } }
                else if hand.isLoose { if arm.n > 0 { CountFace(l: hand.hint ?? .init(id: "", name: "", sets: 1, reps: 10, kg: 0, done: 0), n: hand.shown(arm.n), k: k) } else { LooseFace(k: k, more: { ask = true }) } }
                else { Color.black }
            }.frame(width: g.size.width, height: g.size.height)
        }.ignoresSafeArea().background(Color.black.ignoresSafeArea()).foregroundStyle(Look.chalk)
        .confirmationDialog("练到这里？", isPresented: $ask) {
            if let l = hand.lift, hand.auto(l) { Button("我自己记这组") { withAnimation { hand.done() } } }
            if hand.lift?.heat?.isEmpty == false { Button("跳过热身") { hand.skipHeat() } }
            Button("撤回上一组") { hand.undo() }; Button("练到这里") { hand.finish() }; Button("接着练", role: .cancel) {}
        }
    }
}
private struct Pill: ButtonStyle {
    var main = true, h: CGFloat = 46, size: CGFloat = 17
    func makeBody(configuration c: Configuration) -> some View { c.label.font(.system(size: size, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(main ? Look.ink : Look.chalk).frame(maxWidth: .infinity).frame(height: h).background(main ? Look.chalk : Look.slate, in: Capsule()).scaleEffect(c.isPressed ? 0.96 : 1) }
}
private func kgText(_ v: Double) -> String { v == v.rounded() ? Look.n(v) : String(format: "%.1f", v) }

// 拿起来就开始数。转表冠改重量
struct WaitFace: View {
    @Environment(Hand.self) private var hand
    var l: WristData.Lift, k: CGFloat
    var more: () -> Void
    @State private var turn = 0.0
    var body: some View {
        let auto = hand.auto(l), heat = l.heat?.first, kg = heat?.first ?? l.kg, reps = heat.map { Int($0.last ?? 0) } ?? l.reps
        ZStack(alignment: .bottomLeading) {
            VStack(spacing: 0) { ReliefPic(id: l.id).id(l.id).frame(width: 330 * k).frame(width: 208 * k).clipped(); Spacer(minLength: 0) }
            LinearGradient(stops: [.init(color: .black.opacity(0.2), location: 0), .init(color: .black.opacity(0.1), location: 0.36), .init(color: .black, location: auto ? 0.84 : 0.74)], startPoint: .top, endPoint: .bottom).allowsHitTesting(false)
            VStack(alignment: .leading, spacing: 0) {
                if let h = heat { Text("热身，还有 \(l.heat?.count ?? 1) 组").font(.system(size: 14 * k)).foregroundStyle(Look.soft).id(h.count) }
                Text(l.name).font(Look.hei(29 * k)).lineLimit(1).minimumScaleFactor(0.5)
                HStack(alignment: .firstTextBaseline, spacing: 4 * k) {
                    if kg > 0 { Text(kgText(kg)).font(Look.num(36 * k)); Text("公斤").font(.system(size: 14 * k)).foregroundStyle(Look.soft).padding(.trailing, 9 * k) }
                    Text("\(reps)").font(Look.num(36 * k)); Text(l.seconds ? "秒" : "次").font(.system(size: 14 * k)).foregroundStyle(Look.soft)
                    Spacer(minLength: 0)
                }.frame(height: 40 * k)
                if auto {
                    if let x = hand.half.first {
                        Text(l.way == "arm" ? "这边 \(l.fixed(x.n)) 次，换另一只手" : "左边 \(l.fixed(x.n)) 次，换右边").font(.system(size: 15 * k)).foregroundStyle(Look.soft).lineLimit(1).minimumScaleFactor(0.7).padding(.bottom, 7 * k)
                        Button("两边都做完了") { withAnimation { hand.both() } }.buttonStyle(Pill(h: 42 * k, size: 16 * k))
                    } else { Text(heat != nil ? "拿起来就开始数，热身不算成绩" : l.way == "sides" ? "第 \(l.done + 1) 组，先做左边" : hand.isLoose && hand.reads ? "第 \(l.done + 1) 组，换别的动作也行" : "第 \(l.done + 1) 组，拿起来就开始数").font(.system(size: 15 * k)).foregroundStyle(Look.soft).lineLimit(1).minimumScaleFactor(0.7).padding(.bottom, 4 * k) }
                } else {
                    if l.way == "no", !l.seconds { Text("手不动，手表数不了").font(.system(size: 14.5 * k)).foregroundStyle(Look.soft).padding(.bottom, 8 * k) }
                    Button(heat != nil ? "热身做完了" : "第 \(l.done + 1) 组做完了") { withAnimation { hand.done() } }.buttonStyle(Pill(h: 46 * k, size: 17 * k))
                }
            }.padding(.horizontal, 13 * k).padding(.bottom, 15 * k)
        }
        .overlay(alignment: .topLeading) { Button(action: more) { Image(systemName: "ellipsis").font(.system(size: 17 * k, weight: .bold)).frame(width: 44 * k, height: 40 * k).contentShape(Rectangle()) }.buttonStyle(.plain).padding(.leading, 4 * k).accessibilityLabel("更多") }
        .focusable().digitalCrownRotation($turn, from: -1000, through: 1000, by: 1, sensitivity: .low, isContinuous: true, isHapticFeedbackEnabled: true)
        .onChange(of: turn) { a, b in let q = b.rounded() - a.rounded(); if q != 0, l.kg > 0, heat == nil { hand.edit { $0.kg = max(0, $0.kg + q * ($0.kg < 15 ? 1 : 2.5)) } } }
    }
}
// 做一次，数一次；越来越慢就说一声
struct CountFace: View {
    @Environment(Hand.self) private var hand
    var l: WristData.Lift, n: Int, k: CGFloat
    // 换过动作就写换成了哪个；随便练的第一组写看着像什么
    private var top: String { hand.lift == nil ? (l.id.isEmpty ? "在认是什么动作" : "像\(l.name)") : !hand.moved.isEmpty ? "换成\(hand.moved)" : l.heat?.isEmpty == false ? "热身" : "第 \(l.done + 1) 组" }
    var body: some View {
        let s = hand.slowNow ?? 0, slow = s >= (hand.d.limit ?? 0.4)
        ZStack(alignment: .topLeading) {
            Color.black
            Text(top).font(.system(size: 15 * k)).foregroundStyle(Look.soft).lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: 134 * k, alignment: .leading).padding(.leading, 14 * k).padding(.top, 10 * k).contentTransition(.opacity)
            if slow {
                HStack(spacing: 0) {
                    Text("\(n)").font(Look.num(118 * k)).monospacedDigit().contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.5); Spacer(minLength: 2)
                    VStack(alignment: .trailing, spacing: 4 * k) { Text("越来越慢").font(Look.hei(19 * k)); Text(hand.d.limit != nil ? "再来一次就好" : "动作别变形").font(.system(size: 15 * k)).foregroundStyle(Look.soft) }.lineLimit(1).fixedSize()
                }.padding(.horizontal, 14 * k).padding(.top, 34 * k).frame(height: 156 * k, alignment: .top)
            } else { Text("\(n)").font(Look.num(168 * k)).monospacedDigit().contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.5).frame(width: 208 * k, height: 164 * k).padding(.top, 22 * k) }
            VStack { Spacer(); RepBars(n: n, goal: hand.target, each: Arm.shared.each, h: (slow ? 64 : 40) * k, k: k).padding(.horizontal, 18 * k).padding(.bottom, 20 * k) }
        }.animation(.snappy(duration: 0.2), value: n).accessibilityElement(children: .ignore).accessibilityLabel("数到 \(n)" + (slow ? "，越来越慢" : ""))
    }
}
struct RepBars: View {        // 一次一根，越慢越高
    var n: Int, goal: Int, each: [Double], h: CGFloat, k: CGFloat
    var body: some View {
        let t = max(goal, n), top = each.max() ?? 1, gap: CGFloat = t > 14 ? 3 : 6.6, w = min(11, (172 - gap * CGFloat(t - 1)) / CGFloat(max(1, t)))
        HStack(alignment: .bottom, spacing: gap * k) {
            ForEach(0..<t, id: \.self) { i in Capsule().fill(Look.chalk.opacity(i < n ? 1 : 0.2)).frame(width: max(2, w) * k, height: i < n ? (each.count == n ? max(6 * k, h * CGFloat(pow(each[i] / top, 2.2))) : h * 0.6) : 5 * k) }
        }.frame(maxWidth: .infinity, alignment: t > 14 ? .center : .leading).frame(height: h, alignment: .bottom)
    }
}
// 记好了：数错了转表冠；最多还能做几次
struct AskFace: View {
    @Environment(Hand.self) private var hand
    var x: Hand.Last, k: CGFloat
    @State private var turn = 0.0
    @State private var wrong = false
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { wrong = true } label: { HStack(spacing: 4 * k) { Text(x.name).lineLimit(1).minimumScaleFactor(0.7); if !hand.maybe.isEmpty { Image(systemName: "chevron.down").font(.system(size: 10 * k, weight: .bold)) } }.font(.system(size: 15 * k, weight: .bold)).frame(maxWidth: 134 * k, alignment: .leading).frame(height: 26 * k).contentShape(Rectangle()) }.buttonStyle(.plain).disabled(hand.maybe.isEmpty).padding(.top, 5 * k).accessibilityLabel("\(x.name)，第 \(x.nth) 组。不是这个就点一下")
            HStack(alignment: .lastTextBaseline, spacing: 6 * k) {
                Text("\(x.n)").font(Look.num(92 * k)).monospacedDigit().contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.6); Text("次").font(.system(size: 17 * k)); Spacer(minLength: 2)
                Text("数错了\n转表冠改").font(.system(size: 14 * k)).foregroundStyle(Look.mute).multilineTextAlignment(.trailing).lineSpacing(3).fixedSize()
            }.frame(height: 100 * k)
            Spacer(minLength: 0)
            Text("最多还能做几次").font(.system(size: 16 * k, weight: .heavy)).padding(.leading, 3 * k).padding(.bottom, 8 * k)
            HStack(spacing: 6 * k) { ForEach(0..<4, id: \.self) { i in Button { hand.answer(i) } label: { Text(i == 3 ? "3+" : "\(i)").font(Look.num(24 * k)).frame(maxWidth: .infinity).frame(height: 46 * k).background(Look.slate, in: Capsule()) }.buttonStyle(.plain).accessibilityLabel(i == 0 ? "一次都不行了" : i == 3 ? "三次以上" : "\(i) 次") } }.padding(.bottom, 14 * k)
        }.padding(.horizontal, 13 * k)
        .focusable().digitalCrownRotation($turn, from: -1000, through: 1000, by: 1, sensitivity: .low, isContinuous: true, isHapticFeedbackEnabled: true)
        .onChange(of: turn) { a, b in let q = Int(b.rounded() - a.rounded()); if q != 0 { withAnimation(.snappy(duration: 0.15)) { hand.turn(q) } } }
        .confirmationDialog("刚才做的是", isPresented: $wrong) { ForEach(hand.maybe, id: \.self) { i in Button(hand.name(i)) { hand.correct(i) } }; Button("没错，就是\(x.name)", role: .cancel) {} }
        .task(id: "\(x.n)\(wrong)") { guard !arg("ask"), !wrong else { return }; try? await Task.sleep(for: .seconds(15)); if !Task.isCancelled { hand.answer(nil) } }      // 不理它就算了
    }
}
// 拿不准：问一下
struct PickFace: View {
    @Environment(Hand.self) private var hand
    var ids: [String], more: [String], n: Int, k: CGFloat
    @State private var open = false
    var body: some View {
        VStack(alignment: .leading, spacing: 5 * k) {
            Text("做了 \(n) 次").font(.system(size: 15 * k)).foregroundStyle(Look.soft).padding(.top, 9 * k)
            Text("刚才是哪个").font(Look.hei(24 * k)).padding(.bottom, 1 * k)
            ForEach(ids, id: \.self) { i in
                Button { hand.choose(i) } label: { HStack(spacing: 8 * k) { Image("m-" + i).resizable().scaledToFill().frame(width: 52 * k, height: 40 * k).clipped(); Text(hand.name(i)).font(.system(size: 16 * k, weight: .bold)).lineLimit(1).minimumScaleFactor(0.6); Spacer(minLength: 0) }.padding(.trailing, 10 * k).frame(height: 40 * k).background(Look.slate).clipShape(RoundedRectangle(cornerRadius: 13 * k)) }.buttonStyle(.plain)
            }
            Spacer(minLength: 0)
            Button { open = true } label: { Text("都不是").font(.system(size: 15 * k)).foregroundStyle(Look.soft).frame(maxWidth: .infinity).frame(height: 34 * k).contentShape(Rectangle()) }.buttonStyle(.plain).padding(.bottom, 4 * k)
        }.padding(.horizontal, 11 * k)
        .confirmationDialog("那是哪个", isPresented: $open) { ForEach(more, id: \.self) { i in Button(hand.name(i)) { hand.choose(i) } }; Button("不记这一组", role: .destructive) { hand.dropAsked() } }
        .task(id: "\(ids)\(open)") { guard !arg("pick"), !open else { return }; try? await Task.sleep(for: .seconds(15)); if !Task.isCancelled, let a = ids.first { hand.choose(a) } }      // 不理它就按第一个记，记好以后还能改
    }
}
// 随便练，还没开始
struct LooseFace: View {
    @Environment(Hand.self) private var hand
    var k: CGFloat
    var more: () -> Void
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            VStack(spacing: 0) { ReliefPic(id: "dbcurl").frame(width: 330 * k).frame(width: 208 * k).clipped(); Spacer(minLength: 0) }
            LinearGradient(stops: [.init(color: .black.opacity(0.1), location: 0), .init(color: .black.opacity(0.2), location: 0.36), .init(color: .black, location: 0.74)], startPoint: .top, endPoint: .bottom).allowsHitTesting(false)
            VStack(alignment: .leading, spacing: 4 * k) {
                Text("拿起来就练").font(Look.hei(31 * k)).lineLimit(1).minimumScaleFactor(0.6)
                Text(hand.reads ? "什么动作、几次，手表来认。认不准会问你" : "先在手机上选个动作").font(.system(size: 14.5 * k)).foregroundStyle(Look.soft).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }.padding(.horizontal, 13 * k).padding(.bottom, 18 * k)
        }
        .overlay(alignment: .topLeading) { Button(action: more) { Image(systemName: "ellipsis").font(.system(size: 17 * k, weight: .bold)).frame(width: 44 * k, height: 40 * k).contentShape(Rectangle()) }.buttonStyle(.plain).padding(.leading, 4 * k).accessibilityLabel("更多") }
    }
}
// 歇着：倒计时，下面是刚才那组
struct RestFace: View {
    @Environment(Hand.self) private var hand
    var until: Date, k: CGFloat
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { c in
            let left = max(0, until.timeIntervalSince(c.date)), s = Int(left.rounded(.up)), x = hand.last
            VStack(alignment: .leading, spacing: 0) {
                Text(x?.warm == true ? "热身好了，歇一会儿" : hand.lift.map { $0.full ? "\($0.name)做完了" : "歇一会儿" } ?? "歇一会儿").font(.system(size: 15 * k)).foregroundStyle(Look.soft).lineLimit(1).frame(maxWidth: 130 * k, alignment: .leading).padding(.top, 10 * k)
                Text(String(format: "%d:%02d", s / 60, s % 60)).font(Look.num(88 * k)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity).frame(height: 88 * k)
                if let x, !x.warm, x.line.count > 8 {
                    Curve(y: x.line).stroke(Look.chalk, style: .init(lineWidth: 1.8 * k, lineCap: .round, lineJoin: .round)).frame(height: 36 * k)
                    Text("\(x.n) 次" + (x.slow.map { "，" + slowWords($0) } ?? "")).font(.system(size: 14 * k)).foregroundStyle(Look.soft).lineLimit(1).minimumScaleFactor(0.8).padding(.top, 6 * k)
                } else {
                    GeometryReader { g in ZStack(alignment: .leading) { Capsule().fill(Look.slate); Capsule().fill(Look.chalk).frame(width: g.size.width * min(1, left / max(1, hand.d.total))) } }.frame(height: 5 * k).padding(.horizontal, 14 * k).padding(.top, 8 * k)
                    if let l = hand.lift, !l.full { Text(l.heat?.first.map { "接着热身 \(kgText($0.first ?? 0)) 公斤 \(Int($0.last ?? 0)) 次" } ?? "下一组 " + (l.kg > 0 ? "\(kgText(l.kg)) 公斤 " : "") + "\(l.reps) \(l.seconds ? "秒" : "次")").font(.system(size: 14 * k)).foregroundStyle(Look.soft).lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity).padding(.top, 9 * k) }
                }
                Spacer(minLength: 4)
                HStack(spacing: 7 * k) { Button { withAnimation { hand.undo() } } label: { Image(systemName: "arrow.uturn.backward") }.buttonStyle(Pill(main: false, h: 40 * k, size: 16 * k)).frame(width: 54 * k).accessibilityLabel("撤回"); Button("不歇了") { withAnimation { hand.rested(true) } }.buttonStyle(Pill(h: 40 * k, size: 17 * k)) }.padding(.bottom, 13 * k)
            }.padding(.horizontal, 12 * k).onChange(of: s) { _, v in if v == 0 { withAnimation { hand.rested(false) } } }
        }
    }
}
struct Curve: Shape {
    var y: [Float]
    func path(in r: CGRect) -> Path { Path { p in for (i, v) in y.enumerated() { let q = CGPoint(x: r.minX + r.width * CGFloat(i) / CGFloat(max(1, y.count - 1)), y: r.maxY - r.height * CGFloat(v)); if i == 0 { p.move(to: q) } else { p.addLine(to: q) } } } }
}
func slowWords(_ s: Double) -> String { switch s { case ..<0.05: "快慢差不多"; case ..<0.15: "最后慢了一成"; case ..<0.225: "最后慢了两成"; case ..<0.275: "最后慢了两成半"; case ..<0.35: "最后慢了三成"; case ..<0.45: "最后慢了四成"; case ..<0.75: "最后慢了一半"; default: "最后慢了很多" } }
