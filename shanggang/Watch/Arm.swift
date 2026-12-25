import SwiftUI
import WatchKit
import CoreMotion

// 手表听手的动作：一秒看 50 次，自己认开始、认放下
@MainActor @Observable final class Arm {
    static let shared = Arm()
    private(set) var on = false
    private(set) var n = 0                      // 正在数到几，0 是没在做
    private(set) var each: [Double] = []        // 做完的每一次几秒
    private(set) var line: [Float] = []
    private(set) var able = true
    typealias Seen = (look: [Float], logp: [Float])
    @ObservationIgnored private(set) var net: MoveNet?          // 认动作的模型，没有就不认
    @ObservationIgnored var began: (Int, Seen?) -> Void = { _, _ in }
    @ObservationIgnored var ended: (RepCounter.Reps, Seen?) -> Void = { _, _ in }
    private final class Box: @unchecked Sendable { var c: RepCounter?; var target = 10; var net: MoveNet?; var way = WristWay(); func look(_ r: [SIMD8<Float>]) -> Seen? { net?.look(r.map(way.turn)) } }      // 只在下面那条队伍里碰它
    @ObservationIgnored private let box = Box()
    @ObservationIgnored private let mm = CMMotionManager()
    @ObservationIgnored private let line1: OperationQueue = { let q = OperationQueue(); q.maxConcurrentOperationCount = 1; q.qualityOfService = .userInitiated; return q }()

    func start() {
        guard !on else { return }
        guard mm.isDeviceMotionAvailable, let net = RepNet(Bundle.main.url(forResource: "reps", withExtension: "bin").flatMap { try? Data(contentsOf: $0) }) else { able = false; return }
        on = true; let box = box, dev = WKInterfaceDevice.current(), way = WristWay(left: dev.wristLocation == .left, crownRight: dev.crownOrientation == .right)
        if self.net == nil { self.net = MoveNet(Bundle.main.url(forResource: "moves", withExtension: "bin").flatMap { try? Data(contentsOf: $0) }) }
        let mn = self.net; line1.addOperation { box.c = RepCounter(net); box.net = mn; box.way = way }
        mm.deviceMotionUpdateInterval = 1 / 50
        mm.startDeviceMotionUpdates(to: line1) { m, _ in
            guard let m, box.c != nil else { return }
            WristLean.now = SIMD2(Float(m.gravity.x), Float(m.gravity.y))
            let a = SIMD3<Float>(Float(m.gravity.x + m.userAcceleration.x), Float(m.gravity.y + m.userAcceleration.y), Float(m.gravity.z + m.userAcceleration.z)), g = SIMD3<Float>(Float(m.rotationRate.x), Float(m.rotationRate.y), Float(m.rotationRate.z))
            box.c!.k.least = max(3, Int((Double(box.target) * 0.5).rounded()))
            let x = box.c!.feed(m.timestamp, -a, g); guard x != .none else { return }
            switch x {
            case .count(let n): let w = box.c!.now, k = [3, 5, 8].contains(n) ? box.look(box.c!.recent) : nil; Task { @MainActor in Arm.shared.count(n, w.line, w.each, k) }
            case .done(var r): let k = box.look(r.rows); r.rows = []; let q = r; Task { @MainActor in Arm.shared.over(q, k) }
            case .drop: Task { @MainActor in Arm.shared.n = 0 }
            case .none: break
            }
        }
    }
    func stop() { guard on else { return }; on = false; mm.stopDeviceMotionUpdates(); n = 0; each = []; line = []; let box = box; line1.addOperation { box.c = nil } }
    // 换了动作：从头听，少于打算的一半不算一组
    func aim(_ reps: Int) { let box = box; line1.addOperation { box.target = reps } }
    func again() { n = 0; each = []; line = []; let box = box; line1.addOperation { box.c?.clear() } }
    private func count(_ k: Int, _ l: [Float], _ e: [Double], _ x: Seen?) { guard on else { return }; n = k; line = l; each = e; began(k, x) }
    private func over(_ r: RepCounter.Reps, _ x: Seen?) { guard on else { return }; n = 0; each = []; line = []; ended(r, x) }
    // 截图用
    func pose(_ k: Int) { let d = [2.6, 2.66, 2.64, 2.8, 2.86, 2.96, 3.06, 3.06, 3.12, 3.32]; on = true; n = k; each = Array(d.prefix(k)) }
}

// 证书里没有健康权限的时候，用这个让手表放下手也不停。一次最多一个小时，到了再开
@MainActor final class Stay: NSObject, WKExtendedRuntimeSessionDelegate {
    static let shared = Stay()
    private var s: WKExtendedRuntimeSession?
    func start() { guard s == nil else { return }; let x = WKExtendedRuntimeSession(); x.delegate = self; x.start(); s = x }
    func stop() { s?.invalidate(); s = nil }
    nonisolated func extendedRuntimeSessionDidStart(_ x: WKExtendedRuntimeSession) {}
    nonisolated func extendedRuntimeSessionWillExpire(_ x: WKExtendedRuntimeSession) {}
    nonisolated func extendedRuntimeSession(_ x: WKExtendedRuntimeSession, didInvalidateWith r: WKExtendedRuntimeSessionInvalidationReason, error: Error?) { Task { @MainActor in self.s = nil; if r == .expired, Hand.shared.d.train { self.start() } } }
}
