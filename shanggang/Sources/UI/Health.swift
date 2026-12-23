import SwiftUI
import HealthKit

// Apple 健康：读手机和手表记的数；把喝水、吃的、体重、训练写进去。
@MainActor @Observable final class Health {
    static let shared = Health()
    @ObservationIgnored private let hk = HKHealthStore()
    private(set) var busy = false
    var say = ""
    private(set) var log: [String] = UserDefaults.standard.stringArray(forKey: "sg.healthLog") ?? []
    static var here: Bool { HKHealthStore.isHealthDataAvailable() }

    private func note(_ s: String) { let f = DateFormatter(); f.dateFormat = "M/d HH:mm:ss"; log = Array((["\(f.string(from: Date())) \(s)"] + log).prefix(200)); UserDefaults.standard.set(log, forKey: "sg.healthLog") }

    // 哪一项、按什么算
    private typealias Q = (m: Metric, id: HKQuantityTypeIdentifier, unit: HKUnit, times: Double)
    private let beat = HKUnit.count().unitDivided(by: .minute())
    private var nums: [Q] { [
        (.steps, .stepCount, .count(), 1), (.km, .distanceWalkingRunning, .meterUnit(with: .kilo), 1), (.floors, .flightsClimbed, .count(), 1), (.active, .activeEnergyBurned, .kilocalorie(), 1), (.exercise, .appleExerciseTime, .minute(), 1),
        (.rest, .restingHeartRate, beat, 1), (.walk, .walkingHeartRateAverage, beat, 1), (.hrv, .heartRateVariabilitySDNN, .secondUnit(with: .milli), 1), (.vo2, .vo2Max, HKUnit.literUnit(with: .milli).unitDivided(by: HKUnit.gramUnit(with: .kilo).unitMultiplied(by: .minute())), 1),
        (.oxygen, .oxygenSaturation, .percent(), 100), (.breath, .respiratoryRate, beat, 1), (.temp, .appleSleepingWristTemperature, .degreeCelsius(), 1),
        (.noise, .environmentalAudioExposure, .decibelAWeightedSoundPressureLevel(), 1), (.phones, .headphoneAudioExposure, .decibelAWeightedSoundPressureLevel(), 1), (.sun, .timeInDaylight, .minute(), 1)
    ] }
    private var reads: Set<HKObjectType> { Set(nums.map { HKQuantityType($0.id) as HKObjectType } + [HKCategoryType(.sleepAnalysis), HKCategoryType(.appleStandHour), HKCategoryType(.mindfulSession), HKQuantityType(.bodyMass), HKQuantityType(.distanceCycling), HKObjectType.workoutType(), HKObjectType.stateOfMindType()]) }
    private var writes: Set<HKSampleType> { [HKQuantityType(.dietaryWater), HKQuantityType(.dietaryEnergyConsumed), HKQuantityType(.dietaryProtein), HKQuantityType(.dietaryCarbohydrates), HKQuantityType(.dietaryFatTotal), HKQuantityType(.dietaryCaffeine), HKQuantityType(.bodyMass), HKQuantityType(.distanceWalkingRunning), HKQuantityType(.distanceCycling), HKObjectType.workoutType()] }

    func connect(_ s: Store) async {
        guard Self.here else { say = "这台设备没有「健康」"; return }
        busy = true; defer { busy = false }
        do {
            try await hk.requestAuthorization(toShare: writes, read: reads)
            s.change { $0.settings.health = true }; say = ""; note("连上了")
            await sync(s, days: 60)
        } catch {
            note("没连上：\(error.localizedDescription)")
            // 自己签名装的，证书里没有健康这一项就会到这里
            say = error is HKError ? "这次安装的签名里没有健康权限，所以连不上。换一个带健康权限的证书重新签名才行。睡觉、体重、心情都可以自己记，不影响用。" : "没连上，再试一次"
        }
    }
    func sync(_ s: Store, days: Int = 3) async {
        guard s.data.settings.health, Self.here, !arg("-sgDemo") else { return }
        let read = await pull(s, days: days), n = await push(s)
        note("读了 \(read.0) 个数，带进来 \(read.1) 次训练，写了 \(n) 条")
        if read.0 == 0, s.data.health.isEmpty { say = "没读到数。去「设置 → 健康 → 数据访问与设备 → 上杠」看看是不是都打开了。" } else { say = "" }
    }

    // MARK: 读
    private func pull(_ s: Store, days: Int) async -> (Int, Int) {
        let now = Date(), start = Engine.cal.startOfDay(for: Engine.cal.date(byAdding: .day, value: -days, to: now) ?? now)
        let range = HKQuery.predicateForSamples(withStart: start, end: now)
        var out: [String: [String: Double]] = [:]
        for q in nums {
            let d = HKStatisticsCollectionQueryDescriptor(predicate: .quantitySample(type: HKQuantityType(q.id), predicate: range), options: q.m.sum ? .cumulativeSum : .discreteAverage, anchorDate: start, intervalComponents: DateComponents(day: 1))
            guard let r = try? await d.result(for: hk) else { continue }
            r.enumerateStatistics(from: start, to: now) { x, _ in
                if let v = (q.m.sum ? x.sumQuantity() : x.averageQuantity())?.doubleValue(for: q.unit), v > 0 { out[Store.key(x.startDate), default: [:]][q.m.rawValue] = (v * q.times * 100).rounded() / 100 }
            }
        }
        // 睡觉
        let night = HKQuery.predicateForSamples(withStart: start.addingTimeInterval(-6 * 3600), end: now)
        if let xs = try? await HKSampleQueryDescriptor(predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: night)], sortDescriptors: []).result(for: hk) {
            let ok = Set(HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue))
            for (k, v) in Vital.nights(xs.filter { ok.contains($0.value) }.map { ($0.startDate, $0.endDate) }) { out[k, default: [:]]["sleep"] = v.hours; out[k]!["bed"] = Double(v.bed); out[k]!["wake"] = Double(v.wake) }
        }
        if let xs = try? await HKSampleQueryDescriptor(predicates: [.categorySample(type: HKCategoryType(.appleStandHour), predicate: range)], sortDescriptors: []).result(for: hk) {
            for x in xs where x.value == HKCategoryValueAppleStandHour.stood.rawValue { out[Store.key(x.startDate), default: [:]]["stand", default: 0] += 1 }
        }
        if let xs = try? await HKSampleQueryDescriptor(predicates: [.categorySample(type: HKCategoryType(.mindfulSession), predicate: range)], sortDescriptors: []).result(for: hk) {
            for x in xs { out[Store.key(x.startDate), default: [:]]["mind", default: 0] += x.endDate.timeIntervalSince(x.startDate) / 60 }
        }
        s.merge(out)
        // 体重秤记的：那天自己没记才用
        if let xs = try? await HKSampleQueryDescriptor(predicates: [.quantitySample(type: HKQuantityType(.bodyMass), predicate: range)], sortDescriptors: [SortDescriptor(\.startDate)]).result(for: hk) {
            for x in xs where x.sourceRevision.source != .default() && !s.data.weighs.contains(where: { Engine.cal.isDate($0.at, inSameDayAs: x.startDate) }) { s.weigh((x.quantity.doubleValue(for: .gramUnit(with: .kilo)) * 10).rounded() / 10, on: x.startDate) }
        }
        // 健康里记的心理状态：这里没选才用
        if let xs = try? await HKSampleQueryDescriptor(predicates: [.stateOfMind(range)], sortDescriptors: [SortDescriptor(\.startDate)]).result(for: hk) {
            for x in xs where s.log(on: x.startDate).mood == nil { s.setLog(on: x.startDate) { $0.mood = min(5, max(1, Int(((x.valence + 1) * 2).rounded()) + 1)) } }
        }
        // 手表记的体能训练
        var got = 0
        if let xs = try? await HKSampleQueryDescriptor(predicates: [.workout(range)], sortDescriptors: [SortDescriptor(\.startDate)]).result(for: hk) {
            got = s.bring(xs.filter { $0.sourceRevision.source != .default() && $0.duration >= 120 }.map(turn))
        }
        return (out.values.reduce(0) { $0 + $1.count }, got)
    }
    private func turn(_ w: HKWorkout) -> Session {
        let min = w.duration / 60
        func km(_ id: HKQuantityTypeIdentifier) -> Double { ((w.statistics(for: HKQuantityType(id))?.sumQuantity()?.doubleValue(for: .meterUnit(with: .kilo)) ?? 0) * 100).rounded() / 100 }
        let t: (String, String, RunLog?)
        switch w.workoutActivityType {
        case .running: t = ("跑步", "run", RunLog(km: km(.distanceWalkingRunning), minutes: min, kind: .run))
        case .walking: t = ("走路", "longroad", RunLog(km: km(.distanceWalkingRunning), minutes: min, kind: .walk))
        case .hiking: t = ("徒步", "longroad", RunLog(km: km(.distanceWalkingRunning), minutes: min, kind: .walk))
        case .cycling: t = ("骑车", "bike", RunLog(km: km(.distanceCycling), minutes: min, kind: .bike))
        case .jumpRope: t = ("跳绳", "rope", RunLog(km: 0, minutes: min, kind: .rope))
        case .stairClimbing, .stairs, .stepTraining: t = ("爬楼", "stairs", RunLog(km: 0, minutes: min, kind: .stairs))
        case .traditionalStrengthTraining, .functionalStrengthTraining: t = ("力量训练", "barbell", nil)
        default:
            let names: [HKWorkoutActivityType: String] = [.swimming: "游泳", .basketball: "篮球", .soccer: "足球", .badminton: "羽毛球", .tableTennis: "乒乓球", .tennis: "网球", .volleyball: "排球", .yoga: "瑜伽", .pilates: "普拉提", .highIntensityIntervalTraining: "高强度间歇", .coreTraining: "核心训练", .elliptical: "椭圆机", .rowing: "划船机", .cardioDance: "跳舞", .socialDance: "跳舞", .cooldown: "整理放松", .flexibility: "拉伸", .martialArts: "武术", .boxing: "拳击", .climbing: "攀岩", .mixedCardio: "混合有氧"]
            t = (names[w.workoutActivityType] ?? "别的运动", "morning", RunLog(km: 0, minutes: min, kind: .other))
        }
        return Session(id: w.uuid, name: t.0 + ((t.2?.km ?? 0) > 0 ? " \(Engine.num(t.2!.km)) 公里" : ""), look: t.1, start: w.startDate, end: w.endDate, run: t.2, from: "手表")
    }

    // MARK: 写
    @ObservationIgnored private var sent: [String: Double] = [:]
    private func can(_ t: HKObjectType) -> Bool { hk.authorizationStatus(for: t) == .sharingAuthorized }
    private func push(_ s: Store) async -> Int {
        var out: [HKSample] = []
        let now = Date(), v = s.sum(s.todayEats), day = Store.key(now), from = Engine.cal.startOfDay(for: now)
        // 一天一条，同一个编号，改了就换掉，不会越写越多
        let rows: [(HKQuantityTypeIdentifier, HKUnit, Double)] = [(.dietaryWater, .literUnit(with: .milli), v.ml), (.dietaryEnergyConsumed, .kilocalorie(), v.k), (.dietaryProtein, .gram(), v.p), (.dietaryCarbohydrates, .gram(), v.c), (.dietaryFatTotal, .gram(), v.f), (.dietaryCaffeine, .gramUnit(with: .milli), v.caf)]
        for (id, u, x) in rows {
            let t = HKQuantityType(id), k = "\(day)-\(id.rawValue)", x = x.rounded()
            guard can(t), sent[k] != x, x > 0 || sent[k] != nil else { continue }
            sent[k] = x
            out.append(HKQuantitySample(type: t, quantity: HKQuantity(unit: u, doubleValue: x), start: from, end: now, metadata: [HKMetadataKeySyncIdentifier: "shanggang-\(k)", HKMetadataKeySyncVersion: Int(now.timeIntervalSince1970)]))
        }
        if can(HKQuantityType(.bodyMass)) { for w in s.data.weighs where Engine.days(w.at, now) <= 3 && sent["kg-\(w.id)"] == nil {
            sent["kg-\(w.id)"] = w.kg; out.append(HKQuantitySample(type: HKQuantityType(.bodyMass), quantity: HKQuantity(unit: .gramUnit(with: .kilo), doubleValue: w.kg), start: w.at, end: w.at, metadata: [HKMetadataKeySyncIdentifier: "shanggang-kg-\(w.id)", HKMetadataKeySyncVersion: 1]))
        } }
        var n = 0
        if !out.isEmpty { do { try await hk.save(out); n = out.count } catch { note("没写进去：\(error.localizedDescription)") } }
        if can(HKObjectType.workoutType()) { for x in s.data.sessions where x.from == nil && x.sent != true && Engine.days(x.end, now) <= 7 && x.end > x.start { if await workout(x) { n += 1; s.change { d in if let k = d.sessions.firstIndex(where: { $0.id == x.id }) { d.sessions[k].sent = true } } } } }
        return n
    }
    private func workout(_ x: Session) async -> Bool {
        // 手表同时也记了这一段，就不再写第二份
        let same = HKQuery.predicateForSamples(withStart: x.start, end: x.end)
        if let l = try? await HKSampleQueryDescriptor(predicates: [.workout(same)], sortDescriptors: []).result(for: hk), !l.isEmpty { return true }
        let c = HKWorkoutConfiguration()
        switch x.run?.type { case .run: c.activityType = .running; case .walk: c.activityType = .walking; case .bike: c.activityType = .cycling; case .rope: c.activityType = .jumpRope; case .stairs: c.activityType = .stairs; case .other: c.activityType = .other; case nil: c.activityType = .traditionalStrengthTraining }
        let b = HKWorkoutBuilder(healthStore: hk, configuration: c, device: .local())
        do {
            try await b.beginCollection(at: x.start)
            if let r = x.run, r.km > 0 { let t = HKQuantityType(r.type == .bike ? .distanceCycling : .distanceWalkingRunning); if can(t) { try await b.addSamples([HKQuantitySample(type: t, quantity: HKQuantity(unit: .meterUnit(with: .kilo), doubleValue: r.km), start: x.start, end: x.end)]) } }
            try await b.addMetadata([HKMetadataKeyWorkoutBrandName: x.name, HKMetadataKeyExternalUUID: x.id.uuidString])
            try await b.endCollection(at: x.end); _ = try await b.finishWorkout(); return true
        } catch { note("训练没写进去：\(error.localizedDescription)"); return false }
    }
}

struct HealthPage: View {
    @Environment(Store.self) private var store
    @State private var h = Health.shared
    @State private var open: Metric?
    var body: some View {
        let on = store.data.settings.health, n = store.clock()
        ZStack(alignment: .top) {
            Backdrop(name: "pulse", ratio: 4.0 / 3, stops: [stop(0.4, 0), stop(0.05, 0.14), stop(0.15, 0.28), stop(1, 0.5)])
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Color.clear.frame(height: 214)
                    Text(on ? "身体数据" : "接上\nApple 健康").font(.hei(42)).kerning(-0.5).lineSpacing(2)
                    Text(on ? "手机和手表记的，打开上杠就会更新。只用来和自己比，不能当看病的依据。" : "手机记的步数，手表记的心率、睡觉、跑步，都会自动进来。你在上杠记的喝水、吃的、体重和训练，也会写进「健康」。").font(.system(size: 17)).foregroundStyle(Color.soft).lineSpacing(6).padding(.top, 10)
                    if !h.say.isEmpty { Text(h.say).font(.system(size: 16)).foregroundStyle(Color.tired).lineSpacing(5).padding(.top, 14) }
                    if !on { BigButton(title: h.busy ? "正在读…" : "连上") { Task { await h.connect(store) } }.disabled(h.busy).padding(.top, 22) } else {
                        ForEach(Metric.groups, id: \.self) { g in
                            let ms = Metric.allCases.filter { $0.group == g && last($0, n) != nil }
                            if !ms.isEmpty {
                                Text(g).font(.system(size: 20, weight: .bold)).padding(.top, 28).padding(.bottom, 4)
                                ForEach(ms, id: \.self) { m in row(m, n) }
                            }
                        }
                        BigButton(title: h.busy ? "正在读…" : "现在更新一次", main: false, height: 54) { Task { await h.sync(store, days: 60) } }.disabled(h.busy).padding(.top, 26)
                        Button("不连了") { withAnimation { store.change { $0.settings.health = false } } }.font(.system(size: 16)).foregroundStyle(Color.mute).frame(maxWidth: .infinity).frame(height: 48)
                    }
                    if !h.log.isEmpty { ShareLink(item: h.log.joined(separator: "\n")) { Text("导出同步记录").font(.system(size: 16)).foregroundStyle(Color.mute).frame(maxWidth: .infinity).frame(height: 44) } }
                }.padding(.horizontal, 24).padding(.bottom, 30)
            }.scrollIndicators(.hidden).defaultScrollAnchor(arg("healthmore") ? .bottom : .top)
            HStack { BackButton(); Spacer() }.padding(.horizontal, 12)
        }.foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
    }
    // 最近一次的数，最多往前找一周
    private func last(_ m: Metric, _ n: Date) -> (v: Double, ago: Int)? { for k in 0..<7 { if let d = Engine.cal.date(byAdding: .day, value: -k, to: n), let v = store.health(m, on: d) { return (v, k) } }; return nil }
    @ViewBuilder private func row(_ m: Metric, _ n: Date) -> some View {
        if let l = last(m, n) {
            let xs = (0..<14).reversed().map { k in Engine.cal.date(byAdding: .day, value: -k, to: n).flatMap { store.health(m, on: $0) } }
            Button { withAnimation(.snappy) { open = open == m ? nil : m } } label: {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) { Text(m.name).font(.system(size: 17, weight: .medium)); if l.ago > 0 { Text(l.ago == 1 ? "昨天" : "\(l.ago) 天前").font(.system(size: 13)).foregroundStyle(Color.mute) } }
                        Spacer(minLength: 4); Spark(v: xs).frame(width: 74, height: 26)
                        HStack(alignment: .firstTextBaseline, spacing: 4) { Text(m.text(l.v)).font(.num(28)); Text(m.unit).font(.system(size: 13)).foregroundStyle(Color.mute) }.frame(minWidth: 86, alignment: .trailing).fixedSize()
                    }.frame(height: 50)
                    if open == m { Text(m.about + "小图是最近两周。").font(.system(size: 15)).foregroundStyle(Color.soft).lineSpacing(4).padding(.bottom, 10) }
                }.contentShape(Rectangle())
            }.buttonStyle(Press()).accessibilityElement(children: .combine)
        }
    }
}
struct Spark: View {
    var v: [Double?]
    var body: some View {
        GeometryReader { g in
            let x = v.compactMap { $0 }, lo = x.min() ?? 0, hi = x.max() ?? 1, n = max(1, v.count - 1)
            Path { p in var first = true; for i in v.indices { guard let y = v[i] else { continue }; let c = CGPoint(x: g.size.width * CGFloat(i) / CGFloat(n), y: g.size.height * (hi - lo < 0.0001 ? 0.5 : 1 - CGFloat((y - lo) / (hi - lo)))); if first { p.move(to: c); first = false } else { p.addLine(to: c) } } }.stroke(Color.mute, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
        }.accessibilityHidden(true)
    }
}
