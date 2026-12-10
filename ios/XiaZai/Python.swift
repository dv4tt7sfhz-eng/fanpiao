import Foundation
import JavaScriptCore

/// 内嵌 Python（解析核心 = 电脑版 / 安卓版同一套 yt-dlp 代码）
enum Py {
    private static let queue = DispatchQueue(label: "xz.python", qos: .userInitiated, attributes: .concurrent)

    /// 启动 Python，成功返回 nil，失败返回原因
    static func start() async -> String? {
        await withCheckedContinuation { cont in
            queue.async {
                py_set_js { code in
                    strdup(JSRunner.run(String(cString: code)))
                }
                let res = Bundle.main.resourcePath ?? ""
                var err: UnsafeMutablePointer<CChar>? = nil
                let rc = py_start(res, &err)
                var msg: String? = nil
                if rc != 0 {
                    msg = err.map { String(cString: $0) } ?? "Python 启动失败（\(rc)）"
                }
                py_free(err)
                if msg == nil {
                    let fm = FileManager.default
                    let support = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("core")
                    let cache = fm.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("core")
                    try? fm.createDirectory(at: support, withIntermediateDirectories: true)
                    try? fm.createDirectory(at: cache, withIntermediateDirectories: true)
                    let r = callSync("init", ["files_dir": support.path, "cache_dir": cache.path,
                                              "ca_file": res + "/app_packages/certifi/cacert.pem"])
                    if (r["ok"] as? Bool) != true {
                        msg = (r["error"] as? String) ?? "解析核心启动失败"
                        if let t = r["trace"] as? String { print(t) }
                    }
                }
                cont.resume(returning: msg)
            }
        }
    }

    static func callSync(_ name: String, _ args: [String: Any] = [:]) -> [String: Any] {
        let any = callAnySync(name, args)
        if let d = any as? [String: Any] { return d }
        return ["error": "返回格式不对"]
    }

    static func callAnySync(_ name: String, _ args: [String: Any] = [:]) -> Any? {
        let data = (try? JSONSerialization.data(withJSONObject: args)) ?? Data("{}".utf8)
        let json = String(decoding: data, as: UTF8.self)
        guard let out = py_call(name, json) else { return nil }
        defer { py_free(out) }
        let s = String(cString: out)
        return try? JSONSerialization.jsonObject(with: Data(s.utf8))
    }

    static func call(_ name: String, _ args: [String: Any] = [:]) async -> [String: Any] {
        await withCheckedContinuation { cont in
            queue.async { cont.resume(returning: callSync(name, args)) }
        }
    }

    static func callAny(_ name: String, _ args: [String: Any] = [:]) async -> Any? {
        await withCheckedContinuation { cont in
            queue.async { cont.resume(returning: callAnySync(name, args)) }
        }
    }
}

/// YouTube 的 JS 验证：用 iPhone 自带的 JavaScriptCore 跑（安卓版用的是 WebView 的 V8）
enum JSRunner {
    static func run(_ code: String) -> String {
        final class Box: @unchecked Sendable { var out = "__JSERR__:JS 超时" }
        let box = Box()
        let sem = DispatchSemaphore(value: 0)
        // 解析 YouTube 播放器脚本递归很深：单独开一个栈大的线程
        let t = Thread {
            autoreleasepool {
                let ctx = JSContext()!
                var err: String? = nil
                ctx.exceptionHandler = { _, ex in err = ex?.toString() ?? "JS 出错" }
                let v = ctx.evaluateScript(code)
                if let err { box.out = "__JSERR__:" + err } else { box.out = v?.toString() ?? "" }
            }
            sem.signal()
        }
        t.stackSize = 32 << 20
        t.qualityOfService = .userInitiated
        t.start()
        if sem.wait(timeout: .now() + 120) == .timedOut { return "__JSERR__:JS 超时" }
        return box.out
    }
}
