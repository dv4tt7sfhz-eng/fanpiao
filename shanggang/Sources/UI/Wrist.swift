import SwiftUI
import WatchConnectivity

// 和手表说话。手机 → 手表：今天练什么、现在第几组、喝了多少；手表 → 手机：喝了一杯、做完一组、跑完一次
@MainActor @Observable final class Wrist: NSObject {
    static let shared = Wrist()
    private(set) var paired = false
    private(set) var installed = false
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
        // 时间不一样不算改了
        var k = w; k.snap.at = .distantPast; guard let d = try? JSONEncoder().encode(w), let c = try? JSONEncoder().encode(k), c != last else { return }
        last = c; try? WCSession.default.updateApplicationContext(["d": d])
    }
    // 正在练就给现在这一场，没在练就给今天安排的
    private func lifts(_ s: Store) -> [WristData.Lift] {
        func one(_ id: String, _ sets: Int, _ reps: Int, _ kg: Double, _ done: Int) -> WristData.Lift? { s.ex(id).map { .init(id: id, name: $0.name, sets: sets, reps: reps, kg: kg, done: done, seconds: $0.seconds) } }
        if let a = s.active { return a.session.items.compactMap { one($0.ex, $0.sets, $0.doing, $0.kg, $0.done.count) } }
        guard case .t(let t)? = s.todayPlan, s.todayDone == nil else { return [] }
        return s.items(t).compactMap { one($0.ex, $0.sets, $0.reps, s.kg($0.ex), 0) }
    }
    private func got(_ m: WristNews) {
        guard let s = store else { return }
        switch m.kind {
        case "water": s.eat([Intake(at: m.at, meal: .at(m.at), name: "水", amount: "\(Engine.num(m.a)) 毫升", ml: m.a)])
        case "start": if s.active == nil, case .t(let t)? = s.todayPlan { s.start(t) }
        case "set":
            if s.active == nil, case .t(let t)? = s.todayPlan { s.start(t) }
            guard let a = s.active, let i = m.id.flatMap({ id in a.session.items.firstIndex { $0.ex == id } }) else { return }
            if a.index != i { s.go(i) }
            s.edit { $0.session.items[i].kg = m.a; $0.session.items[i].doing = max(1, Int(m.b)) }; s.logSet()
        case "undo": s.undoSet()
        case "rest": s.endRest(); if let a = s.active, a.session.items.indices.contains(a.index), a.session.items[a.index].full, let n = s.nextIndex { s.go(n) }
        case "end": s.finish()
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
    nonisolated private func read(_ u: [String: Any]) { guard let d = u["n"] as? Data, let m = try? JSONDecoder().decode(WristNews.self, from: d) else { return }; Task { @MainActor in self.got(m) } }
}
struct WatchPage: View {
    @Environment(Store.self) private var store
    @State private var w = Wrist.shared
    var body: some View {
        ZStack(alignment: .top) {
            Backdrop(name: "pulse", ratio: 4.0 / 3, stops: [stop(0.35, 0), stop(0.05, 0.14), stop(0.15, 0.3), stop(1, 0.52)])
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Color.clear.frame(height: 224)
                    Text("手表上\n也能记").font(.hei(42)).kerning(-0.5).lineSpacing(2)
                    Text(w.installed ? "手表上的上杠已经装好，和手机连着。" : w.paired ? "手表连着手机，但是还没装手表上的上杠。" : "没找到配对的 Apple Watch。").font(.system(size: 17, weight: .bold)).foregroundStyle(w.installed ? Color.chalk : Color.tired).padding(.top, 10)
                    Text("手表上能做的：点一下记一杯水；看今天练什么，一组一组记，歇够了震一下；跑步、走路、骑车看心率和距离，结束自动存回手机。").font(.system(size: 17)).foregroundStyle(Color.soft).lineSpacing(6).padding(.top, 10)
                    Text("怎么装").font(.system(size: 20, weight: .bold)).padding(.top, 26).padding(.bottom, 6)
                    ForEach(Array(["手机装「带手表」的那个安装包，签名的时候手表那一份也要一起签。", "打开 iPhone 上的「Watch」App。", "往下找到「上杠」，点「安装」。", "装不上，多半是证书里没有手表。手机上的功能不受影响。"].enumerated()), id: \.offset) { i, t in
                        HStack(alignment: .firstTextBaseline, spacing: 14) { Text("\(i + 1)").font(.num(24)).frame(width: 16); Text(t).font(.system(size: 17)).lineSpacing(5) }.padding(.vertical, 7)
                    }
                    Text("不装手表上的上杠也行：用手表自带的「体能训练」跑，连上 Apple 健康以后，数据一样会进来。").font(.system(size: 16)).foregroundStyle(Color.mute).lineSpacing(5).padding(.top, 14)
                }.padding(.horizontal, 24).padding(.bottom, 30)
            }.scrollIndicators(.hidden)
            HStack { BackButton(); Spacer() }.padding(.horizontal, 12)
        }.foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
    }
}
