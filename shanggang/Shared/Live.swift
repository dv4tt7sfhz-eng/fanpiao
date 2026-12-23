import Foundation
#if os(iOS)
import ActivityKit

// 锁屏和灵动岛：歇多久、第几组、跑了多久
struct LiftAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var title: String
        var sub: String
        var from: Date?            // 倒计时：从什么时候到什么时候
        var until: Date?
        var since: Date?           // 正着数：从什么时候开始
        var big: String?           // 不走字的时候写这个
    }
    var name: String
}
#endif
