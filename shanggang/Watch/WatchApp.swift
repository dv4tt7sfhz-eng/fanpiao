import SwiftUI
import WatchKit
import WatchConnectivity
import HealthKit

@main struct ShanggangWatch: App {
    @WKApplicationDelegateAdaptor(Door.self) private var door
    @State private var hand = Hand.shared
    @Environment(\.scenePhase) private var phase
    var body: some Scene { WindowGroup { WatchHome().environment(hand).preferredColorScheme(.dark) }.onChange(of: phase) { _, p in if p == .active { hand.sync() } } }
}
// 手机上点了开始，手表自己打开
final class Door: NSObject, WKApplicationDelegate {
    func handle(_ c: HKWorkoutConfiguration) { Task { @MainActor in Hand.shared.d.train = true; Hand.shared.sync() } }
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
            var w = WristData(); w.snap.days = [.init(key: Snap.key(Date()), name: "臀腿", line: "5 个动作，大约 55 分钟", look: "legs")]; w.snap.at = Date()
            w.shelf = [.init(id: "dbcurl", name: "哑铃弯举", sets: 1, reps: 10, kg: 10, done: 0, way: "whole")]
            w.lifts = [.init(id: "squat", name: "深蹲", sets: 4, reps: 8, kg: 60, done: 1), .init(id: "rdl", name: "罗马尼亚硬拉", sets: 4, reps: 10, kg: 50, done: 0), .init(id: "hipthrust", name: "臀推", sets: 4, reps: 12, kg: 70, done: 0)]
            if demo("lift") || demo("rest") { w.train = true }; if demo("rest") { w.until = Date().addingTimeInterval(74); w.lifts[0].done = 2 }
            d = w; pose()
        } else if WCSession.isSupported() { WCSession.default.delegate = self; WCSession.default.activate() }
    }
    var snap: Snap { d.snap.on(Date()) }
    var lift: WristData.Lift? { d.lifts.indices.contains(d.index) ? d.lifts[d.index] : d.lifts.first }

    func tell(_ n: WristNews) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated, let x = try? JSONEncoder().encode(n) else { return }
        // 手机在旁边就马上说，说不通就排队，连上了自动送
        if WCSession.default.isReachable { WCSession.default.sendMessage(["n": x], replyHandler: nil) { _ in WCSession.default.transferUserInfo(["n": x]) } } else { WCSession.default.transferUserInfo(["n": x]) }
    }
    // MARK: 自动数
    struct Last: Equatable { var id: String, name: String; var nth: Int, raw: Int, n: Int; var line: [Float] = []; var slow: Double?; var asked = false, warm = false }
    var last: Last?                              // 刚记好的那组
    private(set) var half: [RepCounter.Reps] = []       // 一边做完了，等另一边
    @ObservationIgnored private var late: Task<Void, Never>?
    @ObservationIgnored private var pair: [Int]?        // 刚做完那组，左右各几次
    @ObservationIgnored private var felt = false        // 这一组提醒过慢了
    func auto(_ l: WristData.Lift) -> Bool { d.hand != false && Arm.shared.able && !l.seconds && l.way != nil && l.way != "no" }
    var target: Int { guard let l = lift else { return 10 }; return max(1, Int(l.heat?.first?.last ?? Double(l.reps))) }
    // 正在练就听着，不练就停
    func sync() {
        guard !ProcessInfo.processInfo.arguments.contains("-sgDemo") else { return }
        if d.train { Workout.shared.start(nil); if d.hand != false { Arm.shared.began = { [weak self] in self?.counting($0, $1) }; Arm.shared.ended = { [weak self] in self?.counted($0, $1) }; Arm.shared.start(); aim() } else { Arm.shared.stop() } }
        else { Arm.shared.stop(); half = []; last = nil; asked = nil; hint = nil; if !Workout.shared.on { Workout.shared.drop() } }
    }
    private func counting(_ k: Int, _ look: Arm.Seen?) {
        guard d.train, listens else { return }
        if asked != nil { guard k >= 3 else { return }; choose(asked!.ids[0]) }       // 没理它就又开始做了：先按第一个记
        if d.until != nil { guard k >= max(3, target / 2) else { return }; withAnimation { rested(true) } }      // 没歇完就又开始做了
        if k >= 2, last != nil { flush(); last = nil }
        if let look { see(look) }
        guard let l = lift ?? hint, auto(l) else { return }
        let n = shown(k), dev = WKInterfaceDevice.current()
        if n == target { dev.play(.directionUp) }
        if !felt, let s = slowNow, s >= (d.limit ?? 0.4) { felt = true; dev.play(.directionDown) }
        if d.eyes == true, WCSession.default.isReachable, let x = try? JSONEncoder().encode(WristLive(id: l.id, n: n, line: Arm.shared.line, side: half.count)) { WCSession.default.sendMessage(["l": x], replyHandler: nil, errorHandler: nil) }
    }
    func shown(_ k: Int) -> Int { guard let l = lift ?? hint else { return k }; return l.way == "steps" ? max(1, k / 2) : l.fixed(k) }
    var slowNow: Double? { let x = Arm.shared.each; return x.count >= 5 ? x[x.count - 1] / max(0.3, (x[0] + x[1]) / 2) - 1 : nil }
    private func counted(_ r: RepCounter.Reps, _ look: Arm.Seen?) {
        felt = false; defer { hint = nil }; guard d.train, d.until == nil, listens else { return }
        saw = nil; mind = look
        if knows, half.isEmpty, let look, let net = Arm.shared.net {
            saw = know.rank(look, net, among: choices).first?.id
            if let l = lift, auto(l) {
                switch know.decide(look, net, now: l.id, others: choices) {
                case .to(let id): use(id)
                case .ask(let ids): ask([l.id] + ids, r); return
                case .same: break
                }
            } else if isLoose {
                let g = know.rank(look, net, among: choices)
                if let id = know.plain(look, net, among: choices, over: 0.65) { use(id) } else { ask(g.map(\.id), r); return }
            } else if let id = know.plain(look, net, among: choices, over: 0.95) { use(id) }       // 排的是手不动的动作，其实在做别的
        }
        take(r)
    }
    private func take(_ r: RepCounter.Reps) {
        guard let l = lift, auto(l), !l.full else { return }
        switch l.way {
        case "sides" where half.isEmpty, "arm" where half.isEmpty: withAnimation { half = [r] }; WKInterfaceDevice.current().play(.click)
        case "sides", "arm": half.append(r); both()
        case "steps": var x = r; x.n = max(1, Int((Double(r.n) / 2).rounded())); x.each = []; save(l, x)
        default: save(l, r)
        }
    }
    func poseKnow(_ k: String) {      // 截图用
        d.shelf = [("dbrow", "哑铃划船"), ("pulldown", "高位下拉"), ("dbcurl", "哑铃弯举"), ("lateral", "哑铃侧平举")].map { .init(id: $0.0, name: $0.1, sets: 1, reps: 10, kg: 10, done: 0, way: "whole") }
        if k == "moved" { moved = "深蹲"; d.index = 3; d.lifts[3].heat = nil; return }
        d.loose = true; d.lifts = []; d.index = 0; if k == "hint" { hint = d.shelf?[2] }; if k == "pick" { asked = Asked(ids: ["dbrow", "pulldown", "dbcurl"], more: ["lateral"], r: .init(n: 10, start: 0, end: 30, each: [], wave: [], tops: [])) }
    }
    func poseHalf() { half = [.init(n: 10, start: 0, end: 30, each: [], wave: [], tops: [])] }
    // 两边都做完了：次数取两边的平均
    func both() {
        guard let l = lift, let a = half.first else { return }
        // 左右各数各的：按少的那边算。划船手表只在一只手上，另一只手当成一样
        var x = half.last ?? a; x.n = half.map(\.n).min() ?? a.n; pair = l.way == "sides" && half.count == 2 ? half.map { l.fixed($0.n) } : nil; half = []; Arm.shared.again(); save(l, x); pair = nil
    }
    private func save(_ l: WristData.Lift, _ r: RepCounter.Reps) {
        guard let i = d.lifts.firstIndex(where: { $0.id == l.id }) else { return }
        WKInterfaceDevice.current().play(.success)
        if l.heat?.isEmpty == false {       // 热身不算成绩
            d.lifts[i].heat?.removeFirst(); last = Last(id: l.id, name: l.name, nth: 0, raw: r.n, n: r.n, asked: true, warm: true)
            tell(.init(kind: "warm", id: l.id)); d.total = Double(max(15, min(l.rest ?? 60, d.lifts[i].heat?.isEmpty == true ? 60 : 40))); d.until = Date().addingTimeInterval(d.total); return
        }
        moved = ""; let n = l.fixed(r.n); d.lifts[i].done += 1; if isLoose { d.lifts[i].sets = d.lifts[i].done + 1 }
        if knows, let m = mind { know.learn(l.id, m.look); keep() }
        last = Last(id: l.id, name: l.name, nth: d.lifts[i].done, raw: r.n, n: n, line: r.wave, slow: r.each.count >= 5 ? r.each.last! / max(0.3, (r.each[0] + r.each[1]) / 2) - 1 : nil)
        var m = WristNews(kind: "set", id: l.id, a: l.kg, b: Double(n)); m.raw = r.n; m.each = r.each; m.line = r.wave; m.tops = r.tops; m.saw = knows ? saw : nil; m.sides = pair; if isLoose { m.text = "loose" }; tell(m); pause(l)
    }
    private func pause(_ l: WristData.Lift) { if let r = l.rest { d.total = Double(max(15, r)) }; d.until = Date().addingTimeInterval(d.total) }
    // 数错了：转表冠改，停一下再告诉手机
    func turn(_ k: Int) {
        guard var x = last, !x.warm else { return }; x.n = max(1, min(200, x.n + k)); last = x; late?.cancel()
        late = Task { try? await Task.sleep(for: .seconds(0.8)); guard !Task.isCancelled else { return }; self.flush() }
    }
    private func flush() { guard late != nil, let x = last else { return }; late?.cancel(); late = nil; tell(.init(kind: "fix", id: x.id, b: Double(x.n))) }
    func answer(_ k: Int?) {
        guard let x = last else { return }; flush(); withAnimation { last?.asked = true }
        if let k { WKInterfaceDevice.current().play(.click); tell(.init(kind: "spare", id: x.id, a: Double(k))) }
        if !isLoose, d.lifts.allSatisfy(\.full) { finish() }
    }
    func skipHeat() { guard let l = lift, let i = d.lifts.firstIndex(where: { $0.id == l.id }) else { return }; d.lifts[i].heat = nil; d.until = nil; tell(.init(kind: "skip", id: l.id)) }

    // MARK: 认动作
    struct Asked: Equatable { var ids: [String]; var more: [String] = []; var r: RepCounter.Reps }      // more：都不是的话，再往后猜的
    private(set) var asked: Asked?                       // 拿不准，等你点
    private(set) var hint: WristData.Lift?               // 随便练，还在做第一组：看着像这个
    private(set) var moved = ""                          // 刚换过去的动作名字，正在数的时候写在上面
    @ObservationIgnored private var saw: String?
    @ObservationIgnored private var mind: Arm.Seen?      // 刚做完那组的「长相」
    @ObservationIgnored private lazy var know: Knower = { (try? Data(contentsOf: Self.file)).flatMap { try? JSONDecoder().decode(Knower.self, from: $0) } ?? Knower() }()
    private static let file = URL.documentsDirectory.appending(path: "know.json")
    private func keep() { if let x = try? JSONEncoder().encode(know) { try? x.write(to: Self.file, options: .atomic) } }
    var isLoose: Bool { d.loose == true }
    var reads: Bool { d.know != false && d.hand != false && Arm.shared.able && d.shelf?.isEmpty == false }      // 能自己认
    private var knows: Bool { d.know != false && d.hand != false && Arm.shared.net != nil }
    private var listens: Bool { isLoose ? d.hand != false && Arm.shared.able : lift.map(auto) == true || knows }
    // 能换过去的：随便练是所有能认的，照计划练是今天还没做完的
    private var choices: [String] { isLoose ? (d.shelf ?? []).map(\.id) : d.lifts.filter { auto($0) && !$0.full }.map(\.id) }
    func name(_ id: String) -> String { (d.lifts.first { $0.id == id } ?? d.shelf?.first { $0.id == id })?.name ?? "" }
    private func aim() { Arm.shared.aim(isLoose ? 6 : lift?.way == "steps" ? target * 2 : target) }
    // 换到这个动作；随便练的话没有就加上
    private func use(_ id: String) {
        if let i = d.lifts.firstIndex(where: { $0.id == id && !$0.full }) { if i != d.index { d.index = i; moved = d.lifts[i].name } }
        else if isLoose, let l = d.shelf?.first(where: { $0.id == id }) { d.lifts.append(l); d.index = d.lifts.count - 1; moved = l.name }
    }
    // 做到第 3、5、8 次看一眼
    private func see(_ x: Arm.Seen) {
        guard knows, half.isEmpty, let net = Arm.shared.net else { return }
        if let l = lift, auto(l) {
            if case .to(let id) = know.decide(x, net, now: l.id, others: choices) { withAnimation { use(id) }; WKInterfaceDevice.current().play(.click) }
        } else if let g = know.rank(x, net, among: choices).first { withAnimation { hint = d.shelf?.first { $0.id == g.id } ?? d.lifts.first { $0.id == g.id } } }
    }
    private func ask(_ ids: [String], _ r: RepCounter.Reps) {
        var a: [String] = []; for i in ids where !a.contains(i) { a.append(i) }; guard !a.isEmpty else { return }
        WKInterfaceDevice.current().play(.notification); let k = isLoose || ids.count > 3 ? 3 : a.count; if !isLoose { for i in choices where !a.contains(i) { a.append(i) } }; withAnimation { asked = Asked(ids: Array(a.prefix(k)), more: Array(a.dropFirst(k).prefix(12)), r: r) }
    }
    func choose(_ id: String) { guard let a = asked else { return }; withAnimation { asked = nil; use(id); take(a.r) } }
    func dropAsked() { withAnimation { asked = nil }; Arm.shared.again() }
    // 记好以后发现不是这个动作：挪过去，也记住下次别认错
    var maybe: [String] {
        guard let x = last, !x.warm else { return [] }
        var a: [String] = []; if knows, let m = mind, let net = Arm.shared.net { a = know.rank(m, net, among: choices).prefix(4).map(\.id) }
        for l in d.lifts where !a.contains(l.id) { a.append(l.id) }; return Array(a.filter { $0 != x.id && !name($0).isEmpty }.prefix(6))
    }
    func correct(_ id: String) {
        guard var x = last, !x.warm, x.id != id, let i = d.lifts.firstIndex(where: { $0.id == x.id }) else { return }
        flush(); if let m = mind { know.forget(x.id); know.learn(id, m.look); keep() }
        d.lifts[i].done = max(0, d.lifts[i].done - 1); tell(.init(kind: "move", id: x.id, text: id))
        if let j = d.lifts.firstIndex(where: { $0.id == id }) { d.lifts[j].done += 1; if isLoose { d.lifts[j].sets = d.lifts[j].done + 1 }; d.index = j }
        else if var l = d.shelf?.first(where: { $0.id == id }) { l.done = 1; l.sets = isLoose ? 2 : 1; d.lifts.append(l); d.index = d.lifts.count - 1 }
        if isLoose, d.lifts.indices.contains(i), d.lifts[i].done == 0 { d.lifts.remove(at: i); d.index = d.lifts.firstIndex { $0.id == id } ?? 0 }
        x.id = id; x.name = name(id); x.nth = d.lifts.first { $0.id == id }?.done ?? 1; withAnimation { last = x }; WKInterfaceDevice.current().play(.success)
    }
    // 不按计划，拿起来就练
    func beginLoose() { d.train = true; d.loose = true; d.lifts = []; d.index = 0; d.until = nil; last = nil; WKInterfaceDevice.current().play(.start); tell(.init(kind: "loose")); sync() }

    // MARK: 自己点
    func begin() { d.train = true; d.index = d.lifts.firstIndex { !$0.full } ?? 0; WKInterfaceDevice.current().play(.start); tell(.init(kind: "start")); sync() }
    func done() {
        guard let l = lift, let i = d.lifts.firstIndex(where: { $0.id == l.id }) else { return }
        Arm.shared.again(); if !half.isEmpty { both(); return }
        if l.heat?.isEmpty == false { save(l, .init(n: target, start: 0, end: 0, each: [], wave: [], tops: [])); return }
        WKInterfaceDevice.current().play(.success); d.lifts[i].done += 1; last = Last(id: l.id, name: l.name, nth: d.lifts[i].done, raw: l.reps, n: l.reps, asked: l.seconds)
        tell(.init(kind: "set", id: l.id, a: l.kg, b: Double(l.reps)))
        if isLoose { d.lifts[i].sets = d.lifts[i].done + 1 }; if !isLoose, d.lifts.allSatisfy(\.full), l.seconds { finish() } else { pause(l) }
    }
    func undo() {
        half = []; Arm.shared.again(); if let x = last, x.warm { last = nil; d.until = nil; WKInterfaceDevice.current().play(.retry); tell(.init(kind: "undo")); return }
        let k = last.flatMap { x in d.lifts.firstIndex { $0.id == x.id } } ?? d.lifts.firstIndex { $0.id == lift?.id }
        guard let i = k, d.lifts[i].done > 0 else { return }; d.lifts[i].done -= 1; d.index = i; d.until = nil; last = nil; WKInterfaceDevice.current().play(.retry); tell(.init(kind: "undo"))
    }
    func rested(_ early: Bool) {
        d.until = nil; if early { tell(.init(kind: "rest")) } else { WKInterfaceDevice.current().play(.notification) }
        if !isLoose, d.lifts.allSatisfy(\.full) { finish(); return }
        if lift?.full == true, let n = d.lifts.firstIndex(where: { !$0.full }) { d.index = n }
        if Arm.shared.n == 0 { Arm.shared.again() }; aim()
    }
    func finish() { d.train = false; d.loose = nil; d.until = nil; d.lifts = []; last = nil; half = []; asked = nil; hint = nil; WKInterfaceDevice.current().play(.stop); tell(.init(kind: "end")); Arm.shared.stop(); Workout.shared.drop() }
    func edit(_ f: (inout WristData.Lift) -> Void) { if let l = lift, let i = d.lifts.firstIndex(where: { $0.id == l.id }) { f(&d.lifts[i]) } }
    fileprivate func take(_ w: WristData) {
        let was = d; d = w
        if was.until == nil, w.until != nil, last == nil || last!.id != lift?.id { Arm.shared.again(); half = [] }      // 手机上先点了，别再记一遍
        if was.lifts.indices.contains(was.index), w.lifts.indices.contains(w.index), was.lifts[was.index].id != w.lifts[w.index].id { half = []; if was.until == nil, w.until == nil { Arm.shared.again() } }      // 歇完自己换的不清：可能已经开始做了
        if was.train != w.train || was.hand != w.hand || was.index != w.index { sync() }
    }
}
extension Hand: WCSessionDelegate {
    nonisolated func session(_ s: WCSession, activationDidCompleteWith st: WCSessionActivationState, error: Error?) { read(s.receivedApplicationContext) }
    nonisolated func session(_ s: WCSession, didReceiveApplicationContext c: [String: Any]) { read(c) }
    nonisolated private func read(_ c: [String: Any]) { guard let x = c["d"] as? Data, let w = try? JSONDecoder().decode(WristData.self, from: x) else { return }; Task { @MainActor in self.take(w) } }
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
    @ObservationIgnored private var busy = false       // 正在开，别开两次
    var time: TimeInterval { b?.elapsedTime ?? 0 }

    func start(_ k: String?) {
        guard s == nil, !busy, HKHealthStore.isHealthDataAvailable() else { return }
        kind = k ?? ""; km = 0; beat = nil; say = ""; busy = true
        Task {
            defer { busy = false }
            let read: Set<HKObjectType> = [HKQuantityType(.heartRate), HKQuantityType(.distanceWalkingRunning), HKQuantityType(.distanceCycling), HKQuantityType(.activeEnergyBurned)]
            do { try await hk.requestAuthorization(toShare: [HKObjectType.workoutType(), HKQuantityType(.distanceWalkingRunning), HKQuantityType(.distanceCycling), HKQuantityType(.activeEnergyBurned)], read: read) } catch { if k != nil { say = "签名里没有健康权限，手表量不了" } else { Stay.shared.start() }; return }
            let c = HKWorkoutConfiguration(); c.activityType = k == nil ? .traditionalStrengthTraining : k == "走路" ? .walking : k == "骑车" ? .cycling : .running; c.locationType = k == nil ? .indoor : .outdoor
            do {
                let x = try HKWorkoutSession(healthStore: hk, configuration: c), y = x.associatedWorkoutBuilder()
                y.dataSource = HKLiveWorkoutDataSource(healthStore: hk, workoutConfiguration: c); y.delegate = self
                s = x; b = y; let n = Date(); x.startActivity(with: n); try await y.beginCollection(at: n); on = k != nil; paused = false
            } catch { say = "没开起来，再试一次"; s = nil; b = nil; if k == nil { Stay.shared.start() } }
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
    func drop() { Stay.shared.stop(); guard let s, let b else { return }; s.end(); b.discardWorkout(); self.s = nil; self.b = nil; on = false }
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
    @State private var page = demo("move") ? 1 : 0
    var body: some View {
        if Workout.shared.on { RunFace() } else if hand.d.train { LiftFace() } else {
            TabView(selection: $page) { TodayTab().tag(0); MoveTab().tag(1) }.tabViewStyle(.verticalPage)
        }
    }
}
struct Bold: ButtonStyle {
    var main = true, h: CGFloat = 46
    func makeBody(configuration c: Configuration) -> some View { c.label.font(.system(size: 17, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(main ? Look.ink : Look.chalk).frame(maxWidth: .infinity).frame(height: h).background(main ? Look.chalk : Look.slate, in: Capsule()).scaleEffect(c.isPressed ? 0.96 : 1) }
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
                if s.done == nil, !hand.d.lifts.isEmpty { Button("开始训练") { hand.begin() }.buttonStyle(Bold(h: hand.reads ? 40 : 46)).padding(.top, 4) }
                if hand.reads { Button("随便练") { hand.beginLoose() }.buttonStyle(Bold(main: s.done != nil || hand.d.lifts.isEmpty, h: 38)).padding(.top, 2) }
            }.padding(.horizontal, 6)
        }.foregroundStyle(Look.chalk)
    }
}
struct MoveTab: View {
    @State private var b = Workout.shared
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("动一动").font(Look.hei(28)); if !b.say.isEmpty { Text(b.say).font(.system(size: 13)).foregroundStyle(Look.soft) }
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
                Text(t >= 3600 ? String(format: "%d:%02d:%02d", t / 3600, t / 60 % 60, t % 60) : String(format: "%d:%02d", t / 60, t % 60)).font(Look.num(58)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(b.paused ? Look.soft : Look.chalk)
                HStack(alignment: .firstTextBaseline, spacing: 4) { Text(String(format: "%.2f", b.km)).font(Look.num(34)); Text("公里").font(.system(size: 13)).foregroundStyle(Look.mute) }
                HStack(alignment: .firstTextBaseline, spacing: 4) { Text(b.beat.map { Look.n($0) } ?? "—").font(Look.num(34)).foregroundStyle(Look.chalk); Text("心率").font(.system(size: 13)).foregroundStyle(Look.mute) }
                Spacer(minLength: 4)
                HStack(spacing: 8) { Button(b.paused ? "接着来" : "暂停") { b.hold() }.buttonStyle(Bold(main: !b.paused)); if b.paused { Button("结束") { b.end() }.buttonStyle(Bold()) } }
            }.padding(.horizontal, 6).foregroundStyle(Look.chalk).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
