import SwiftUI
import WatchConnectivity
import HealthKit

// 和手表说话。手机 → 手表：今天练什么、现在第几组、喝了多少；手表 → 手机：喝了一杯、做完一组、跑完一次
@MainActor @Observable final class Wrist: NSObject {
    static let shared = Wrist()
    private(set) var paired = false
    private(set) var installed = false
    private(set) var live: WristLive?           // 手表正在数
    @ObservationIgnored private var quiet: Task<Void, Never>?
    @ObservationIgnored var eyes = false { didSet { if eyes != oldValue, let s = store { send(s, s.snap) } } }     // 训练页开着
    @ObservationIgnored private weak var store: Store?
    @ObservationIgnored private var last = Data()

    func start(_ s: Store) {
        guard WCSession.isSupported(), store == nil else { return }
        store = s; WCSession.default.delegate = self; WCSession.default.activate()
    }
    func send(_ s: Store, _ x: Snap) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated, WCSession.default.isWatchAppInstalled else { return }
        var w = WristData(snap: x); w.lifts = lifts(s); w.train = s.active != nil
        if let a = s.active { w.index = a.index; w.until = a.restUntil; w.total = a.restTotal }
        if s.isLoose { w.loose = true }; if s.data.settings.hand, s.data.settings.know { w.shelf = shelf(s) }; if !s.data.settings.know { w.know = false }
        w.hand = s.data.settings.hand; w.limit = Counting.limit(s.data.sessions); w.eyes = eyes && s.active != nil
        // 时间不一样不算改了
        var k = w; k.snap.at = .distantPast; guard let d = try? JSONEncoder().encode(w), let c = try? JSONEncoder().encode(k), c != last else { return }
        last = c; try? WCSession.default.updateApplicationContext(["d": d])
    }
    private func lift(_ s: Store, _ id: String, _ sets: Int, _ reps: Int, _ kg: Double, _ done: Int, _ rest: Int, _ warm: [SetPlan]? = nil) -> WristData.Lift? {
        guard let e = s.ex(id) else { return nil }
        var l = WristData.Lift(id: id, name: e.name, sets: sets, reps: reps, kg: kg, done: done, seconds: e.seconds); let f = Counting.fix(id, s.data.sessions)
        l.way = Counting.way(e).rawValue; l.rest = rest; l.heat = warm?.map { [$0.kg, Double($0.reps)] }; if f.mul != 1 { l.mul = f.mul }; if f.add != 0 { l.add = f.add }; return l
    }
    // 随便练：手表能认的动作都给它，带上你上次用的重量。家里没有的器械不给，除非练过
    private func shelf(_ s: Store) -> [WristData.Lift] { let p = s.data.flow?.place ?? .gym, did = Set(s.data.sessions.suffix(60).flatMap { $0.items.map(\.ex) }); return Catalog.all.filter { Counting.way($0) != .no && (p.has($0) || did.contains($0.id)) }.compactMap { lift(s, $0.id, 1, s.last($0.id)?.reps ?? 10, s.kg($0.id), 0, 90) } }
    // 正在练就给现在这一场，没在练就给今天安排的
    private func lifts(_ s: Store) -> [WristData.Lift] {
        func one(_ id: String, _ sets: Int, _ reps: Int, _ kg: Double, _ done: Int, _ rest: Int, _ warm: [SetPlan]? = nil) -> WristData.Lift? { lift(s, id, sets, reps, kg, done, rest, warm) }
        if let a = s.active {
            // 减重量接着做的那一段：手表上也写轻一点的重量，还算在刚才那一组里
            return a.session.items.enumerated().compactMap { i, l in
                if i == a.index, let p = a.drop { return one(l.ex, l.sets, p.reps, p.kg, max(0, l.done.count - 1), l.rest) }
                return one(l.ex, l.sets, l.doing, l.kg, l.done.count, l.rest, l.warmNow == nil ? nil : Array((l.warm ?? []).dropFirst(l.warmDone)))
            }
        }
        guard case .t(let t)? = s.todayPlan, s.todayDone == nil else { return [] }
        return s.items(t).compactMap { one($0.ex, $0.sets, $0.reps, s.kg($0.ex), 0, $0.rest) }
    }
    // 手机上点了开始：手表自己打开。证书里没有健康权限就打不开，手表上自己点一下也行
    func wake() {
        guard paired, installed, HKHealthStore.isHealthDataAvailable() else { return }
        let c = HKWorkoutConfiguration(); c.activityType = .traditionalStrengthTraining; c.locationType = .indoor; HKHealthStore().startWatchApp(with: c) { _, _ in }
    }
    fileprivate func hear(_ x: WristLive) {
        guard let s = store, let a = s.active else { return }
        // 手表认出来换了动作，手机跟着换
        if a.restUntil == nil, a.session.items.indices.contains(a.index), a.session.items[a.index].ex != x.id, let i = a.session.items.firstIndex(where: { $0.ex == x.id && !$0.full }) { withAnimation(.snappy) { s.go(i) } }
        withAnimation(.snappy(duration: 0.2)) { live = x }; quiet?.cancel(); quiet = Task { try? await Task.sleep(for: .seconds(9)); if !Task.isCancelled { withAnimation { self.live = nil } } }
    }
    func pose(_ x: WristLive) { live = x }     // 截图用
    private func got(_ m: WristNews) {
        guard let s = store else { return }
        switch m.kind {
        case "start": if s.active == nil, case .t(let t)? = s.todayPlan { s.start(t) }
        case "set":
            if s.active == nil, m.text != "loose", case .t(let t)? = s.todayPlan { s.start(t) }
            if s.active == nil, m.text == "loose" { s.startLoose() }
            if s.isLoose, let id = m.id { withAnimation(.snappy) { s.addLoose(id) } }
            // 手机上点了「减重量接着做」：手表数的这一段算进去
            if let a = s.active, a.drop != nil, a.session.items.indices.contains(a.index), a.session.items[a.index].ex == m.id { withAnimation(.snappy) { live = nil; s.editDrop { $0.reps = max(1, Int(m.b)) }; s.logDrop() }; return }
            guard let a = s.active, let i = m.id.flatMap({ id in a.session.items.lastIndex { $0.ex == id && (!$0.full || s.isLoose) } ?? a.session.items.lastIndex { $0.ex == id } }) else { return }
            if a.index != i { s.go(i) }
            withAnimation(.snappy) { live = nil }; let plan = a.session.items[i].later?[a.session.items[i].done.count + 1] == nil ? a.session.items[i].doing : nil      // 下一组还是打算的次数，除非单独改过
            s.edit { $0.session.items[i].kg = m.a; $0.session.items[i].doing = max(1, Int(m.b)) }; s.logSet(work: true)
            if let r = m.raw, let id = m.id { let y = Counting.small(m.line ?? [], m.tops ?? []); s.note(id, RepNote(raw: r, said: Int(m.b), each: m.each ?? [], line: y.line, tops: y.tops, saw: m.saw)) }
            if let q = m.sides, q.count == 2, q[0] != q[1], let k = s.active?.session.items[i].done.count { s.edit { $0.session.items[i].done[k - 1].sides = q; $0.session.items[i].done[k - 1].reps = max(1, min(q[0], q[1])) } }
            if let plan { s.edit { if $0.session.items.indices.contains(i) { $0.session.items[i].doing = plan } } }
        case "warm": if let i = m.id.flatMap({ id in s.active?.session.items.firstIndex { $0.ex == id } }), s.active?.session.items[i].warmNow != nil { if s.active?.index != i { s.go(i) }; withAnimation(.snappy) { live = nil }; s.logSet() }
        case "skip": if let i = m.id.flatMap({ id in s.active?.session.items.firstIndex { $0.ex == id } }) { if s.active?.index != i { s.go(i) }; s.skipWarm() }
        case "loose": s.startLoose()
        case "move": if let a = m.id, let b = m.text { withAnimation(.snappy) { _ = s.moveSet(a, to: b) } }
        case "fix": if let id = m.id { s.refix(id, Int(m.b)) }
        case "spare": if let id = m.id { s.spare(id, Int(m.a)) }
        case "undo": s.undoSet()
        case "rest": s.afterRest()
        case "end": live = nil; let x = s.finish(); if eyes, let x { withAnimation { Nav.shared?.finished = x } }      // 手机开着训练页，就接着看练完了那一页
        case "run": s.bring([Session(id: UUID(uuidString: m.id ?? "") ?? UUID(), name: (CardioKind(rawValue: m.text ?? "") ?? .run).rawValue + (m.a > 0 ? " \(Engine.num(m.a)) 公里" : ""), look: m.text == "走路" ? "longroad" : m.text == "骑车" ? "bike" : "run", start: m.at, end: m.at.addingTimeInterval(m.b), run: RunLog(km: m.a, minutes: m.b / 60, kind: CardioKind(rawValue: m.text ?? "") ?? .run, hr: m.hr), from: "手表")])
        default: break
        }
    }
}
extension Wrist: WCSessionDelegate {
    nonisolated func session(_ s: WCSession, activationDidCompleteWith st: WCSessionActivationState, error: Error?) { let p = s.isPaired, i = s.isWatchAppInstalled; Task { @MainActor in self.paired = p; self.installed = i; self.last = Data(); if let x = self.store { self.send(x, x.snap) } } }
    nonisolated func sessionDidBecomeInactive(_ s: WCSession) {}
    nonisolated func sessionDidDeactivate(_ s: WCSession) { s.activate() }
    nonisolated func sessionWatchStateDidChange(_ s: WCSession) { let p = s.isPaired, i = s.isWatchAppInstalled; Task { @MainActor in self.paired = p; self.installed = i; self.last = Data(); if let x = self.store { self.send(x, x.snap) } } }
    nonisolated func session(_ s: WCSession, didReceiveUserInfo u: [String: Any]) { read(u) }
    nonisolated func session(_ s: WCSession, didReceiveMessage u: [String: Any]) { read(u) }
    nonisolated private func read(_ u: [String: Any]) { if let d = u["l"] as? Data, let x = try? JSONDecoder().decode(WristLive.self, from: d) { Task { @MainActor in self.hear(x) } }; guard let d = u["n"] as? Data, let m = try? JSONDecoder().decode(WristNews.self, from: d) else { return }; Task { @MainActor in self.got(m) } }
}
