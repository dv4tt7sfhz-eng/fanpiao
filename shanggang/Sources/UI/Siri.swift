import AppIntents
import SwiftUI

// 对 Siri 说一句，或者放进「快捷指令」
struct SipIntent: AppIntent {
    static let title: LocalizedStringResource = "喝一杯水"
    static let description = IntentDescription("在上杠里记一杯水。")
    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let s = Store.shared else { return .result(dialog: "先打开一次上杠") }
        s.drink(s.data.goals.cup); let v = Int(s.sum(s.todayEats).ml)
        return .result(dialog: "记好了，今天喝了 \(v) 毫升")
    }
}
struct AteIntent: AppIntent {
    static let title: LocalizedStringResource = "记吃了什么"
    static let description = IntentDescription("说一句吃了什么，记进今天。")
    @Parameter(title: "吃了什么", requestValueDialog: "吃了什么？") var words: String
    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let s = Store.shared else { return .result(dialog: "先打开一次上杠") }
        Foods.shared.load(); let r = Eat.hear(words, Foods.shared.list(s)); guard !r.found.isEmpty else { return .result(dialog: "没听懂，打开上杠再说一次") }
        let x = r.found.map { Eat.make($0.food, $0.n, at: s.clock(), meal: $0.meal) }; s.eat(x)
        return .result(dialog: "记了\(x.map(\.name).joined(separator: "、"))，一共 \(Int(x.reduce(0) { $0 + $1.k })) 千卡")
    }
}
struct WeighIntent: AppIntent {
    static let title: LocalizedStringResource = "记体重"
    @Parameter(title: "多少公斤", requestValueDialog: "多少公斤？") var kg: Double
    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let s = Store.shared, kg >= 25, kg <= 250 else { return .result(dialog: "这个数不对，再说一次") }
        s.weigh((kg * 10).rounded() / 10); return .result(dialog: "记好了，\(Engine.num(kg)) 公斤")
    }
}
struct WhatIntent: AppIntent {
    static let title: LocalizedStringResource = "今天练什么"
    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let s = Store.shared else { return .result(dialog: "先打开一次上杠") }
        let x = s.snap; if let d = x.done { return .result(dialog: "今天练完了：\(d)") }
        return .result(dialog: "\(x.days.first.map { $0.rest ? "今天休息" : "今天练\($0.name)，\($0.line)" } ?? "还没安排")")
    }
}
struct GoIntent: AppIntent {
    static let title: LocalizedStringResource = "开始训练"
    static let openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult {
        if let s = Store.shared, s.active == nil, case .t(let t)? = s.todayPlan { s.start(t) }
        Nav.shared?.path = []; Nav.shared?.tab = .today; if Store.shared?.active != nil { Nav.shared?.training = true }
        return .result()
    }
}
struct ShanggangShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: SipIntent(), phrases: ["\(.applicationName)记一杯水", "用\(.applicationName)喝一杯水"], shortTitle: "喝一杯水", systemImageName: "drop.fill")
        AppShortcut(intent: AteIntent(), phrases: ["\(.applicationName)记一下吃的", "用\(.applicationName)记吃了什么"], shortTitle: "记吃了什么", systemImageName: "fork.knife")
        AppShortcut(intent: WeighIntent(), phrases: ["\(.applicationName)记体重"], shortTitle: "记体重", systemImageName: "scalemass.fill")
        AppShortcut(intent: WhatIntent(), phrases: ["\(.applicationName)今天练什么"], shortTitle: "今天练什么", systemImageName: "calendar")
        AppShortcut(intent: GoIntent(), phrases: ["\(.applicationName)开始训练"], shortTitle: "开始训练", systemImageName: "dumbbell.fill")
    }
}
