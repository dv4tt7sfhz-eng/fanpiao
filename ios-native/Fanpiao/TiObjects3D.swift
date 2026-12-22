import SwiftUI
import SceneKit
import UIKit

// MARK: - 6.8 钛与光第 4 步：每个功能一个钛金属 3D 小物件
//
// 功能页顶上原来是「圆环 + 一个字」的立体标志；钛与光里换成代表这个功能的钛金属小物件，用圆柱、球、圆环、方块拼（像搭积木）：
// 这周：7 根钛柱（每天蛋白吃了多少，够了的那天柱顶亮蛋白红）；我的：玻璃光球；专属功能：4×4 的钛块（自己的类型那块亮）；
// 今天不一样：旋钮；首页样式：5 片散开的玻璃片；推送：钛铃铛；喝水：钛边玻璃杯（里面是水的青光）；
// 囤货柜：钛架子；每元蛋白：一摞钛币（顶上一圈蛋白红的光）；设置：钛齿轮。
// 手指左右拖着转（松手有惯性，上下滑还是滚页面）；点一下跳起来转一圈、亮一下；平时跟着手机歪、轻轻晃；反光慢慢滑过去。
// 出场：光先亮，物件再转着浮上来（光先动，东西后动）。

enum TiObj: String {
    case week, me, perks, diff, style, push, water, stock, value, settings
    /// 6.24 自建科幻模型的页面：段位、成就、AI 设置、备份、健康
    case level, badges, ai, backup, health
    /// 6.9.2 别的页面：一枚钛金属徽章，正面一个发光的图标（评审：挤出来的立体字像 PPT 艺术字）
    case token

    /// 没有专门物件的页面用哪个图标（专属功能页按功能自己的图标）
    static func symbol(kind: EmblemKind, glyph: String?) -> String? {
        switch kind {
        case .music: return "music.note"
        case .persona: return "theatermasks.fill"
        case .launch: return nil
        default: break
        }
        guard let g = glyph else { return nil }
        let pages: [String: String] = [
            "茶": "cup.and.saucer.fill", "kg": "scalemass.fill", "Lv": "chart.line.uptrend.xyaxis", "学": "book.fill",
            "铃": "bell.fill", "色": "paintpalette.fill", "章": "rosette", "备": "externaldrive.fill", "CSV": "tablecells.fill",
            "卡": "rectangle.stack.fill", "件": "square.grid.2x2.fill", "拍": "camera.fill", "AI": "sparkles", "肤": "drop.fill",
            "享": "square.and.arrow.up.fill", "她": "moon.stars.fill", "健": "heart.fill",
        ]
        if let s = pages[g] { return s }
        return Perk.allCases.first(where: { $0.glyph == g })?.icon
    }

    /// 图标画成一张白色透明底的图（贴在徽章正面发光）
    static func symbolImage(_ name: String) -> UIImage? {
        let cfg = UIImage.SymbolConfiguration(pointSize: 220, weight: .semibold)
        guard let sym = UIImage(systemName: name, withConfiguration: cfg)?.withTintColor(.white, renderingMode: .alwaysOriginal) else { return nil }
        let side: CGFloat = 512
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: f).image { _ in
            let s = sym.size
            let k = min(300 / max(1, s.width), 300 / max(1, s.height))
            let w = s.width * k, h = s.height * k
            sym.draw(in: CGRect(x: (side - w) / 2, y: (side - h) / 2, width: w, height: h))
        }
    }

    /// 页面顶上的标志 → 物件（没有对应物件的还用原来的字标志）
    static func of(kind: EmblemKind, glyph: String?) -> TiObj? {
        switch kind {
        case .launch: return .me
        case .week: return .week
        case .me: return .me
        case .diff: return .diff
        case .style: return .style
        case .push: return .push
        case .perks:
            switch glyph ?? "" {
            case "": return .perks
            case "水": return .water
            case "囤": return .stock
            case "¥": return .value
            case "设": return .settings
            case "Lv": return .level
            case "章": return .badges
            case "AI": return .ai
            case "备": return .backup
            case "健": return .health
            default: return nil
            }
        default: return nil
        }
    }
}

enum TiObjBuild {
    // 材质：亮钛、暗钛、玻璃、光
    static func ti(_ w: CGFloat = 0.66, rough: CGFloat = 0.24) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = UIColor(red: w * 0.98, green: w, blue: w * 1.03, alpha: 1)
        m.metalness.contents = 1.0
        m.roughness.contents = rough
        return m
    }
    static func dark() -> SCNMaterial { ti(0.3, rough: 0.32) }
    static func glass(_ tint: UIColor = .white, alpha: CGFloat = 0.1) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .blinn
        m.diffuse.contents = tint.withAlphaComponent(alpha)
        m.specular.contents = UIColor.white
        m.shininess = 80
        m.reflective.contents = EmblemBuild.envTi
        m.fresnelExponent = 2.4
        m.transparencyMode = .dualLayer
        m.blendMode = .alpha
        m.isDoubleSided = true
        m.writesToDepthBuffer = false
        return m
    }
    static func light(_ c: UIColor, _ k: CGFloat = 1.5) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = c
        m.emission.contents = c
        m.emission.intensity = k
        return m
    }

    static func node(_ g: SCNGeometry, _ m: SCNMaterial, _ p: SCNVector3 = SCNVector3Zero) -> SCNNode {
        g.materials = [m]
        let n = SCNNode(geometry: g)
        n.position = p
        return n
    }
    static func box(_ w: CGFloat, _ h: CGFloat, _ l: CGFloat, _ c: CGFloat) -> SCNBox {
        let b = SCNBox(width: w, height: h, length: l, chamferRadius: c)
        b.chamferSegmentCount = 4
        return b
    }
    static func cyl(_ r: CGFloat, _ h: CGFloat) -> SCNCylinder {
        let c = SCNCylinder(radius: r, height: h)
        c.radialSegmentCount = 64
        return c
    }
    static func torus(_ R: CGFloat, _ r: CGFloat) -> SCNTorus {
        let t = SCNTorus(ringRadius: R, pipeRadius: r)
        t.ringSegmentCount = 72
        t.pipeSegmentCount = 16
        return t
    }
    static func sphere(_ r: CGFloat) -> SCNSphere {
        let s = SCNSphere(radius: r)
        s.segmentCount = 40
        return s
    }

    /// 搭一个物件。返回（整个物件，点一下要亮一下的那个材质）
    static func make(_ o: TiObj, bars: [Double], mine: Int?, symbol: String? = nil, warm: Bool = false, labels: [String] = []) -> (SCNNode, SCNMaterial?) {
        // 6.34 暖色页面：这周是 7 根旧铜管（高低是真的数据）
        if warm, o == .week { return WarmObj.pipes(bars: bars, labels: labels) }
        // 6.16 GPT 在 Blender 里建的模型（带贴图），有就用，没有就用下面代码拼的
        if let m = TiModels.node(for: o) { return (m, nil) }
        let root = SCNNode()
        var glow: SCNMaterial?
        let red = Ti.proUI, cyan = UIColor(red: 0.39, green: 0.82, blue: 1, alpha: 1), cool = UIColor(red: 0.88, green: 0.92, blue: 1, alpha: 1)
        switch o {
        case .week:
            // 7 根钛柱立在一块暗钛底座上；够了的那天柱顶亮红光
            root.addChildNode(node(box(2.15, 0.12, 0.62, 0.05), dark(), SCNVector3(0, -0.62, 0)))
            let vals: [Double] = bars.count == 7 ? bars : [0.62, 0.9, 0.48, 1, 0.74, 0.86, 0.4]
            let lm = light(red, 1.6); glow = lm
            for i in 0..<7 {
                let v = max(0.12, min(1.15, vals[i]))
                let h = CGFloat(0.18 + 1.0 * v)
                let x = Float(i - 3) * 0.29
                root.addChildNode(node(cyl(0.1, h), ti(0.7), SCNVector3(x, Float(-0.56 + h / 2), 0)))
                if vals[i] >= 0.9 {
                    root.addChildNode(node(cyl(0.104, 0.05), lm, SCNVector3(x, Float(-0.56 + h + 0.02), 0)))
                }
            }
        case .me:
            // 玻璃珠 + 里面一团光 + 斜着的一道钛环（就是首页右上角那颗光球）
            let bead = glass(.white, alpha: 0.13); bead.fresnelExponent = 1.6
            root.addChildNode(node(sphere(0.62), bead))
            let core = light(cool, 1.8); glow = core
            root.addChildNode(node(sphere(0.22), core))
            let halo = node(sphere(0.38), glass(cool, alpha: 0.16))
            root.addChildNode(halo)
            let ring = node(torus(0.98, 0.05), ti(0.8, rough: 0.16))
            ring.eulerAngles = SCNVector3(0.36, 0, -0.32)
            root.addChildNode(ring)
        case .perks:
            // 4×4 的钛块：自己的饭票人格那块浮起来、亮着
            let lm = light(cool, 1.7); glow = lm
            for i in 0..<16 {
                let r = i / 4, c = i % 4
                let on = i == mine
                let n = node(box(0.36, 0.36, on ? 0.3 : 0.2, 0.06), on ? lm : (((r + c) % 2 == 0) ? ti(0.7) : ti(0.5)),
                             SCNVector3(Float(c) * 0.43 - 0.645, 0.645 - Float(r) * 0.43, on ? 0.12 : 0))
                root.addChildNode(n)
            }
            root.eulerAngles = SCNVector3(-0.32, 0.38, 0)
        case .diff:
            // 旋钮：暗钛底圈 + 亮钛钮帽（一圈防滑纹）+ 一道指示光
            let base = node(torus(0.82, 0.07), dark()); base.eulerAngles.x = .pi / 2
            root.addChildNode(base)
            let cap = node(cyl(0.66, 0.34), ti(0.72)); cap.eulerAngles.x = .pi / 2
            root.addChildNode(cap)
            for i in 0..<24 {
                let a = Float(i) / 24 * 2 * .pi
                let g = node(box(0.05, 0.05, 0.34, 0.01), ti(0.5), SCNVector3(0.67 * cos(a), 0.67 * sin(a), 0))
                root.addChildNode(g)
            }
            let lm = light(cool, 2); glow = lm
            root.addChildNode(node(box(0.07, 0.36, 0.03, 0.03), lm, SCNVector3(0, 0.36, 0.185)))
            root.eulerAngles = SCNVector3(-0.5, 0.2, 0)
        case .style:
            // 5 片圆角玻璃 / 钛片，像一手牌一样散开
            let lm = light(cool, 1.3); glow = lm
            for i in 0..<5 {
                let pivot = SCNNode()
                pivot.position = SCNVector3(0, -0.8, Float(i) * 0.05)
                pivot.eulerAngles.z = Float(2 - i) * 0.2
                let mat: SCNMaterial = i == 4 ? glass(cool, alpha: 0.14) : (i % 2 == 0 ? ti(0.62) : dark())
                let plate = node(box(0.86, 1.22, 0.035, 0.1), mat, SCNVector3(0, 0.75, 0))
                pivot.addChildNode(plate)
                if i == 4 { plate.addChildNode(node(box(0.5, 0.06, 0.04, 0.03), lm, SCNVector3(0, 0.36, 0.02))) }
                root.addChildNode(pivot)
            }
        case .push:
            // 钛铃铛：钟身 + 顶 + 下沿一圈 + 小挂环 + 里面一颗提醒橙的铃舌
            let body = node(SCNCone(topRadius: 0.3, bottomRadius: 0.68, height: 0.86), ti(0.72), SCNVector3(0, 0.02, 0))
            (body.geometry as? SCNCone)?.radialSegmentCount = 64
            root.addChildNode(body)
            root.addChildNode(node(sphere(0.31), ti(0.72), SCNVector3(0, 0.44, 0)))
            let lip = node(torus(0.68, 0.06), ti(0.82, rough: 0.16), SCNVector3(0, -0.41, 0))
            root.addChildNode(lip)
            let hook = node(torus(0.12, 0.035), dark(), SCNVector3(0, 0.82, 0)); hook.eulerAngles.x = .pi / 2
            root.addChildNode(hook)
            let lm = light(UIColor(red: 1, green: 0.62, blue: 0.04, alpha: 1), 1.4); glow = lm
            root.addChildNode(node(sphere(0.13), lm, SCNVector3(0, -0.52, 0)))
        case .water:
            // 钛边玻璃杯，里面是水的青光
            root.addChildNode(node(cyl(0.56, 1.34), glass(.white, alpha: 0.07)))
            let rim = node(torus(0.56, 0.035), ti(0.85, rough: 0.14), SCNVector3(0, 0.67, 0))
            root.addChildNode(rim)
            root.addChildNode(node(cyl(0.58, 0.07), ti(0.6), SCNVector3(0, -0.69, 0)))
            let wm = light(cyan, 0.9); wm.transparency = 0.8; glow = wm
            root.addChildNode(node(cyl(0.5, 0.74), wm, SCNVector3(0, -0.28, 0)))
            root.addChildNode(node(cyl(0.505, 0.012), light(UIColor.white, 1.2), SCNVector3(0, 0.09, 0)))
        case .stock:
            // 钛架子：两块侧板、三层隔板，上面放着小罐子、小盒子；中间一层有一盒亮着
            let m = ti(0.66)
            root.addChildNode(node(box(0.06, 1.5, 0.62, 0.02), m, SCNVector3(-0.75, 0, 0)))
            root.addChildNode(node(box(0.06, 1.5, 0.62, 0.02), m, SCNVector3(0.75, 0, 0)))
            for y: Float in [-0.72, -0.02, 0.68] {
                root.addChildNode(node(box(1.46, 0.05, 0.62, 0.02), m, SCNVector3(0, y, 0)))
            }
            root.addChildNode(node(cyl(0.14, 0.4), dark(), SCNVector3(-0.45, -0.5, 0)))
            root.addChildNode(node(cyl(0.14, 0.4), ti(0.5), SCNVector3(-0.13, -0.5, 0)))
            root.addChildNode(node(box(0.42, 0.3, 0.32, 0.04), dark(), SCNVector3(0.4, -0.55, 0)))
            let lm = light(cool, 1.4); glow = lm
            root.addChildNode(node(box(0.36, 0.42, 0.3, 0.05), lm, SCNVector3(-0.36, 0.2, 0)))
            root.addChildNode(node(cyl(0.12, 0.44), ti(0.78), SCNVector3(0.1, 0.2, 0)))
            root.addChildNode(node(cyl(0.12, 0.34), dark(), SCNVector3(0.42, 0.15, 0)))
            root.eulerAngles = SCNVector3(-0.12, -0.42, 0)
        case .value:
            // 一摞钛币，最上面一枚有一圈蛋白红的光
            let m = ti(0.74, rough: 0.2)
            let offs: [Float] = [0.03, -0.04, 0.05, -0.02, 0]
            for i in 0..<5 {
                let y = -0.5 + Float(i) * 0.13
                root.addChildNode(node(cyl(0.62, 0.11), m, SCNVector3(offs[i], y, offs[(i + 2) % 5])))
                root.addChildNode(node(torus(0.62, 0.055), ti(0.86, rough: 0.14), SCNVector3(offs[i], y, offs[(i + 2) % 5])))
            }
            let lm = light(red, 1.6); glow = lm
            let top = node(torus(0.4, 0.03), lm, SCNVector3(0, -0.5 + 4 * 0.13 + 0.06, 0))
            root.addChildNode(top)
            root.eulerAngles = SCNVector3(0.5, 0, 0)
        case .token, .level, .badges, .ai, .backup, .health:
            // 钛金属徽章：一圈倒角的钛边、正面一块深色玻璃，上面一个发光的白色图标，外面一圈细细的光
            let disc = node(cyl(0.84, 0.14), ti(0.62)); disc.eulerAngles.x = .pi / 2
            root.addChildNode(disc)
            for z: Float in [0.07, -0.07] {
                let rim = node(torus(0.84, 0.05), ti(0.84, rough: 0.14), SCNVector3(0, 0, z)); rim.eulerAngles.x = .pi / 2
                root.addChildNode(rim)
            }
            let face = node(cyl(0.7, 0.02), dark(), SCNVector3(0, 0, 0.072)); face.eulerAngles.x = .pi / 2
            root.addChildNode(face)
            let ring = node(torus(0.74, 0.011), light(UIColor(red: 0.88, green: 0.92, blue: 1, alpha: 1), 1.6), SCNVector3(0, 0, 0.085)); ring.eulerAngles.x = .pi / 2
            root.addChildNode(ring)
            if let name = symbol, let img = TiObj.symbolImage(name) {
                let m = SCNMaterial()
                m.lightingModel = .constant
                m.diffuse.contents = img
                m.emission.contents = img
                m.emission.intensity = 1.3
                m.transparent.contents = img
                m.transparencyMode = .aOne
                m.writesToDepthBuffer = false
                glow = m
                let plane = SCNPlane(width: 1.02, height: 1.02)
                plane.materials = [m]
                root.addChildNode(SCNNode(geometry: plane))
                root.childNodes.last?.position = SCNVector3(0, 0, 0.09)
            }
            root.eulerAngles = SCNVector3(-0.08, 0.22, 0)
        case .settings:
            // 钛齿轮：一圈轮缘、10 个齿、中间的轴，轴心一点光
            let gear = SCNNode()
            let rim = node(torus(0.6, 0.15), ti(0.7)); rim.eulerAngles.x = .pi / 2
            gear.addChildNode(rim)
            for i in 0..<10 {
                let a = Float(i) / 10 * 2 * .pi
                let t = node(box(0.24, 0.26, 0.3, 0.05), ti(0.7), SCNVector3(0.8 * cos(a), 0.8 * sin(a), 0))
                t.eulerAngles.z = a
                gear.addChildNode(t)
            }
            for i in 0..<5 {
                let a = Float(i) / 5 * 2 * .pi
                let s = node(box(0.08, 0.5, 0.12, 0.03), dark(), SCNVector3(0.27 * cos(a + .pi / 2), 0.27 * sin(a + .pi / 2), 0))
                s.eulerAngles.z = a
                gear.addChildNode(s)
            }
            let hub = node(cyl(0.2, 0.36), ti(0.8, rough: 0.16)); hub.eulerAngles.x = .pi / 2
            gear.addChildNode(hub)
            let lm = light(cool, 1.9); glow = lm
            let dot = node(cyl(0.08, 0.38), lm); dot.eulerAngles.x = .pi / 2
            gear.addChildNode(dot)
            gear.name = "spin"
            root.addChildNode(gear)
            root.eulerAngles = SCNVector3(-0.3, 0.3, 0)
        }
        return (root, glow)
    }

    static func scene() -> SCNScene {
        let s = SCNScene()
        s.lightingEnvironment.contents = EmblemBuild.envTi
        s.lightingEnvironment.intensity = 1.35
        let key = SCNNode(); key.light = SCNLight(); key.light!.type = .directional; key.light!.intensity = 850
        key.eulerAngles = SCNVector3(-0.6, -0.55, 0); key.name = "key"; s.rootNode.addChildNode(key)
        let amb = SCNNode(); amb.light = SCNLight(); amb.light!.type = .ambient; amb.light!.intensity = 140
        s.rootNode.addChildNode(amb)
        let rim = SCNNode(); rim.light = SCNLight(); rim.light!.type = .directional; rim.light!.intensity = 520
        rim.light!.color = UIColor(red: 0.88, green: 0.93, blue: 1, alpha: 1)
        rim.eulerAngles = SCNVector3(-0.15, .pi * 0.82, 0); s.rootNode.addChildNode(rim)
        return s
    }
}

/// 3D 的钛金属小物件（能拖着转、点一下有反应）
struct TiObject3DView: UIViewRepresentable {
    let obj: TiObj
    var bars: [Double] = []
    var mine: Int? = nil
    var symbol: String? = nil
    var live = true
    /// 6.34 换成暖色真材料（铜管、旧木架），灯也换成右上一盏暖灯
    var warm = false
    var labels: [String] = []
    var onReady: () -> Void = {}

    func makeCoordinator() -> Coord { Coord() }

    func makeUIView(context: Context) -> SCNView {
        let v = SCNView(frame: .zero, options: [SCNView.Option.preferredRenderingAPI.rawValue: SCNRenderingAPI.metal.rawValue])
        v.backgroundColor = .clear
        v.isOpaque = false
        v.antialiasingMode = .multisampling4X
        v.preferredFramesPerSecond = 60
        v.rendersContinuously = true
        v.isPlaying = true
        let c = context.coordinator
        c.live = live
        c.onReady = onReady
        let s = warm ? WarmObj.scene() : TiObjBuild.scene()
        v.scene = s
        c.cam.camera = SCNCamera()
        c.cam.camera!.projectionDirection = .vertical
        c.cam.camera!.fieldOfView = 34
        c.cam.camera!.zNear = 0.1
        c.cam.position = SCNVector3(0, 0, 4.4)
        s.rootNode.addChildNode(c.cam)
        v.pointOfView = c.cam
        let (o, glow) = TiObjBuild.make(obj, bars: bars, mine: mine, symbol: symbol, warm: warm, labels: labels)
        if warm, !WarmObj.has(obj) { WarmObj.brass(o) }
        if warm, obj == .water, !TiModels.needsLoad(obj) { WarmObj.water(o) }
        c.glow = glow
        c.baseGlow = glow?.emission.intensity ?? 1
        c.spinner = o.childNode(withName: "spin", recursively: true)
        // 6.34 暖色页的架子放大一点（以前在页面里显得很小）
        let big: Float = warm && obj == .stock ? 1.4 : warm && (obj == .me || obj == .settings || obj == .value) ? 1.18 : 1
        o.scale = SCNVector3(big, big, big)
        c.holder.addChildNode(o)
        if !(warm && obj == .week), TiModels.needsLoad(obj) {
            TiModels.request(obj) { [weak c] m in
                guard let c else { return }
                c.holder.childNodes.forEach { $0.removeFromParentNode() }
                m.scale = SCNVector3(big, big, big)
                if warm, !WarmObj.has(obj) { WarmObj.brass(m) }
                if warm, obj == .water { WarmObj.water(m) }
                c.holder.addChildNode(m)
                c.glow = nil
                c.spinner = m.childNode(withName: "spin", recursively: true)
            }
        }
        c.holder.opacity = 0
        c.holder.scale = SCNVector3(0.72, 0.72, 0.72)
        c.key = s.rootNode.childNode(withName: "key", recursively: false)
        c.key?.light?.intensity = 0
        s.rootNode.addChildNode(c.holder)
        c.view = v
        v.delegate = c
        // 左右拖着转（上下滑还是滚页面）；点一下跳一下
        let pan = UIPanGestureRecognizer(target: c, action: #selector(Coord.pan(_:)))
        pan.delegate = c
        v.addGestureRecognizer(pan)
        v.addGestureRecognizer(UITapGestureRecognizer(target: c, action: #selector(Coord.tap(_:))))
        return v
    }

    func updateUIView(_ v: SCNView, context: Context) {
        context.coordinator.onReady = onReady
    }

    final class Coord: NSObject, SCNSceneRendererDelegate, UIGestureRecognizerDelegate, @unchecked Sendable {
        let holder = SCNNode()
        let cam = SCNNode()
        weak var view: SCNView?
        var key: SCNNode?
        var glow: SCNMaterial?
        var baseGlow: CGFloat = 1
        var spinner: SCNNode?
        var live = true
        var onReady: () -> Void = {}
        private var ready = false
        /// 手指转的角度和松手后的速度（每秒多少弧度）
        private var yaw: Float = 0, vel: Float = 0
        private var dragging = false
        private var roll: Float = 0, pitch: Float = 0
        private var last = CACurrentMediaTime()
        private let t0 = CACurrentMediaTime()

        @MainActor func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
            guard let p = g as? UIPanGestureRecognizer else { return true }
            let v = p.velocity(in: p.view)
            return abs(v.x) > abs(v.y) * 1.2
        }

        @MainActor @objc func pan(_ g: UIPanGestureRecognizer) {
            let w = Float(max(1, g.view?.bounds.width ?? 300))
            switch g.state {
            case .began: dragging = true; vel = 0
            case .changed:
                let dx = Float(g.translation(in: g.view).x)
                g.setTranslation(.zero, in: g.view)
                yaw += dx / w * 3.4
            default:
                dragging = false
                vel = Float(g.velocity(in: g.view).x) / w * 3.4
                vel = max(-14, min(14, vel))
            }
        }

        @MainActor @objc func tap(_ g: UITapGestureRecognizer) {
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
            // 光先亮一下，物件再跳起来转一圈
            if let glow {
                let k = baseGlow
                glow.emission.intensity = k * 2.4
                SCNTransaction.begin()
                SCNTransaction.animationDuration = 0.9
                glow.emission.intensity = k
                SCNTransaction.commit()
            }
            let up = SCNAction.moveBy(x: 0, y: 0.28, z: 0, duration: 0.2); up.timingMode = .easeOut
            let down = SCNAction.moveBy(x: 0, y: -0.28, z: 0, duration: 0.34); down.timingMode = .easeIn
            let spin = SCNAction.rotateBy(x: 0, y: 2 * .pi, z: 0, duration: 0.62); spin.timingMode = .easeInEaseOut
            holder.childNodes.first?.runAction(.sequence([.wait(duration: 0.06), .group([.sequence([up, down]), spin])]))
            spinner?.runAction(.rotateBy(x: 0, y: 0, z: -.pi, duration: 0.9))
        }

        func renderer(_ r: SCNSceneRenderer, updateAtTime time: TimeInterval) {
            let now = CACurrentMediaTime()
            let dt = Float(min(0.05, now - last)); last = now
            if !dragging {
                yaw += vel * dt
                vel *= pow(0.06, dt)          // 松手后慢慢停
                yaw *= pow(0.55, dt)          // 再慢慢转回正面
            }
            let t = Float(now - t0)
            if live {
                roll += (Float(Tilt.rawRoll) - roll) * 0.1
                pitch += (Float(Tilt.rawPitch) - pitch) * 0.1
            }
            let sway: Float = live ? 1 : 0
            holder.eulerAngles = SCNVector3(-pitch * 0.25 + sway * 0.04 * sin(t * 0.6), yaw + roll * 0.45 + sway * 0.12 * sin(t * 0.45), 0)
            // 齿轮这种自己慢慢转
            if live, let s = spinner, s.action(forKey: "idle") == nil {
                s.runAction(.repeatForever(.rotateBy(x: 0, y: 0, z: -2 * .pi, duration: 18)), forKey: "idle")
            }
            if live { r.scene?.lightingEnvironment.contentsTransform = SCNMatrix4MakeRotation(t * 0.14, 0, 1, 0) }
        }

        func renderer(_ r: SCNSceneRenderer, didRenderScene scene: SCNScene, atTime time: TimeInterval) {
            guard !ready else { return }
            ready = true
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.onReady()
                // 出场：光先亮（0.35 秒），物件再转着浮上来
                SCNTransaction.begin()
                SCNTransaction.animationDuration = 0.35
                self.key?.light?.intensity = 850
                SCNTransaction.commit()
                let appear = SCNAction.group([
                    .fadeIn(duration: 0.5),
                    .scale(to: 1, duration: 0.75),
                ])
                appear.timingMode = .easeOut
                self.holder.runAction(.sequence([.wait(duration: self.live ? 0.18 : 0), appear]))
                if self.live { self.yaw = -0.9; self.vel = 0 }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in self?.view?.preferredFramesPerSecond = 30 }
            }
        }
    }
}

/// 功能页顶上的钛金属物件（占 height 高）
struct TiObjectHeader: View {
    let obj: TiObj
    var bars: [Double] = []
    var symbol: String? = nil
    var height: CGFloat = 170
    var labels: [String] = []
    @Environment(\.warmUI) private var warmUI
    @State private var ready = false
    @AppStorage(Depth.key) private var depthPref = true
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        let mine = Persona.types.firstIndex { $0.code == Persona.code }
        let warm = warmUI && Warm.tex
        ZStack {
            // 3D 画出来之前：一团很淡的冷光占着位置
            Circle()
                .fill(RadialGradient(colors: [Color(hex: warm ? 0xffc98a : 0xdfe8ff).opacity(0.16), .clear], center: .center, startRadius: 0, endRadius: height * 0.5))
                .frame(width: height, height: height)
                .opacity(ready ? 0.5 : 1)
            // 这周的柱子要等这周的记录读出来再搭（不然先搭一个假的、又换一次）
            if !(obj == .week && bars.isEmpty) {
                TiObject3DView(obj: obj, bars: bars, mine: mine, symbol: symbol, live: depthPref && !reduce && !Depth.flatArg, warm: warm, labels: labels) {
                    ready = true
                }
                .frame(width: height * 1.6, height: height)
            }
        }
        .frame(height: height)
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }
}


// MARK: - 6.16 GPT 建模（Blender 脚本 → USDZ，带贴图）
enum TiModels {
    /// 物件 → 模型文件名、摆放角度（绕 x 转多少：平放的东西要立起来朝着镜头）
    private static let map: [TiObj: (String, Float, Float)] = [
        .push: ("ti_push", 0.18, 0.3), .diff: ("ti_diff", 0.75, 0), .settings: ("ti_settings", 1.15, 0),
        .value: ("ti_value", 1.1, 0), .water: ("ti_water", 0.25, 0), .stock: ("ti_stock", 0.2, -0.5),
        .style: ("ti_pane", 1.05, 0.3),
        // 6.22 科幻模型：我的 = 陀螺仪，专属功能 = 发光芯片
        .me: ("ti_gyro", 0.3, 0.5), .perks: ("ti_chip", 0.95, 0.55),
        // 6.24 我自己在 Blender 建的（拉丝钛、滚花、六边形网格、磨砂玻璃贴图）
        .week: ("ti_holo", 0.25, 0.35), .level: ("ti_reactor", 0.1, 0.4), .badges: ("ti_portal", 0.05, 0.35),
        .ai: ("ti_orb", 0.2, 0.3), .backup: ("ti_cube", 0.35, 0.6), .health: ("ti_capsule", 0.1, 0.3),
    ]
    private static var cache: [String: SCNNode] = [:]

    static func node(for o: TiObj) -> SCNNode? {
        guard let e = map[o], let base = load(e.0) else { return nil }
        let tilt = e.1, yaw = e.2
        let holder = SCNNode()
        let m = base.clone()
        // 摆正：放大到和原来的物件一样大（最长边 1.9），中心放到原点
        let (mn, mx) = bounds(m)
        let size = max(mx.x - mn.x, mx.y - mn.y, mx.z - mn.z)
        guard size > 0 else { return nil }
        let k = 1.9 / size
        m.scale = SCNVector3(k, k, k)
        m.position = SCNVector3(-(mn.x + mx.x) / 2 * k, -(mn.y + mx.y) / 2 * k, -(mn.z + mx.z) / 2 * k)
        holder.addChildNode(m)
        let root = SCNNode()
        holder.eulerAngles = SCNVector3(tilt, yaw, 0)
        if o == .settings { holder.name = "spin" }
        root.addChildNode(holder)
        return root
    }

    /// 在后台只读这一页要的那个模型（不一次读 7 个，不和刚打开的界面抢）：没读好之前先显示代码拼的，读好了当场换上
    private static let lock = NSLock()
    private static var pending: Set<String> = []
    private static func load(_ name: String) -> SCNNode? {
        lock.lock(); defer { lock.unlock() }; return cache[name]
    }
    static func needsLoad(_ o: TiObj) -> Bool {
        guard let e = map[o] else { return false }
        return load(e.0) == nil
    }
    static func request(_ o: TiObj, done: @escaping (SCNNode) -> Void) {
        guard let e = map[o] else { return }
        let file = e.0
        lock.lock(); let busy = pending.contains(file); pending.insert(file); lock.unlock()
        DispatchQueue.global(qos: .userInitiated).async {
            if !busy, let url = Bundle.main.url(forResource: file, withExtension: "usdz"),
               let sc = try? SCNScene(url: url, options: [.checkConsistency: false]) {
                let n = SCNNode()
                for c in sc.rootNode.childNodes where c.camera == nil && c.light == nil { n.addChildNode(c) }
                lock.lock(); cache[file] = n; lock.unlock()
            }
            // 别的页面已经在读同一个：等它读完
            var tries = 0
            while load(file) == nil && tries < 100 { Thread.sleep(forTimeInterval: 0.1); tries += 1 }
            DispatchQueue.main.async { if let m = node(for: o) { done(m) } }
        }
    }

    /// 自己按每个零件的顶点框算总的包围盒（扁平化以后 boundingBox 会是 0，见 5.9 的坑）
    private static func bounds(_ root: SCNNode) -> (SCNVector3, SCNVector3) {
        var mn = SCNVector3(Float.greatestFiniteMagnitude, .greatestFiniteMagnitude, .greatestFiniteMagnitude)
        var mx = SCNVector3(-Float.greatestFiniteMagnitude, -.greatestFiniteMagnitude, -.greatestFiniteMagnitude)
        root.enumerateHierarchy { n, _ in
            guard n.geometry != nil else { return }
            let (a, b) = n.boundingBox
            for x in [a.x, b.x] { for y in [a.y, b.y] { for z in [a.z, b.z] {
                let p = root.convertPosition(SCNVector3(x, y, z), from: n)
                mn = SCNVector3(min(mn.x, p.x), min(mn.y, p.y), min(mn.z, p.z))
                mx = SCNVector3(max(mx.x, p.x), max(mx.y, p.y), max(mx.z, p.z))
            } } }
        }
        return mn.x > mx.x ? (SCNVector3Zero, SCNVector3Zero) : (mn, mx)
    }
}
