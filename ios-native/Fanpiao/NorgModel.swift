import SwiftUI
import QuartzCore
import Observation

/// 启动参数（云端 Mac 截图用）
enum LaunchArgs {
    static let all = ProcessInfo.processInfo.arguments
    static func has(_ k: String) -> Bool { all.contains(k) }
    static func value(_ k: String) -> String? {
        guard let i = all.firstIndex(of: k), i + 1 < all.count else { return nil }
        return all[i + 1]
    }
}

/// 开场动画和当前标签页
@MainActor
@Observable
final class UIState {
    /// 0 = 今天，1 = 排餐，3 = 我的（4.5.1 起「此刻」不再是标签，变成打开 App 先看的场景页）
    var tab: Int = { let t = Int(LaunchArgs.value("-fpTab") ?? "") ?? 0; return t == 4 ? 0 : t }()
    /// 5.2：「记一笔」弹出来记哪一顿（nil = 没弹）
    var record: SlotPick? = nil
    /// 5.2 截图用：一打开就看某一顿的详细
    var mealDetail: SlotPick? = nil
    /// 5.3 录屏用：打开时的准备（示例数据、算好今天）都做完了，演示动作等它再开始
    var ready = false
    /// 5.4 桌面小组件上点了「吃了」：打开 App 以后首页把这一顿记上（和点卡片上的「吃了」一样的动画）
    var eatRequest: String? = nil

    // MARK: 4.5.1 场景页（打开 App 先看它；选完、做完，它就缩进底栏的玻璃浮窗，露出主页面）
    /// 场景页在不在
    var gateOn = UIState.gateAtLaunch
    /// 0 = 铺满屏幕，1 = 缩成底栏玻璃浮窗（中间的值就是变形到一半）
    var gateP: Double = 0
    /// 底栏玻璃浮窗在屏幕上的位置（收进去 / 长出来的那一头）
    var gateRect: CGRect? = nil
    /// 变形的时候先藏住系统浮窗，落稳了再交还（看不出换了一个）
    var gateHideAcc = false
    /// 刚打开 App：场景页从模糊里浮出来（0 → 1）
    var gateIntro: Double = UIState.gateAtLaunch ? 0 : 1
    /// 什么时候切到后台的：离开超过 30 分钟再回来，再看一次场景页
    @ObservationIgnored var leftAt: Date? = nil
    @ObservationIgnored private var gateGen = 0
    /// 场景页里的按钮不一定拿得到 UIState，用这个找到它
    static weak var current: UIState?

    init() { UIState.current = self }

    /// 截图时用 -fpTab 0/1/3 直接看主页面；-fpTab 4 或者不写就和真的打开一样，先看场景页
    static var gateAtLaunch: Bool {
        if LaunchArgs.has("-fpNoGate") { return false }
        if let t = LaunchArgs.value("-fpTab") { return t == "4" }
        // 刚离开不到 30 分钟、离开时场景页已经处理完：系统把 App 关掉了再打开，也不再挡一次
        let d = UserDefaults.standard
        let left = d.double(forKey: "fp.leftAt")
        if left > 0, Date().timeIntervalSince1970 - left < 1800, !d.bool(forKey: "fp.gateWasOn") { return false }
        return true
    }

    /// 切到后台时记一下：什么时候走的、场景页那时还开着没有
    func noteLeaving() {
        leftAt = Date()
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: "fp.leftAt")
        UserDefaults.standard.set(gateOn, forKey: "fp.gateWasOn")
    }

    /// 选完 / 做完 / 先跳过：场景页缩成底栏的玻璃浮窗
    func gateFinish(after ms: Int = 0) {
        guard gateOn else { return }
        gateGen += 1
        let gen = gateGen
        Task { @MainActor in
            if ms > 0 { try? await Task.sleep(for: .milliseconds(ms)) }
            guard gen == self.gateGen, self.gateOn, self.gateP < 0.01 else { return }
            // 系统设置里开了「减弱动态效果」：不做变形，直接淡出
            if UIAccessibility.isReduceMotionEnabled {
                withAnimation(.easeOut(duration: 0.25)) { self.gateOn = false }
                return
            }
            let r = AccessoryAnchor.frame()
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) {
                self.gateRect = r
                self.gateHideAcc = r != nil
            }
            withAnimation(.spring(response: 0.62, dampingFraction: 0.84)) { self.gateP = 1 }
            try? await Task.sleep(for: .milliseconds(660))
            guard gen == self.gateGen else { return }
            withTransaction(t) { self.gateHideAcc = false }
            try? await Task.sleep(for: .milliseconds(380))
            guard gen == self.gateGen else { return }
            withAnimation(.easeOut(duration: 0.16)) { self.gateOn = false }
        }
    }

    /// 点底栏玻璃浮窗 / 离开很久回来：场景页从浮窗里长出来，铺满屏幕
    func gateShow() {
        guard !gateOn else { return }
        if UIAccessibility.isReduceMotionEnabled {
            gateGen += 1
            gateP = 0
            gateIntro = 1
            withAnimation(.easeOut(duration: 0.25)) { gateOn = true }
            return
        }
        gateGen += 1
        let gen = gateGen
        let r = AccessoryAnchor.frame()
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) {
            gateRect = r
            gateP = 1
            gateIntro = 1
            gateHideAcc = r != nil
            gateOn = true
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(20))
            guard gen == self.gateGen else { return }
            withAnimation(.spring(response: 0.6, dampingFraction: 0.82)) { self.gateP = 0 }
            try? await Task.sleep(for: .milliseconds(700))
            guard gen == self.gateGen else { return }
            // 场景页已经铺满、盖住了底栏：系统浮窗可以放回来（下次收进去时要量它的位置）
            withTransaction(t) { self.gateHideAcc = false }
        }
    }

    /// 打开 App：开场标志淡掉以后，场景页从模糊里浮出来
    func gateEnter(delay ms: Int) {
        guard gateOn, gateIntro < 1 else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(ms))
            withAnimation(.spring(response: 0.95, dampingFraction: 0.88)) { self.gateIntro = 1 }
        }
    }
    var bootShow = !LaunchArgs.has("-fpNoSplash")
    var splashOpacity: Double = LaunchArgs.has("-fpNoSplash") ? 0 : 1
    var pageOpacity: Double = LaunchArgs.has("-fpNoSplash") ? 1 : 0
    var heroRise: CGFloat = LaunchArgs.has("-fpNoSplash") ? 0 : 226

    /// 和预览一样：开场标志 0.3 秒后 0.3 秒淡出；首页 0.3 秒后 0.2 秒淡入；人物 0.42 秒后 0.9 秒升上来；1.5 秒后拿掉开场
    func playBoot() {
        Task { @MainActor in
            bootShow = true
            splashOpacity = 1
            pageOpacity = 0
            heroRise = 226
            try? await Task.sleep(for: .milliseconds(40))
            withAnimation(.linear(duration: 0.3).delay(0.3)) { splashOpacity = 0 }
            withAnimation(.easeOut(duration: 0.2).delay(0.3)) { pageOpacity = 1 }
            withAnimation(.timingCurve(0.14, 0.7, 0.1, 1, duration: 0.9).delay(0.42)) { heroRise = 0 }
            try? await Task.sleep(for: .milliseconds(1500))
            bootShow = false
        }
    }

    func skipBoot() {
        bootShow = false
        splashOpacity = 0
        pageOpacity = 1
        heroRise = 0
    }

    func replayBoot() {
        tab = 0
        playBoot()
    }
}

/// 屏幕刷新时回调（CADisplayLink 要一个 NSObject 当 target）
@MainActor
final class LinkProxy: NSObject {
    let fire: @MainActor () -> Void
    init(_ fire: @escaping @MainActor () -> Void) { self.fire = fire }
    @objc func step() { fire() }
}

/// 今日卡片的动画状态。和预览里的逐帧动画引擎一样：按录屏量出来的关键点插值。
@MainActor
@Observable
final class TodayMotion {
    enum Mode { case train, diet }

    var mode: Mode = (LaunchArgs.value("-fpMode") == "diet" || LaunchArgs.value("-fpShow") == "diet") ? .diet : .train
    /// 正在播的动画：diet / train / open / close
    var anim: String? = nil
    var at: Double = 0
    /// 安排三餐整页开着
    var sheet = LaunchArgs.value("-fpShow") == "sheet"
    /// 饮食整页开着
    var dsheet = LaunchArgs.value("-fpShow") == "diet"

    // 4.4.3：整页里往上滑时，上面那一大块（大标题、说明、星期条）跟着收起，列表占满屏幕
    /// 列表往上滑了多少（设计点）
    var sheetScroll: Double = 0
    /// 往下滑时底部大按钮缩成一个小圆，往回滑再展开（学 Apple Music 的底栏）
    var ctaMini = false
    /// 关整页前先让列表滚回顶上
    var scrollTopTick = 0
    /// 大标题收进顶栏的进度：0 = 原样，1 = 收好
    var collapse: Double { sheet ? min(1, max(0, sheetScroll / 120)) : 0 }

    // 4.5.0（31）：整页开着时，系统浮窗藏起来，换成整页上面的玻璃条（见 MealPill.swift）
    /// 系统浮窗先藏着（免得和整页底部的红色大按钮叠在一起）
    var accOff = TodayMotion.startsOpen
    /// 自己画的那条玻璃条在不在
    var pillOn = TodayMotion.startsOpen
    /// 停在哪个整页：sheet = 安排三餐；diet = 饮食
    var pillKind = LaunchArgs.value("-fpShow") == "diet" ? "diet" : "sheet"
    /// 0 = 在底栏浮窗原来的位置，1 = 停在整页上（中间的值就是飞在半路）
    var fly: Double = TodayMotion.startsOpen ? 1 : 0
    /// 打开整页那一刻量到的底栏浮窗位置（窗口坐标，点）
    var accRect: CGRect? = nil
    /// 落稳时轻轻震一下
    var pillLand = 0
    /// 点玻璃条：列表滚到那一顿
    var jumpSlot = ""
    var jumpTick = 0
    /// 录屏演示用：让整页列表滚到某个位置
    var scrollToY: Double = 0
    var scrollDur: Double = 1
    var scrollYTick = 0
    @ObservationIgnored private var pillGen = 0
    private static var startsOpen: Bool { ["sheet", "diet"].contains(LaunchArgs.value("-fpShow") ?? "") }

    @ObservationIgnored private var link: CADisplayLink?
    @ObservationIgnored private var proxy: LinkProxy?
    @ObservationIgnored private var stepFn: ((Double) -> Bool)?
    @ObservationIgnored private var t0: CFTimeInterval = 0
    @ObservationIgnored private var drag: DragInfo?

    private struct DragInfo {
        var on = false
        var kind = "diet"
        var p: Double = 0
    }

    var running: Bool { stepFn != nil }

    // MARK: 动画引擎

    private func run(_ f: @escaping (Double) -> Bool) {
        stepFn = f
        // 时钟从第一帧真正画出来时才开始走：整页第一帧比较重，不这样的话动画会直接跳过开头那一段
        t0 = 0
        if link == nil {
            let p = LinkProxy { [weak self] in self?.tick() }
            let l = CADisplayLink(target: p, selector: #selector(LinkProxy.step))
            l.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
            l.add(to: .main, forMode: .common)
            link = l
            proxy = p
        }
    }

    /// 录屏看细节用：-fpSlow 2.5 让整页动画和玻璃条都慢 2.5 倍
    static let slow = max(1, Double(LaunchArgs.value("-fpSlow") ?? "") ?? 1)

    private func tick() {
        guard let f = stepFn else { stopLink(); return }
        if t0 == 0 { t0 = CACurrentMediaTime() }
        let el = (CACurrentMediaTime() - t0) / Self.slow
        if !f(el) {
            stepFn = nil
            stopLink()
        }
    }

    private func stopLink() {
        link?.invalidate()
        link = nil
        proxy = nil
    }

    /// 整页打开 / 收起（时长和预览一样）
    func startAnim(_ kind: String) {
        guard stepFn == nil else { return }
        let durs: [String: Double] = ["open": 0.45, "close": 0.63, "dopen": 0.47, "dclose": 0.62]
        let dur = durs[kind] ?? 0.5
        anim = kind
        at = 0
        // 玻璃条和整页用同一个时钟：卡顿时一起慢，不会一个先到一个后到
        let pillUp = kind == "open" || kind == "dopen"
        let pillDown = (kind == "close" || kind == "dclose") && pillOn
        if pillUp { pillOpen(kind == "open" ? "sheet" : "diet") }
        if pillDown { pillGen += 1 }
        var landed = false
        var cardDone = false
        // 往上飞的弹簧比整页动画多 0.2 秒才完全停稳：整页先收尾，玻璃条接着轻轻弹两下停好
        let total = pillUp ? max(dur, 0.66) : dur
        run { [weak self] el in
            guard let self else { return false }
            if !cardDone {
                if el >= dur {
                    cardDone = true
                    self.anim = nil
                    self.at = 0
                    if kind == "open" { self.sheet = true }
                    if kind == "close" { self.sheet = false }
                    if kind == "dopen" { self.dsheet = true }
                    if kind == "dclose" { self.dsheet = false }
                    if pillDown {
                        self.fly = 0
                        self.pillHandBack()
                    }
                } else {
                    self.at = el
                    if pillDown {
                        // 往下飞：不弹，稳稳落回底栏
                        self.fly = 1 - Self.spring(el, z: 0.9, w: 12)
                    }
                }
            }
            if pillUp {
                // 往上飞：带一点弹（冲过头约 3% 再回来）
                self.fly = el >= total ? 1 : Self.spring(el, z: 0.76, w: 13.5)
                if !landed && self.fly > 0.985 {
                    landed = true
                    self.pillLand += 1
                }
            }
            return el < total
        }
    }

    /// 录屏里慢是手指在拖；只借用它的轨迹形状，进度 p 0→1 对应整条轨迹（跳过手指停顿那段）
    func dragToTime(_ kind: String, _ p: Double) -> Double {
        if kind == "diet" {
            return p < 0.35 ? p / 0.35 * 0.283 : 0.433 + (p - 0.35) / 0.65 * (1.15 - 0.433)
        }
        return p < 0.35 ? p / 0.35 * 0.35 : 0.35 + (p - 0.35) / 0.65 * (1.15 - 0.35)
    }

    /// 点击或松手后自动播完：0.42 秒，快起慢停
    func runSwitch(_ kind: String, _ p0: Double, _ toEnd: Bool) {
        guard stepFn == nil else { return }
        let target: Double = toEnd ? 1 : 0
        let dur = max(0.12, 0.42 * abs(target - p0))
        anim = kind
        at = dragToTime(kind, p0)
        run { [weak self] el in
            guard let self else { return false }
            let x = min(1, el / dur)
            let e = 1 - pow(1 - x, 3)
            let p = p0 + (target - p0) * e
            if x >= 1 {
                self.anim = nil
                self.at = 0
                if toEnd { self.mode = kind == "diet" ? .diet : .train }
                return false
            }
            self.at = self.dragToTime(kind, p)
            return true
        }
    }

    // MARK: 按钮

    func showTrain() { if mode != .train && stepFn == nil { runSwitch("train", 0, true) } }
    func showDiet() { if mode != .diet && stepFn == nil && !sheet { runSwitch("diet", 0, true) } }
    func openSheet() { if mode == .train && !sheet && stepFn == nil { startAnim("open") } }
    func closeSheet() {
        guard sheet && stepFn == nil else { return }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) { ctaMini = false }
        // 列表滑下去了：先滚回顶上（大标题跟着展开），再播关整页的动画
        if sheetScroll > 2 {
            scrollTopTick += 1
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(340))
                if self.sheet && self.stepFn == nil { self.startAnim("close") }
            }
        } else {
            startAnim("close")
        }
    }
    func closeDiet() { if dsheet && stepFn == nil { startAnim("dclose") } }
    func tapCard() {
        guard !sheet, !dsheet, stepFn == nil else { return }
        startAnim(mode == .train ? "open" : "dopen")
    }

    // MARK: 整页上的玻璃条：起飞、降落

    /// 打开整页：替身先一帧不差地盖住系统浮窗，系统浮窗同时藏起来；接着跟整页同一个时钟往上飞（startAnim 里每帧算 fly）
    private func pillOpen(_ kind: String) {
        pillGen += 1
        let r = AccessoryAnchor.frame()
        if LaunchArgs.has("-fpProbe") || LaunchArgs.has("-fpPillDemo") {
            NSLog("FPPROBE open %@", r.map { NSCoder.string(for: $0) } ?? "nil")
            AccessoryAnchor.dump()
        }
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) {
            accRect = r ?? accRect
            pillKind = kind
            fly = 0
            pillOn = true
            accOff = true
        }
    }

    /// 整页收完、玻璃条已经落回底栏：再把系统浮窗放出来（正好在替身底下，底栏也跟着回来），替身再淡掉
    private func pillHandBack() {
        pillGen += 1
        let gen = pillGen
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(Int(60 * Self.slow)))
            guard gen == self.pillGen else { return }
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) { self.accOff = false }
            try? await Task.sleep(for: .milliseconds(Int(450 * Self.slow)))
            guard gen == self.pillGen else { return }
            withAnimation(.easeOut(duration: 0.16)) { self.pillOn = false }
        }
    }

    /// 弹簧的位移曲线（0 → 1）：z = 阻尼比（越小越弹），w = 角频率（越大越快）
    static func spring(_ t: Double, z: Double, w: Double) -> Double {
        guard t > 0 else { return 0 }
        let r = sqrt(1 - z * z)
        let wd = w * r
        return 1 - exp(-z * w * t) * (cos(wd * t) + z / r * sin(wd * t))
    }

    /// 点整页上的玻璃条：列表滚到那一顿
    func jump(_ slot: String) {
        jumpSlot = slot
        jumpTick += 1
    }

    func scrollList(_ y: Double, _ dur: Double) {
        scrollToY = y
        scrollDur = dur
        scrollYTick += 1
    }

    /// 云端录屏用：整页打开（玻璃条飞上去）→ 往上滑（收进顶栏、红按钮缩成圆）→ 滑回来 → 收起（飞回底栏）→ 饮食整页也来一遍
    func pillDemo() async {
        try? await Task.sleep(for: .milliseconds(1600))
        if Self.slow > 1 {
            // 慢动作版只看起飞和降落
            openSheet()
            try? await Task.sleep(for: .milliseconds(Int(1900 * Self.slow)))
            closeSheet()
            return
        }
        openSheet()
        try? await Task.sleep(for: .milliseconds(1900))
        scrollList(330, 1.4)
        try? await Task.sleep(for: .milliseconds(2400))
        scrollList(0, 1.1)
        try? await Task.sleep(for: .milliseconds(1700))
        closeSheet()
        try? await Task.sleep(for: .milliseconds(2300))
        runSwitch("diet", 0, true)
        try? await Task.sleep(for: .milliseconds(1300))
        startAnim("dopen")
        try? await Task.sleep(for: .milliseconds(2300))
        startAnim("dclose")
    }

    // MARK: 卡片左右滑：动画跟手，松手后接着播完或退回

    func cardDrag(dx: Double, dy: Double) {
        if sheet || dsheet { return }
        if drag == nil {
            if stepFn != nil { return }
            drag = DragInfo()
        }
        guard var g = drag else { return }
        if !g.on {
            if abs(dx) < 8 || abs(dx) < abs(dy) { return }
            g.kind = mode == .train ? "diet" : "train"
            g.on = true
        }
        let dir: Double = g.kind == "diet" ? -1 : 1
        g.p = cl(dx * dir / 300, 0, 1)
        drag = g
        anim = g.kind
        at = dragToTime(g.kind, g.p)
    }

    func cardDragEnd(vx: Double) {
        guard let g = drag else { return }
        drag = nil
        guard g.on else { return }
        let dir: Double = g.kind == "diet" ? -1 : 1
        let fling = vx * dir > 0.35
        anim = nil
        runSwitch(g.kind, g.p, g.p > 0.3 || (fling && g.p > 0.03))
    }

    /// 云端录屏用：自己把几个动画播一遍
    func autoplay() async {
        try? await Task.sleep(for: .milliseconds(1200))
        runSwitch("diet", 0, true)
        try? await Task.sleep(for: .milliseconds(1200))
        startAnim("dopen")
        try? await Task.sleep(for: .milliseconds(1500))
        startAnim("dclose")
        try? await Task.sleep(for: .milliseconds(1300))
        runSwitch("train", 0, true)
        try? await Task.sleep(for: .milliseconds(1400))
        startAnim("open")
        try? await Task.sleep(for: .milliseconds(1600))
        startAnim("close")
    }
}
