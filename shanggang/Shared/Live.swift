import Foundation
#if os(iOS)
import ActivityKit
import AppIntents

// 灵动岛和锁屏上的按钮：点了在 App 进程里做
@MainActor enum LiveHook { static var run: ((Int) async -> Void)? }
struct RestIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "调整组间休息"
    static let isDiscoverable = false
    @Parameter(title: "秒") var delta: Int          // 0 是不歇了
    init() {}
    init(_ d: Int) { delta = d }
    @MainActor func perform() async throws -> some IntentResult { await LiveHook.run?(delta); return .result() }
}

// 锁屏和灵动岛：歇多久、第几组、跑了多久
struct LiftAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var title: String
        var sub: String
        var from: Date?            // 倒计时：从什么时候到什么时候
        var until: Date?
        var since: Date?           // 正着数：从什么时候开始
        var big: String?           // 不走字的时候写这个
        var next: String?          // 歇着：下一组多少公斤 × 多少次（锁屏用）
        var name: String?          // 哪个动作
        var look: String?          // 动作照片
        var done: Int?             // 做完几组、一共几组
        var sets: Int?
        var style: Int?            // 锁屏用哪一套样子
        var light: Bool?           // 手机现在是浅色。锁屏上那张卡自己分不出来，要 App 告诉它
    }
    var name: String
}
#endif
