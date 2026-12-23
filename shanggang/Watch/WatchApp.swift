import SwiftUI
import WatchKit
import WatchConnectivity
import HealthKit

@main struct ShanggangWatch: App {
    @State private var hand = Hand.shared
    var body: some Scene { WindowGroup { WatchHome().environment(hand).preferredColorScheme(.dark) } }
}
private func demo(_ s: String) -> Bool { let a = ProcessInfo.processInfo.arguments; return a.contains("-sgDemo") && a.contains(s) }

// 手表这边的数据：手机给一份，自己先改，再告诉手机
@MainActor @Observable final class Hand: NSObject {
    static let shared = Hand()
    var d: WristData { didSet { if let x = try? JSONEncoder().encode(d) { UserDefaults.standard.set(x, forKey: "d") } } }
    override init() {
        d = UserDefaults.standard.data(forKey: "d").flatMap { try? JSONDecoder().decode(WristData.self, from: $0) } ?? WristData()
        super.init()
        if ProcessInfo.processInfo.arguments.contains("-sgDemo") {
            var w = WristData(); w.snap.days = [.init(key: Snap.key(Date()), name: "臀腿", line: "5 个动作，大约 55 分钟", look: "legs")]; w.snap.ml = 1000; w.snap.mlGoal = 2200; w.snap.at = Date()
            w.lifts = [.init(id: "squat", name: "深蹲", sets: 4, reps: 8, kg: 60, done: 1), .init(id: "rdl", name: "罗马尼亚硬拉", sets: 4, reps: 10, kg: 50, done: 0), .init(id: "hipthrust", name: "臀推", sets: 4, reps: 12, kg: 70, done: 0)]
            if demo("lift") || demo("rest") { w.train = true }; if demo("rest") { w.until = Date().addingTimeInterval(74); w.lifts[0].done = 2 }
            d = w
        } else if WCSession.isSupported() { WCSession.default.delegate = self; WCSession.default.activate() }
    }
    var snap: Snap { d.snap.on(Date()) }
    var lift: WristData.Lift? { d.lifts.indices.contains(d.index) ? d.lifts[d.index] : d.lifts.first }

    func tell(_ n: WristNews) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated, let x = try? JSONEncoder().encode(n) else { return }
        // 手机在旁边就马上说，说不通就排队，连上了自动送
        if WCSession.default.isReachable { WCSession.default.sendMessage(["n": x], replyHandler: nil) { _ in WCSession.default.transferUserInfo(["n": x]) } } else { WCSession.default.transferUserInfo(["n": x]) }
    }
    func drink() { var s = snap; s.ml += s.cup; d.snap = s; WKInterfaceDevice.current().play(.click); tell(.init(kind: "water", a: s.cup)) }
    func begin() { d.train = true; d.index = d.lifts.firstIndex { !$0.full } ?? 0; WKInterfaceDevice.current().play(.start); tell(.init(kind: "start")); Workout.shared.start(nil) }
    func done() {
        guard let l = lift, let i = d.lifts.firstIndex(where: { $0.id == l.id }) else { return }
        WKInterfaceDevice.current().play(.success); d.lifts[i].done += 1
        tell(.init(kind: "set", id: l.id, a: l.kg, b: Double(l.reps)))
        if d.lifts.allSatisfy(\.full) { finish() } else { d.until = Date().addingTimeInterval(d.total) }
    }
    func undo() { guard let l = lift, l.done > 0, let i = d.lifts.firstIndex(where: { $0.id == l.id }) else { return }; d.lifts[i].done -= 1; d.until = nil; WKInterfaceDevice.current().play(.retry); tell(.init(kind: "undo")) }
    func rested(_ early: Bool) { d.until = nil; if early { tell(.init(kind: "rest")) } else { WKInterfaceDevice.current().play(.notification) }; if lift?.full == true, let n = d.lifts.firstIndex(where: { !$0.full }) { d.index = n } }
    func finish() { d.train = false; d.until = nil; d.lifts = []; WKInterfaceDevice.current().play(.stop); tell(.init(kind: "end")); Workout.shared.drop() }
    func edit(_ f: (inout WristData.Lift) -> Void) { if let l = lift, let i = d.lifts.firstIndex(where: { $0.id == l.id }) { f(&d.lifts[i]) } }
}
extension Hand: WCSessionDelegate {
    nonisolated func session(_ s: WCSession, activationDidCompleteWith st: WCSessionActivationState, error: Error?) { read(s.receivedApplicationContext) }
    nonisolated func session(_ s: WCSession, didReceiveApplicationContext c: [String: Any]) { read(c) }
    nonisolated private func read(_ c: [String: Any]) { guard let x = c["d"] as? Data, let w = try? JSONDecoder().decode(WristData.self, from: x) else { return }; Task { @MainActor in self.d = w } }
}

// 体能训练：开着它，手腕放下也不会停，还能量心率和距离
@MainActor @Observable final class Workout: NSObject {
    static let shared = Workout()
    private(set) var on = false
    private(set) var paused = false
    private(set) var beat: Double?
    private(set) var km = 0.0
    private(set) var say = ""
    @ObservationIgnored private let hk = HKHealthStore()
    @ObservationIgnored private var s: HKWorkoutSession?
    @ObservationIgnored private var b: HKLiveWorkoutBuilder?
    @ObservationIgnored private var kind = "跑步"
    var time: TimeInterval { b?.elapsedTime ?? 0 }

    func start(_ k: String?) {
        guard s == nil, HKHealthStore.isHealthDataAvailable() else { return }
        kind = k ?? ""; km = 0; beat = nil; say = ""
        Task {
            let read: Set<HKObjectType> = [HKQuantityType(.heartRate), HKQuantityType(.distanceWalkingRunning), HKQuantityType(.distanceCycling), HKQuantityType(.activeEnergyBurned)]
            do { try await hk.requestAuthorization(toShare: [HKObjectType.workoutType(), HKQuantityType(.distanceWalkingRunning), HKQuantityType(.distanceCycling), HKQuantityType(.activeEnergyBurned)], read: read) } catch { if k != nil { say = "签名里没有健康权限，手表量不了" }; return }
            let c = HKWorkoutConfiguration(); c.activityType = k == nil ? .traditionalStrengthTraining : k == "走路" ? .walking : k == "骑车" ? .cycling : .running; c.locationType = k == nil ? .indoor : .outdoor
            do {
                let x = try HKWorkoutSession(healthStore: hk, configuration: c), y = x.associatedWorkoutBuilder()
                y.dataSource = HKLiveWorkoutDataSource(healthStore: hk, workoutConfiguration: c); y.delegate = self
                s = x; b = y; let n = Date(); x.startActivity(with: n); try await y.beginCollection(at: n); on = k != nil; paused = false
            } catch { say = "没开起来，再试一次"; s = nil; b = nil }
        }
    }
    func hold() { if paused { s?.resume() } else { s?.pause() }; paused.toggle(); WKInterfaceDevice.current().play(.click) }
    // 跑完：存进健康，再告诉手机
    func end() {
        guard let s, let b else { return }
        let t = time, k = km, n = kind; s.end()
        Task {
            try? await b.endCollection(at: Date()); let w = try? await b.finishWorkout()
            let hr = b.statistics(for: HKQuantityType(.heartRate))?.averageQuantity()?.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
            Hand.shared.tell(.init(kind: "run", at: w?.startDate ?? Date().addingTimeInterval(-t), id: (w?.uuid ?? UUID()).uuidString, text: n, a: (k * 100).rounded() / 100, b: t, hr: hr?.rounded()))
            self.s = nil; self.b = nil; on = false; WKInterfaceDevice.current().play(.success)
        }
    }
    // 力量训练由手机写进健康，手表这份不留
    func drop() { guard let s, let b else { return }; s.end(); b.discardWorkout(); self.s = nil; self.b = nil; on = false }
    private func read(_ t: Set<HKSampleType>) {
        guard let b else { return }
        if t.contains(HKQuantityType(.heartRate)) { beat = b.statistics(for: HKQuantityType(.heartRate))?.mostRecentQuantity()?.doubleValue(for: HKUnit.count().unitDivided(by: .minute())) }
        for d in [HKQuantityType(.distanceWalkingRunning), HKQuantityType(.distanceCycling)] where t.contains(d) { if let v = b.statistics(for: d)?.sumQuantity()?.doubleValue(for: .meterUnit(with: .kilo)) { km = v } }
    }
}
extension Workout: HKLiveWorkoutBuilderDelegate {
    nonisolated func workoutBuilder(_ b: HKLiveWorkoutBuilder, didCollectDataOf t: Set<HKSampleType>) { Task { @MainActor in self.read(t) } }
    nonisolated func workoutBuilderDidCollectEvent(_ b: HKLiveWorkoutBuilder) {}
}

struct WatchHome: View {
    @Environment(Hand.self) private var hand
    @State private var page = demo("water") ? 1 : demo("move") ? 2 : 0
    var body: some View {
        if Workout.shared.on { RunFace() } else if hand.d.train { LiftFace() } else {
            TabView(selection: $page) { TodayTab().tag(0); WaterTab().tag(1); MoveTab().tag(2) }.tabViewStyle(.verticalPage)
        }
    }
}
struct Bold: ButtonStyle {
    var main = true
    func makeBody(configuration c: Configuration) -> some View { c.label.font(.system(size: 17, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(main ? Look.ink : Look.chalk).frame(maxWidth: .infinity).frame(height: 46).background(main ? Look.chalk : Look.slate, in: Capsule()).scaleEffect(c.isPressed ? 0.96 : 1) }
}
struct TodayTab: View {
    @Environment(Hand.self) private var hand
    var body: some View {
        let s = hand.snap, d = s.day(Date())
        ZStack(alignment: .bottomLeading) {
            TodayBack(snap: s, now: Date()).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 4) {
                Spacer()
                Text(s.done != nil ? "练完了" : d?.name ?? "上杠").font(Look.hei(36)).lineLimit(1).minimumScaleFactor(0.5)
                Text(s.done ?? d?.line ?? "在手机上打开一次上杠").font(.system(size: 14)).foregroundStyle(Look.soft).lineLimit(2)
                if s.done == nil, !hand.d.lifts.isEmpty { Button("开始训练") { hand.begin() }.buttonStyle(Bold()).padding(.top, 4) }
            }.padding(.horizontal, 6)
        }.foregroundStyle(Look.chalk)
    }
}
struct WaterTab: View {
    @Environment(Hand.self) private var hand
    var body: some View {
        let s = hand.snap
        ZStack {
            WaterBack().ignoresSafeArea()
            VStack(spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 4) { Text(Look.n(s.ml)).font(Look.num(56)).contentTransition(.numericText()); Text("/ \(Look.n(s.mlGoal))").font(.system(size: 14)).foregroundStyle(Look.soft) }
                Spacer()
                Button("喝一杯，\(Look.n(s.cup))") { withAnimation { hand.drink() } }.buttonStyle(Bold())
            }.padding(.horizontal, 6)
        }.foregroundStyle(Look.chalk)
    }
}
struct MoveTab: View {
    @State private var b = Workout.shared
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("动一动").font(Look.hei(28)); if !b.say.isEmpty { Text(b.say).font(.system(size: 13)).foregroundStyle(Look.yellow) }
            Button("跑步") { b.start("跑步") }.buttonStyle(Bold()); HStack(spacing: 8) { Button("走路") { b.start("走路") }.buttonStyle(Bold(main: false)); Button("骑车") { b.start("骑车") }.buttonStyle(Bold(main: false)) }
        }.padding(.horizontal, 6).foregroundStyle(Look.chalk)
    }
}
struct RunFace: View {
    @State private var b = Workout.shared
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let t = Int(b.time)
            VStack(alignment: .leading, spacing: 0) {
                Text(t >= 3600 ? String(format: "%d:%02d:%02d", t / 3600, t / 60 % 60, t % 60) : String(format: "%d:%02d", t / 60, t % 60)).font(Look.num(58)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(b.paused ? Look.yellow : Look.chalk)
                HStack(alignment: .firstTextBaseline, spacing: 4) { Text(String(format: "%.2f", b.km)).font(Look.num(34)); Text("公里").font(.system(size: 13)).foregroundStyle(Look.mute) }
                HStack(alignment: .firstTextBaseline, spacing: 4) { Text(b.beat.map { Look.n($0) } ?? "—").font(Look.num(34)).foregroundStyle(Look.red); Text("心率").font(.system(size: 13)).foregroundStyle(Look.mute) }
                Spacer(minLength: 4)
                HStack(spacing: 8) { Button(b.paused ? "接着来" : "暂停") { b.hold() }.buttonStyle(Bold(main: !b.paused)); if b.paused { Button("结束") { b.end() }.buttonStyle(Bold()) } }
            }.padding(.horizontal, 6).foregroundStyle(Look.chalk).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
struct LiftFace: View {
    @Environment(Hand.self) private var hand
    @State private var turn = 0.0
    @State private var ask = false
    var body: some View {
        Group {
            if let u = hand.d.until { rest(u) } else if let l = hand.lift { lift(l) } else { Color.clear }
        }.foregroundStyle(Look.chalk).padding(.horizontal, 6)
        .confirmationDialog("练到这里？", isPresented: $ask) { Button("练到这里") { hand.finish() }; Button("撤回上一组") { hand.undo() }; Button("接着练", role: .cancel) {} }
    }
    private func lift(_ l: WristData.Lift) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack { Text(l.name).font(Look.hei(24)).lineLimit(1).minimumScaleFactor(0.5); Spacer(minLength: 2); Button { ask = true } label: { Image(systemName: "ellipsis").font(.system(size: 16, weight: .bold)).frame(width: 34, height: 34) }.buttonStyle(.plain).accessibilityLabel("更多") }
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 4) { Text(l.kg == 0 ? "自重" : l.kg == l.kg.rounded() ? Look.n(l.kg) : String(format: "%.1f", l.kg)).font(l.kg == 0 ? Look.hei(34) : Look.num(60)).lineLimit(1).minimumScaleFactor(0.6); if l.kg > 0 { Text("公斤").font(.system(size: 14)).foregroundStyle(Look.mute) }; Spacer(); Text("\(l.reps) \(l.seconds ? "秒" : "次")").font(.system(size: 18, weight: .bold)) }
                .focusable().digitalCrownRotation($turn, from: -1000, through: 1000, by: 1, sensitivity: .low, isContinuous: true, isHapticFeedbackEnabled: true)
                .onChange(of: turn) { a, b in let k = b.rounded() - a.rounded(); if k != 0, l.kg > 0 { hand.edit { $0.kg = max(0, $0.kg + k * 2.5) } } }
            Spacer(minLength: 0)
            Button("第 \(l.done + 1) 组做完了") { withAnimation { hand.done() } }.buttonStyle(Bold())
        }
    }
    private func rest(_ u: Date) -> some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { x in
            let left = max(0, u.timeIntervalSince(x.date)), s = Int(left.rounded(.up))
            VStack(spacing: 6) {
                Text(hand.lift.map { $0.full ? "\($0.name)做完了" : "第 \($0.done) 组记好了" } ?? "").font(.system(size: 15, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
                ZStack { Circle().stroke(Look.slate, lineWidth: 8); Circle().trim(from: 0, to: min(1, left / max(1, hand.d.total))).stroke(Look.chalk, style: StrokeStyle(lineWidth: 8, lineCap: .round)).rotationEffect(.degrees(-90)); Text(String(format: "%d:%02d", s / 60, s % 60)).font(Look.num(40)).monospacedDigit() }.padding(4)
                HStack(spacing: 8) { Button("撤回") { hand.undo() }.buttonStyle(Bold(main: false)); Button("不歇了") { withAnimation { hand.rested(true) } }.buttonStyle(Bold()) }
            }.onChange(of: s) { _, v in if v == 0 { withAnimation { hand.rested(false) } } }
        }
    }
}
