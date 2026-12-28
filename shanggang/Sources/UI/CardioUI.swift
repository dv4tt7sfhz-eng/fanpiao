import SwiftUI
import CoreLocation
import AVFoundation
import UserNotifications

let effortNames = ["轻松", "适中", "困难", "竭尽全力"]
// 越白越累
func effortColor(_ e: Int?) -> Color { switch e { case 1: Color(hex: 0x3F464C); case 2: Color(hex: 0x6E777E); case 3: Color(hex: 0xB4BBC0); case 4: Color.chalk; default: Color(hex: 0x4A5157) } }

// 有氧时计时、量距离、说话
@Observable final class Tracker: NSObject, CLLocationManagerDelegate {
    enum Gps { case off, waiting, good, denied }
    private(set) var gps = Gps.off
    private(set) var km = 0.0
    private(set) var over = false
    @ObservationIgnored private let store: Store
    @ObservationIgnored private let lm = CLLocationManager()
    @ObservationIgnored private var last: CLLocation?
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var saved = Date.distantPast
    @ObservationIgnored private let voice = AVSpeechSynthesizer()
    @ObservationIgnored private var beeped = -1

    init(_ s: Store) { store = s; super.init(); km = s.data.cardio?.km ?? 0 }
    var course: Course? { store.data.cardio?.course.flatMap { Cardio.map[$0] } }

    func start(fresh: Bool) {
        guard let a = store.data.cardio, timer == nil else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .voicePrompt, options: [.duckOthers])
        voice.delegate = self
        if a.outdoors {
            lm.delegate = self; lm.desiredAccuracy = kCLLocationAccuracyBest; lm.activityType = .fitness; lm.distanceFilter = 4
            gps = .waiting; lm.requestWhenInUseAuthorization(); go()
        }
        let t = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common); timer = t
        if fresh { say(course.map { "\($0.name)，开始。\($0.phases[0].name)，\(amount($0.phases[0]))" } ?? "开始") }
    }
    private func go() {
        guard lm.authorizationStatus == .authorizedWhenInUse || lm.authorizationStatus == .authorizedAlways else { return }
        lm.allowsBackgroundLocationUpdates = true; lm.pausesLocationUpdatesAutomatically = false; lm.showsBackgroundLocationIndicator = true; lm.startUpdatingLocation()
    }
    func stop() {
        timer?.invalidate(); timer = nil; lm.stopUpdatingLocation(); voice.stopSpeaking(at: .immediate); Feel.prepare(); CardioNotice.cancel()
    }
    func pause() { sync(); store.editCardio { $0.pausedAt = self.store.clock() }; last = nil; say("暂停") }
    func resume() { let n = store.clock(); store.editCardio { if let p = $0.pausedAt { $0.paused += n.timeIntervalSince(p); $0.pausedAt = nil } }; last = nil; say("继续") }
    func skip() { guard let c = course else { return }; sync(); let n = store.clock(); store.editCardio { $0.skip(c.phases.count, now: n) }; beeped = -1; announce(c) }
    private func sync() { let k = km; store.editCardio { $0.km = k }; saved = store.clock() }

    private func tick() {
        guard var a = store.data.cardio, a.pausedAt == nil, !over else { return }
        let n = store.clock(); a.km = km
        if let s = a.split(now: n) { store.editCardio { $0.km = a.km; $0.splits = a.splits }; if a.kind != .bike || a.splits.count % 5 == 0 { say("\(a.splits.count) 公里，这一公里 \(spoken(s))") } }
        if let c = course {
            if a.phase >= c.phases.count { over = true; return }   // 上次走完了没来得及记
            if c.phases[a.phase].km == 0 {
                let l = Int(a.left(c.phases[a.phase], now: n).rounded(.up))
                if (1...3).contains(l), l != beeped { beeped = l; Feel.tick(store.data.settings) }
            }
            if a.advance(c.phases, now: n) > 0 { store.editCardio { $0 = a }; beeped = -1; announce(c) }
        }
        if n.timeIntervalSince(saved) > 8 { sync() }
    }
    private func amount(_ p: Phase) -> String { p.km > 0 ? (p.km < 1 ? "\(Int(p.km * 1000)) 米" : "\(Engine.num(p.km)) 公里") : spoken(p.seconds) }
    private func announce(_ c: Course) {
        guard let a = store.data.cardio else { return }
        if store.data.settings.buzz { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
        if a.phase >= c.phases.count { over = true; say("全部做完了，很好"); return }
        let p = c.phases[a.phase]; say("\(p.name)，\(amount(p))")
    }
    private func say(_ s: String) {
        guard store.data.settings.voice else { return }
        try? AVAudioSession.sharedInstance().setActive(true)
        let u = AVSpeechUtterance(string: s); u.voice = AVSpeechSynthesisVoice(language: "zh-CN"); u.rate = 0.5; voice.speak(u)
    }
    // 定位
    func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        switch m.authorizationStatus { case .denied, .restricted: gps = .denied; case .notDetermined: gps = .waiting; default: if gps == .denied { gps = .waiting }; if timer != nil { go() } }
    }
    func locationManager(_ m: CLLocationManager, didFailWithError e: Error) { if gps == .good { gps = .waiting } }
    func locationManager(_ m: CLLocationManager, didUpdateLocations ls: [CLLocation]) {
        guard let a = store.data.cardio, a.pausedAt == nil else { return }
        for l in ls {
            // 不准的、太久以前的不要
            guard l.horizontalAccuracy > 0, l.horizontalAccuracy < 30, abs(l.timestamp.timeIntervalSinceNow) < 15 else { continue }
            gps = .good
            if let p = last {
                let d = l.distance(from: p), t = l.timestamp.timeIntervalSince(p.timestamp)
                // 站着不动时定位会飘；一下子跳很远的是信号错了
                guard t > 0 else { continue }
                if d / t > (a.kind == .bike ? 25 : 9) { last = l; continue }
                if d < max(3, l.horizontalAccuracy * 0.25) { continue }
                km += d / 1000
            }
            last = l
        }
    }
}
extension Tracker: AVSpeechSynthesizerDelegate {
    func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) { if !s.isSpeaking { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) } }
}

// 室内的课，锁屏以后用通知提醒换段
enum CardioNotice {
    static func plan(_ a: ActiveCardio, now: Date) {
        cancel()
        guard !a.outdoors, a.pausedAt == nil, let c = a.course.flatMap({ Cardio.map[$0] }) else { return }
        var at = a.phaseAt - a.elapsed(now)
        for k in a.phase..<c.phases.count {
            guard c.phases[k].km == 0, k - a.phase < 60 else { break }
            at += c.phases[k].seconds; guard at > 1 else { continue }
            let m = UNMutableNotificationContent(); m.sound = .default
            if k + 1 < c.phases.count { m.title = c.phases[k + 1].name; m.body = c.phases[k + 1].km > 0 ? "" : spoken(c.phases[k + 1].seconds) } else { m.title = "做完了"; m.body = c.name }
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "cardio-\(k)", content: m, trigger: UNTimeIntervalNotificationTrigger(timeInterval: at, repeats: false)))
        }
    }
    static func cancel() { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: (0..<120).map { "cardio-\($0)" }) }
}

// 正在做有氧
struct CardioRunPage: View {
    @Environment(Nav.self) private var nav
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var tracker: Tracker?
    @State private var ending = false
    @State private var saving = false
    var body: some View {
        ZStack {
            if let a = store.data.cardio, let t = tracker { if saving || t.over { CardioDone(a: a, km: t.km) { t.stop(); dismiss() } } else { page(a, t) } }
            else { Color.ink.ignoresSafeArea() }
        }
        .foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea()).preferredColorScheme(.dark)
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            guard tracker == nil, let a = store.data.cardio else { return }
            let t = Tracker(store); t.start(fresh: a.elapsed(store.clock()) < 3); tracker = t
            if a.kind == .run || a.kind == .walk, store.data.settings.nod || Buds.allowed { Buds.shared.start(.run) }; Heart.shared.start(a.kind, outdoors: a.outdoors, store); Live.cardio(store, km: t.km)
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false; tracker?.stop(); Buds.shared.stop(); Heart.shared.stop(); Live.end() }
        .onChange(of: store.data.cardio?.pausedAt) { _, _ in if let t = tracker { Live.cardio(store, km: t.km) } }
        .onChange(of: store.data.cardio?.phase) { _, _ in if let t = tracker { Live.cardio(store, km: t.km) } }
        .onChange(of: Int((tracker?.km ?? 0) * 10)) { _, _ in if let t = tracker { Live.cardio(store, km: t.km) } }
        .onChange(of: phase) { _, p in if p == .background, let a = store.data.cardio { CardioNotice.plan(a, now: store.clock()) } else if p == .active { CardioNotice.cancel() } }
    }
    private func page(_ a: ActiveCardio, _ t: Tracker) -> some View {
        ZStack {
            Backdrop(name: photo(a.photo), stops: [stop(0.45, 0), stop(0.12, 0.14), stop(0.4, 0.3), stop(0.93, 0.5), stop(1, 0.62)])
            VStack(spacing: 0) {
                HStack {
                    Text(a.name).font(.system(size: 17, weight: .medium)); MusicButton(); Spacer()
                    if a.outdoors { Text(t.gps == .good ? "定位好了" : t.gps == .denied ? "没开定位，不算距离" : "正在找定位").font(.system(size: 15)).foregroundStyle(t.gps == .good ? Color.soft : Color.tired) }
                }.frame(height: 44)
                Spacer()
                TimelineView(.periodic(from: .now, by: 0.25)) { _ in
                    let n = store.clock(), e = a.elapsed(n)
                    let now = with(a, t.km)
                    VStack(spacing: 0) {
                        if let c = t.course, a.phase < c.phases.count {
                            let p = c.phases[a.phase], left = now.left(p, now: n)
                            Text(p.name).font(.hei(38)).lineLimit(1).minimumScaleFactor(0.6)
                            big(p.km > 0 ? String(format: "%.2f", left) : clockText(left.rounded(.up)), p.km > 0 ? "公里" : nil)
                            PhaseBar(phases: c.phases, at: a.phase, part: p.km > 0 ? 1 - left / p.km : 1 - left / max(1, p.seconds)).frame(height: 34).padding(.top, 6)
                            Text(a.phase + 1 < c.phases.count ? "接下来：\(c.phases[a.phase + 1].name)" : "最后一段").font(.system(size: 16)).foregroundStyle(Color.soft).padding(.top, 14)
                        } else { big(clockText(e), nil) }
                        HStack(alignment: .top, spacing: 0) {
                            if t.course != nil { stat("用了", clockText(e)) }
                            if a.outdoors { stat("公里", String(format: "%.2f", t.km)); stat("每公里", t.km > 0.05 ? clockText(e / t.km) : "0:00") }
                        }.padding(.top, 30)
                        extra(store.zones)
                    }
                }
                Spacer()
                HStack(spacing: 12) {
                    BigButton(title: a.pausedAt == nil ? "暂停" : "接着来", main: a.pausedAt != nil, height: 64) { Feel.tap(store.data.settings); a.pausedAt == nil ? t.pause() : t.resume() }
                    if t.course != nil, a.pausedAt == nil { BigButton(title: "下一段", height: 64) { Feel.tap(store.data.settings); t.skip() } }
                    if a.pausedAt != nil || t.course == nil { BigButton(title: "结束", main: a.pausedAt == nil, height: 64) { ending = true } }
                }
            }.padding(.horizontal, 24).padding(.bottom, 12)
        }.turns(420)
        .confirmationDialog("到这里结束？", isPresented: $ending, titleVisibility: .visible) {
            Button("结束，记下来") { if a.pausedAt == nil { t.pause() }; saving = true }
            Button("不记了，直接丢掉", role: .destructive) { t.stop(); store.undoableAll("这次没记", then: { nav.cardio = true }) { store.cancelCardio() }; dismiss() }
            Button("接着来", role: .cancel) {}
        }
    }
    // 耳机和手表量的：步频、上下晃、心率
    @ViewBuilder private func extra(_ z: [Vital.Zone]) -> some View {
        let b = Buds.shared, h = Heart.shared.now
        if b.rate != nil || h != nil {
            HStack(alignment: .top, spacing: 0) {
                if let h { stat(z.last { Int(h) >= $0.lo }?.name ?? "心率", whole(h)) }
                if let r = b.rate { stat("步每分钟", whole(r)) }
                if let c = b.bounce { stat("厘米上下晃", String(format: "%.1f", c)) }
            }.padding(.top, 16)
        }
    }
    private func with(_ a: ActiveCardio, _ km: Double) -> ActiveCardio { var x = a; x.km = km; return x }
    private func big(_ s: String, _ unit: String?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) { Text(s).font(.num(136)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.45); if let unit { Text(unit).font(.system(size: 20, weight: .medium)) } }.frame(height: 140)
    }
    private func stat(_ t: String, _ v: String) -> some View { VStack(spacing: 2) { Text(v).font(.num(34)).monospacedDigit(); Text(t).font(.system(size: 15)).foregroundStyle(Color.mute) }.frame(maxWidth: .infinity) }
}
// 一段一段：越高越吃力
struct PhaseBar: View {
    var phases: [Phase]
    var at = -1
    var part = 0.0
    var body: some View {
        GeometryReader { g in
            let w = phases.map { max(20, $0.km > 0 ? $0.km * 330 : $0.seconds) }, sum = w.reduce(0, +), gap: CGFloat = phases.count > 14 ? 1.5 : 3
            HStack(alignment: .bottom, spacing: gap) {
                ForEach(phases.indices, id: \.self) { i in
                    let ww = max(2, (g.size.width - gap * CGFloat(phases.count - 1)) * w[i] / sum)
                    RoundedRectangle(cornerRadius: 2.5).fill(effortColor(phases[i].level).opacity(at < 0 || i < at ? 1 : i == at ? 0.5 : 0.38))
                        .overlay(alignment: .leading) { if i == at { Rectangle().fill(Color.chalk).frame(width: max(0, ww * min(1, max(0, part)))) } }
                        .clipShape(RoundedRectangle(cornerRadius: 2.5)).frame(width: ww, height: g.size.height * (0.34 + 0.22 * CGFloat(phases[i].level - 1)))
                }
            }.frame(height: g.size.height, alignment: .bottom)
        }.accessibilityHidden(true)
    }
}
struct EffortPick: View {
    @Binding var value: Int?
    var body: some View {
        HStack(spacing: 8) {
            ForEach(1...4, id: \.self) { i in
                Button { value = value == i ? nil : i } label: {
                    VStack(spacing: 6) { EffortBars(level: i, color: value == i ? Color.ink : Color.chalk); Text(effortNames[i - 1]).font(.system(size: 14, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7) }
                        .foregroundStyle(value == i ? Color.ink : Color.chalk).frame(maxWidth: .infinity).frame(height: 58).background(value == i ? Color.chalk : Color.slate, in: RoundedRectangle(cornerRadius: 14))
                }.buttonStyle(Press()).accessibilityAddTraits(value == i ? .isSelected : [])
            }
        }
    }
}
struct CardioDone: View {
    var a: ActiveCardio
    var close: () -> Void
    @State private var km: Double
    @State private var effort: Int?
    @State private var end = Date()
    @Environment(Store.self) private var store
    init(a: ActiveCardio, km: Double, close: @escaping () -> Void) { self.a = a; self.close = close; _km = State(initialValue: (km * 100).rounded() / 100) }
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Backdrop(name: photo(a.photo), stops: [stop(0.25, 0), stop(0, 0.14), stop(0.1, 0.34), stop(0.9, 0.54), stop(1, 0.66)])
            VStack(alignment: .leading, spacing: 0) {
                Text("做完了").font(.hei(72)).kerning(-2)
                Text("\(a.name)，用了 \(spoken(a.elapsed(end)))").font(.system(size: 18, weight: .bold)).padding(.top, 2)
                if a.outdoors, km > 0.05 { Text("\(Engine.num(km)) 公里，每公里 \(spoken(a.elapsed(end) / km))").font(.system(size: 17)).foregroundStyle(Color.soft).padding(.top, 6) }
                if a.kind.hasDistance, !a.outdoors || km < 0.05 { StepRow(title: "大约几公里（可以不填）", value: Engine.num(km), minus: { km = max(0, km - 0.5) }, plus: { km = min(200, km + 0.5) }).padding(.top, 6) }
                Text("这次感觉怎么样").font(.system(size: 17, weight: .bold)).padding(.top, 18).padding(.bottom, 10)
                EffortPick(value: $effort)
                BigButton(title: "记下来", height: 64) { store.finishCardio(km: km, effort: effort, cadence: Buds.shared.average, hr: Heart.shared.average, top: Heart.shared.top); close() }.padding(.top, 22)
            }.padding(.horizontal, 24).padding(.bottom, 16)
        }.turns(420).onAppear { end = store.clock(); if a.pausedAt == nil { let n = end; store.editCardio { $0.pausedAt = n } } }
    }
}

// 有氧：随便开始，或者挑一节课
struct CardioPage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var log = false
    var body: some View {
        ZStack(alignment: .top) {
            Backdrop(name: "longroad", stops: [stop(0.3, 0), stop(0, 0.12), stop(0.2, 0.2), stop(1, 0.42)])
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Color.clear.frame(height: 176)
                    Text("有氧").font(.hei(52)).kerning(-1)
                    Text("直接开始").font(.system(size: 18, weight: .bold)).padding(.top, 18).padding(.bottom, 10)
                    VStack(spacing: 8) {
                        BigButton(title: "户外跑步") { go(.run, true) }
                        HStack(spacing: 8) { small("户外走路", .walk, true); small("户外骑车", .bike, true); small("跑步机", .run, false) }
                        HStack(spacing: 8) { small("室内单车", .bike, false); small("跳绳", .rope, false); small("爬楼", .stairs, false) }
                    }
                    Text("户外会用定位量距离，锁屏了也在算。").font(.system(size: 15)).foregroundStyle(Color.mute).padding(.top, 10)
                    ForEach(CardioKind.allCases, id: \.self) { k in
                        let cs = Cardio.all.filter { $0.kind == k }
                        Text(k == .run ? "跟着课跑" : k.rawValue).font(.system(size: 18, weight: .bold)).padding(.top, 26).padding(.bottom, 4)
                        ForEach(cs) { c in Button { nav.path.append(.course(c.id)) } label: { CourseRow(c: c) }.door(.course(c.id), 18).buttonStyle(Press()) }
                    }
                    BigButton(title: "补记一次", main: false, height: 54) { log = true }.padding(.top, 20)
                }.padding(.horizontal, 24).padding(.bottom, 30)
            }.scrollIndicators(.hidden)
            HStack { BackButton(); Spacer() }.padding(.horizontal, 12)
        }.foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea()).turns(360).sheet(isPresented: $log) { RunSheet() }
    }
    private func small(_ t: String, _ k: CardioKind, _ out: Bool) -> some View {
        Button { go(k, out) } label: { Text(t).font(.system(size: 16, weight: .medium)).lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity).frame(height: 50).knob(RoundedRectangle(cornerRadius: 14)) }.buttonStyle(Press())
    }
    private func go(_ k: CardioKind, _ out: Bool) { Feel.tap(store.data.settings); if store.data.cardio == nil { store.startCardio(nil, kind: k, outdoors: out) }; nav.cardio = true }
}
struct CourseRow: View {
    var c: Course
    var body: some View {
        HStack(spacing: 14) {
            Cover(name: c.photo).frame(width: 64, height: 64).clipShape(RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 3) {
                Text(c.name).font(.system(size: 18, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8)
                HStack(spacing: 6) { EffortBars(level: c.effort); Text("\(c.isTest ? "大约 " : "")\(c.minutes) 分钟，\(effortNames[c.effort - 1])").font(.system(size: 15)).foregroundStyle(Color.mute) }
            }
            Spacer(minLength: 0)
        }.frame(height: 78).contentShape(Rectangle())
    }
}
struct CoursePage: View {
    var id: String
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var out = true
    @State private var put: String?
    var body: some View {
        let c = Cardio.map[id] ?? Cardio.all[0]
        DetailShell(photoName: c.photo, id: c.id, share: "\(c.name)，\(c.minutes) 分钟。\(c.about)\n" + groups(c).map { "\($0.0)：\($0.1)" }.joined(separator: "\n")) {
            Text(c.name).font(.hei(c.name.count > 6 ? 40 : 50)).kerning(-1).lineLimit(1).minimumScaleFactor(0.6)
            Text("\(c.isTest ? "大约 " : "")\(c.minutes) 分钟，\(effortNames[c.effort - 1])，\(c.level)").font(.system(size: 16)).foregroundStyle(Color.soft).padding(.top, 2)
            Text(c.about).font(.system(size: 17)).foregroundStyle(Color.soft).lineSpacing(6).padding(.top, 12)
            PhaseBar(phases: c.phases).frame(height: 64).padding(.top, 22)
            VStack(spacing: 0) {
                ForEach(Array(groups(c).enumerated()), id: \.offset) { _, g in
                    HStack(alignment: .firstTextBaseline, spacing: 10) { EffortBars(level: g.2); Text(g.0).font(.system(size: 17, weight: .medium)).lineLimit(1).minimumScaleFactor(0.8); Spacer(minLength: 8); Text(g.1).font(.system(size: 16)).foregroundStyle(Color.mute).lineLimit(1).fixedSize() }.frame(minHeight: 42)
                }
            }.padding(.top, 14)
            if c.kind.hasDistance {
                HStack(spacing: 8) { Chip(title: "在户外", on: out) { out = true }; Chip(title: c.kind == .bike ? "室内单车" : "跑步机", on: !out) { out = false } }.padding(.top, 14)
                if out, c.isTest { Text("这节课按距离算，要开定位。").font(.system(size: 15)).foregroundStyle(Color.mute).padding(.top, 8) }
                if !out, c.isTest { Text("跑步机上量不到距离，跑完一段自己点「下一段」。").font(.system(size: 15)).foregroundStyle(Color.mute).padding(.top, 8) }
            }
        } bottom: {
            HStack(spacing: 12) {
                DayMenu(title: put ?? "放进某一天") { d, n in store.set(c.id, on: d); put = "放进\(n)了" }.frame(maxWidth: 150)
                BigButton(title: "开始") { Feel.tap(store.data.settings); if store.data.cardio == nil { store.startCardio(c, kind: c.kind, outdoors: c.kind.hasDistance && out) }; nav.cardio = true }
            }
        }
    }
    // 重复的来回合成一行
    private func groups(_ c: Course) -> [(String, String, Int)] {
        func amount(_ p: Phase) -> String { p.km > 0 ? (p.km < 1 ? "\(Int(p.km * 1000)) 米" : "\(Engine.num(p.km)) 公里") : spoken(p.seconds) }
        func base(_ s: String) -> String { s.components(separatedBy: "，")[0] }
        var out: [(String, String, Int)] = [], i = 0
        let ps = c.phases
        while i < ps.count {
            var n = 1
            while i + 2 * n + 1 < ps.count, base(ps[i + 2 * n].name) == base(ps[i].name), base(ps[i + 2 * n + 1].name) == base(ps[i + 1].name), ps[i + 2 * n].level == ps[i].level { n += 1 }
            if n > 1 { out.append((base(ps[i].name), base(ps[i].name).contains("米") ? "一共 \(n) 次" : "\(amount(ps[i]))，一共 \(n) 次", ps[i].level)); out.append(("中间\(base(ps[i + 1].name))", amount(ps[i + 1]), ps[i + 1].level)); i += 2 * n }
            else { out.append((ps[i].name, amount(ps[i]), ps[i].level)); i += 1 }
        }
        return out
    }
}
// 选一天
struct DayMenu: View {
    var title: String
    var pick: (Date, String) -> Void
    @Environment(Store.self) private var store
    var body: some View {
        Menu {
            ForEach(0..<8, id: \.self) { k in
                let d = Engine.cal.date(byAdding: .day, value: k, to: store.clock()) ?? store.clock(), n = k == 0 ? "今天" : k == 1 ? "明天" : (k == 7 ? "下" : "") + Engine.dayNames[Engine.weekday(d)]
                Button(n + (store.plan(on: d).map { "（现在是\($0.name)）" } ?? "（现在休息）")) { pick(d, n) }
            }
        } label: { Text(title).font(.system(size: 17, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 10).frame(maxWidth: .infinity).frame(height: 60).knob(Capsule()) }
    }
}
