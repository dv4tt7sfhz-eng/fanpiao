import SwiftUI
import SceneKit

// MARK: - 6.0 金黄 3D 标志动画（照着 Msats「教练」页做的）
//
// 用户发了 Msats 的录屏：点进「教练」时，镜头一开始贴在标志上（整屏都是黄色、带动态模糊），
// 然后一边转一边往后拉，露出一个金黄色的立体标志，停在页面顶上，下面的玻璃卡片透出后面的黄色。
// 用户要：打开软件做一个一样的动画，字母是 fanpiao；不同功能各做一个这样的黄色立体动画。
// 做法：SceneKit 里一个「C 形圆环 + 字」的立体标志（字是挤出来的真 3D 字，有倒角高光），
// 相机从贴近圆环的地方沿一条弧线拉远、同时转正，开动态模糊；停下后标志跟着手机倾斜轻轻转。

enum EmblemKind {
    case launch, perks, persona, diff, music, style, push, week, me

    func glyph() -> String {
        switch self {
        case .launch: return "fanpiao"
        case .perks: return Persona.code.isEmpty ? "16" : Persona.code
        case .persona: return "MBTI"
        case .diff: return "变"
        case .music: return "♪"
        case .style: return "5"
        case .push: return "铃"
        case .week: return "7"
        case .me: return "我"
        }
    }
}

/// 搭标志和相机（不在主线程上的东西：里面的动作回调在 3D 渲染线程跑）
enum EmblemBuild {
    /// 主金属色：钛与光里是钛银，黑金里是金
    static var gold: UIColor { Look.tiNow ? Ti.front : goldUI }
    static let goldUI = UIColor(red: 254 / 255, green: 197 / 255, blue: 0, alpha: 1)
    /// 金属上最亮的那条边（倒角、光环）
    static var bright: UIColor { Look.tiNow ? Ti.bevel : UIColor(red: 1, green: 0.86, blue: 0.45, alpha: 1) }

    static func material(_ c: UIColor, emission: CGFloat, rough: CGFloat = 0.32, metal: CGFloat = 0.15) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = c
        m.metalness.contents = metal
        m.roughness.contents = rough
        m.emission.contents = c.withAlphaComponent(1)
        m.emission.intensity = emission
        return m
    }

    /// 环境光：钛金属用冷白的那条带（反出来是干净的银），金用暖白
    static var env: UIImage { Look.tiNow ? envTi : envGold }
    static let envTi: UIImage = {
        UIGraphicsImageRenderer(size: CGSize(width: 256, height: 128)).image { ctx in
            let cs = CGColorSpaceCreateDeviceRGB()
            let w = UIColor.white.cgColor, k = UIColor(white: 0.1, alpha: 1).cgColor, d = UIColor(white: 0.05, alpha: 1).cgColor
            let cool = UIColor(red: 0.84, green: 0.86, blue: 0.9, alpha: 1).cgColor, floor = UIColor(white: 0.22, alpha: 1).cgColor
            let g = CGGradient(colorsSpace: cs, colors: [w, w, k, k, cool, cool, d, d, floor, floor] as CFArray,
                               locations: [0, 0.16, 0.24, 0.35, 0.42, 0.58, 0.65, 0.8, 0.9, 1])!
            ctx.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: 128), options: [])
        }
    }()
    static let envGold: UIImage = {
        UIGraphicsImageRenderer(size: CGSize(width: 256, height: 128)).image { ctx in
            // 6.2 像摄影棚：顶上一条亮光、中间一条暖白（正面反射它，所以正面是亮金）、中间夹着暗带（边上出现金属的明暗线）
            let cs = CGColorSpaceCreateDeviceRGB()
            let w = UIColor.white.cgColor, k = UIColor(white: 0.1, alpha: 1).cgColor, d = UIColor(white: 0.05, alpha: 1).cgColor
            let warm = UIColor(red: 0.92, green: 0.82, blue: 0.62, alpha: 1).cgColor, floor = UIColor(white: 0.22, alpha: 1).cgColor
            let g = CGGradient(colorsSpace: cs, colors: [w, w, k, k, warm, warm, d, d, floor, floor] as CFArray,
                               locations: [0, 0.16, 0.24, 0.35, 0.42, 0.58, 0.65, 0.8, 0.9, 1])!
            ctx.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: 128), options: [])
        }
    }()

    /// 圆环半径 1，字在中间；正面在 z ≈ 0.08
    static func emblem(_ text: String) -> SCNNode {
        let root = SCNNode()
        // 6.1.2 像金属的金（以前自发光太强，看起来是柠檬黄塑料）：正面 #FEC500、金属感更强；侧面更深；倒角最亮
        let front = material(gold, emission: 0.03, rough: 0.22, metal: 0.8)
        let side = material(Look.tiNow ? Ti.side : UIColor(red: 0.7, green: 0.48, blue: 0, alpha: 1), emission: 0.02, rough: Look.tiNow ? 0.34 : 0.3, metal: 0.8)
        let bevel = material(bright, emission: 0.05, rough: 0.12, metal: 0.92)

        // C 形圆环：缺口朝右（三点钟方向，稍微偏下），长的字（fanpiao、ENFP）尾巴从缺口穿出去，不会被圆环挡住
        let gapMid: CGFloat = -0.06, gap: CGFloat = 1.2
        let arc = UIBezierPath(arcCenter: .zero, radius: 1, startAngle: gapMid + gap / 2, endAngle: gapMid + gap / 2 + (2 * .pi - gap), clockwise: true)
        let outline = arc.cgPath.copy(strokingWithWidth: 0.2, lineCap: .round, lineJoin: .round, miterLimit: 1)
        let ringPath = UIBezierPath(cgPath: outline)
        ringPath.flatness = 0.002
        let ring = SCNShape(path: ringPath, extrusionDepth: 0.16)
        ring.chamferRadius = 0.04
        ring.chamferMode = .both
        ring.materials = [front, front, side, bevel, bevel]
        root.addChildNode(SCNNode(geometry: ring))

        // 字：苹果圆体最粗那一档；中文用苹方
        let cjk = text.unicodeScalars.contains { $0.value >= 0x2E80 }
        let size: CGFloat = 100
        let font: UIFont = {
            if cjk { return UIFont(name: "PingFangSC-Semibold", size: size) ?? .systemFont(ofSize: size, weight: .heavy) }
            let base = UIFont.systemFont(ofSize: size, weight: .black)
            if let d = base.fontDescriptor.withDesign(.rounded) { return UIFont(descriptor: d, size: size) }
            return base
        }()
        let t = SCNText(string: text, extrusionDepth: 16)
        t.font = font
        t.flatness = 0.25
        // 6.3.3 倒角统一 3.5：中文笔画多的字（锅、窗）倒角一大，细笔画会被「吃掉」、整个字碎掉或不见
        t.chamferRadius = 3.5
        t.materials = [front, front, side, bevel]
        let tn = SCNNode(geometry: t)
        let (mn, mx) = t.boundingBox
        let w = CGFloat(mx.x - mn.x), h = CGFloat(mx.y - mn.y)
        // 字越多越扁：长的（fanpiao）宽 1.9、尾巴从缺口穿出去；四个字母（ENFP）宽 1.62 待在圈里；短的（我、7）高 1.05
        let target: CGFloat = text.count >= 5 ? 1.9 / max(w, 1) : text.count == 4 ? 1.5 / max(w, 1) : min(1.05 / max(h, 1), 1.45 / max(w, 1))
        tn.pivot = SCNMatrix4MakeTranslation((mn.x + mx.x) / 2, (mn.y + mx.y) / 2, (mn.z + mx.z) / 2)
        tn.scale = SCNVector3(target, target, target)
        // 往右斜一点，像手写的那样有速度感
        let shear = SCNNode()
        var m = matrix_identity_float4x4
        m.columns.1 = simd_float4(text.count >= 4 ? 0.2 : 0.12, 1, 0, 0)
        shear.simdTransform = m
        shear.addChildNode(tn)
        shear.position = SCNVector3(text.count >= 5 ? 0.16 : text.count == 4 ? 0.04 : 0, text.count >= 4 ? -0.02 : 0, 0.07)
        root.addChildNode(shear)
        return root
    }

    struct Pose { var p: simd_float3; var roll: Float }

    /// 相机：从贴着圆环左上角（整屏黄色）沿弧线拉远、转正，停在 end。
    /// near = false（页面顶上的标志）：从圆环外面一点开始，只扫过一段黄色的环，不会铺满一整块
    static func pose(_ t: Float, end: Pose, near: Bool = true) -> Pose {
        let start = near ? Pose(p: simd_float3(-0.82, 0.62, 0.36), roll: -0.7) : Pose(p: simd_float3(-0.45, 0.35, 2.6), roll: -0.45)
        let k = min(max(t, 0), 1)
        // 拉远用对数插值（每一帧放大的比例一样，像 Msats 那样「刷」地一下拉开），平移快一点先到位
        let ez = 1 - pow(1 - k, 3.2)
        let exy = 1 - pow(1 - k, 2.4)
        let er = 1 - pow(1 - k, 2.8)
        let z = start.p.z * pow(end.p.z / start.p.z, ez)
        // 中途往右甩一点（扫过字），再回到中间
        let swing = sin(k * .pi) * 0.55 * (1 - k)
        let x = start.p.x + (end.p.x - start.p.x) * exy + swing
        let y = start.p.y + (end.p.y - start.p.y) * exy
        return Pose(p: simd_float3(x, y, z), roll: start.roll + (end.roll - start.roll) * er)
    }

    /// 相机那一段飞行（回调在 3D 渲染线程跑，所以放在这里建）
    static func fly(end: Pose, near: Bool, duration dur: Double, done: @escaping () -> Void) -> SCNAction {
        let move = SCNAction.customAction(duration: dur) { n, e in
            let k = Float(e / CGFloat(dur))
            let p = pose(k, end: end, near: near)
            n.simdPosition = p.p
            n.simdEulerAngles = simd_float3(0, 0, p.roll)
            // 快停的时候把模糊收掉
            n.camera?.motionBlurIntensity = CGFloat(max(0, 0.9 * (1 - k * 1.25)))
        }
        return .sequence([move, .run { _ in done() }])
    }

    static func scene() -> SCNScene {
        let s = SCNScene()
        s.lightingEnvironment.contents = env
        s.lightingEnvironment.intensity = 1.3
        let key = SCNNode(); key.light = SCNLight(); key.light!.type = .directional; key.light!.intensity = 900
        key.eulerAngles = SCNVector3(-0.55, -0.6, 0); s.rootNode.addChildNode(key)
        let amb = SCNNode(); amb.light = SCNLight(); amb.light!.type = .ambient; amb.light!.intensity = 180
        s.rootNode.addChildNode(amb)
        let rim = SCNNode(); rim.light = SCNLight(); rim.light!.type = .directional; rim.light!.intensity = 500
        rim.light!.color = Look.tiNow ? UIColor(red: 0.9, green: 0.94, blue: 1, alpha: 1) : UIColor(red: 1, green: 0.9, blue: 0.6, alpha: 1)
        rim.eulerAngles = SCNVector3(-0.2, .pi * 0.8, 0); s.rootNode.addChildNode(rim)
        return s
    }
}

/// 6.1.1 标志的几何体在后台线程搭好、按字缓存：打开页面时不卡主线程（以前每次在主线程挤字、倒角，要卡一下），
/// 第二次打开同一个字直接复用。软件一打开就先把常用的几个搭好。
final class EmblemCache: @unchecked Sendable {
    static let shared = EmblemCache()
    /// 页面真的要用的走快队列；提前搭的走慢队列（不挡着要用的）
    private let q = DispatchQueue(label: "fp.emblem", qos: .userInitiated)
    private let slow = DispatchQueue(label: "fp.emblem.prewarm", qos: .utility)
    private let lock = NSLock()
    private var protos: [String: SCNNode] = [:]
    private var waiting: [String: [(SCNNode) -> Void]] = [:]

    /// 要一个标志；搭好了在主线程回调（搭过的几乎马上）
    func get(_ text: String, prewarm: Bool = false, _ done: @escaping (SCNNode) -> Void) {
        lock.lock()
        if let p = protos[text] {
            lock.unlock()
            DispatchQueue.main.async { done(p.clone()) }
            return
        }
        let first = waiting[text] == nil
        waiting[text, default: []].append(done)
        lock.unlock()
        guard first else { return }
        (prewarm ? slow : q).async {
            let n = EmblemBuild.emblem(text)
            self.lock.lock()
            self.protos[text] = n
            let ws = self.waiting.removeValue(forKey: text) ?? []
            self.lock.unlock()
            DispatchQueue.main.async { for w in ws { w(n.clone()) } }
        }
    }

    func prewarm(_ texts: [String]) { for t in texts { get(t, prewarm: true) { _ in } } }
}

/// 6.2 3D 标志停稳以后拍一张存起来（只在黑金里：底是纯黑）。下次 3D 来不及时先用这张——
/// 它就是 3D 停好时的样子，之后换成真的 3D 也看不出来；第一次用（还没拍过）才用画出来的平面金标。
final class EmblemSnap: @unchecked Sendable {
    static let shared = EmblemSnap()
    private let lock = NSLock()
    private var mem: [String: UIImage] = [:]
    private var dir: URL { FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("emblem", isDirectory: true) }
    /// 标志的样子改了就把 v 加一，旧照片自动不用
    static func key(_ text: String, _ d: CGFloat) -> String {
        text.unicodeScalars.map { String($0.value, radix: 16) }.joined(separator: "_") + "-\(Int(d.rounded()))-v4\(Look.tiNow ? "ti" : "")"
    }
    func image(_ text: String, _ d: CGFloat) -> UIImage? {
        let k = Self.key(text, d)
        lock.lock(); defer { lock.unlock() }
        if let i = mem[k] { return i }
        if let i = UIImage(contentsOfFile: dir.appendingPathComponent(k + ".png").path) { mem[k] = i; return i }
        return nil
    }
    func has(_ text: String, _ d: CGFloat) -> Bool { image(text, d) != nil }
    /// 拍出来是空的（有的机器 / 模拟器拍 Metal 画面会拍成全透明）就不存，兜底还用画出来的平面金标
    static func blank(_ cg: CGImage) -> Bool {
        let w = 24, h = 24
        var px = [UInt8](repeating: 0, count: w * h * 4)
        let ok: Bool = px.withUnsafeMutableBytes { buf in
            guard let ctx = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard ok else { return true }
        var lit = 0
        for i in stride(from: 0, to: px.count, by: 4) where px[i + 3] > 128 && px[i] > 120 && px[i + 1] > 70 { lit += 1 }
        return lit < 14
    }
    func save(_ img: UIImage, _ text: String, _ d: CGFloat) {
        let k = Self.key(text, d)
        lock.lock(); mem[k] = img; lock.unlock()
        let dir = self.dir
        DispatchQueue.global(qos: .utility).async {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try? img.pngData()?.write(to: dir.appendingPathComponent(k + ".png"))
        }
    }
}

/// 视图有了大小才开始（要按宽高算标志最后停在哪）
final class EmblemSCNView: SCNView {
    var onLayout: ((CGSize) -> Void)?
    override func layoutSubviews() {
        super.layoutSubviews()
        if bounds.width > 10, bounds.height > 10, let f = onLayout { onLayout = nil; f(bounds.size) }
    }
}

/// 金黄立体标志。centerY：标志最后停在离视图顶多少点；diameter：最后多大（点）
/// 6.1.1：等「字搭好 + 着色器准备好 + 第一帧画出来」三件事都好了才开始飞，不会一打开黑着、也不会飞到一半才出现。
struct Emblem3D: UIViewRepresentable {
    let text: String
    var centerY: CGFloat
    var diameter: CGFloat
    var duration: Double = 1.3
    /// true：从贴着圆环开始（打开软件那一下，整屏黄色）；false：页面顶上的，从环外面一点开始
    var near: Bool = false
    /// 开始飞的那一刻（打开动画用它收掉平面的占位）
    var onStart: (() -> Void)? = nil
    var onSettle: (() -> Void)? = nil
    /// 外面说「来不及了，用平面的」→ 不再开始
    var cancelled: Bool = false
    /// 外面已经用平面的标志放过进场了：3D 好了以后直接停在最后的位置（不再飞一次），画出第一帧时叫 onStart
    var skipFly: Bool = false

    func makeCoordinator() -> Coord { Coord() }

    func makeUIView(context: Context) -> EmblemSCNView {
        let v = EmblemSCNView(frame: .zero, options: [SCNView.Option.preferredRenderingAPI.rawValue: SCNRenderingAPI.metal.rawValue])
        v.backgroundColor = .clear
        v.isOpaque = false
        v.antialiasingMode = .multisampling4X
        v.preferredFramesPerSecond = 60
        v.rendersContinuously = true
        v.isPlaying = true
        v.isUserInteractionEnabled = false
        let c = context.coordinator
        c.onSettle = onSettle
        c.onStart = onStart
        c.near = near
        c.text = text
        c.view = v
        let s = EmblemBuild.scene()
        v.scene = s
        v.delegate = c
        c.holder.opacity = 0
        s.rootNode.addChildNode(c.holder)
        c.cam.camera = SCNCamera()
        c.cam.camera!.projectionDirection = .horizontal
        c.cam.camera!.fieldOfView = 40
        c.cam.camera!.zNear = 0.01
        s.rootNode.addChildNode(c.cam)
        v.pointOfView = c.cam
        let (cy, dia, dur) = (centerY, diameter, duration)
        c.cfg = (cy, dia, dur)
        v.onLayout = { [weak c] size in
            c?.size = size
            c?.tryStart()
        }
        EmblemCache.shared.get(text) { [weak c, weak v] node in
            guard let c, let v else { return }
            c.holder.addChildNode(node)
            // 着色器、几何体先在后台交给显卡准备好，第一帧就不会卡
            v.prepare([s]) { _ in
                DispatchQueue.main.async { [weak c] in
                    c?.prepared = true
                    c?.tryStart()
                }
            }
        }
        return v
    }

    func updateUIView(_ v: EmblemSCNView, context: Context) {
        context.coordinator.cancelled = cancelled
        context.coordinator.skipFly = skipFly
    }

    final class Coord: NSObject, SCNSceneRendererDelegate {
        let holder = SCNNode()
        let cam = SCNNode()
        weak var view: SCNView?
        var onSettle: (() -> Void)?
        var onStart: (() -> Void)?
        var near = false
        var text = ""
        var cfg: (CGFloat, CGFloat, Double) = (0, 0, 1.3)
        var size: CGSize?
        var prepared = false
        var started = false
        var cancelled = false
        var skipFly = false
        /// 直接停好的那种：第一帧画出来以后只叫 onStart，不飞
        var still = false
        var settled = false
        /// 渲染线程画完下一帧后再开始飞（这时候标志已经停在起点、看得见了）
        var armFirstFrame = false
        var end = EmblemBuild.Pose(p: .zero, roll: 0)
        var t0 = CACurrentMediaTime()

        @MainActor func tryStart() {
            guard !started, !cancelled, prepared, let size else { return }
            started = true
            let (centerY, diameter, duration) = cfg
            // 最后：标志直径 = diameter 点。横向视角 40°，可见宽度 W = 2·D·tan20°
            let span: Float = 2.25                         // 圆环加粗边的总宽
            let frac = Float(diameter / size.width)
            let tanH = Float(tan(20 * Double.pi / 180))
            let D = span / (frac * 2 * tanH)
            let visW = 2 * D * tanH
            let visH = visW * Float(size.height / size.width)
            let offY = (0.5 - Float(centerY / size.height)) * visH   // 标志在中心上方多少
            end = EmblemBuild.Pose(p: simd_float3(0, -offY, D), roll: 0)
            if !(Depth.on && duration > 0) || skipFly {
                cam.simdPosition = end.p
                holder.opacity = 1
                settled = true
                still = true
                view?.preferredFramesPerSecond = 30
                armFirstFrame = true
                return
            }
            let p0 = EmblemBuild.pose(0, end: end, near: near)
            cam.simdPosition = p0.p
            cam.simdEulerAngles = simd_float3(0, 0, p0.roll)
            cam.camera?.motionBlurIntensity = 0
            holder.opacity = 1
            armFirstFrame = true
        }

        @MainActor func beginFly() {
            guard !cancelled else { holder.opacity = 0; return }
            // 刚要飞的时候外面已经换成平面的了：直接停好，不飞
            if skipFly && !still {
                still = true
                cam.simdPosition = end.p
                cam.simdEulerAngles = .zero
                settled = true
                view?.preferredFramesPerSecond = 30
            }
            if still {
                onStart?()
                DispatchQueue.main.async { [weak self] in self?.onSettle?() }
                snapLater()
                return
            }
            let duration = cfg.2
            onStart?()
            cam.camera?.motionBlurIntensity = 0.9
            cam.runAction(EmblemBuild.fly(end: end, near: near, duration: duration) { [weak self] in
                DispatchQueue.main.async {
                    UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.7)
                    self?.cam.camera?.motionBlurIntensity = 0
                    self?.settled = true
                    // 停稳以后只是跟着手机轻轻转，30 帧就够，省电
                    self?.view?.preferredFramesPerSecond = 30
                    self?.onSettle?()
                    self?.snapLater()
                }
            })
            // 停下前标志轻轻「顶」一下（落稳的弹性）
            let pop = SCNAction.sequence([.wait(duration: duration * 0.82), .scale(to: 1.045, duration: 0.12), .scale(to: 1, duration: 0.22)])
            holder.runAction(pop)
            t0 = CACurrentMediaTime()
        }

        /// 停稳半秒后拍一张（拍过就不拍）
        @MainActor func snapLater() {
            guard Look.gold, !EmblemSnap.shared.has(text, cfg.1) else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                guard let self, let v = self.view, let size = self.size, v.window != nil else { return }
                let full = v.snapshot()
                guard let cg = full.cgImage else { return }
                let side = self.cfg.1 * 1.3
                let r = CGRect(x: size.width / 2 - side / 2, y: self.cfg.0 - side / 2, width: side, height: side)
                let sc = full.scale
                let px = CGRect(x: r.minX * sc, y: r.minY * sc, width: r.width * sc, height: r.height * sc).integral
                    .intersection(CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
                guard px.width > 10, px.height > 10, let crop = cg.cropping(to: px), !EmblemSnap.blank(crop) else { return }
                EmblemSnap.shared.save(UIImage(cgImage: crop, scale: sc, orientation: .up), self.text, self.cfg.1)
            }
        }

        func renderer(_ r: SCNSceneRenderer, updateAtTime time: TimeInterval) {
            // 停稳以后：跟着手机倾斜转一点，再慢慢晃
            let t = Float(CACurrentMediaTime() - t0)
            let w: Float = settled ? 1 : 0
            holder.eulerAngles.y = w * (Float(Tilt.rawRoll) * 0.35 + 0.08 * sin(t * 0.8))
            holder.eulerAngles.x = w * (Float(Tilt.rawPitch) * -0.22 + 0.04 * sin(t * 0.6))
        }

        func renderer(_ r: SCNSceneRenderer, didRenderScene scene: SCNScene, atTime time: TimeInterval) {
            guard armFirstFrame else { return }
            armFirstFrame = false
            DispatchQueue.main.async { [weak self] in self?.beginFly() }
        }
    }
}

/// 平面的金色标志：3D 还没准备好（或者手机太慢）时先顶上，也带一点立体的翻转
struct FlatEmblem: View {
    let text: String
    let size: CGFloat
    var body: some View {
        if Look.gold, let img = EmblemSnap.shared.image(text, size) {
            // 拍过 3D 停好的样子：直接用它
            Image(uiImage: img).resizable().scaledToFit()
                .frame(width: size * 1.3, height: size * 1.3)
                .frame(width: size, height: size)
        } else {
            drawn
        }
    }

    @ViewBuilder
    private var drawn: some View {
        let gold = LinearGradient(colors: [hx(0xffd34d), hx(0xfec500), hx(0xc88e00)], startPoint: .topLeading, endPoint: .bottomTrailing)
        ZStack {
            Circle()
                .trim(from: 0.095, to: 0.905)
                .stroke(gold, style: StrokeStyle(lineWidth: size * 0.088, lineCap: .round))
                .rotationEffect(.degrees(3.4))
                .padding(size * 0.044)
            Text(text)
                .font(.system(size: size * (text.count >= 4 ? 0.21 : 0.42), weight: .black, design: .rounded))
                .italic()
                .foregroundStyle(gold)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .frame(width: size * 0.92)
                .offset(x: text.count >= 4 ? size * 0.03 : 0)
        }
        .frame(width: size, height: size)
        .shadow(color: hx(0xfec500).opacity(0.35), radius: size * 0.08)
    }
}

/// 页面顶上的标志：占 height 高；拉镜头那一下扫过的黄色环会铺到下面的卡片后面
/// 6.1.1：3D 1.2 秒内还没开始飞（比如很旧的手机），就换成平面的翻转进来，不让顶上空着
struct EmblemHeader: View {
    let kind: EmblemKind
    var glyph: String? = nil
    var height: CGFloat = 210
    /// 6.8 这周：最近 7 天每天蛋白吃了多少（钛柱的高低）
    var bars: [Double]? = nil
    /// 6.34 这周：每根管子是星期几
    var labels: [String] = []
    @State private var tilt = Tilt.shared
    @State private var started = false
    /// 3D 没能马上开始：先用平面的翻进来，3D 好了再无缝换成 3D（停好的，不再飞一次）
    @State private var flat = false
    @State private var flatIn = false
    @State private var handed = false

    var body: some View {
        // 6.8 钛与光第 4 步：有对应钛金属物件的功能，换成那个物件
        if Look.ti, let o = TiObj.of(kind: kind, glyph: glyph) {
            TiObjectHeader(obj: o, bars: bars ?? [], height: height, labels: labels)
        } else if Look.ti, let s = TiObj.symbol(kind: kind, glyph: glyph) {
            // 6.9.2 别的页面：钛金属徽章 + 发光的图标（不再用挤出来的立体字）
            TiObjectHeader(obj: .token, symbol: s, height: height)
        } else {
            legacy
        }
    }

    @ViewBuilder
    private var legacy: some View {
        let H = max(UIScreen.main.bounds.height, 700)
        let text = glyph ?? kind.glyph()
        // 3D 层往上多铺一截（盖到页面标题那里），飞进来时不会被一条直边切掉
        let lift: CGFloat = 160
        Color.clear
            .frame(height: height)
            .frame(maxWidth: .infinity)
            .background(alignment: .top) {
                Emblem3D(text: text, centerY: height * 0.5 + lift, diameter: height * 0.82, near: false,
                         onStart: {
                             started = true
                             if flat { withAnimation(.easeOut(duration: 0.3)) { handed = true } }
                         },
                         skipFly: flat)
                    .frame(height: H + lift)
                    // 6.3 飞进来那一下只在标志这一块里（下面渐渐淡掉），不再横过下面的文字和卡片
                    .mask(alignment: .top) {
                        VStack(spacing: 0) {
                            Color.black.frame(height: lift + height + 10)
                            LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 60)
                            Spacer(minLength: 0)
                        }
                    }
                    .padding(.horizontal, -16)
                    .offset(y: -lift)
                    .allowsHitTesting(false)
            }
            .overlay {
                if flat && !handed {
                    FlatEmblem(text: text, size: height * 0.82)
                        .scaleEffect(flatIn ? 1 : 1.9)
                        .rotation3DEffect(.degrees(flatIn ? 0 : 60), axis: (x: 1, y: -0.6, z: 0), perspective: 0.55)
                        .opacity(flatIn ? 1 : 0)
                        .blur(radius: flatIn ? 0 : 10)
                        .transition(.opacity)
                }
            }
            .onAppear { tilt.start() }
            .task {
                // 3D 0.35 秒内还没开始飞：先放平面的进场（截图时可以用 -fpFlatAfter 秒数 拉长等 3D 的时间）
                try? await Task.sleep(for: .seconds(Double(LaunchArgs.value("-fpFlatAfter") ?? "") ?? 0.35))
                guard !started, !Task.isCancelled else { return }
                flat = true
                try? await Task.sleep(for: .milliseconds(16))
                withAnimation(.spring(response: 0.8, dampingFraction: 0.78)) { flatIn = true }
            }
            .accessibilityHidden(true)
    }
}

// MARK: 打开软件的动画

struct LaunchIntro: View {
    let done: () -> Void
    @State private var tag = false
    @State private var out = false
    @State private var finished = false
    @State private var started3D = false
    @State private var flat = false
    @State private var flatIn = false

    var body: some View {
        // 6.9.4 钛与光：一点光长成光球，钛环转进来，「fanpiao」细字淡进来、一道光扫过（不再用挤出来的立体字）
        if Look.ti { TiLaunchIntro(done: done) } else { legacy }
    }

    @ViewBuilder
    private var legacy: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            // 背后一团很淡的金光，标志停下时亮一下
            RadialGradient(colors: [hx(0xfec500).opacity(tag ? 0.22 : 0.06), .clear], center: .center, startRadius: 0, endRadius: 320)
                .ignoresSafeArea()
                .animation(.easeOut(duration: 0.6), value: tag)
            GeometryReader { g in
                ZStack {
                    Emblem3D(text: "fanpiao", centerY: g.size.height * 0.46, diameter: g.size.width * 0.7, duration: 1.35, near: true,
                             onStart: { started3D = true },
                             onSettle: { settle() },
                             cancelled: flat)
                        .opacity(flat ? 0 : 1)
                    if flat {
                        FlatEmblem(text: "fanpiao", size: g.size.width * 0.7)
                            .position(x: g.size.width / 2, y: g.size.height * 0.46)
                            .scaleEffect(flatIn ? 1 : 3.2, anchor: UnitPoint(x: 0.25, y: 0.3))
                            .rotation3DEffect(.degrees(flatIn ? 0 : 62), axis: (x: 1, y: -1, z: 0.2), perspective: 0.5)
                            .rotationEffect(.degrees(flatIn ? 0 : -38))
                            .blur(radius: flatIn ? 0 : 14)
                            .opacity(flatIn ? 1 : 0)
                    }
                }
            }
            .ignoresSafeArea()
            VStack(spacing: 6) {
                Spacer()
                Text("饭票").font(.system(size: 22, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                Text("下一顿，吃这个").font(.system(size: 14, weight: .semibold, design: .rounded)).foregroundStyle(.white.opacity(0.55))
            }
            .padding(.bottom, 90)
            .opacity(tag ? 1 : 0)
            .offset(y: tag ? 0 : 14)
            .rotation3DEffect(.degrees(tag ? 0 : -50), axis: (1, 0, 0), anchor: .bottom, perspective: 0.5)
        }
        .opacity(out ? 0 : 1)
        .scaleEffect(out ? 1.12 : 1)
        .contentShape(Rectangle())
        .onTapGesture { finish() }
        .task {
            // 3D 0.9 秒内还没开始飞（第一次装好、旧手机）：用平面的金色标志翻进来，不让人看黑屏
            try? await Task.sleep(for: .seconds(Double(LaunchArgs.value("-fpFlatAfter") ?? "") ?? 0.9))
            if !started3D {
                flat = true
                withAnimation(.spring(response: 0.95, dampingFraction: 0.8)) { flatIn = true }
                try? await Task.sleep(for: .seconds(0.95))
                settle()
            }
            // 保底：不管怎样过一会儿就进软件（截图要停住时不进）
            guard !LaunchArgs.has("-fpIntroHold") else { return }
            try? await Task.sleep(for: .seconds(3.6))
            finish()
        }
        .accessibilityLabel("饭票")
    }

    private func settle() {
        guard !tag else { return }
        withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { tag = true }
        let hold = LaunchArgs.has("-fpIntroHold") ? 30.0 : 0.9
        DispatchQueue.main.asyncAfter(deadline: .now() + hold) { finish() }
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        withAnimation(.easeIn(duration: 0.38)) { out = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { done() }
    }
}

/// 设置里：配色 + 打开动画
struct LookPicker: View {
    @AppStorage(Look.key) private var look = "ti"
    @AppStorage("fp.intro") private var intro = true
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("配色").font(.system(size: 15, weight: .bold))
            HStack(spacing: 8) {
                // 用 Color(hex:)，不经过 hx()：在钛金属配色里，黑金那格也要显示真的金色
                swatch("ti", "钛与光", "黑底、玻璃、钛银", [Color(hex: 0x000000), Color(hex: 0xd9dade), Color(hex: 0xff375f)])
                swatch("gold", "黑金", "纯黑、金黄", [Color(hex: 0x000000), Color(hex: 0x1c1c1e), Color(hex: 0xfec500)])
                swatch("red", "饭票红", "原来的红色", [Color(hex: 0x0c0a0b), Color(hex: 0xe8434c), Color(hex: 0xa9d38f)])
            }
            Toggle(isOn: $intro) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("打开时的标志动画").font(.system(size: 15, weight: .bold))
                    Text("立体的 fanpiao 从屏幕里拉出来，点一下就跳过").font(.system(size: 12)).foregroundStyle(PS.ink2)
                }
            }
            // 6.1.2 桌面图标：黑金 / 原来的绿色（换的时候系统会弹一下提示，这是苹果规定的）
            Text("桌面图标").font(.system(size: 15, weight: .bold))
            HStack(spacing: 14) {
                iconChoice(nil, "iconPrevGreen", "原来的绿色")
                iconChoice("AppIconGold", "iconPrevGold", "黑金")
                Spacer(minLength: 0)
            }
        }
        .padding(14)
        .glassCard(cornerRadius: 18)
    }

    @State private var icon: String? = UIApplication.shared.alternateIconName

    private func iconChoice(_ name: String?, _ preview: String, _ label: String) -> some View {
        let on = icon == name
        return Button {
            guard UIApplication.shared.supportsAlternateIcons, !on else { return }
            UIApplication.shared.setAlternateIconName(name) { err in
                if err == nil { DispatchQueue.main.async { icon = name } }
            }
        } label: {
            VStack(spacing: 6) {
                Image(preview).resizable().scaledToFit().frame(width: 58, height: 58)
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(on ? hx(0xfec500) : .white.opacity(0.15), lineWidth: on ? 2 : 0.5))
                    .rotation3DEffect(.degrees(on ? 0 : 8), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
                Text(label).font(.system(size: 11.5, weight: on ? .heavy : .semibold)).foregroundStyle(on ? .white : PS.ink2)
            }
        }
        .buttonStyle(.press(0.94))
        .animation(.spring(response: 0.4, dampingFraction: 0.75), value: on)
    }

    private func swatch(_ id: String, _ name: String, _ sub: String, _ cs: [Color]) -> some View {
        let on = look == id
        return Button {
            Look.tiNow = id == "ti"
            withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { look = id }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: -6) {
                    ForEach(0..<cs.count, id: \.self) { i in
                        Circle().fill(cs[i]).frame(width: 24, height: 24).overlay(Circle().strokeBorder(.white.opacity(0.25), lineWidth: 1))
                    }
                }
                Text(name).font(.system(size: 15, weight: .heavy)).foregroundStyle(.white)
                Text(sub).font(.system(size: 11)).foregroundStyle(PS.ink2).lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .glassCard(cornerRadius: 16, interactive: true)
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(on ? hx(0xfec500) : .clear, lineWidth: 1.5))
        }
        .buttonStyle(.press(0.96))
    }
}
