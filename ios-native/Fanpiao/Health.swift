import SwiftUI
import HealthKit

// MARK: - 5.4 Apple 健康
//
// 读：Apple Watch 记下的活动千卡（只算手表的，iPhone 自己估的不准）。今天按「今天到现在」和「前 7 天平均」里大的那个算，
//     早上刚起床不会因为还没动就少排吃的；练得多的那天目标跟着变多。
// 写：每天吃了多少热量、蛋白、碳水、脂肪，喝了多少水、咖啡因，还有体重。同一天的数用同一个编号写，改了就替换，不会越写越多。

@MainActor
final class HealthSync {
    static let shared = HealthSync()
    private let store = HKHealthStore()
    /// 这次打开以后写过的数（一样就不再写）
    private var written: [String: Double] = [:]

    static var available: Bool { HKHealthStore.isHealthDataAvailable() }
    static var on: Bool { UserDefaults.standard.bool(forKey: "fp.health") }
    static var useActive: Bool { UserDefaults.standard.object(forKey: "fp.healthActive") as? Bool ?? true }

    private let writeIDs: [HKQuantityTypeIdentifier] = [.dietaryEnergyConsumed, .dietaryProtein, .dietaryCarbohydrates, .dietaryFatTotal,
                                                        .dietaryWater, .dietaryCaffeine, .bodyMass]

    func request() async throws {
        let share = Set<HKSampleType>(writeIDs.map { HKQuantityType($0) as HKSampleType })
        let read: Set<HKObjectType> = [HKQuantityType(.activeEnergyBurned), HKQuantityType(.bodyMass)]
        try await store.requestAuthorization(toShare: share, read: read)
    }

    /// App 的一天从凌晨 4 点开始
    static func dayStart(_ d: Date) -> Date {
        Calendar.current.startOfDay(for: d.addingTimeInterval(-4 * 3600)).addingTimeInterval(4 * 3600)
    }

    static func start(of date: String) -> Date {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        let d = f.date(from: date) ?? Date()
        return Calendar.current.startOfDay(for: d).addingTimeInterval(4 * 3600)
    }

    /// 手表记下的活动千卡：今天到现在的，和前 7 天每天的平均。没有手表的数据 → (nil, nil)
    func watchActive() async -> (today: Double?, avg: Double?) {
        let start = Self.dayStart(Date())
        let from = start.addingTimeInterval(-7 * 86400)
        let type = HKQuantityType(.activeEnergyBurned)
        let pred = HKQuery.predicateForSamples(withStart: from, end: Date(), options: [])
        let samples: [HKQuantitySample] = await withCheckedContinuation { c in
            let q = HKSampleQuery(sampleType: type, predicate: pred, limit: HKObjectQueryNoLimit, sortDescriptors: nil) { _, s, _ in
                c.resume(returning: (s as? [HKQuantitySample]) ?? [])
            }
            store.execute(q)
        }
        var byDay: [Int: Double] = [:]
        var any = false
        for s in samples {
            let model = s.device?.model ?? ""
            let product = s.sourceRevision.productType ?? ""
            guard model.localizedCaseInsensitiveContains("watch") || product.hasPrefix("Watch") else { continue }
            any = true
            let k = Int((s.startDate.timeIntervalSince(from) / 86400).rounded(.down))
            byDay[k, default: 0] += s.quantity.doubleValue(for: .kilocalorie())
        }
        guard any else { return (nil, nil) }
        let past = (0..<7).compactMap { byDay[$0] }.filter { $0 > 50 }
        let avg = past.isEmpty ? nil : past.reduce(0, +) / Double(past.count)
        return (byDay[7] ?? 0, avg)
    }

    /// 把这一天吃的、喝的写进「健康」（同一天用同一个编号，改了就替换）
    func writeDay(_ date: String, kcal: Double, p: Double, cb: Double, f: Double, water: Double, caf: Double) async {
        let start = Self.start(of: date)
        let end = min(Date(), start.addingTimeInterval(86400 - 1))
        guard end > start else { return }
        let rows: [(HKQuantityTypeIdentifier, HKUnit, Double, String)] = [
            (.dietaryEnergyConsumed, .kilocalorie(), kcal, "kcal"), (.dietaryProtein, .gram(), p, "p"),
            (.dietaryCarbohydrates, .gram(), cb, "cb"), (.dietaryFatTotal, .gram(), f, "f"),
            (.dietaryWater, .literUnit(with: .milli), water, "water"), (.dietaryCaffeine, .gramUnit(with: .milli), caf, "caf")
        ]
        for (id, unit, v, k) in rows {
            let type = HKQuantityType(id)
            guard store.authorizationStatus(for: type) == .sharingAuthorized else { continue }
            let key = "\(date)-\(k)"
            let val = max(0, (v * 10).rounded() / 10)
            if written[key] == val { continue }
            if val == 0 && written[key] == nil { continue }
            written[key] = val
            let meta: [String: Any] = [HKMetadataKeySyncIdentifier: "fanpiao-\(key)",
                                       HKMetadataKeySyncVersion: Int(Date().timeIntervalSince1970 * 1000)]
            let sample = HKQuantitySample(type: type, quantity: HKQuantity(unit: unit, doubleValue: val), start: start, end: end, metadata: meta)
            try? await store.save(sample)
        }
    }

    func writeWeight(_ kg: Double, date: String) async {
        let type = HKQuantityType(.bodyMass)
        guard store.authorizationStatus(for: type) == .sharingAuthorized else { return }
        let meta: [String: Any] = [HKMetadataKeySyncIdentifier: "fanpiao-weight-\(date)",
                                   HKMetadataKeySyncVersion: Int(Date().timeIntervalSince1970 * 1000)]
        let now = Date()
        try? await store.save(HKQuantitySample(type: type, quantity: HKQuantity(unit: .gramUnit(with: .kilo), doubleValue: kg), start: now, end: now, metadata: meta))
    }
}

extension AppModel {
    /// 读手表的活动千卡：和现在用的差得多就改今天的目标（打开 App、回到前台、刚接上健康时）
    func healthRefresh() async {
        guard HealthSync.available, HealthSync.on, hasProfile, !LaunchArgs.has("-fpHealthDemo") else { return }
        let cur = home?.x?.act.kcal
        let fromHealth = home?.x?.act.src == "health"
        if HealthSync.useActive {
            let a = await HealthSync.shared.watchActive()
            if a.today == nil && a.avg == nil {
                if cur != nil && fromHealth { await setActive(nil) }
            } else {
                let est = max(a.today ?? 0, a.avg ?? 0).rounded()
                if cur == nil || abs((cur ?? 0) - est) >= 25 { await setActive(est) }
            }
        } else if cur != nil && fromHealth {
            await setActive(nil)
        }
        await healthWrite()
    }

    /// 把今天吃的、喝的写进「健康」
    func healthWrite() async {
        guard HealthSync.available, HealthSync.on, !LaunchArgs.has("-fpHealthDemo"),
              let h = home, h.date == Self.today, let x = h.x else { return }
        await HealthSync.shared.writeDay(h.date, kcal: h.eaten.kcal, p: h.eaten.p, cb: h.eaten.cb, f: h.eaten.f, water: x.water.ml, caf: x.caf.mg)
    }
}

// MARK: - 我的 → Apple 健康

struct HealthSheet: View {
    @Environment(AppModel.self) private var model
    @AppStorage("fp.health") private var on = false
    @AppStorage("fp.healthActive") private var useActive = true
    @State private var msg: String?
    @State private var busy = false

    private var demo: Bool { LaunchArgs.has("-fpHealthDemo") }

    var body: some View {
        SheetFrame(title: "Apple 健康") {
            // 6.1.3 每个功能页顶上都有自己的金色立体标志
            EmblemHeader(kind: .perks, glyph: "健", height: 150)
            Text("接上以后，饭票会：\n· 读 Apple Watch 记下的活动消耗，练得多的那天多排一点吃的；\n· 把每天吃了多少热量、蛋白、碳水、脂肪，喝了多少水、咖啡因，还有体重，写进「健康」App。")
                .font(.footnote).foregroundStyle(Palette.ink2)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 14) {
                Toggle(isOn: Binding(get: { on || demo }, set: { v in
                    if v { Task { await enable() } } else { on = false; Task { await model.setActive(nil) } }
                })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("接 Apple 健康")
                        Text(on || demo ? "吃的、喝的、体重会写进「健康」" : "要你在弹出来的页面里点「允许」").font(.caption).foregroundStyle(Palette.ink2)
                    }
                }
                .disabled(busy)
                if on || demo {
                    Divider().overlay(.white.opacity(0.08))
                    Toggle(isOn: Binding(get: { useActive }, set: { v in
                        useActive = v
                        Task { if v { await model.healthRefresh() } else { await model.setActive(nil) } }
                    })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("按手表的活动千卡算每天吃多少")
                            Text("没开就按你填的平时活动量算").font(.caption).foregroundStyle(Palette.ink2)
                        }
                    }
                }
            }
            .padding(16)
            .glassCard(cornerRadius: 22)
            .animation(.spring(response: 0.42, dampingFraction: 0.86), value: on)

            if on || demo {
                VStack(alignment: .leading, spacing: 6) {
                    Text("今天").font(.caption).foregroundStyle(Palette.ink2)
                    if let k = model.home?.x?.act.kcal {
                        Text("手表记下的活动：约 \(Fmt.n(k)) 千卡").font(.headline)
                        if let h = model.home {
                            Text("今天的目标按这个算：\(Fmt.k(h.T.kcal)) 千卡，蛋白 \(Fmt.n(h.T.protein))g").font(.subheadline).foregroundStyle(Palette.ink2)
                        }
                    } else {
                        Text(useActive ? "还没读到 Apple Watch 的数据" : "没用手表的数字").font(.headline)
                        Text("按你填的平时活动量算").font(.subheadline).foregroundStyle(Palette.ink2)
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassCard(cornerRadius: 22)
            }
            if let msg {
                Label(msg, systemImage: "exclamationmark.circle.fill")
                    .font(.footnote.weight(.semibold)).foregroundStyle(PS.warn)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("只读 Apple Watch 记的活动消耗；早上还没怎么动时，按前 7 天的平均算，不会因为刚起床就少排吃的。手表的数字也有误差，最准的办法还是看两周的体重变化。")
                .font(.caption).foregroundStyle(Palette.ink3)
                .fixedSize(horizontal: false, vertical: true)
            Text("如果是自己签名装的饭票，签名不带「健康」的权限时会接不上，这时换个签名方式就好。")
                .font(.caption).foregroundStyle(Palette.ink3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .task {
            // 截图用：假装接上了，今天手表记了 520 千卡（不碰真的健康数据）
            if demo {
                while !(UIState.current?.ready ?? true) { try? await Task.sleep(for: .milliseconds(100)) }
                await model.setActive(520)
            }
        }
    }

    private func enable() async {
        guard HealthSync.available else { msg = "这台设备用不了 Apple 健康"; return }
        busy = true
        defer { busy = false }
        do {
            try await HealthSync.shared.request()
            on = true
            msg = nil
            await model.healthRefresh()
        } catch {
            on = false
            msg = "没接上：\(error.localizedDescription)"
        }
    }
}
