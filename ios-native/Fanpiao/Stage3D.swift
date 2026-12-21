import SwiftUI
import SceneKit
import CoreMotion

// MARK: - 5.9 立体：真 3D 的管饭猫 + 立体动画 + 跟着手机倾斜
//
// 用户：「最强的那种（真正的 3D 物体），还有动画本身要是立体的」。
// 1. 管饭猫换成真 3D 模型（就是做 IP 时 Blender 建的那只，材质烘焙成贴图导出 USDZ）：
//    坐在卡片上沿，一直呼吸、轻轻晃；手指拖着能转；点一下跳起来转一圈、冒小爱心；手机一歪它跟着看过来。
// 2. 「吃了」的动画是 3D 的：一只碗弹出来，鸡蛋、鸡腿、西兰花、牛奶从上面掉进碗里（真物理，会弹），
//    冒热气，彩纸从碗里炸出来，一张 3D 饭票转着飞向你。
// 3. 全部吃完：3D 烟花（火箭升空、在不同远近炸开），管饭猫跳舞。
// 4. 首页跟着手机倾斜：卡片微微转、背景往反方向挪，像有前后层次。
// 设置 → 首页样式 底下「立体效果」能关；开了系统「减弱动态效果」自动不放。

enum Depth {
    static let key = "fp.depth3d"
    /// 截图时强制平面（只读一次）
    static let flatArg = LaunchArgs.has("-fpFlat")
    /// 6.9.2 截图检查「滑到边往后倒」：倒了的卡片往右挪
    static let fallDebug = LaunchArgs.has("-fpFallDebug")
    static var on: Bool {
        if flatArg { return false }
        return (UserDefaults.standard.object(forKey: key) as? Bool ?? true) && !UIAccessibility.isReduceMotionEnabled
    }
}

// MARK: 手机倾斜

@MainActor @Observable
final class Tilt {
    static let shared = Tilt()
    /// 左右歪（-1…1）、前后歪（-1…1），已经平滑过
    var roll = 0.0
    var pitch = 0.0
    /// 给 3D 渲染线程读的（每帧读一次，不需要精确同步）
    nonisolated(unsafe) static var rawRoll = 0.0
    nonisolated(unsafe) static var rawPitch = 0.0
    @ObservationIgnored private let mm = CMMotionManager()
    @ObservationIgnored private var started = false
    @ObservationIgnored private var ref: CMAttitude?
    @ObservationIgnored private var fake: Timer?

    func start() {
        guard !started else { return }
        started = true
        if LaunchArgs.has("-fpTilt") {
            // 截图 / 录屏（模拟器没有陀螺仪）：假装慢慢左右前后歪
            let t0 = Date()
            fake = Timer.scheduledTimer(withTimeInterval: 1 / 30, repeats: true) { [weak self] _ in
                let t = Date().timeIntervalSince(t0)
                Task { @MainActor in
                    self?.roll = 0.8 * sin(t * 1.3)
                    self?.pitch = 0.5 * sin(t * 0.9 + 1)
                    Tilt.rawRoll = self?.roll ?? 0; Tilt.rawPitch = self?.pitch ?? 0
                }
            }
            return
        }
        guard mm.isDeviceMotionAvailable else { return }
        mm.deviceMotionUpdateInterval = 1 / 30
        mm.startDeviceMotionUpdates(to: .main) { [weak self] m, _ in
            guard let self, let m else { return }
            if self.ref == nil { self.ref = m.attitude.copy() as? CMAttitude }
            let a = m.attitude.copy() as! CMAttitude
            if let r = self.ref { a.multiply(byInverseOf: r) }
            let tr = max(-1, min(1, a.roll / 0.5)), tp = max(-1, min(1, a.pitch / 0.5))
            // 6.6 手机放着不动时不再每帧都通知界面重画（玻璃卡片的光都跟着它，省电）
            let nr = self.roll + (tr - self.roll) * 0.18, np = self.pitch + (tp - self.pitch) * 0.18
            if abs(nr - self.roll) > 0.0015 { self.roll = nr }
            if abs(np - self.pitch) > 0.0015 { self.pitch = np }
            Tilt.rawRoll = self.roll; Tilt.rawPitch = self.pitch
            // 漂移校正：每帧把参考姿势往现在挪一点点
            if abs(a.roll) > 0.9 || abs(a.pitch) > 0.9 { self.ref = m.attitude.copy() as? CMAttitude }
        }
    }
}

/// 跟着手机倾斜微微转（像拿着一张有厚度的卡片），带一道跟着跑的反光
struct DepthTilt: ViewModifier {
    var angle = 4.0
    var shine = false
    var radius: CGFloat = 26
    @State private var m = Tilt.shared
    func body(content: Content) -> some View {
        if Depth.on {
            content
                .rotation3DEffect(.degrees(m.roll * angle), axis: (0, 1, 0), perspective: 0.5)
                .rotation3DEffect(.degrees(-m.pitch * angle * 0.7), axis: (1, 0, 0), perspective: 0.5)
                .overlay {
                    if shine {
                        GeometryReader { g in
                            RadialGradient(colors: [.white.opacity(0.22), .clear], center: .center, startRadius: 0, endRadius: g.size.width * 0.6)
                                .frame(width: g.size.width * 1.2, height: g.size.width * 1.2)
                                .position(x: g.size.width * (0.5 + m.roll * 0.6), y: g.size.height * (0.3 + m.pitch * 0.5))
                                .blendMode(.plusLighter)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
                        .allowsHitTesting(false)
                    }
                }
                .onAppear { m.start() }
        } else {
            content
        }
    }
}

/// 背景往反方向挪：前后两层动得不一样快，就有了深度
struct DepthParallax: ViewModifier {
    var amount: CGFloat = 16
    @State private var m = Tilt.shared
    func body(content: Content) -> some View {
        if Depth.on {
            content.offset(x: -m.roll * amount, y: -m.pitch * amount).scaleEffect(1.06).onAppear { m.start() }
        } else { content }
    }
}

extension View {
    func depthTilt(_ angle: Double = 4, shine: Bool = false, radius: CGFloat = 26) -> some View { modifier(DepthTilt(angle: angle, shine: shine, radius: radius)) }
    func depthParallax(_ amount: CGFloat = 16) -> some View { modifier(DepthParallax(amount: amount)) }
}

// MARK: 模型

enum Assets3D {
    /// 管饭猫：脚底在原点，高 1
    static let cat: SCNNode? = {
        guard let url = Bundle.main.url(forResource: "cat3d", withExtension: "usdz"),
              let s = try? SCNScene(url: url, options: nil) else { return nil }
        let holder = SCNNode()
        for c in s.rootNode.childNodes { holder.addChildNode(c) }
        // 贴图自己挂上（USDZ 里的贴图 SceneKit 没读出来，猫是一团白）：材质 m_xxx 对应 CatTex/tex_xxx.png
        var hit = 0
        holder.enumerateHierarchy { n, _ in
            for m in n.geometry?.materials ?? [] {
                let key = (m.name ?? "").replacingOccurrences(of: "m_", with: "", options: .anchored)
                // 材质名找不到就用物体名（USD 里网格和材质都按物体起名）
                let cands = [key, (n.name ?? ""), (n.parent?.name ?? "")].map { $0.replacingOccurrences(of: "_0", with: ".0") } + [key, n.name ?? ""]
                if let path = cands.lazy.compactMap({ Bundle.main.path(forResource: "tex_" + $0, ofType: "png") }).first, let img = UIImage(contentsOfFile: path) {
                    m.diffuse.contents = img
                    m.lightingModel = .physicallyBased
                    m.roughness.contents = 0.5
                    m.metalness.contents = 0.0
                    hit += 1
                }
            }
        }
        NSLog("fp3d: cat textures %d", hit)
        // 摆正：按「身体→头」是上、「头→鼻子」是前，把猫转成站着、脸朝镜头
        // （不同的导入方式坐标轴不一样，5.9 第一版猫是躺着的）
        func center(_ name: String) -> simd_float3? {
            guard let n = holder.childNode(withName: name, recursively: true) else { return nil }
            let (a, b) = bounds(n, in: holder)
            if a.x > b.x { return nil }
            return simd_float3((a.x + b.x) / 2, (a.y + b.y) / 2, (a.z + b.z) / 2)
        }
        let orient = SCNNode(); orient.addChildNode(holder)
        if let head = center("head"), let body = center("body"), let nose = center("nose") {
            let up = simd_normalize(head - body)
            var q = simd_quatf(from: up, to: simd_float3(0, 1, 0))
            let f = q.act(nose - head)
            let ang = atan2(f.x, f.z)
            q = simd_quatf(angle: -ang, axis: simd_float3(0, 1, 0)) * q
            orient.simdOrientation = q
            NSLog("fp3d: cat up %.2f %.2f %.2f nose-dir %.2f %.2f %.2f", up.x, up.y, up.z, f.x, f.y, f.z)
        }
        let top = SCNNode(); top.addChildNode(orient)
        // 包围盒要在合并前按顶点算（合并后的 boundingBox 读出来是 0）
        let b = bounds(top)
        // 不合并成一个网格：合并会丢掉贴图坐标和一部分网格（第一版猫没身子、没脸、一团白）
        return normalize(top, height: 1, box: b)
    }()

    static let food: SCNScene? = {
        guard let url = Bundle.main.url(forResource: "food3d", withExtension: "usdz"),
              let s = try? SCNScene(url: url, options: nil) else { return nil }
        FoodTex.apply(s.rootNode)
        return s
    }()

    /// 按名字取一个道具（复制一份，原点放到中心）
    static func prop(_ name: String, size: Float) -> SCNNode? {
        guard let n = food?.rootNode.childNode(withName: name, recursively: true) else {
            NSLog("fp3d: prop %@ not found; food=%@ names=%@", name, food == nil ? "nil" : "ok", names(food?.rootNode).joined(separator: ","))
            return nil
        }
        let c = n.clone()
        // 6.1.3 以前这里把变换清成单位矩阵，连导出时「Z 朝上 → Y 朝上」的旋转也清掉了：碗躺着、碗口对着镜头（看起来像个白盘子）。
        // 现在保留世界变换里的旋转和缩放，只把位置归零
        var t = n.worldTransform
        t.m41 = 0; t.m42 = 0; t.m43 = 0
        c.transform = t
        let holder = SCNNode(); holder.addChildNode(c)
        let (mn, mx) = bounds(holder)
        let f = holder
        let ext = max(mx.x - mn.x, mx.y - mn.y, mx.z - mn.z)
        NSLog("fp3d: prop %@ ext=%.3f geo=%@ names=%@", name, ext, f.geometry == nil ? "none" : "yes", names(n).joined(separator: ","))
        let s = size / max(ext, 0.0001)
        let w = SCNNode()
        f.position = SCNVector3(-(mn.x + mx.x) / 2, -(mn.y + mx.y) / 2, -(mn.z + mx.z) / 2)
        w.addChildNode(f)
        w.scale = SCNVector3(s, s, s)
        return w
    }

    static func names(_ n: SCNNode?, depth: Int = 0) -> [String] {
        guard let n, depth < 4 else { return [] }
        return [String(repeating: "-", count: depth) + (n.name ?? "?")] + n.childNodes.flatMap { names($0, depth: depth + 1) }
    }

    /// 按顶点算整棵树的包围盒（在 root 的坐标里）
    static func bounds(_ root: SCNNode, in space: SCNNode? = nil) -> (SCNVector3, SCNVector3) {
        let space = space ?? root
        var mn = SCNVector3(Float.greatestFiniteMagnitude, Float.greatestFiniteMagnitude, Float.greatestFiniteMagnitude)
        var mx = SCNVector3(-Float.greatestFiniteMagnitude, -Float.greatestFiniteMagnitude, -Float.greatestFiniteMagnitude)
        root.enumerateHierarchy { n, _ in
            guard let g = n.geometry, let src = g.sources(for: .vertex).first,
                  src.bytesPerComponent == 4, src.componentsPerVector >= 3 else { return }
            let data = src.data
            let stride = src.dataStride, off = src.dataOffset
            // 抽样（顶点多时隔几个取一个，够准了）
            let step = max(1, src.vectorCount / 4000)
            data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
                var i = 0
                while i < src.vectorCount {
                    let base = i * stride + off
                    if base + 12 <= raw.count {
                        let x = raw.loadUnaligned(fromByteOffset: base, as: Float.self)
                        let y = raw.loadUnaligned(fromByteOffset: base + 4, as: Float.self)
                        let z = raw.loadUnaligned(fromByteOffset: base + 8, as: Float.self)
                        let p = n.convertPosition(SCNVector3(x, y, z), to: space)
                        mn = SCNVector3(min(mn.x, p.x), min(mn.y, p.y), min(mn.z, p.z))
                        mx = SCNVector3(max(mx.x, p.x), max(mx.y, p.y), max(mx.z, p.z))
                    }
                    i += step
                }
            }
        }
        if mn.x > mx.x { return (SCNVector3(-0.5, 0, -0.5), SCNVector3(0.5, 1, 0.5)) }
        return (mn, mx)
    }

    static func normalize(_ n: SCNNode, height: Float, box: (SCNVector3, SCNVector3)? = nil) -> SCNNode {
        let (mn, mx) = box ?? bounds(n)
        NSLog("fp3d: model box %.2f %.2f %.2f – %.2f %.2f %.2f", mn.x, mn.y, mn.z, mx.x, mx.y, mx.z)
        let h = mx.y - mn.y
        let s = height / max(h, 0.0001)
        n.position = SCNVector3(-(mn.x + mx.x) / 2 * s, -mn.y * s, -(mn.z + mx.z) / 2 * s)
        n.scale = SCNVector3(s, s, s)
        let w = SCNNode()
        w.addChildNode(n)
        return w
    }

    /// 柔和的环境光贴图（上暖下深红），让带 PBR 材质的模型不发灰
    static let environment: UIImage = {
        let r = UIGraphicsImageRenderer(size: CGSize(width: 256, height: 128))
        return r.image { ctx in
            let cs = CGColorSpaceCreateDeviceRGB()
            let g = CGGradient(colorsSpace: cs, colors: [UIColor(red: 1, green: 0.95, blue: 0.9, alpha: 1).cgColor,
                                                         UIColor(red: 0.9, green: 0.75, blue: 0.7, alpha: 1).cgColor,
                                                         UIColor(red: 0.35, green: 0.08, blue: 0.1, alpha: 1).cgColor] as CFArray,
                               locations: [0, 0.5, 1])!
            ctx.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: 128), options: [])
        }
    }()

    /// 发光圆点（粒子用）
    static func dot(_ size: CGFloat = 64, soft: Bool = true) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: size, height: size)).image { ctx in
            let cs = CGColorSpaceCreateDeviceRGB()
            let g = CGGradient(colorsSpace: cs, colors: [UIColor.white.cgColor, UIColor.white.withAlphaComponent(soft ? 0.35 : 0.9).cgColor, UIColor.white.withAlphaComponent(0).cgColor] as CFArray,
                               locations: [0, soft ? 0.35 : 0.6, 1])!
            ctx.cgContext.drawRadialGradient(g, startCenter: CGPoint(x: size / 2, y: size / 2), startRadius: 0,
                                             endCenter: CGPoint(x: size / 2, y: size / 2), endRadius: size / 2, options: [])
        }
    }

    static let heart: UIImage = {
        let cfg = UIImage.SymbolConfiguration(pointSize: 60, weight: .bold)
        return UIImage(systemName: "heart.fill", withConfiguration: cfg)!.withTintColor(UIColor(red: 1, green: 0.5, blue: 0.58, alpha: 1), renderingMode: .alwaysOriginal)
    }()

    static func baseScene() -> SCNScene {
        let s = SCNScene()
        s.lightingEnvironment.contents = environment
        s.lightingEnvironment.intensity = 0.8
        let amb = SCNNode(); amb.light = SCNLight(); amb.light!.type = .ambient
        amb.light!.color = UIColor(red: 1, green: 0.92, blue: 0.9, alpha: 1); amb.light!.intensity = 120
        s.rootNode.addChildNode(amb)
        let key = SCNNode(); key.light = SCNLight(); key.light!.type = .directional
        key.light!.intensity = 650; key.light!.color = UIColor(red: 1, green: 0.96, blue: 0.9, alpha: 1)
        key.eulerAngles = SCNVector3(-0.7, -0.5, 0)
        s.rootNode.addChildNode(key)
        let rim = SCNNode(); rim.light = SCNLight(); rim.light!.type = .directional
        rim.light!.intensity = 520; rim.light!.color = UIColor(red: 1, green: 0.35, blue: 0.38, alpha: 1)
        rim.eulerAngles = SCNVector3(-0.3, .pi * 0.85, 0)
        s.rootNode.addChildNode(rim)
        return s
    }

    static func view() -> SCNView {
        let v = SCNView(frame: .zero, options: [SCNView.Option.preferredRenderingAPI.rawValue: SCNRenderingAPI.metal.rawValue])
        v.backgroundColor = .clear
        v.isOpaque = false
        v.antialiasingMode = .multisampling4X
        v.preferredFramesPerSecond = 60
        v.rendersContinuously = true
        v.isPlaying = true
        return v
    }
}

// MARK: 3D 管饭猫

/// hop / dance 每变一次就跳一下 / 跳舞
struct Cat3DView: UIViewRepresentable {
    /// 猫占视图高度的比例、脚底在视图里的位置（从上往下）
    var catFrac: Float = 0.5
    var baseFrac: Float = 0.85
    var hop = 0
    var dance = 0
    /// 6.4 跳哪一段：0 招牌舞、1 左右摇、2 后空翻、3 太空步
    var move = 0
    var interactive = true

    func makeCoordinator() -> Coord { Coord() }

    func makeUIView(context: Context) -> SCNView {
        let v = Assets3D.view()
        let c = context.coordinator
        c.setup(v, catFrac: catFrac, baseFrac: baseFrac)
        if interactive {
            v.addGestureRecognizer(UITapGestureRecognizer(target: c, action: #selector(Coord.tap)))
            v.addGestureRecognizer(UIPanGestureRecognizer(target: c, action: #selector(Coord.pan(_:))))
        } else { v.isUserInteractionEnabled = false }
        c.lastHop = hop; c.lastDance = dance
        return v
    }

    func updateUIView(_ v: SCNView, context: Context) {
        let c = context.coordinator
        if hop != c.lastHop { c.lastHop = hop; c.jump(small: true) }
        if dance != c.lastDance { c.lastDance = dance; c.dance(move) }
    }

    final class Coord: NSObject, SCNSceneRendererDelegate {
        var lastHop = 0, lastDance = 0
        let holder = SCNNode()     // 拖动、倾斜转这个
        let jumper = SCNNode()     // 跳、转圈动这个
        var cat: SCNNode?
        let cam = SCNNode()
        var camBase = SCNVector3Zero
        var spin: Float = 0
        var spinVel: Float = 0
        var dragging = false
        var t0 = CACurrentMediaTime()

        @MainActor func setup(_ v: SCNView, catFrac: Float, baseFrac: Float) {
            let s = Assets3D.baseScene()
            v.scene = s
            v.delegate = self
            s.rootNode.addChildNode(holder)
            holder.addChildNode(jumper)
            if let c = Assets3D.cat?.clone() {
                cat = c
                // 呼吸：放在单独一层上（不能直接缩放模型那一层，那层的缩放是把模型变成高 1 的）
                let breath = SCNNode()
                breath.addChildNode(c)
                jumper.addChildNode(breath)
                let up = SCNAction.scale(to: 1.025, duration: 1.6); up.timingMode = .easeInEaseOut
                let dn = SCNAction.scale(to: 1.0, duration: 1.6); dn.timingMode = .easeInEaseOut
                breath.runAction(.repeatForever(.sequence([up, dn])))
            } else {
                NSLog("fp3d: cat model missing")
            }
            // 脚下一团软影子
            let sh = SCNNode(geometry: SCNPlane(width: 0.9, height: 0.5))
            let m = SCNMaterial(); m.diffuse.contents = Assets3D.dot(128, soft: true); m.lightingModel = .constant
            m.transparency = 0.35; m.writesToDepthBuffer = false; m.multiply.contents = UIColor.black
            m.diffuse.contents = Assets3D.dot(128, soft: true).withTintColor(.black)
            sh.geometry!.firstMaterial = m
            sh.eulerAngles.x = -.pi / 2
            sh.position = SCNVector3(0, 0.002, 0)
            sh.opacity = 0.45
            s.rootNode.addChildNode(sh)
            // 相机：猫高 1，占视图 catFrac，脚底在 baseFrac
            cam.camera = SCNCamera()
            cam.camera!.fieldOfView = 22
            cam.camera!.wantsHDR = false
            let visible = 1 / catFrac
            let dist = Float(Double(visible) / (2 * tan(11 * Double.pi / 180)))
            let centerY = (baseFrac - 0.5) * visible
            camBase = SCNVector3(0, centerY + 0.08, dist)
            cam.position = camBase
            cam.eulerAngles.x = -0.04
            s.rootNode.addChildNode(cam)
            v.pointOfView = cam
            holder.eulerAngles.y = -0.25
        }

        func renderer(_ r: SCNSceneRenderer, updateAtTime time: TimeInterval) { tick() }

        func tick() {
            let t = Float(CACurrentMediaTime() - t0)
            let roll = Tilt.rawRoll, pitch = Tilt.rawPitch
            // 没拖的时候：慢慢晃 + 跟着手机歪看过来；松手后转的惯性慢慢停
            if !dragging {
                spin += spinVel
                spinVel *= 0.94
                spin *= 0.97
            }
            let sway = 0.18 * sin(t * 0.7)
            holder.eulerAngles.y = -0.25 + sway + spin + Float(roll) * 0.45
            holder.eulerAngles.x = Float(pitch) * 0.12
            cam.position = SCNVector3(camBase.x + Float(roll) * 0.25, camBase.y + Float(pitch) * 0.12, camBase.z)
        }

        @MainActor @objc func tap() {
            // 6.1 INFP 管饭猫抱抱：点它不是跳，而是往前倾、张开一点、冒很多爱心
            if Perk.hug.on { hug(); UIImpactFeedbackGenerator(style: .soft).impactOccurred(); return }
            jump(small: false)
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        }

        @MainActor @objc func pan(_ g: UIPanGestureRecognizer) {
            let dx = Float(g.translation(in: g.view).x)
            switch g.state {
            case .began: dragging = true
            case .changed:
                spin += dx * 0.012
                g.setTranslation(.zero, in: g.view)
            default:
                dragging = false
                spinVel = Float(g.velocity(in: g.view).x) * 0.0002
            }
        }

        func jump(small: Bool) {
            guard jumper.action(forKey: "jump") == nil else { return }
            let hgt: CGFloat = small ? 0.18 : 0.42
            let squash = SCNAction.customAction(duration: 0.12) { n, e in
                let k = Float(e / 0.12)
                n.scale = SCNVector3(1 + 0.12 * k, 1 - 0.14 * k, 1 + 0.12 * k)
            }
            let up = SCNAction.moveBy(x: 0, y: hgt, z: 0, duration: 0.26); up.timingMode = .easeOut
            let stretch = SCNAction.scale(to: 1, duration: 0.12)
            let down = SCNAction.moveBy(x: 0, y: -hgt, z: 0, duration: 0.24); down.timingMode = .easeIn
            let land = SCNAction.customAction(duration: 0.18) { n, e in
                let k = Float(e / 0.18)
                let s = sin(k * .pi)
                n.scale = SCNVector3(1 + 0.1 * s, 1 - 0.12 * s, 1 + 0.1 * s)
            }
            var seq: [SCNAction] = [squash, .group([up, stretch])]
            if !small {
                let turn = SCNAction.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 0.5); turn.timingMode = .easeInEaseOut
                seq = [squash, .group([.sequence([up, down]), stretch, turn]), land]
                hearts()
            } else {
                seq += [down, land]
            }
            jumper.runAction(.sequence(seq), forKey: "jump")
        }

        func hug() {
            guard jumper.action(forKey: "jump") == nil else { return }
            let lean = SCNAction.rotateTo(x: 0.32, y: 0, z: 0, duration: 0.35, usesShortestUnitArc: true); lean.timingMode = .easeOut
            let big = SCNAction.scale(to: 1.12, duration: 0.35); big.timingMode = .easeOut
            let hold = SCNAction.wait(duration: 0.6)
            let back = SCNAction.rotateTo(x: 0, y: 0, z: 0, duration: 0.45, usesShortestUnitArc: true); back.timingMode = .easeInEaseOut
            let small = SCNAction.scale(to: 1, duration: 0.45); small.timingMode = .easeInEaseOut
            jumper.runAction(.sequence([.group([lean, big]), hold, .group([back, small])]), forKey: "jump")
            hearts(count: 70)
        }

        func dance(_ m: Int = 0) {
            jumper.removeAllActions()
            jumper.transform = SCNMatrix4Identity
            if m == 1 { sway(); return }
            if m == 2 { flip(); return }
            if m == 3 { moonwalk(); return }
            var steps: [SCNAction] = []
            for i in 0..<4 {
                let up = SCNAction.moveBy(x: 0, y: 0.3, z: 0, duration: 0.2); up.timingMode = .easeOut
                let dn = SCNAction.moveBy(x: 0, y: -0.3, z: 0, duration: 0.2); dn.timingMode = .easeIn
                let tilt = SCNAction.rotateTo(x: 0, y: CGFloat(i % 2 == 0 ? 0.6 : -0.6), z: CGFloat(i % 2 == 0 ? -0.25 : 0.25), duration: 0.4, usesShortestUnitArc: true)
                steps.append(.group([.sequence([up, dn]), tilt]))
            }
            let spinAll = SCNAction.rotateBy(x: 0, y: .pi * 4, z: 0, duration: 0.9); spinAll.timingMode = .easeInEaseOut
            let hi = SCNAction.moveBy(x: 0, y: 0.5, z: 0, duration: 0.45); hi.timingMode = .easeOut
            let lo = SCNAction.moveBy(x: 0, y: -0.5, z: 0, duration: 0.45); lo.timingMode = .easeIn
            steps.append(.group([.sequence([hi, lo]), spinAll]))
            steps.append(.rotateTo(x: 0, y: 0, z: 0, duration: 0.3, usesShortestUnitArc: true))
            jumper.runAction(.sequence(steps), forKey: "jump")
            hearts(count: 60)
        }

        /// 6.4 左右摇：身子往一边歪、再往另一边，最后蹦一下
        func sway() {
            var steps: [SCNAction] = []
            // 位置：右 → 左 → 右 → 左 → 右 → 中间（每一步都是平滑地滑过去）
            let deltas: [CGFloat] = [0.2, -0.4, 0.4, -0.4, 0.4, -0.2]
            for (i, d) in deltas.enumerated() {
                let dir: CGFloat = i == deltas.count - 1 ? 0 : (d > 0 ? 1 : -1)
                let side = SCNAction.moveBy(x: d, y: 0, z: 0, duration: 0.26); side.timingMode = .easeInEaseOut
                let lean = SCNAction.rotateTo(x: 0, y: 0.25 * dir, z: -0.32 * dir, duration: 0.26, usesShortestUnitArc: true); lean.timingMode = .easeInEaseOut
                steps.append(.group([side, lean]))
            }
            let up = SCNAction.moveBy(x: 0, y: 0.35, z: 0, duration: 0.22); up.timingMode = .easeOut
            let dn = SCNAction.moveBy(x: 0, y: -0.35, z: 0, duration: 0.22); dn.timingMode = .easeIn
            steps.append(.group([.sequence([up, dn]), .rotateTo(x: 0, y: 0, z: 0, duration: 0.44, usesShortestUnitArc: true)]))
            jumper.runAction(.sequence(steps), forKey: "jump")
            hearts(count: 40)
        }

        /// 6.4 后空翻：蹲一下、跳起来绕身体中间翻一整圈、落地压扁再弹回
        func flip() {
            let crouch = SCNAction.customAction(duration: 0.16) { n, e in
                let k = Float(e / 0.16)
                n.scale = SCNVector3(1 + 0.1 * k, 1 - 0.16 * k, 1 + 0.1 * k)
            }
            let air = SCNAction.customAction(duration: 0.78) { n, e in
                let k = Float(e / 0.78)
                let s = k * k * (3 - 2 * k)
                let hgt = 4 * 0.75 * k * (1 - k)
                let c: Float = 0.5
                // 绕身体中间（高 0.5）转：先往下挪到中心、转、再挪回去并抬高
                let a = SCNMatrix4Mult(SCNMatrix4MakeTranslation(0, -c, 0), SCNMatrix4MakeRotation(-2 * .pi * s, 1, 0, 0))
                n.transform = SCNMatrix4Mult(a, SCNMatrix4MakeTranslation(0, c + hgt, 0))
            }
            let land = SCNAction.customAction(duration: 0.2) { n, e in
                let k = Float(e / 0.2)
                let q = sin(k * .pi)
                n.transform = SCNMatrix4MakeScale(1 + 0.14 * q, 1 - 0.2 * q, 1 + 0.14 * q)
            }
            jumper.runAction(.sequence([crouch, air, land, .run { $0.transform = SCNMatrix4Identity }]), forKey: "jump")
            hearts(count: 70)
        }

        /// 6.4 太空步：往后滑、身子往前探，滑两次再回到中间
        func moonwalk() {
            var steps: [SCNAction] = []
            for _ in 0..<2 {
                let glide = SCNAction.moveBy(x: -0.32, y: 0, z: 0, duration: 0.85); glide.timingMode = .easeOut
                let lean = SCNAction.rotateTo(x: 0.1, y: -0.5, z: 0.12, duration: 0.3, usesShortestUnitArc: true)
                let bob = SCNAction.sequence([.moveBy(x: 0, y: 0.05, z: 0, duration: 0.2), .moveBy(x: 0, y: -0.05, z: 0, duration: 0.2)])
                steps.append(.group([glide, lean, .repeat(bob, count: 2)]))
                let back = SCNAction.moveBy(x: 0.32, y: 0, z: 0, duration: 0.3); back.timingMode = .easeInEaseOut
                steps.append(.group([back, .rotateTo(x: 0, y: 0.4, z: -0.08, duration: 0.3, usesShortestUnitArc: true)]))
            }
            steps.append(.rotateTo(x: 0, y: 0, z: 0, duration: 0.3, usesShortestUnitArc: true))
            jumper.runAction(.sequence(steps), forKey: "jump")
            hearts(count: 30)
        }

        func hearts(count: CGFloat = 24) {
            let ps = SCNParticleSystem()
            ps.particleImage = Assets3D.heart
            ps.birthRate = count / 0.2
            ps.emissionDuration = 0.2
            ps.loops = false
            ps.particleLifeSpan = 1.1
            ps.particleLifeSpanVariation = 0.3
            ps.particleSize = 0.07
            ps.particleSizeVariation = 0.03
            ps.particleVelocity = 0.9
            ps.particleVelocityVariation = 0.4
            ps.spreadingAngle = 55
            ps.emittingDirection = SCNVector3(0, 1, 0)
            ps.acceleration = SCNVector3(0, -0.6, 0)
            ps.blendMode = .alpha
            ps.isLightingEnabled = false
            let fade = CAKeyframeAnimation(); fade.values = [0, 1, 1, 0]; fade.keyTimes = [0, 0.1, 0.7, 1]
            ps.propertyControllers = [.opacity: SCNParticlePropertyController(animation: fade)]
            let n = SCNNode(); n.position = SCNVector3(0, 0.95, 0.1)
            holder.parent?.addChildNode(n)
            n.addParticleSystem(ps)
            n.runAction(.sequence([.wait(duration: 2), .removeFromParentNode()]))
        }
    }
}

// MARK: 「吃了」的 3D 动画：碗、掉进来的菜、热气、彩纸、飞出来的饭票

struct EatStage3D: UIViewRepresentable {
    var trigger: Int
    func makeCoordinator() -> Coord { Coord() }
    func makeUIView(context: Context) -> SCNView {
        let v = Assets3D.view()
        v.isUserInteractionEnabled = false
        v.isHidden = true
        context.coordinator.view = v
        context.coordinator.last = trigger
        // 6.3 先在后台把第一场搭好
        let c = context.coordinator
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { c.prebuild() }
        return v
    }
    func updateUIView(_ v: SCNView, context: Context) {
        let c = context.coordinator
        if trigger != c.last { c.last = trigger; c.play() }
    }

    final class Coord {
        weak var view: SCNView?
        var last = 0
        var gen = 0

        /// 6.3 下一次要用的场景提前在后台搭好、交给显卡准备好：按「吃了」时不卡
        var next: (SCNScene, SCNNode)?
        var building = false
        @MainActor func prebuild() {
            guard next == nil, !building else { return }
            building = true
            DispatchQueue.global(qos: .utility).async { [weak self] in
                let built = EatBuild.make()
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.building = false
                    self.next = built
                    self.view?.prepare([built.0], completionHandler: nil)
                }
            }
        }

        @MainActor func play() {
            guard let v = view else { return }
            gen += 1
            let my = gen
            let (s, cam) = next ?? EatBuild.make()
            next = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in self?.prebuild() }
            v.scene = s; v.pointOfView = cam
            v.isHidden = false
            v.alpha = 1
            // 收尾：等碗和菜立体地退场（场景里的时间，第一帧慢的时候也对得上）以后，整体再淡掉
            s.rootNode.runAction(.sequence([.wait(duration: 2.95), .run { _ in
                DispatchQueue.main.async { [weak self] in
                    guard let self, my == self.gen else { return }
                    UIView.animate(withDuration: 0.3, animations: { v.alpha = 0 }) { _ in
                        if my == self.gen { v.isHidden = true; v.scene = nil }
                    }
                }
            }]))
        }
    }
}

// MARK: 3D 烟花：火箭升空、在不同远近炸开

struct Fireworks3D: UIViewRepresentable {
    var trigger: Int
    func makeCoordinator() -> Coord { Coord() }
    func makeUIView(context: Context) -> SCNView {
        let v = Assets3D.view()
        v.isUserInteractionEnabled = false
        v.isHidden = true
        context.coordinator.view = v
        context.coordinator.last = trigger
        return v
    }
    func updateUIView(_ v: SCNView, context: Context) {
        let c = context.coordinator
        if trigger != c.last { c.last = trigger; c.play() }
    }

    final class Coord {
        weak var view: SCNView?
        var last = 0
        var gen = 0

        @MainActor func play() {
            guard let v = view else { return }
            gen += 1
            let my = gen
            let (s, cam) = FireBuild.make()
            v.scene = s; v.pointOfView = cam
            v.isHidden = false; v.alpha = 1
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(4600))
                guard my == self.gen else { return }
                UIView.animate(withDuration: 0.4, animations: { v.alpha = 0 }) { _ in
                    if my == self.gen { v.isHidden = true; v.scene = nil }
                }
            }
        }
    }
}

enum FireBuild {
    /// 钛与光：白 + 三种数据的颜色
    static var palette: [UIColor] { Look.tiNow ? [.white, Ti.proUI, Ti.kcalUI, Ti.moneyUI, UIColor(white: 0.8, alpha: 1)] : classic }
    static let classic: [UIColor] = [UIColor(red: 1, green: 0.82, blue: 0.48, alpha: 1), UIColor(red: 1, green: 0.5, blue: 0.55, alpha: 1),
                                     UIColor(red: 0.66, green: 0.9, blue: 0.56, alpha: 1), UIColor(red: 0.6, green: 0.82, blue: 1, alpha: 1),
                                     UIColor(red: 0.85, green: 0.6, blue: 1, alpha: 1)]

    static func make() -> (SCNScene, SCNNode) {
        let s = SCNScene()
        let cam = SCNNode(); cam.camera = SCNCamera(); cam.camera!.fieldOfView = 50
        cam.camera!.projectionDirection = .horizontal
        cam.camera!.wantsHDR = true; cam.camera!.bloomIntensity = 1.2; cam.camera!.bloomThreshold = 0.5; cam.camera!.bloomBlurRadius = 8
        cam.position = SCNVector3(0, 1.2, 9); cam.look(at: SCNVector3(0, 2.4, 0))
        s.rootNode.addChildNode(cam)
        // 相机慢慢绕一点，远近层次更明显
        cam.runAction(.move(to: SCNVector3(1.6, 1.4, 8.4), duration: 4.5))
        let shells: [(Float, Float, Float, Double)] = [(-2.4, 3.4, -2, 0), (2.2, 3.9, -4, 0.3), (0, 4.4, 0.5, 0.65), (-1.2, 2.8, 2, 1.0), (2.8, 2.6, 1, 1.25), (0.6, 4.8, -6, 1.5)]
        for (i, sh) in shells.enumerated() {
            let target = SCNVector3(sh.0, sh.1, sh.2)
            let color = palette[i % palette.count]
            let rocket = SCNNode()
            rocket.position = SCNVector3(sh.0 * 0.6, -3.5, sh.2)
            s.rootNode.addChildNode(rocket)
            let trail = SCNParticleSystem()
            trail.particleImage = Assets3D.dot(32, soft: false)
            trail.birthRate = 260; trail.particleLifeSpan = 0.35; trail.particleSize = 0.05
            trail.particleVelocity = 0.3; trail.spreadingAngle = 30; trail.emittingDirection = SCNVector3(0, -1, 0)
            trail.particleColor = UIColor(red: 1, green: 0.9, blue: 0.7, alpha: 1); trail.blendMode = .additive; trail.isLightingEnabled = false
            let up = SCNAction.move(to: target, duration: 0.55); up.timingMode = .easeOut
            let big = i % 2 == 0
            rocket.runAction(.sequence([.wait(duration: sh.3), .run { $0.addParticleSystem(trail) }, up, .run { n in
                n.removeAllParticleSystems()
                burst(at: n, color: color, big: big)
            }, .wait(duration: 2.5), .removeFromParentNode()]))
        }
        return (s, cam)
    }

    static func burst(at n: SCNNode, color: UIColor, big: Bool) {
        let count = big ? 70 : 48
        let geo = SCNSphere(radius: big ? 0.045 : 0.038)
        geo.segmentCount = 8
        let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = color; m.emission.contents = color
        m.blendMode = .add; m.writesToDepthBuffer = false
        geo.firstMaterial = m
        let R = Float(big ? 2.2 : 1.6)
        for k in 0..<count {
            // 球面上均匀撒点（黄金角）
            let y = 1 - 2 * (Float(k) + 0.5) / Float(count)
            let r = sqrt(max(0, 1 - y * y))
            let th = Float(k) * 2.39996
            let dir = SCNVector3(r * cos(th), y, r * sin(th))
            let sp = SCNNode(geometry: geo)
            n.parent?.addChildNode(sp)
            sp.position = n.position
            let out = SCNAction.move(by: SCNVector3(dir.x * R, dir.y * R, dir.z * R), duration: 0.9); out.timingMode = .easeOut
            let fall = SCNAction.move(by: SCNVector3(0, -0.9, 0), duration: 0.9); fall.timingMode = .easeIn
            let shrink = SCNAction.scale(to: 0.2, duration: 0.9)
            sp.runAction(.sequence([out, .group([fall, shrink, .fadeOut(duration: 0.9)]), .removeFromParentNode()]))
            // 一半拖一条短尾巴
            if k % 2 == 0 {
                let tail = SCNNode(geometry: geo)
                n.parent?.addChildNode(tail)
                tail.position = n.position; tail.scale = SCNVector3(0.6, 0.6, 0.6); tail.opacity = 0.5
                let o2 = SCNAction.move(by: SCNVector3(dir.x * R * 0.82, dir.y * R * 0.82, dir.z * R * 0.82), duration: 1.0); o2.timingMode = .easeOut
                tail.runAction(.sequence([o2, .group([.fadeOut(duration: 0.6), .move(by: SCNVector3(0, -0.6, 0), duration: 0.6)]), .removeFromParentNode()]))
            }
        }
        // 炸开那一下的闪光
        let flash = SCNNode(geometry: SCNSphere(radius: 0.35))
        let fm = SCNMaterial(); fm.lightingModel = .constant; fm.diffuse.contents = Assets3D.dot(64, soft: true); fm.blendMode = .add; fm.writesToDepthBuffer = false
        flash.geometry!.firstMaterial = fm
        n.parent?.addChildNode(flash); flash.position = n.position
        flash.runAction(.sequence([.group([.scale(to: 3, duration: 0.25), .fadeOut(duration: 0.25)]), .removeFromParentNode()]))
    }
}

/// 设置里的开关
struct DepthToggle: View {
    @AppStorage(Depth.key) private var on = true
    var body: some View {
        Toggle(isOn: $on) {
            VStack(alignment: .leading, spacing: 2) {
                Text("立体效果").font(.system(size: 15, weight: .bold))
                Text("3D 的「吃了」和烟花、手机一歪卡片和玻璃上的光跟着动、列表滑到边上往后倒。觉得晕或想省电就关掉").font(.system(size: 12)).foregroundStyle(PS.ink2)
            }
        }
        .padding(14)
        .glassCard(cornerRadius: 18)
    }
}

/// 「吃了」那一幕（放在不属于主线程的地方建，里面的动作回调在 3D 渲染线程跑）
enum EatBuild {
    static func make() -> (SCNScene, SCNNode) {
        let s = Assets3D.baseScene()
        // 6.30 写实贴图：红色轮廓光会把白瓷碗、馒头染成粉的，这一场换成暖白
        s.rootNode.enumerateChildNodes { n, _ in
            if let l = n.light, l.type == .directional, l.intensity == 520 {
                l.color = UIColor(red: 1, green: 0.88, blue: 0.78, alpha: 1); l.intensity = 380
            }
        }
        s.physicsWorld.gravity = SCNVector3(0, -14, 0)
        s.physicsWorld.speed = 1
        let cam = SCNNode(); cam.camera = SCNCamera(); cam.camera!.projectionDirection = .horizontal; cam.camera!.fieldOfView = 44
        // 6.1.2 斜 3/4 的角度（以前偏俯视，碗看起来像一个白盘子）
        cam.position = SCNVector3(-0.9, 1.7, 6.9); cam.look(at: SCNVector3(0, 0.45, 0))
        s.rootNode.addChildNode(cam)
        // 相机一边推近一边绕过去一点
        let orbit = SCNAction.customAction(duration: 2.6) { n, e in
            let k = Float(e / 2.6)
            let a = -0.13 + 0.22 * k
            let r: Float = 6.95 - 0.6 * k
            n.position = SCNVector3(sin(a) * r, 1.7 - 0.25 * k, cos(a) * r)
            n.look(at: SCNVector3(0, 0.45, 0))
        }
        cam.runAction(orbit)

        let stage = SCNNode()
        stage.position = SCNVector3(0, -0.6, 0)
        s.rootNode.addChildNode(stage)

        // 碗：从 0 弹出来
        if let bowl = Assets3D.prop("bowl", size: 2.6) {
            bowl.scale = SCNVector3(bowl.scale.x * 0.01, bowl.scale.y * 0.01, bowl.scale.z * 0.01)
            let full = Assets3D.prop("bowl", size: 2.6)!.scale
            bowl.position = SCNVector3(0, 0.45, 0)
            stage.addChildNode(bowl)
            let pop = SCNAction.customAction(duration: 0.45) { n, e in
                let k = Double(e / 0.45)
                let o = 1 + 1.2 * pow(2, -8 * k) * sin((k * 4.5 - 0.25) * .pi)   // 回弹
                let f = Float(k >= 1 ? 1 : o)
                n.scale = SCNVector3(full.x * f, full.y * f, full.z * f)
            }
            bowl.runAction(pop)
            // 物理：碗是静止的凹形
            bowl.physicsBody = SCNPhysicsBody(type: .kinematic, shape: SCNPhysicsShape(node: bowl, options: [.type: SCNPhysicsShape.ShapeType.concavePolyhedron, .scale: NSValue(scnVector3: full)]))
            bowl.physicsBody?.restitution = 0.35
            bowl.physicsBody?.friction = 0.8
        }
        if let rice = Assets3D.prop("rice", size: 1.6) {
            rice.position = SCNVector3(0, 0.85, 0)
            rice.opacity = 0
            stage.addChildNode(rice)
            rice.runAction(.sequence([.wait(duration: 0.25), .fadeIn(duration: 0.15)]))
            rice.physicsBody = SCNPhysicsBody(type: .kinematic, shape: SCNPhysicsShape(node: rice, options: [.type: SCNPhysicsShape.ShapeType.convexHull]))
        }
        // 菜一个个掉进来
        let pool = ["egg", "drumstick", "broccoli", "milk", "egg"].shuffled().prefix(4)
        for (i, name) in pool.enumerated() {
            let size: Float = name == "milk" ? 0.75 : name == "drumstick" ? 0.9 : 0.6
            guard let it = Assets3D.prop(name, size: size) else { continue }
            it.position = SCNVector3(Float.random(in: -0.45...0.45), 4.2 + Float(i) * 0.3, Float.random(in: -0.3...0.3))
            it.eulerAngles = SCNVector3(Float.random(in: 0...6), Float.random(in: 0...6), Float.random(in: 0...6))
            it.opacity = 0
            stage.addChildNode(it)
            it.runAction(.sequence([.wait(duration: 0.3 + Double(i) * 0.16), .run { n in
                n.opacity = 1
                let b = SCNPhysicsBody(type: .dynamic, shape: SCNPhysicsShape(node: n, options: [.type: SCNPhysicsShape.ShapeType.convexHull]))
                b.mass = 0.3; b.restitution = 0.45; b.friction = 0.6; b.rollingFriction = 0.2
                b.angularVelocity = SCNVector4(Float.random(in: -1...1), 1, Float.random(in: -1...1), Float.random(in: 4...9))
                n.physicsBody = b
            }]))
        }
        // 热气
        let steam = SCNNode(); steam.position = SCNVector3(0, 1.0, 0)
        stage.addChildNode(steam)
        let sp = SCNParticleSystem()
        sp.particleImage = Assets3D.dot(96, soft: true)
        sp.birthRate = 18; sp.emissionDuration = 2.4; sp.loops = false
        sp.particleLifeSpan = 1.6; sp.particleSize = 0.22; sp.particleSizeVariation = 0.1
        sp.particleVelocity = 0.7; sp.spreadingAngle = 18; sp.emittingDirection = SCNVector3(0, 1, 0)
        sp.particleColor = UIColor.white.withAlphaComponent(0.13)
        sp.emitterShape = SCNSphere(radius: 0.45); sp.birthLocation = .volume
        sp.blendMode = .additive; sp.isLightingEnabled = false
        let grow = CAKeyframeAnimation(); grow.values = [0.5, 1.6]
        sp.propertyControllers = [.size: SCNParticlePropertyController(animation: grow)]
        steam.runAction(.sequence([.wait(duration: 0.8), .run { $0.addParticleSystem(sp) }, .wait(duration: 1.3), .run { n in
            // 6.3.4 退场前先停热气、把剩下的收掉（以前最后留一团灰色的烟）
            sp.birthRate = 0
        }, .wait(duration: 0.5), .run { $0.removeAllParticleSystems() }]))
        // 彩纸：从碗里炸出来（真 3D 小纸片，有物理、会转）
        // 钛与光：彩纸是银、白，加上三种数据的颜色（蛋白红、热量绿、钱蓝）
        let colors: [UIColor] = Look.tiNow
            ? [UIColor(white: 0.85, alpha: 1), .white, Ti.proUI, Ti.kcalUI, Ti.moneyUI, UIColor(white: 0.6, alpha: 1)]
            : Look.gold
            ? [UIColor(red: 0.996, green: 0.773, blue: 0, alpha: 1), .white, UIColor(red: 1, green: 0.88, blue: 0.5, alpha: 1), UIColor(red: 0.72, green: 0.5, blue: 0, alpha: 1), .white]
            : [UIColor(red: 1, green: 0.82, blue: 0.48, alpha: 1), UIColor(red: 0.66, green: 0.83, blue: 0.56, alpha: 1),
               UIColor(red: 1, green: 0.54, blue: 0.56, alpha: 1), .white, UIColor(red: 0.6, green: 0.8, blue: 1, alpha: 1)]
        stage.runAction(.sequence([.wait(duration: 1.25), .run { st in
            for i in 0..<46 {
                let g = SCNBox(width: 0.1, height: 0.012, length: 0.16, chamferRadius: 0.004)
                let m = SCNMaterial(); m.diffuse.contents = colors[i % colors.count]; m.lightingModel = .physicallyBased; m.metalness.contents = 0.3; m.roughness.contents = 0.4
                m.isDoubleSided = true
                g.firstMaterial = m
                let n = SCNNode(geometry: g)
                n.position = SCNVector3(Float.random(in: -0.4...0.4), 1.1, Float.random(in: -0.4...0.4))
                st.addChildNode(n)
                let b = SCNPhysicsBody(type: .dynamic, shape: nil)
                b.mass = 0.01; b.damping = 0.55; b.angularDamping = 0.1
                b.collisionBitMask = 0
                n.physicsBody = b
                let a = Float.random(in: 0...(2 * .pi)), sp = Float.random(in: 1.2...3.2)
                b.velocity = SCNVector3(cos(a) * sp, Float.random(in: 6...10), sin(a) * sp + 1.2)
                b.angularVelocity = SCNVector4(Float.random(in: -1...1), Float.random(in: -1...1), Float.random(in: -1...1), Float.random(in: 8...20))
            }
        }]))
        // 饭票：从碗里转着升起来、飞向你
        if let tk = Assets3D.prop("ticket", size: 1.5) {
            // 黑金：饭票是金色的（票面换成金色金属，白条不动）
            if Look.gold {
                tk.enumerateHierarchy { n, _ in
                    guard n.name == "ticket", let g = n.geometry?.copy() as? SCNGeometry else { return }
                    let m = SCNMaterial()
                    m.lightingModel = .physicallyBased
                    m.diffuse.contents = Look.tiNow ? Ti.front : UIColor(red: 0.996, green: 0.773, blue: 0, alpha: 1)
                    m.metalness.contents = Look.tiNow ? 0.85 : 0.6
                    m.roughness.contents = Look.tiNow ? 0.24 : 0.28
                    g.materials = [m]
                    n.geometry = g
                }
            }
            // 从碗前面升起（以前从碗里面穿出来）
            tk.position = SCNVector3(0, 1.0, 1.7)
            // 饭票在 Blender 里是平放的；道具现在保留了「Y 朝上」，要立起来正对镜头
            tk.eulerAngles = SCNVector3(Float.pi / 2, 0, 0)
            tk.opacity = 0
            let base = tk.scale
            tk.scale = SCNVector3(base.x * 0.3, base.y * 0.3, base.z * 0.3)
            stage.addChildNode(tk)
            let rise = SCNAction.move(to: SCNVector3(0, 2.4, 2.2), duration: 0.7); rise.timingMode = .easeOut
            let grow = SCNAction.customAction(duration: 0.7) { n, e in
                let k = Float(e / 0.7)
                n.scale = SCNVector3(base.x * (0.3 + 0.9 * k), base.y * (0.3 + 0.9 * k), base.z * (0.3 + 0.9 * k))
            }
            let spin = SCNAction.rotateBy(x: .pi * 2 + 1.2, y: .pi * 2, z: 0.3, duration: 0.9); spin.timingMode = .easeOut
            let away = SCNAction.move(to: SCNVector3(0.4, 3.6, 5.5), duration: 0.45); away.timingMode = .easeIn
            tk.runAction(.sequence([.wait(duration: 1.3), .fadeIn(duration: 0.08), .group([rise, grow, spin]), .wait(duration: 0.15), .group([away, .fadeOut(duration: 0.45)])]))
        }
        // 6.1.2 立体地退场：碗和菜一起往下、往后缩走（以前是整层平面地淡掉，留下一个半透明的碗）
        stage.runAction(.sequence([.wait(duration: 2.45), .run { st in
            st.enumerateHierarchy { n, _ in n.physicsBody = nil }
        }, {
            let drop = SCNAction.move(by: SCNVector3(0, -1.6, -2.4), duration: 0.42); drop.timingMode = .easeIn
            let shrink = SCNAction.scale(to: 0.25, duration: 0.42); shrink.timingMode = .easeIn
            let tip = SCNAction.rotateBy(x: 0.5, y: 0.6, z: 0, duration: 0.42)
            return SCNAction.group([drop, shrink, tip])
        }()]))
        return (s, cam)
    }
}
