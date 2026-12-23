import SwiftUI
import CoreBluetooth

// 蓝牙心率：胸带、臂带，还有会「心率广播」的手表和手环。用的是通用的标准，不挑牌子
@MainActor @Observable final class Belt: NSObject {
    static let shared = Belt()
    struct Found: Identifiable, Equatable { var id: UUID; var name: String }
    private(set) var found: [Found] = []
    private(set) var name: String?             // 连上的那个
    private(set) var beat: Double?
    private(set) var say = ""
    private(set) var scanning = false
    @ObservationIgnored private var c: CBCentralManager?
    @ObservationIgnored private var p: CBPeripheral?
    @ObservationIgnored private var want: UUID?
    @ObservationIgnored private var all: [UUID: CBPeripheral] = [:]
    nonisolated(unsafe) static let service = CBUUID(string: "180D")
    nonisolated(unsafe) static let rate = CBUUID(string: "2A37")

    // look：打开找设备那一页；不是的话只连上次连过的
    func start(last: String?, look: Bool) {
        want = last.flatMap { UUID(uuidString: $0) }; scanning = look; say = ""
        guard look || want != nil else { return }
        if c == nil { c = CBCentralManager(delegate: self, queue: .main) } else { ready() }
    }
    private func ready() {
        guard let c else { return }
        switch c.state {
        case .poweredOn:
            if let want, p == nil, let old = c.retrievePeripherals(withIdentifiers: [want]).first { all[old.identifier] = old; p = old; old.delegate = self; c.connect(old) }
            if scanning { c.scanForPeripherals(withServices: [Self.service]) }
        case .poweredOff: say = "蓝牙没开。从屏幕右上角往下滑，打开蓝牙。"
        case .unauthorized: say = "没有允许用蓝牙。去「设置 → 上杠 → 蓝牙」打开。"
        case .unsupported: say = "这台设备没有蓝牙。"
        default: break
        }
    }
    func endLook() { scanning = false; c?.stopScan() }
    func connect(_ f: Found) { guard let c, let x = all[f.id] else { return }; if let p, p.identifier != x.identifier { c.cancelPeripheralConnection(p) }; p = x; x.delegate = self; say = "正在连 \(f.name)"; c.connect(x) }
    func drop() { if let c, let p { c.cancelPeripheralConnection(p) }; p = nil; name = nil; beat = nil }
    // 标准格式：第一个字节的最低位说后面的心率占一个字节还是两个
    nonisolated static func parse(_ d: Data) -> Double? { let b = [UInt8](d); guard b.count >= 2 else { return nil }; if b[0] & 1 == 0 { return Double(b[1]) }; return b.count >= 3 ? Double(UInt16(b[1]) | UInt16(b[2]) << 8) : nil }
}
extension Belt: CBCentralManagerDelegate, CBPeripheralDelegate {
    nonisolated func centralManagerDidUpdateState(_ c: CBCentralManager) { MainActor.assumeIsolated { ready() } }
    nonisolated func centralManager(_ c: CBCentralManager, didDiscover x: CBPeripheral, advertisementData a: [String: Any], rssi: NSNumber) {
        MainActor.assumeIsolated { all[x.identifier] = x; let n = x.name ?? "没有名字的设备"; if !found.contains(where: { $0.id == x.identifier }) { found.append(Found(id: x.identifier, name: n)) } }
    }
    nonisolated func centralManager(_ c: CBCentralManager, didConnect x: CBPeripheral) { MainActor.assumeIsolated { name = x.name ?? "心率设备"; say = "" }; x.discoverServices([Belt.service]) }
    nonisolated func centralManager(_ c: CBCentralManager, didFailToConnect x: CBPeripheral, error: Error?) { MainActor.assumeIsolated { say = "没连上，靠近一点再试一次"; name = nil } }
    nonisolated func centralManager(_ c: CBCentralManager, didDisconnectPeripheral x: CBPeripheral, error: Error?) { MainActor.assumeIsolated { if x.identifier == p?.identifier { name = nil; beat = nil; if error != nil { c.connect(x) } } } }     // 走远断开的，回来自己连上
    nonisolated func peripheral(_ x: CBPeripheral, didDiscoverServices e: Error?) { for s in x.services ?? [] where s.uuid == Belt.service { x.discoverCharacteristics([Belt.rate], for: s) } }
    nonisolated func peripheral(_ x: CBPeripheral, didDiscoverCharacteristicsFor s: CBService, error: Error?) { for k in s.characteristics ?? [] where k.uuid == Belt.rate { x.setNotifyValue(true, for: k) } }
    nonisolated func peripheral(_ x: CBPeripheral, didUpdateValueFor k: CBCharacteristic, error: Error?) { guard let d = k.value, let v = Belt.parse(d), v > 25, v < 240 else { return }; MainActor.assumeIsolated { beat = v; Heart.shared.feed(v) } }
}
struct BeltPage: View {
    var sheet = false
    @Environment(Store.self) private var store
    @State private var b = Belt.shared
    var body: some View {
        PhotoPage(name: "pulse", head: 280, back: !sheet) {
            Text("练的时候\n看心率").font(.hei(42)).kerning(-0.5).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
            Text("心率胸带、臂带都能连。手表和手环也行，先在它自己的设置里打开「心率广播」（佳明、华为、小米、OPPO 的多数都有；Apple Watch 没有，要用健康那一页）。").font(.system(size: 17)).foregroundStyle(Color.soft).lineSpacing(6).padding(.top, 10)
            if let n = b.name {
                Slab { HStack { VStack(alignment: .leading, spacing: 3) { Text(n).font(.system(size: 18, weight: .bold)); Text(b.beat == nil ? "连上了，等第一个数" : "连着").font(.system(size: 14)).foregroundStyle(Color.mute) }; Spacer(); if let v = b.beat { Text(whole(v)).font(.num(48)).contentTransition(.numericText()) }; Image(systemName: "heart.fill").foregroundStyle(Color(hex: 0xD2342D)) } }.padding(.top, 20)
                Button("断开，以后也不自动连") { b.drop(); store.change { $0.settings.belt = nil } }.font(.system(size: 16)).foregroundStyle(Color.mute).frame(maxWidth: .infinity).frame(height: 48)
            } else {
                HStack(spacing: 10) { ProgressView(); Text(b.found.isEmpty ? "正在找，戴好以后靠近手机" : "找到了，点一下连上").font(.system(size: 16)).foregroundStyle(Color.soft) }.padding(.top, 24).opacity(b.say.isEmpty ? 1 : 0)
                ForEach(b.found) { f in Button { b.connect(f); store.change { $0.settings.belt = f.id.uuidString } } label: { HStack { Text(f.name).font(.system(size: 18, weight: .medium)); Spacer(); Text("连上").font(.system(size: 16, weight: .bold)).foregroundStyle(Color.ink).padding(.horizontal, 18).frame(height: 40).background(Color.chalk, in: Capsule()) }.frame(height: 64).contentShape(Rectangle()) }.buttonStyle(Press()) }
            }
            if !b.say.isEmpty { Text(b.say).font(.system(size: 16)).foregroundStyle(Color.tired).lineSpacing(5).padding(.top, 14) }
        }
        .onAppear { if !arg("belt") { b.start(last: store.data.settings.belt, look: true) } }.onDisappear { b.endLook() }
    }
}
