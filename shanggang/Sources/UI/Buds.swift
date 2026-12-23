import SwiftUI
import CoreMotion
import HealthKit
import MediaPlayer

// AirPods：点头记一组、摇头撤回；跑步时数步频
@MainActor @Observable final class Buds: NSObject {
    static let shared = Buds()
    enum Use { case off, sets, run }
    private(set) var worn = false                      // 戴着，而且在往手机送数
    private(set) var denied = false
    private(set) var rate: Double?                     // 每分钟几步
    private(set) var bounce: Double?                   // 上下晃几厘米
    private(set) var pitch = 0.0
    private(set) var yaw = 0.0
    // 用到的时候才建：光是建出来、或者叫它停，系统就会弹「运动与健身」的询问
    @ObservationIgnored private var m: CMHeadphoneMotionManager?
    @ObservationIgnored private var head = HeadSense()
    @ObservationIgnored private var step = StepSense()
    @ObservationIgnored private var use = Use.off
    @ObservationIgnored private var act: ((HeadSense.Kind) -> Void)?
    @ObservationIgnored private var rates: [Double] = []
    @ObservationIgnored private var zero: (Double, Double)?
    @ObservationIgnored private var shown = 0.0
    // 在 AirPods 那一页允许过了才在跑步时用，不会一开跑就弹窗
    static var allowed: Bool { CMHeadphoneMotionManager.authorizationStatus() == .authorized }

    func start(_ u: Use, _ f: ((HeadSense.Kind) -> Void)? = nil) {
        act = f; use = u; head = HeadSense(); step.clear(); rates = []; rate = nil; bounce = nil; zero = nil
        let s = CMHeadphoneMotionManager.authorizationStatus(); denied = s == .denied || s == .restricted
        guard !denied else { return }
        let m = self.m ?? CMHeadphoneMotionManager(); self.m = m
        guard m.isDeviceMotionAvailable, !m.isDeviceMotionActive else { return }
        m.delegate = self
        m.startDeviceMotionUpdates(to: .main) { [weak self] d, _ in guard let d else { return }; MainActor.assumeIsolated { self?.got(d) } }
    }
    func stop() { if let m, m.isDeviceMotionActive { m.stopDeviceMotionUpdates() }; use = .off; act = nil; worn = false }
    var average: Double? { rates.isEmpty ? nil : (rates.reduce(0, +) / Double(rates.count)).rounded() }

    private func got(_ d: CMDeviceMotion) {
        if !worn { worn = true }
        let p = d.attitude.pitch * 180 / .pi, y = d.attitude.yaw * 180 / .pi, t = d.timestamp
        if use == .run {
            // 竖直方向的加速度：和重力方向一致的那一份
            let g = d.gravity, a = d.userAcceleration; step.feed(-(a.x * g.x + a.y * g.y + a.z * g.z), at: t)
            if t - shown > 2 { shown = t; if let n = step.now { rate = n.rate; bounce = n.bounce; rates.append(n.rate) } else { rate = nil; bounce = nil } }
        } else if let k = head.feed(pitch: p, yaw: y, at: t) { act?(k) }
        if use == .sets, t - shown > 0.05 { shown = t; if zero == nil { zero = (p, y) }; pitch = p - zero!.0; yaw = HeadSense.near(y, zero!.1) - zero!.1 }
    }
}
extension Buds: CMHeadphoneMotionManagerDelegate {
    nonisolated func headphoneMotionManagerDidConnect(_ m: CMHeadphoneMotionManager) { Task { @MainActor in self.worn = true } }
    nonisolated func headphoneMotionManagerDidDisconnect(_ m: CMHeadphoneMotionManager) { Task { @MainActor in self.worn = false; self.rate = nil } }
}

// 心率：手表、胸带、AirPods Pro 3 测的，一边跑一边看。要先连上 Apple 健康
@MainActor @Observable final class Heart: NSObject {
    static let shared = Heart()
    private(set) var now: Double?
    @ObservationIgnored private var at = Date.distantPast
    @ObservationIgnored private let hk = HKHealthStore()
    @ObservationIgnored private var query: HKAnchoredObjectQuery?
    @ObservationIgnored private var session: NSObject?
    @ObservationIgnored private(set) var all: [Double] = []

    // 蓝牙心率带的数从这里进来
    func feed(_ v: Double) { all.append(v); at = Date(); now = v }
    func start(_ kind: CardioKind?, outdoors: Bool, _ s: Store) {
        guard !arg("-sgDemo") else { now = arg("train") || arg("breath") || arg("running") ? 142 : nil; return }
        all = []; now = nil
        if let b = s.data.settings.belt { Belt.shared.start(last: b, look: false) }
        guard s.data.settings.health, Health.here, query == nil else { return }
        let t = HKQuantityType(.heartRate)
        let take: @Sendable (HKAnchoredObjectQuery, [HKSample]?, [HKDeletedObject]?, HKQueryAnchor?, Error?) -> Void = { _, xs, _, _, _ in
            let v = (xs as? [HKQuantitySample] ?? []).map { ($0.endDate, $0.quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))) }
            Task { @MainActor in Heart.shared.got(v) }
        }
        let q = HKAnchoredObjectQuery(type: t, predicate: HKQuery.predicateForSamples(withStart: Date(), end: nil), anchor: nil, limit: HKObjectQueryNoLimit, resultsHandler: take)
        q.updateHandler = take; hk.execute(q); query = q
        // iOS 26 起手机自己也能开体能训练，AirPods Pro 3 才会开始测心率
        if #available(iOS 26.0, *) {
            let c = HKWorkoutConfiguration(); c.activityType = kind == .walk ? .walking : kind == .bike ? .cycling : kind == .rope ? .jumpRope : kind == .stairs ? .stairs : kind == nil ? .traditionalStrengthTraining : .running; c.locationType = outdoors ? .outdoor : .indoor
            if let w = try? HKWorkoutSession(healthStore: hk, configuration: c) {
                let b = w.associatedWorkoutBuilder(); b.dataSource = HKLiveWorkoutDataSource(healthStore: hk, workoutConfiguration: c)
                w.startActivity(with: Date()); session = w; Task { try? await b.beginCollection(at: Date()) }
            }
        }
    }
    private func got(_ v: [(Date, Double)]) { for x in v { all.append(x.1); if x.0 > at { at = x.0; now = x.1 } } }
    // 停下来：不在「健康」里留第二份训练，上杠会自己写一份
    func stop() {
        if let q = query { hk.stop(q); query = nil }
        if #available(iOS 26.0, *), let w = session as? HKWorkoutSession { let b = w.associatedWorkoutBuilder(); w.end(); b.discardWorkout(); session = nil }
        now = nil; at = .distantPast; if Belt.shared.name != nil { Belt.shared.drop() }
    }
    var average: Double? { all.isEmpty ? nil : (all.reduce(0, +) / Double(all.count)).rounded() }
    var top: Double? { all.max() }
}

// AirPods 这一页：说清楚怎么用，当场试一下
struct BudsPage: View {
    var sheet = false
    @Environment(Store.self) private var store
    @State private var b = Buds.shared
    @State private var said = ""
    @State private var count = 0
    var body: some View {
        PhotoPage(name: "buds", head: 290, ratio: 4.0 / 3, back: !sheet, bottom: false) {
            Text("手上没空\n就点点头").font(.hei(42)).kerning(-0.5).lineSpacing(2)
            Text("戴着 AirPods 练，这组做完连着点两下头，就记好了。点错了连着摇两下头，撤回刚才那组。").font(.system(size: 17)).foregroundStyle(Color.soft).lineSpacing(6).padding(.top, 10)
            Toggle(isOn: Binding(get: { store.data.settings.nod }, set: { v in store.change { $0.settings.nod = v } })) { VStack(alignment: .leading, spacing: 2) { Text("点头记组").font(.system(size: 18, weight: .medium)); Text("训练时才会用").font(.system(size: 14)).foregroundStyle(Color.mute) } }.tint(Color(hex: 0x2C9A57)).frame(height: 68).padding(.top, 14)
            Slab {
                VStack(alignment: .leading, spacing: 12) {
                    Text(b.denied ? "没有允许读动作" : !b.worn ? "还没连上耳机" : said.isEmpty ? "试一下：连着点两下头" : said).font(.system(size: 20, weight: .bold)).contentTransition(.opacity)
                    if b.worn { HStack { Spacer(); face; Spacer() }.frame(height: 128) }
                    Text(b.denied ? "去「设置 → 上杠 → 运动与健身」打开。" : b.worn ? "这个圆跟着你的头动。认出 \(count) 次。" : "戴上 AirPods Pro、AirPods 3 以后的，或者 AirPods Max，这里就会动。").font(.system(size: 15)).foregroundStyle(Color.mute).lineSpacing(4).fixedSize(horizontal: false, vertical: true)
                }
            }.padding(.top, 10)
            Text("跑步的时候").font(.system(size: 20, weight: .bold)).padding(.top, 26)
            Text("耳机会数你一分钟跑几步，估一下身体上下晃多少。多数人慢跑在 160 到 180 步。步子小一点、快一点，膝盖会轻松些。\n\n戴 AirPods Pro 3 或者手表，连上 Apple 健康以后还能看心率。").font(.system(size: 17)).foregroundStyle(Color.soft).lineSpacing(6).padding(.top, 8)
        }
        .onAppear { b.start(.sets) { k in Feel.tap(store.data.settings); withAnimation(.snappy) { said = k == .nod ? "认出来了：点头" : "认出来了：摇头"; count += 1 } } }
        .onDisappear { b.stop() }
    }
    private var face: some View {
        ZStack { Circle().fill(Color.slate); HStack(spacing: 26) { Capsule().fill(Color.chalk).frame(width: 8, height: 20); Capsule().fill(Color.chalk).frame(width: 8, height: 20) }.offset(x: CGFloat(max(-34, min(34, -b.yaw * 1.1))), y: CGFloat(max(-34, min(34, -b.pitch * 1.4)))) }.frame(width: 118, height: 118).clipShape(Circle()).accessibilityHidden(true)
    }
}

// 放歌：Apple Music 能直接控制；别的 App 只能帮你打开
struct MusicButton: View {
    @State private var open = false
    var body: some View { Button { open = true } label: { Image(systemName: "music.note").font(.system(size: 18, weight: .semibold)).frame(width: 44, height: 44).contentShape(Rectangle()) }.accessibilityLabel("放歌").sheet(isPresented: $open) { MusicSheet() } }
}
struct MusicSheet: View {
    @Environment(\.openURL) private var openURL
    @State private var title = ""
    @State private var artist = ""
    @State private var playing = false
    @State private var ok = MPMediaLibrary.authorizationStatus() == .authorized
    private var p: MPMusicPlayerController { MPMusicPlayerController.systemMusicPlayer }
    private let apps = [("QQ 音乐", "qqmusic://"), ("网易云音乐", "orpheus://"), ("汽水音乐", "luna://"), ("酷狗音乐", "kugouURL://"), ("Apple Music", "music://")]
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("放歌").font(.hei(30))
            Slab {
                VStack(alignment: .leading, spacing: 12) {
                    Text(!ok ? "控制 Apple Music" : title.isEmpty ? "Apple Music 没在放" : title).font(.system(size: 19, weight: .bold)).lineLimit(1)
                    if ok {
                        if !artist.isEmpty { Text(artist).font(.system(size: 15)).foregroundStyle(Color.mute).lineLimit(1) }
                        HStack(spacing: 14) { RoundButton(icon: "backward.fill", label: "上一首") { p.skipToPreviousItem(); read() }; RoundButton(icon: playing ? "pause.fill" : "play.fill", label: playing ? "暂停" : "播放", w: 88) { if playing { p.pause() } else { p.play() }; read() }; RoundButton(icon: "forward.fill", label: "下一首") { p.skipToNextItem(); read() } }.frame(maxWidth: .infinity)
                    } else { BigButton(title: "允许", main: false, height: 50) { MPMediaLibrary.requestAuthorization { s in DispatchQueue.main.async { ok = s == .authorized; read() } } } }
                }
            }
            Text("别的 App 只能帮你打开，在那边点播放再回来，歌会接着放。").font(.system(size: 15)).foregroundStyle(Color.mute).lineSpacing(4)
            ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(apps, id: \.0) { a in Chip(title: a.0, on: false) { if let u = URL(string: a.1) { openURL(u) } } } }.padding(.horizontal, 24) }.scrollIndicators(.hidden).padding(.horizontal, -24)
            Spacer(minLength: 0)
        }.padding(24).foregroundStyle(Color.chalk).presentationDetents([.height(390)]).presentationBackground(Color(hex: 0x0E1113)).presentationDragIndicator(.visible)
        .onAppear { read(); p.beginGeneratingPlaybackNotifications() }.onDisappear { p.endGeneratingPlaybackNotifications() }
        .onReceive(NotificationCenter.default.publisher(for: .MPMusicPlayerControllerNowPlayingItemDidChange)) { _ in read() }.onReceive(NotificationCenter.default.publisher(for: .MPMusicPlayerControllerPlaybackStateDidChange)) { _ in read() }
    }
    private func read() { guard ok else { return }; title = p.nowPlayingItem?.title ?? ""; artist = p.nowPlayingItem?.artist ?? ""; playing = p.playbackState == .playing }
}
