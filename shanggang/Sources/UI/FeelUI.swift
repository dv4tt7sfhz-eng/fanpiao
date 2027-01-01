import SwiftUI

// 找发力感：上面是 3D 人，下面一次只讲一步。能跟着数，能点酸在哪里，做完自己查
struct FeelPage: View {
    var e: Exercise
    @Environment(\.dismiss) private var dismiss
    @Environment(Store.self) private var store
    @State private var stage: FigStage
    @State private var at = 0
    @State private var ready: Set<Int> = []          // 调好了几样
    @State private var count: Int?                   // 正在数几
    @State private var rep = 0                       // 第几次
    @State private var holding = false
    @State private var job: Task<Void, Never>?
    @State private var part = 0                      // 放下去、用力、最紧
    @State private var sore: Int?
    @State private var right: [Int: Bool] = [:]
    @AppStorage("lesson.talk") private var talk = false
    static let names = ["先摸到它", "空手先收紧", "把位置调好", "轻轻试 5 次", "每一段什么感觉", "酸错地方了？", "做完查一下"]
    init(e: Exercise) { self.e = e; _stage = State(initialValue: FigStage(e.id, .full)) }
    private var g: FeelGuide? { FeelGuide.map[e.id] }
    private var touch: String { FigWords.map[e.id]?.steps.first { $0.k == "find" }?.line ?? "练的是\(e.what)。" }
    private var move: FigBook.Move? { FigBook.shared?.moves[e.id] }
    var body: some View {
        GeometryReader { z in
            ZStack(alignment: .top) {
                FigView(stage: stage, high: 0.27).ignoresSafeArea()
                LinearGradient(stops: [stop(0.85, 0), stop(0.6, 0.55), stop(0, 1)], startPoint: .top, endPoint: .bottom).frame(height: 130).ignoresSafeArea().allowsHitTesting(false)      // 名字压在人头上也看得清
                VStack(spacing: 0) { Spacer(); LinearGradient(stops: [stop(0, 0), stop(0.92, 0.16), stop(1, 0.3)], startPoint: .top, endPoint: .bottom).frame(height: z.size.height * 0.62) }.ignoresSafeArea().allowsHitTesting(false)
                VStack(spacing: 0) {
                    HStack {
                        GlassButton(icon: "xmark", label: "关掉") { dismiss() }
                        Spacer(); Text(e.name).font(.system(size: 17, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7).shadow(color: .black, radius: 6); Spacer()
                        GlassButton(icon: talk ? "speaker.wave.2.fill" : "speaker.slash.fill", label: talk ? "别念了" : "念给我听") { talk.toggle(); if talk { say() } else { Voice.hush() } }
                    }
                    Spacer(minLength: 0)
                    if let g {
                        ScrollViewReader { sc in ScrollView {
                            VStack(alignment: .leading, spacing: 14) {
                                HStack(alignment: .firstTextBaseline, spacing: 12) { Text("\(at + 1)").font(.num(44)); Text(Self.names[at]).font(.hei(30)).lineLimit(1).minimumScaleFactor(0.7) }.accessibilityElement(children: .combine)
                                step(g)
                                Color.clear.frame(height: 1).id("end")
                            }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, 6).padding(.bottom, 14)
                        }.scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize).frame(height: z.size.height * 0.47).id(at).transition(.opacity)
                            .onChange(of: right) { if right.count > 1 { down(sc) } }          // 答完两问，第三问和结果自己滑上来
                            .onChange(of: part) { if part == 2 { down(sc) } } }
                        bar
                    } else { Text("这个动作还没写").font(.system(size: 17)).padding(.bottom, 80) }
                }.padding(.horizontal, 18).padding(.top, 6).padding(.bottom, 8)
            }
        }.foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea()).preferredColorScheme(.dark).statusBarHidden()
            .onAppear {
                UIApplication.shared.isIdleTimerDisabled = true
                let a = ProcessInfo.processInfo.arguments; if let i = a.firstIndex(of: "-sgStep"), i + 1 < a.count, let k = Int(a[i + 1]), Self.names.indices.contains(k) { at = k; if k == 5 { sore = 0 } }
                pose()
            }
            .onDisappear { job?.cancel(); UIApplication.shared.isIdleTimerDisabled = store.active != nil; Voice.hush() }
    }

    // 一步一步
    @ViewBuilder private func step(_ g: FeelGuide) -> some View {
        switch at {
        case 0:
            line(touch)
            line("平时先用手摸着做两下，手知道它在哪里，脑子才找得到。", soft: true)
        case 1:
            line(g.empty)
            go(count.map { "夹住，\($0)" } ?? "跟我数五下", on: count != nil) { squeeze() }
            line("能感觉到它变硬，再去拿重量。感觉不到就多做两遍。", soft: true)
        case 2:
            ForEach(g.set.indices, id: \.self) { i in
                Button { Feel.tick(store.data.settings); withAnimation(.snappy) { if ready.contains(i) { ready.remove(i) } else { ready.insert(i) } } } label: {
                    HStack(alignment: .top, spacing: 14) {
                        Image(systemName: ready.contains(i) ? "checkmark.circle.fill" : "circle").font(.system(size: 24)).foregroundStyle(ready.contains(i) ? Color.chalk : Color.mute)
                        Text(g.set[i]).font(.system(size: 17)).lineSpacing(5).multilineTextAlignment(.leading); Spacer(minLength: 0)
                    }.padding(16).frame(maxWidth: .infinity, alignment: .leading).grouped(RoundedRectangle(cornerRadius: 18))
                }.buttonStyle(Press()).accessibilityAddTraits(ready.contains(i) ? .isSelected : [])
            }
        case 3:
            if loop { line("做 10 秒就停，只管感觉，不管做了多少。") } else {
                line(FeelGuide.light(e, kg: store.kg(e.id), bar: store.data.settings.bar, store.data.weights(e)) + "。")
                line("做 5 次，每次停 2 秒。停在：\(g.hold)。")
            }
            go(loop ? count.map { "还有 \($0) 秒" } ?? "开始 10 秒" : rep == 0 ? "跟着他做" : holding ? "第 \(rep) 次，停住 \(count ?? 2)" : "第 \(rep) 次", on: rep > 0 || count != nil) { loop ? ten() : five() }
            line("停住的时候，问自己：是不是刚才摸到的那块在用力？", soft: true)
        case 4:
            feel(0, "放下去、回来的时候", g.long); feel(1, "用力的时候", g.work); feel(2, "最重、最紧的那一下", g.peak)
        case 5:
            line("点一下你酸在哪里。")
            ForEach(g.wrongs.indices, id: \.self) { i in
                let w = g.wrongs[i], on = sore == i
                Button { Feel.tick(store.data.settings); withAnimation(.snappy) { sore = on ? nil : i } } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack { Text(w.place).font(.system(size: 18, weight: .bold)); Spacer(); Image(systemName: on ? "chevron.up" : "chevron.down").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.mute) }
                        if on { Text("多半是因为：\(w.why)。").font(.system(size: 16)).foregroundStyle(Color.soft).lineSpacing(5); Text("这样改：\(w.fix)。").font(.system(size: 17, weight: .semibold)).lineSpacing(5) }
                    }.multilineTextAlignment(.leading).padding(16).frame(maxWidth: .infinity, alignment: .leading).grouped(RoundedRectangle(cornerRadius: 18))
                }.buttonStyle(Press()).accessibilityAddTraits(on ? .isSelected : [])
            }
            line("肌肉发酸发热是正常的。刺痛、发麻、关节里面疼，马上停；过两三天还疼，去看医生。", soft: true)
        default:
            ForEach(g.ask.indices, id: \.self) { i in
                VStack(alignment: .leading, spacing: 10) {
                    Text(g.ask[i] + "？").font(.system(size: 17, weight: .semibold)).lineSpacing(5)
                    HStack(spacing: 10) { answer(i, true, "做对了"); answer(i, false, "还不太对") }
                }.padding(16).frame(maxWidth: .infinity, alignment: .leading).grouped(RoundedRectangle(cornerRadius: 18))
            }
            if right.count == g.ask.count {
                if right.values.allSatisfy({ $0 }) { line("找到了。正式做的时候就照这个感觉，重量一点一点加，感觉没了就退回去。") }
                else { line("还差一点，很正常。换轻一点，再试 5 次。"); go("回到第 4 步再试", on: false) { withAnimation(.snappy) { right = [:]; go(3) } } }
            }
        }
    }
    private func down(_ sc: ScrollViewProxy) { Task { @MainActor in try? await Task.sleep(for: .milliseconds(120)); withAnimation(.snappy) { sc.scrollTo("end", anchor: .bottom) } } }
    private func line(_ t: String, soft: Bool = false) -> some View { Text(t).font(.system(size: soft ? 16 : 18)).foregroundStyle(soft ? Color.soft : Color.chalk).lineSpacing(6).fixedSize(horizontal: false, vertical: true) }
    private func go(_ t: String, on: Bool, _ f: @escaping () -> Void) -> some View {
        Button(action: f) { Text(t).font(.system(size: 18, weight: .bold)).monospacedDigit().foregroundStyle(on ? Color.chalk : Color.ink).frame(maxWidth: .infinity).frame(height: 56).background(on ? Color.white.opacity(0.14) : Color.chalk, in: Capsule()) }.buttonStyle(Press()).disabled(on)
    }
    private func feel(_ i: Int, _ t: String, _ s: String) -> some View {
        Button { Feel.tick(store.data.settings); withAnimation(.snappy) { part = i }; pose(); if talk { Voice.hush(); Voice.say(t + "。" + s) } } label: {
            VStack(alignment: .leading, spacing: 5) { Text(t).font(.system(size: 15, weight: .semibold)).foregroundStyle(part == i ? Color.ink.opacity(0.7) : Color.mute); Text(s).font(.system(size: 17, weight: part == i ? .semibold : .regular)).lineSpacing(5) }
                .multilineTextAlignment(.leading).foregroundStyle(part == i ? Color.ink : Color.chalk).padding(16).frame(maxWidth: .infinity, alignment: .leading).background(part == i ? Color.chalk : Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 18))
        }.buttonStyle(Press()).accessibilityAddTraits(part == i ? .isSelected : [])
    }
    private func answer(_ i: Int, _ v: Bool, _ t: String) -> some View {
        let on = right[i] == v
        return Button {
            Feel.tick(store.data.settings); withAnimation(.snappy) { right[i] = v }
            if let g, right.count == g.ask.count { let ok = right.values.allSatisfy { $0 }; store.change { $0.felt[e.id] = ok ? store.clock() : nil } }
        } label: { Text(t).font(.system(size: 16, weight: .semibold)).foregroundStyle(on ? Color.ink : Color.chalk).frame(maxWidth: .infinity).frame(height: 46).background(on ? Color.chalk : Color.white.opacity(0.1), in: Capsule()) }.buttonStyle(Press()).accessibilityLabel("第 \(i + 1) 问，\(t)").accessibilityAddTraits(on ? .isSelected : [])
    }
    private var bar: some View {
        VStack(spacing: 12) {
            HStack(spacing: 5) { ForEach(Self.names.indices, id: \.self) { i in Button { go(i) } label: { Capsule().fill(i <= at ? Color.chalk : Color.white.opacity(0.2)).frame(height: 4).frame(maxWidth: .infinity).frame(height: 24).contentShape(Rectangle()) }.accessibilityLabel("第 \(i + 1) 步，\(Self.names[i])") } }
            HStack(spacing: 10) {
                if at > 0 { Button { go(at - 1) } label: { Text("上一步").font(.system(size: 17, weight: .semibold)).frame(width: 112, height: 54).background(Color.white.opacity(0.1), in: Capsule()) }.buttonStyle(Press()) }
                Button { if at == Self.names.count - 1 { dismiss() } else { go(at + 1) } } label: { Text(at == Self.names.count - 1 ? "好了" : "下一步").font(.system(size: 18, weight: .bold)).foregroundStyle(Color.ink).frame(maxWidth: .infinity).frame(height: 54).background(Color.chalk, in: Capsule()) }.buttonStyle(Press())
            }
        }
    }

    // 换一步：人跟着换姿势
    private func go(_ i: Int) { job?.cancel(); count = nil; rep = 0; holding = false; withAnimation(.easeOut(duration: 0.25)) { at = i }; pose(); if talk { say() } }
    private var loop: Bool { move?.loop ?? false }
    private func pose() {
        guard let m = move, let g else { return }
        let still = ProcessInfo.processInfo.arguments.contains("-sgStill")
        switch at {
        case 0, 1: freeze(m.loop || m.downFirst || ["pecdeck", "crunchm", "cablecrunch", "curlmachine"].contains(e.id) ? 0 : g.stop(m)); stage.near = true      // 挑看得清那块肉的姿势
        case 2: freeze(0); stage.near = false
        case 4 where !m.loop:
            stage.near = true
            switch part { case 0: freeze(m.downFirst ? 1.3 : 2.8); case 1: stage.clock = 0; stage.playing = !still; default: freeze(m.downFirst ? 2.2 : 1.35) }
        case 5: stage.near = false; stage.playing = !still
        default: stage.near = at == 4; stage.playing = !still
        }
        stage.wake()
    }
    private func freeze(_ t: Float) { stage.playing = false; stage.clock = t }
    private func say() {
        guard let g else { return }
        let t = [touch, g.empty, g.set.joined(separator: "。"), loop ? "做十秒就停" : "做五次，每次停两秒。停在\(g.hold)", g.long + g.work + g.peak, g.wrongs.map { "如果\($0.place)，\($0.fix)" }.joined(separator: "。"), g.ask.joined(separator: "。")][at]
        Voice.hush(); Voice.say(Self.names[at] + "。" + t)
    }
    private func wait(_ s: Double) async -> Bool { try? await Task.sleep(for: .seconds(s)); return !Task.isCancelled }
    private func squeeze() {
        job?.cancel(); job = Task { @MainActor in
            for n in 1...5 { count = n; Feel.tap(store.data.settings); if talk { Voice.say("\(n)") }; guard await wait(1) else { return } }
            count = nil; Feel.restOver(store.data.settings)
        }
    }
    private func ten() {
        job?.cancel(); job = Task { @MainActor in
            for n in stride(from: 10, to: 0, by: -1) { count = n; if n <= 3 { Feel.tap(store.data.settings) }; guard await wait(1) else { return } }
            count = nil; Feel.restOver(store.data.settings)
        }
    }
    // 跟着做 5 次：人做到该停的地方，停 2 秒，再接着
    private func five() {
        guard let m = move, let g else { return }
        let h = Double(g.stop(m)), all = Double(m.period)
        job?.cancel(); job = Task { @MainActor in
            for n in 1...5 {
                rep = n; holding = false; stage.clock = 0; stage.playing = true; stage.wake(); if talk { Voice.say("第\(n)次") }
                guard await wait(h) else { return }
                stage.playing = false; stage.clock = Float(h); stage.wake(); holding = true
                for k in [2, 1] { count = k; Feel.tap(store.data.settings); guard await wait(1) else { return } }
                holding = false; count = nil; stage.playing = true; stage.wake()
                guard await wait(max(0.2, all - h)) else { return }
            }
            rep = 0; Feel.restOver(store.data.settings)
        }
    }
}

// 动作页里的入口
struct FeelCard: View {
    var e: Exercise
    var done: Date?
    var now: Date
    var tap: () -> Void
    var body: some View {
        Button(action: tap) {
            HStack(spacing: 14) {
                Image(systemName: "hand.point.up.left.fill").font(.system(size: 22, weight: .semibold)).frame(width: 50, height: 50).knob(Circle())
                VStack(alignment: .leading, spacing: 3) { Text("找发力感").font(.hei(22)); Text(done.map { "\(dayText($0, now: now))找到过，再练练" } ?? "7 步，先摸到它，再轻轻试 5 次").font(.system(size: 15)).foregroundStyle(Color.soft).lineLimit(1).minimumScaleFactor(0.8) }
                Spacer(minLength: 0); Image(systemName: done == nil ? "arrow.right" : "checkmark").font(.system(size: 17, weight: .semibold)).foregroundStyle(Color.soft)
            }.padding(16).frame(maxWidth: .infinity, alignment: .leading).grouped(RoundedRectangle(cornerRadius: 20)).contentShape(Rectangle())
        }.buttonStyle(Press()).accessibilityElement(children: .ignore).accessibilityLabel("找发力感").accessibilityAddTraits(.isButton)
    }
}
