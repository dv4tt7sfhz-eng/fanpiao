import SwiftUI

// 1.8 手表数次数，手机上看到的：正在数、歇着看这一组、每一次多快、数得准吗

// 手的线：一次一个峰，峰上一个点
struct HandLine: View {
    var y: [Double]                    // 0 到 1
    var tops: [Int] = []
    var width: CGFloat = 2.4, dot: CGFloat = 7
    var nums = false
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height - (nums ? 20 : 0), dy: CGFloat = nums ? 20 : 0, n = CGFloat(max(1, y.count - 1))
            let at: (Int) -> CGPoint = { i in CGPoint(x: w * CGFloat(i) / n, y: dy + dot / 2 + (h - dot) * (1 - CGFloat(y[i]))) }
            ZStack(alignment: .topLeading) {
                Path { p in for i in y.indices { if i == 0 { p.move(to: at(0)) } else { p.addLine(to: at(i)) } } }.stroke(Color.chalk, style: .init(lineWidth: width, lineCap: .round, lineJoin: .round))
                ForEach(Array(tops.enumerated()), id: \.offset) { k, i in if y.indices.contains(i) {
                    Circle().fill(Color.chalk).frame(width: dot, height: dot).position(at(i))
                    if nums { Text("\(k + 1)").font(.num(15)).foregroundStyle(Color.mute).position(x: at(i).x, y: at(i).y - 14) }
                } }
            }
        }.accessibilityHidden(true)
    }
}
extension RepNote { var curve: [Double] { line.map { min(1, max(0, Double($0) / 100)) } } }

// 训练页：手表正在数的这一组
struct LiveCard: View {
    var x: WristLive, nth: Int, goal: Int
    // 每个高点放一个圆点
    private var tops: [Int] {
        let y = x.line; var t: [Int] = []; guard y.count > 6 else { return [] }
        for i in 1..<(y.count - 1) where y[i] > 0.6 && y[i] >= y[i - 1] && y[i] > y[i + 1] { if let l = t.last, y[l...i].min()! > 0.5 { if y[i] > y[l] { t[t.count - 1] = i } } else { t.append(i) } }
        return t
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack { Text(x.side > 0 ? "第 \(nth) 组，另一边" : "第 \(nth) 组").font(.system(size: 15, weight: .bold)); Spacer(); Image(systemName: "applewatch").font(.system(size: 14, weight: .semibold)); Text("手表正在数").font(.system(size: 14)) }.foregroundStyle(Color.soft)
            HStack(alignment: .lastTextBaseline, spacing: 8) { Text("\(x.n)").font(.num(112)).monospacedDigit().contentTransition(.numericText()).frame(height: 100); Text("次，要做 \(goal) 次").font(.system(size: 15)).foregroundStyle(Color.mute) }.padding(.top, 4)
            HandLine(y: x.line.map { Double(min(1, max(0, $0))) }, tops: tops).frame(height: 62).padding(.trailing, -16).opacity(x.line.count > 6 ? 1 : 0)
        }.padding(.horizontal, 16).padding(.top, 13).padding(.bottom, 15).background(Color.two(0xF6F7F7, 0x171B1E), in: RoundedRectangle(cornerRadius: 22)).clipped()
            .accessibilityElement(children: .ignore).accessibilityLabel("手表正在数，第 \(nth) 组，\(x.n) 次")
    }
}
// 歇着：刚才这一组怎么样，最多还能做几次
struct DoneStrip: View {
    var ex: String, nth: Int, set: SetLog
    var more: () -> Void
    @Environment(Store.self) private var store
    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            if let n = set.note, n.line.count > 8 {
                Button(action: more) {
                    HStack(spacing: 12) {
                        HandLine(y: n.curve, width: 1.8, dot: 1).frame(width: 128, height: 34)
                        VStack(alignment: .leading, spacing: 2) { Text("手表数了 \(set.reps) 次").font(.system(size: 15, weight: .bold)); if let s = n.slow { Text(Counting.words(s)).font(.system(size: 13)).foregroundStyle(Color.mute) } }
                        Spacer(minLength: 0); Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(Color.mute)
                    }.contentShape(Rectangle())
                }.buttonStyle(Press()).accessibilityLabel("看这一组每一次多快")
                Hair()
            }
            HStack(spacing: 7) {
                Text("最多还能做几次").font(.system(size: 15, weight: .bold)).fixedSize(); Spacer(minLength: 2)
                ForEach(0..<4, id: \.self) { i in let on = set.spare == i
                    Button { Feel.tick(store.data.settings); withAnimation(.snappy) { store.spare(ex, on ? nil : i) } } label: { Text(i == 3 ? "3+" : "\(i)").font(.num(21)).foregroundStyle(on ? Color.ink : Color.chalk).frame(width: 46, height: 40).background(on ? Color.chalk : Color.two(0xD8DCDE, 0xFFFFFF, 1, 0.13), in: Capsule()) }
                        .buttonStyle(Press()).accessibilityLabel(i == 0 ? "一次都不行了" : i == 3 ? "还能做三次以上" : "还能做 \(i) 次").accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }.padding(.horizontal, 12).padding(.vertical, 12).grouped(RoundedRectangle(cornerRadius: 20)).padding(.horizontal, -8)
    }
}

// 每一次多快
struct RepsPage: View {
    var l: ExLog
    @State var i: Int
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        let e = store.ex(l.ex), s = l.done[min(i, l.done.count - 1)], n = s.note, slow = n?.slow
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 12) { Button { dismiss() } label: { GlassIcon(icon: "chevron.left") }.accessibilityLabel("返回"); Text("\(e?.name ?? "")，第 \(i + 1) 组").font(.system(size: 22, weight: .black)).lineLimit(1).minimumScaleFactor(0.7) }.padding(.top, 14)
                if let n, n.line.count > 8 {
                    HandLine(y: n.curve, tops: n.tops, width: 2.6, dot: 8, nums: true).frame(height: 138).padding(.horizontal, -18).padding(.top, 22).id(i)
                    Text("手抬起来，再放下去，这条线就是你的手").font(.system(size: 13)).foregroundStyle(Color.mute).padding(.top, 10)
                }
                Text(head(slow)).font(.hei(38)).kerning(-1.2).lineLimit(1).minimumScaleFactor(0.7).padding(.top, 18)
                Text(line(s, n)).font(.system(size: 16)).foregroundStyle(Color.soft).lineSpacing(5).padding(.top, 5)
                if let n, n.each.count > 1 {
                    let top = n.each.max() ?? 1, many = n.each.count > 14
                    HStack(alignment: .bottom, spacing: many ? 3 : 7) {
                        ForEach(Array(n.each.enumerated()), id: \.offset) { k, v in let edge = k == 0 || k == n.each.count - 1
                            VStack(spacing: 5) {
                                if !many || edge { Text(String(format: "%.1f", v)).font(.num(16)).foregroundStyle(edge ? Color.chalk : Color.mute).fixedSize() }
                                RoundedRectangle(cornerRadius: many ? 4 : 8).fill(Color.chalk.opacity(edge ? 1 : 0.42)).frame(height: max(8, 112 * v / top))
                                if !many || edge || (k + 1) % 5 == 0 { Text("\(k + 1)").font(.num(15)).foregroundStyle(Color.mute).fixedSize() } else { Text(" ").font(.num(15)) }
                            }.frame(maxWidth: .infinity)
                        }
                    }.frame(height: 160, alignment: .bottom).padding(.top, 18).accessibilityElement(children: .ignore).accessibilityLabel("每一次用了几秒：" + n.each.map { String(format: "%.1f", $0) }.joined(separator: "，"))
                    Text("每一次用了几秒").font(.system(size: 13)).foregroundStyle(Color.mute).padding(.top, 8)
                }
                VStack(spacing: 0) {
                    ForEach(l.done.indices, id: \.self) { k in if k != i, let m = l.done[k].note {
                        Hair()
                        Button { withAnimation(.snappy) { i = k } } label: {
                            HStack(spacing: 10) {
                                Text("第 \(k + 1) 组").font(.system(size: 16, weight: .bold)).frame(width: 64, alignment: .leading)
                                HandLine(y: m.curve, width: 1.8, dot: 1).frame(height: 28).opacity(m.line.count > 8 ? 0.85 : 0)
                                Text("\(l.done[k].reps)").font(.num(24)); Text("次" + (m.slow.map { $0 < 0.05 ? "" : "，慢 \(Int(($0 * 100).rounded()))%" } ?? "")).font(.system(size: 13)).foregroundStyle(Color.mute).frame(width: 76, alignment: .leading)
                            }.frame(height: 60).contentShape(Rectangle())
                        }.buttonStyle(Press()).accessibilityElement(children: .ignore).accessibilityLabel("看第 \(k + 1) 组，\(l.done[k].reps) 次").accessibilityAddTraits(.isButton)
                    } }
                }.padding(.top, 18)
            }.padding(.horizontal, 18).padding(.bottom, 30)
        }.scrollIndicators(.hidden).foregroundStyle(Color.chalk).presentationDetents([.large]).presentationBackground(Color.ink).presentationDragIndicator(.visible)
    }
    private func head(_ s: Double?) -> String { guard let s else { return "手表数的这一组" }; return s < 0.05 ? "从头到尾一样快" : s < 0.15 ? "后面慢了一点点" : "做到后面慢了" }
    private func line(_ s: SetLog, _ n: RepNote?) -> String {
        var t = ""
        if let x = n?.each, x.count > 1 { t = String(format: "第一次 %.1f 秒，最后一次 %.1f 秒。", x[0], x[x.count - 1]) } else if n != nil { t = "这一组\((n!.said ?? n!.raw) == s.reps ? "" : "你改过次数，")分不清每一次几秒，只记了次数。" }
        switch s.spare { case 0?: t += "你说一次都做不动了。偶尔可以，不用每组都这样。"; case 1?, 2?: t += "你说还能做 \(s.spare!) 次，刚刚好。"; case 3?: t += "你说还能做三次以上，可以再重一点。"; default: break }
        return t
    }
}

// 手表数得准吗
struct MarksPage: View {
    @Environment(Store.self) private var store
    var body: some View {
        let ms = Counting.marks(store.data.sessions), all = ms.reduce(0) { $0 + $1.sets }, same = ms.reduce(0) { $0 + $1.same }, still = Catalog.all.filter { Counting.way($0) == .no && !$0.seconds }.map(\.name)
        PhotoPage(name: "countlit", head: 296, ratio: 420.0 / 402, back: true) {
            Text("手表数得准吗").font(.hei(42)).kerning(-1.4).lineLimit(1).minimumScaleFactor(0.7)
            Text(all == 0 ? "还没数过。戴着手表练一次，这里就有你自己的数。" : "数了 \(all) 组，\(same) 组不用改。你改过几次，它就记住你怎么做。").font(.system(size: 16)).foregroundStyle(Color.soft).lineSpacing(5).padding(.top, 5)
            VStack(spacing: 0) { ForEach(ms.prefix(12), id: \.ex) { m in if let e = store.ex(m.ex) { row(m, e) } } }.padding(.top, 12)
            Hair()
            part("先拿别人的数据测过", "用一半人教它，再拿另一半没见过的人测，一共 \(Tested.sets) 组：\(Tested.same) 数得一模一样，\(Tested.near) 差一次以内。弯举、侧平举最准，俯卧撑、卷腹最容易差。")
            part("这些数不了", still.joined(separator: "、") + "，还有平板支撑。手不动，手表感觉不到，做完点一下。")
            part("这些没测过", Catalog.all.filter { Counting.untried.contains($0.id) }.map(\.name).joined(separator: "、") + "。公开的数据里没有，先试试，数错了转表冠改。")
            know
            Text("数据：Microsoft Exercise Recognition from Wearable Sensors dataset").font(.system(size: 12)).foregroundStyle(Color.mute).padding(.top, 18)
        }
    }
    // 1.10 认动作
    @ViewBuilder private var know: some View {
        let ks = Counting.knows(store.data.sessions), all = ks.reduce(0) { $0 + $1.sets }, ok = ks.reduce(0) { $0 + $1.right }
        Text("认动作准吗").font(.hei(32)).padding(.top, 34)
        Text(all == 0 ? "还没认过。每个动作你自己练过一次，它就记住你怎么做，下次就准多了。" : "认了 \(all) 组，\(ok) 组一次就认对。练得越多，认得越准。").font(.system(size: 16)).foregroundStyle(Color.soft).lineSpacing(5).padding(.top, 5)
        VStack(spacing: 0) { ForEach(ks.prefix(12), id: \.ex) { k in if let e = store.ex(k.ex) { Hair(); HStack(spacing: 10) { Fig(e: e, h: 52); Text(e.name).font(.system(size: 17, weight: .heavy)).lineLimit(1); Spacer(minLength: 4); Text("\(k.sets) 组，认对 \(k.right) 组").font(.system(size: 14)).foregroundStyle(Color.mute).fixedSize() }.frame(height: 60).accessibilityElement(children: .combine) } } }.padding(.top, 10)
        Hair()
        part("怎么认的", "先比你自己做过的，再问一个小模型。你的动作只存在手表里，不会传出去。")
        part("没练过的动作", "公开数据里有真人做的 14 种，没见过的人来做，一天练六个动作的话，\(Tested.know) 能认对。别的动作是用上杠自己的 3D 动作教的，第一次容易认错，所以会先问你一句。")
    }
    private func row(_ m: Counting.Mark, _ e: Exercise) -> some View {
        VStack(spacing: 0) {
            Hair()
            HStack(spacing: 10) {
                Fig(e: e, h: 62)
                VStack(alignment: .leading, spacing: 8) { Text(e.name).font(.system(size: 17, weight: .heavy)).lineLimit(1); HStack(spacing: 4) { ForEach(0..<min(10, m.sets), id: \.self) { k in Circle().strokeBorder(Color.mute, lineWidth: 1.4).background(Circle().fill(Double(k) < Double(m.same) * Double(min(10, m.sets)) / Double(m.sets) - 0.01 ? Color.chalk : .clear)).frame(width: 9, height: 9) } } }
                Spacer(minLength: 4)
                Text("\(m.sets) 组，" + (m.same == m.sets ? "没改过" : "改过 \(m.sets - m.same) 组")).font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.8)
            }.frame(height: 70)
        }.accessibilityElement(children: .combine)
    }
    private func part(_ t: String, _ s: String) -> some View { VStack(alignment: .leading, spacing: 5) { Text(t).font(.system(size: 17, weight: .heavy)); Text(s).font(.system(size: 14.5)).foregroundStyle(Color.mute).lineSpacing(5).fixedSize(horizontal: false, vertical: true) }.padding(.top, 16) }
}
// 数次数的模型在没见过的人身上测出来的
enum Tested { static let sets = 376, same = "66%", near = "89%", know = "98%" }

struct WatchPage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var w = Wrist.shared
    var body: some View {
        PhotoPage(name: "pulse", head: 280, ratio: 4.0 / 3, back: true, bottom: false) {
            Text("手表帮你\n数次数、认动作").font(.hei(42)).kerning(-0.5).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
            Text(w.installed ? "手表上的上杠已经装好，和手机连着。" : w.paired ? "手表连着手机，但是还没装手表上的上杠。" : "没找到配对的 Apple Watch。").font(.system(size: 17, weight: .bold)).foregroundStyle(w.installed ? Color.chalk : Color.tired).padding(.top, 10)
            Text("拿起来就开始数，放下就记好，不用点。换了动作，它自己跟过去；拿不准会问你。数错了，转表冠改。").font(.system(size: 17)).foregroundStyle(Color.soft).lineSpacing(6).padding(.top, 10)
            Toggle(isOn: Binding(get: { store.data.settings.hand }, set: { v in store.change { $0.settings.hand = v } })) { VStack(alignment: .leading, spacing: 2) { Text("自动数次数").font(.system(size: 18, weight: .medium)); Text("关掉就做完一组点一下").font(.system(size: 14)).foregroundStyle(Color.mute) } }.tint(Color.on).frame(height: 68).padding(.top, 12)
            Hair()
            if store.data.settings.hand { Toggle(isOn: Binding(get: { store.data.settings.know }, set: { v in store.change { $0.settings.know = v } })) { VStack(alignment: .leading, spacing: 2) { Text("自己认动作").font(.system(size: 18, weight: .medium)); Text("关掉就照手机上排好的顺序来").font(.system(size: 14)).foregroundStyle(Color.mute) } }.tint(Color.on).frame(height: 68); Hair() }
            Button { nav.path.append(.marks) } label: { HStack { VStack(alignment: .leading, spacing: 2) { Text("准不准").font(.system(size: 18, weight: .medium)); Text("数得准吗，认得准吗，哪些做不了").font(.system(size: 14)).foregroundStyle(Color.mute) }; Spacer(); Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold)).foregroundStyle(Color.mute) }.frame(height: 68).contentShape(Rectangle()) }.door(.marks, 18).buttonStyle(Press())
            Hair()
            Text("手表上还能：看今天练什么，歇够了震一下；跑步、走路、骑车看心率和距离，结束自动存回手机。").font(.system(size: 16)).foregroundStyle(Color.mute).lineSpacing(5).fixedSize(horizontal: false, vertical: true).padding(.top, 16)
            Text("怎么装").font(.system(size: 20, weight: .bold)).padding(.top, 24).padding(.bottom, 6)
            ForEach(Array(["手机装「带手表」的那个安装包，签名的时候手表那一份也要一起签。", "打开 iPhone 上的「Watch」App。", "往下找到「上杠」，点「安装」。", "装不上，多半是证书里没有手表。手机上的功能不受影响。"].enumerated()), id: \.offset) { i, t in
                HStack(alignment: .firstTextBaseline, spacing: 14) { Text("\(i + 1)").font(.num(24)).frame(width: 16); Text(t).font(.system(size: 17)).lineSpacing(5) }.padding(.vertical, 7)
            }
            Text("不装手表上的上杠也行：用手表自带的「体能训练」跑，连上 Apple 健康以后，数据一样会进来。").font(.system(size: 16)).foregroundStyle(Color.mute).lineSpacing(5).padding(.top, 14)
        }
    }
}
