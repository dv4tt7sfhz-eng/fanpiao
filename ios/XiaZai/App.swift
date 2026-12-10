import SwiftUI

@main
struct XiaZaiApp: App {
    @State private var store = Store()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
                .task {
                    let args = ProcessInfo.processInfo.arguments
                    if args.contains("-xzDemo") { store.loadDemo() }
                    await store.boot()
                    // 截图测试：-xzURL <链接> 启动后自动解析
                    if let i = args.firstIndex(of: "-xzURL"), i + 1 < args.count {
                        await store.parse(args[i + 1])
                        // -xzAutoDL：再自动下载最小的视频选项（测试下载 + 合并 + 存相册）
                        if args.contains("-xzAutoDL"), let v = store.outcome?.videos.first {
                            let vids = v.options.filter { $0.kind == "video" }
                            if let o = vids.min(by: { ($0.size > 0 ? $0.size : .max) < ($1.size > 0 ? $1.size : .max) }) ?? v.options.first {
                                store.download(v, o)
                            }
                        }
                    }
                }
                // 快捷指令 / 其他 App：xiazaiqi://dl?url=<链接>
                .onOpenURL { url in
                    guard url.scheme == "xiazaiqi",
                          let q = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?
                            .first(where: { $0.name == "url" || $0.name == "text" })?.value else { return }
                    Task { await store.parse(q) }
                }
        }
        .onChange(of: phase) { _, p in
            if p == .active { store.checkClipboard() }
        }
    }
}
