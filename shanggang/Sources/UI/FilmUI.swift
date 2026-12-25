import SwiftUI

// 教程片子：镜头一路走，讲到哪里哪里亮。上面是时间，下面是一句话，按钮几秒后自己藏起来，碰一下屏幕又出来
struct FilmPage: View {
    var e: Exercise
    @Environment(\.dismiss) private var dismiss
    @Environment(Store.self) private var store
    @State private var stage: FigStage
    @State private var tools = true
    @State private var touched = 0
    @State private var listing = false
    @State private var steps = false
    @State private var was = true
    @AppStorage("lesson.talk") private var talk = false       // 边做边听，不用看屏幕
    init(e: Exercise) { self.e = e; _stage = State(initialValue: FigStage(e.id, .film)) }
    var body: some View {
        ZStack {
            FigView(stage: stage, high: 0.40).ignoresSafeArea()
            FilmNotes(stage: stage).ignoresSafeArea()
            VStack(spacing: 0) {
                LinearGradient(stops: [stop(0.62, 0), stop(0, 1)], startPoint: .top, endPoint: .bottom).frame(height: 150); Spacer()
                LinearGradient(stops: [stop(0, 0), stop(0.80, 0.42), stop(1, 0.8)], startPoint: .top, endPoint: .bottom).frame(height: 360)
            }.ignoresSafeArea().allowsHitTesting(false)
            Color.clear.contentShape(Rectangle()).padding(.top, 120).padding(.bottom, 170).allowsHitTesting(false)
            VStack(spacing: 0) {
                if let f = stage.film {
                    let i = min(stage.step, f.tape.shots.count - 1), q = f.tape.shots[i], ink = stage.strip
                    top(f, q.ch.isEmpty ? e.name : q.ch)
                    Spacer()
                    VStack(spacing: 9) {
                        Text(q.title).font(.hei(36)).kerning(2).lineLimit(1).minimumScaleFactor(0.6).opacity(ink.words)
                        Text(q.sub).font(.system(size: 17, weight: .medium)).foregroundStyle(Color.chalk.opacity(0.82)).lineLimit(1).minimumScaleFactor(0.7).opacity(ink.sub)
                    }.offset(y: ink.up * 7).multilineTextAlignment(.center).padding(.bottom, 26).accessibilityElement(children: .ignore).accessibilityLabel("\(q.title)。\(q.sub)")
                    buttons(f)
                } else { Spacer(); Text("这个动作还没有教程").font(.system(size: 17)); GlassButton(icon: "xmark", label: "关掉") { dismiss() }.padding(.vertical, 40) }
            }.padding(.horizontal, 22).padding(.top, 8).padding(.bottom, 6)
        }
        .simultaneousGesture(TapGesture().onEnded { withAnimation(.easeOut(duration: 0.25)) { tools = true }; touched += 1 })
        .foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea()).preferredColorScheme(.dark).statusBarHidden()
        .task(id: "\(touched)\(stage.playing)\(listing)") {
            guard stage.playing, !listing, !UIAccessibility.isVoiceOverRunning, !arg("filmtools") else { return }
            try? await Task.sleep(for: .seconds(3.6)); if !Task.isCancelled { withAnimation(.easeOut(duration: 0.5)) { tools = false } }
        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            let a = ProcessInfo.processInfo.arguments; if let i = a.firstIndex(of: "-sgAt"), i + 1 < a.count, let t = Float(a[i + 1]) { stage.playing = false; stage.time = max(0, t); if let f = stage.film { stage.step = f.shot(stage.time) } }
            if arg("filmlist") { listing = true }; if talk { say() }
        }
        .onChange(of: stage.step) { _, _ in if talk, stage.playing { say() } }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = store.active != nil; Voice.hush() }
        .sheet(isPresented: $listing, onDismiss: { stage.playing = was; stage.wake() }) { list }
        .fullScreenCover(isPresented: $steps, onDismiss: { stage.playing = true; stage.wake() }) { LessonPage(e: e) }
    }
    private func top(_ f: FilmReel, _ t: String) -> some View {
        VStack(spacing: 11) {
            HStack { Text(t).font(.system(size: 16, weight: .semibold)).lineLimit(1); Spacer(minLength: 12); Text(clock(stage.time)).font(.num(18)) + Text(" / \(clock(f.total))").font(.num(18)).foregroundStyle(Color.mute) }
            GeometryReader { g in Capsule().fill(.white.opacity(0.2)).overlay(alignment: .leading) { Capsule().fill(Color.chalk).frame(width: g.size.width * CGFloat(min(1, stage.time / f.total))) } }.frame(height: 1.6)
        }.shadow(color: .black.opacity(0.6), radius: 5).padding(.top, 6).accessibilityElement(children: .ignore).accessibilityLabel("\(t)，第 \(Int(stage.time)) 秒，一共 \(Int(f.total)) 秒")
    }
    private func clock(_ s: Float) -> String { "\(Int(s) / 60):" + String(format: "%02d", Int(s) % 60) }
    private func buttons(_ f: FilmReel) -> some View {
        VStack(spacing: 14) {
            GeometryReader { g in
                let k = CGFloat(min(1, max(0, stage.time / f.total)))
                ZStack(alignment: .leading) { Capsule().fill(.white.opacity(0.2)).frame(height: 2.5); Capsule().fill(Color.chalk).frame(width: g.size.width * k, height: 2.5); Circle().fill(Color.chalk).frame(width: 12, height: 12).offset(x: g.size.width * k - 6) }.frame(maxHeight: .infinity).contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0).onChanged { v in if stage.playing { was = true; stage.playing = false }; touched += 1; stage.seek(Float(min(1, max(0, v.location.x / g.size.width))) * f.total) }.onEnded { _ in stage.playing = was; was = true; stage.wake() })
            }.frame(height: 26).opacity(tools ? 1 : 0).allowsHitTesting(tools).accessibilityElement().accessibilityLabel("放到第 \(stage.step + 1) 段，一共 \(f.tape.shots.count) 段").accessibilityAdjustableAction { d in stage.chapter(d == .increment ? min(f.tape.shots.count - 1, stage.step + 1) : max(0, stage.step - 1)) }
            HStack(spacing: 0) {
                Group {
                    small(stage.playing ? "pause.fill" : "play.fill", stage.playing ? "停一下" : "接着放") { stage.playing.toggle(); stage.wake() }; Spacer(minLength: 0)
                    small("list.number", "有哪些段") { was = stage.playing; stage.playing = false; listing = true }; Spacer(minLength: 0)
                }.opacity(tools ? 1 : 0).allowsHitTesting(tools)
                Button { dismiss() } label: { Image(systemName: "xmark").font(.system(size: 19, weight: .bold)).frame(width: 56, height: 56).background(Color.white.opacity(0.13), in: Circle()).contentShape(Circle()) }.buttonStyle(Press()).accessibilityLabel("关掉")
                Group {
                    Spacer(minLength: 0); small("repeat", stage.loop ? "放完再来，开着" : "放完再来，关着", stage.loop ? 1 : 0.45) { stage.loop.toggle() }; Spacer(minLength: 0)
                    Button { let v: [Float] = [1, 1.5, 0.5]; stage.speed = v[((v.firstIndex(of: stage.speed) ?? 0) + 1) % 3]; touched += 1 } label: { Text(stage.speed == 1 ? "1×" : stage.speed > 1 ? "1.5×" : "0.5×").font(.num(21)).frame(width: 52, height: 52).contentShape(Rectangle()) }.buttonStyle(Press()).accessibilityLabel("快慢，现在 \(stage.speed == 1 ? "正常" : stage.speed > 1 ? "快一点" : "慢一半")")
                }.opacity(tools ? 1 : 0).allowsHitTesting(tools)
            }
        }
    }
    private func small(_ i: String, _ t: String, _ o: Double = 1, _ f: @escaping () -> Void) -> some View { Button { f(); touched += 1 } label: { Image(systemName: i).font(.system(size: 20, weight: .semibold)).opacity(o).frame(width: 52, height: 52).contentShape(Rectangle()) }.buttonStyle(Press()).accessibilityLabel(t) }
    private func say() { guard let f = stage.film, f.tape.shots.indices.contains(stage.step) else { return }; let q = f.tape.shots[stage.step]; Voice.hush(); Voice.say(q.title + "。" + q.sub) }
    private var list: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("\(e.name)教程").font(.hei(30)).padding(.bottom, 10)
                if let f = stage.film { ForEach(f.tape.shots.indices, id: \.self) { i in
                    let q = f.tape.shots[i]
                    Button { listing = false; was = true; stage.chapter(i) } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 14) {
                            Text(clock(f.begins[i])).font(.num(20)).foregroundStyle(Color.mute).frame(width: 44, alignment: .leading)
                            VStack(alignment: .leading, spacing: 3) { Text(q.title).font(.system(size: 18, weight: .bold)); Text(q.sub).font(.system(size: 15)).foregroundStyle(Color.mute) }
                            Spacer(minLength: 0); if i == stage.step { Circle().fill(Color.chalk).frame(width: 8, height: 8) }
                        }.padding(.vertical, 12).contentShape(Rectangle())
                    }.buttonStyle(Press()); Hair()
                } }
                Toggle(isOn: $talk) { VStack(alignment: .leading, spacing: 2) { Text("念给我听").font(.system(size: 17, weight: .semibold)); Text("边做边听，不用看屏幕").font(.system(size: 14)).foregroundStyle(Color.mute) } }.tint(Color.white.opacity(0.45)).padding(.vertical, 16)
                if FigWords.map[e.id] != nil {
                    Button { was = false; listing = false; DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { steps = true } } label: {
                        HStack { VStack(alignment: .leading, spacing: 3) { Text("一步一步慢慢看").font(.system(size: 18, weight: .bold)); Text("先找到那块肉，感觉不对怎么办").font(.system(size: 14)).foregroundStyle(Color.soft) }; Spacer(); Image(systemName: "chevron.right").foregroundStyle(Color.mute) }
                            .padding(16).background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 18)).contentShape(Rectangle())
                    }.buttonStyle(Press())
                }
            }.padding(24)
        }.foregroundStyle(Color.chalk).presentationDetents([.medium, .large]).presentationBackground(Color(hex: 0x0E1113)).presentationDragIndicator(.visible)
    }
}
