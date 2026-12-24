import AppIntents

/// 快捷指令里能选的 App
enum ScrollApp: String, AppEnum {
  case douyin, kuaishou, xhs, bili, weibo, zhihu, channels, tieba, toutiao, tencentvideo, iqiyi, youtube, x, instagram, tiktok, wzry, hpjy, other
  static let typeDisplayRepresentation: TypeDisplayRepresentation = "刷的 App"
  static let caseDisplayRepresentations: [ScrollApp: DisplayRepresentation] = [
    .douyin: "抖音", .kuaishou: "快手", .xhs: "小红书", .bili: "哔哩哔哩", .weibo: "微博", .zhihu: "知乎", .channels: "微信", .tieba: "百度贴吧", .toutiao: "今日头条",
    .tencentvideo: "腾讯视频", .iqiyi: "爱奇艺", .youtube: "YouTube", .x: "X（推特）", .instagram: "Instagram", .tiktok: "TikTok", .wzry: "王者荣耀", .hpjy: "和平精英", .other: "别的 App",
  ]
  var label: String { self == .other ? "" : (Catalog.app(rawValue)?.label ?? "") }
}

/// 放在「打开抖音时」的自动化里。该停一下时把本我叫到前面，不该停时什么都不做，所以不会来回打转。
struct PauseIntent: AppIntent {
  static let title: LocalizedStringResource = "先呼一口气"
  static let description = IntentDescription("点开刷的 App 时，先走一条新路。结果是「是」表示该停一下。")
  static let openAppWhenRun = false

  @available(iOS 26.0, *)
  static var supportedModes: IntentModes { [.background, .foreground(.dynamic)] }

  @Parameter(title: "App", default: .douyin) var app: ScrollApp

  static var parameterSummary: some ParameterSummary { Summary("打开\(\.$app)时，先呼一口气") }

  @MainActor
  func perform() async throws -> some IntentResult & ReturnsValue<Bool> {
    let stop = RoadStore.me.reach(app.rawValue, app.label)
    if stop, #available(iOS 26.0, *), systemContext.currentMode.canContinueInForeground {
      try? await continueInForeground(alwaysConfirm: false)
      RoadPresenter.check()
    }
    return .result(value: stop)
  }
}

enum RoadChoice: String, AppEnum {
  case tired, bored, avoid
  static let typeDisplayRepresentation: TypeDisplayRepresentation = "哪条路"
  static let caseDisplayRepresentations: [RoadChoice: DisplayRepresentation] = [.tired: "累", .bored: "无聊", .avoid: "躲事"]
}

/// 自己来走一条路：可以放到桌面、操作按钮，或者对 Siri 说
struct RoadIntent: AppIntent {
  static let title: LocalizedStringResource = "走一条新路"
  static let description = IntentDescription("累了听雨，无聊读 1 页，躲事只写 2 分钟。")
  static let openAppWhenRun = true
  @Parameter(title: "哪条路", default: .tired) var road: RoadChoice
  @MainActor
  func perform() async throws -> some IntentResult {
    RoadStore.me.pending = RoadStore.Reach(mode: "self", road: road.rawValue, app: "", label: "")
    RoadPresenter.check()
    return .result()
  }
}

struct BenwoShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(intent: RoadIntent(), phrases: ["用\(.applicationName)走一条新路", "\(.applicationName)我累了"], shortTitle: "走一条新路", systemImageName: "wind")
  }
}
