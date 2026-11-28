import AppIntents
import SwiftUI

// 4.9 Siri、快捷指令、操作按钮：不用打开 App 就能问「今天还能吃多少」；也能一句话打开「此刻」。
// 问的时候直接用 App 里同一个排餐引擎现算，不是旧缓存。

struct TodayLeftIntent: AppIntent {
    static var title: LocalizedStringResource = "今天还能吃多少"
    static var description = IntentDescription("看看今天还差多少热量、蛋白，还能花多少钱。")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let s = try? String(contentsOf: AppModel.stateFile, encoding: .utf8), !s.isEmpty,
              let r = try? Engine.shared.callSync("home", [.raw(s), .str(AppModel.today)], as: StateAndHome.self) else {
            return .result(dialog: "先打开饭票填一下身体资料，饭票才能帮你算。")
        }
        return .result(dialog: IntentDialog(stringLiteral: Self.say(r.v)))
    }

    @MainActor static func say(_ h: HomeVM) -> String {
        if h.meals.allSatisfy({ $0.items.isEmpty }) { return "今天还没排饭，打开饭票选一下今天怎么吃吧。" }
        let kLeft = max(0, h.kcalCap - h.eaten.kcal)
        let pLeft = max(0, h.T.protein - h.eaten.p)
        let next = PillText.next(model: h)
        var out: [String] = []
        if h.nonum {
            out.append(pLeft > 8 ? "今天蛋白还差一些。" : "今天蛋白差不多够了。")
        } else {
            out.append("今天还能吃约 \(Fmt.n(kLeft)) 千卡，蛋白还差 \(Fmt.n(pLeft)) 克。")
            if h.eaten.kcal > h.kcalCap { out[0] = "今天热量已经超了 \(Fmt.n(h.eaten.kcal - h.kcalCap)) 千卡，后面清淡一点就好。" }
        }
        if let n = next {
            out.append("下一顿是\(n.name)：\(n.items.filter { !$0.done }.map(\.n).prefix(3).joined(separator: "、"))。")
        } else {
            out.append("今天排的都吃完了，辛苦啦。")
        }
        return out.joined(separator: "")
    }
}

struct OpenNowIntent: AppIntent {
    static var title: LocalizedStringResource = "这顿吃什么"
    static var description = IntentDescription("打开饭票，直接看「此刻」该做什么。")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        if UIMode.legacy { UIState.current?.gateShow() } else { UIState.current?.tab = 0 }
        return .result()
    }
}

struct FanpiaoShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: TodayLeftIntent(),
                    phrases: ["\(.applicationName)今天还能吃多少", "问\(.applicationName)今天还差多少蛋白"],
                    shortTitle: "今天还能吃多少",
                    systemImageName: "fork.knife")
        AppShortcut(intent: OpenNowIntent(),
                    phrases: ["\(.applicationName)这顿吃什么", "打开\(.applicationName)此刻"],
                    shortTitle: "这顿吃什么",
                    systemImageName: "sparkles")
    }
}

extension PillText {
    /// 不靠 AppModel 的版本（快捷指令里用）
    static func next(model h: HomeVM) -> Meal? {
        let order = ["b", "l", "d", "s"]
        let start = order.firstIndex(of: Route.guessSlot()) ?? 0
        let rotated = Array(order[start...]) + Array(order[..<start])
        for s in rotated {
            if let meal = h.meals.first(where: { $0.slot == s }), !meal.skip, meal.items.contains(where: { !$0.done }) { return meal }
        }
        return nil
    }
}
