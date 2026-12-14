import SwiftUI
import SceneKit

// MARK: - 6.7 钛与光第 3 步：首页立体三环
//
// 三道有厚度的钛金属圆轨，里面亮着三条光：蛋白红（外）、热量绿（中）、钱蓝（里）。
// 吃了多少，光就沿着轨道从 12 点钟方向顺时针走到哪；光的头上有一颗更亮的光点。
// 手机一歪，整组环跟着转一点；没事的时候，金属上的反光慢慢滑过去（会动的只有光）。
// 3D 还没画出第一帧时先显示平面的三环（模拟器没有显卡时要好几秒），画好了再换成 3D。

enum RingsBuild {
    /// 三道环的半径（外到内）和管子粗细
    static let radii: [Float] = [1.0, 0.765, 0.53]
    static let pipe: Float = 0.088

    static func metal(_ c: UIColor, rough: CGFloat, metal: CGFloat) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = c
        m.metalness.contents = metal
        m.roughness.contents = rough
        return m
    }

    /// 发光的那条：本身是这个颜色，还自己发光（开了光晕会晕开一点）
    static func glow(_ c: UIColor, _ k: CGFloat) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = c
        m.metalness.contents = 0.3
        m.roughness.contents = 0.24
        m.emission.contents = c
        m.emission.intensity = k
        m.isDoubleSided = true
        return m
    }

    /// 往白色里调一点（光点比光带更亮、更白）
    static func lighter(_ c: UIColor, _ k: CGFloat) -> UIColor {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        c.getRed(&r, green: &g, blue: &b, alpha: &a)
        return UIColor(red: r + (1 - r) * k, green: g + (1 - g) * k, blue: b + (1 - b) * k, alpha: 1)
    }

    /// 轨道的钛：深色金属，掺一点点自己那道光的颜色（像苹果的圆环底下那圈暗的）
    static func trackColor(_ c: UIColor) -> UIColor {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        c.getRed(&r, green: &g, blue: &b, alpha: &a)
        let base: CGFloat = 0.2
        return UIColor(red: base + r * 0.07, green: base + g * 0.07, blue: base + b * 0.07, alpha: 1)
    }

    /// 一段弯的管子：圆心在原点、躺在 xy 平面上，从 12 点钟方向顺时针走 angle（弧度）
    static func arc(R: Float, r: Float, angle: Float, sides: Int = 14) -> SCNGeometry {
        let a = max(0.001, angle)
        let n = max(3, Int(a / (2 * .pi) * 132) + 2)
        var v: [SCNVector3] = [], nm: [SCNVector3] = []
        v.reserveCapacity(n * (sides + 1)); nm.reserveCapacity(n * (sides + 1))
        for i in 0..<n {
            let t = a * Float(i) / Float(n - 1)
            let ox = sin(t), oy = cos(t)                 // 从圆心往外的方向
            for j in 0...sides {
                let p = 2 * Float.pi * Float(j) / Float(sides)
                let c = cos(p), s = sin(p)
                let nx = ox * c, ny = oy * c, nz = s
                v.append(SCNVector3(R * ox + r * nx, R * oy + r * ny, r * nz))
                nm.append(SCNVector3(nx, ny, nz))
            }
        }
        var idx: [UInt32] = []
        idx.reserveCapacity((n - 1) * sides * 6)
        let row = UInt32(sides + 1)
        for i in 0..<(n - 1) {
            for j in 0..<sides {
                let k = UInt32(i) * row + UInt32(j)
                idx.append(contentsOf: [k, k + row, k + 1, k + 1, k + row, k + row + 1])
            }
        }
        return SCNGeometry(sources: [SCNGeometrySource(vertices: v), SCNGeometrySource(normals: nm)],
                           elements: [SCNGeometryElement(indices: idx, primitiveType: .triangles)])
    }
}

/// 3D 的三环（SceneKit）。fracs：外到内三道环走了多少（0…1）；over：钱超了，钱环的光点变成提醒橙
struct Rings3DView: UIViewRepresentable {
    let fracs: [Double]
    var colors: [UIColor] = [Ti.proUI, Ti.kcalUI, Ti.moneyUI]
    var over = false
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
        v.isUserInteractionEnabled = false
        let c = context.coordinator
        c.onReady = onReady
        c.view = v
        c.build(colors: colors)
        v.scene = c.scene
        v.pointOfView = c.cam
        v.delegate = c
        c.set(fracs, over: over)
        c.boost()
        return v
    }

    func updateUIView(_ v: SCNView, context: Context) {
        context.coordinator.onReady = onReady
        if context.coordinator.set(fracs, over: over) { context.coordinator.boost() }
    }

    final class Coord: NSObject, SCNSceneRendererDelegate, @unchecked Sendable {
        let scene = SCNScene()
        let cam = SCNNode()
        /// 跟着手机转的那一组
        let root = SCNNode()
        var lights: [SCNNode] = [], caps: [SCNNode] = [], heads: [SCNNode] = []
        var mats: [SCNMaterial] = [], headMats: [SCNMaterial] = []
        var headColors: [UIColor] = []
        var onReady: () -> Void = {}
        weak var view: SCNView?
        private var boostID = 0
        private let lock = NSLock()
        private var from: [Float] = [0, 0, 0], to: [Float] = [0, 0, 0]
        private var shown: [Float] = [-1, -1, -1]
        private var animStart = CACurrentMediaTime()
        private var over = false, overShown = false
        private var ready = false
        private var roll: Float = 0, pitch: Float = 0
        private let t0 = CACurrentMediaTime()

        func build(colors: [UIColor]) {
            let s = scene
            s.lightingEnvironment.contents = EmblemBuild.envTi
            s.lightingEnvironment.intensity = 1.3
            let key = SCNNode(); key.light = SCNLight(); key.light!.type = .directional; key.light!.intensity = 650
            key.eulerAngles = SCNVector3(-0.7, -0.5, 0); s.rootNode.addChildNode(key)
            let amb = SCNNode(); amb.light = SCNLight(); amb.light!.type = .ambient; amb.light!.intensity = 120
            s.rootNode.addChildNode(amb)
            let rim = SCNNode(); rim.light = SCNLight(); rim.light!.type = .directional; rim.light!.intensity = 380
            rim.light!.color = UIColor(red: 0.88, green: 0.93, blue: 1, alpha: 1)
            rim.eulerAngles = SCNVector3(0.3, .pi * 0.85, 0); s.rootNode.addChildNode(rim)

            cam.camera = SCNCamera()
            cam.camera!.projectionDirection = .horizontal
            cam.camera!.fieldOfView = 36
            cam.camera!.zNear = 0.1
            // 光带有一点光晕
            cam.camera!.wantsHDR = true
            cam.camera!.bloomIntensity = 0.75
            cam.camera!.bloomThreshold = 0.85
            cam.camera!.bloomBlurRadius = 9
            cam.position = SCNVector3(0, 0, 3.75)
            s.rootNode.addChildNode(cam)
            s.rootNode.addChildNode(root)

            headColors = colors.map { RingsBuild.lighter($0, 0.55) }
            for i in 0..<3 {
                let R = RingsBuild.radii[i], p = RingsBuild.pipe
                let torus = SCNTorus(ringRadius: CGFloat(R), pipeRadius: CGFloat(p * 0.9))
                torus.ringSegmentCount = 96
                torus.pipeSegmentCount = 20
                torus.materials = [RingsBuild.metal(RingsBuild.trackColor(colors[i]), rough: 0.3, metal: 1)]
                let track = SCNNode(geometry: torus)
                track.eulerAngles.x = .pi / 2
                root.addChildNode(track)

                let mat = RingsBuild.glow(colors[i], 1.05)
                mats.append(mat)
                let light = SCNNode(); light.isHidden = true
                root.addChildNode(light); lights.append(light)
                let capG = SCNSphere(radius: CGFloat(p * 1.06)); capG.segmentCount = 20; capG.materials = [mat]
                let cap = SCNNode(geometry: capG); cap.position = SCNVector3(0, R, 0); cap.isHidden = true
                root.addChildNode(cap); caps.append(cap)
                let hm = RingsBuild.glow(headColors[i], 2.1)
                headMats.append(hm)
                let headG = SCNSphere(radius: CGFloat(p * 1.22)); headG.segmentCount = 24; headG.materials = [hm]
                let head = SCNNode(geometry: headG); head.isHidden = true
                root.addChildNode(head); heads.append(head)
            }
        }

        /// 主线程调：换新的进度（从现在显示的地方走过去）。返回 true = 要开始走
        @discardableResult
        func set(_ fr: [Double], over: Bool) -> Bool {
            let target = (0..<3).map { Float(max(0, min(1, $0 < fr.count ? fr[$0] : 0))) }
            lock.lock(); defer { lock.unlock() }
            self.over = over
            guard target != to else { return false }
            let now = CACurrentMediaTime()
            // 现在正走到哪就从哪开始
            from = (0..<3).map { shown[$0] < 0 ? 0 : current($0, now) }
            to = target
            animStart = now
            return true
        }

        /// 主线程调：光在走的这几秒 60 帧，走完了降到 30 帧（只是反光慢慢滑，省电）
        func boost() {
            boostID += 1
            let id = boostID
            view?.preferredFramesPerSecond = 60
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.2) { [weak self] in
                guard let self, self.boostID == id else { return }
                self.view?.preferredFramesPerSecond = 30
            }
        }

        private func current(_ i: Int, _ now: Double) -> Float {
            let k = Float(max(0, min(1, (now - animStart - Double(i) * 0.13) / 1.2)))
            let e = 1 - pow(1 - k, 3)
            return from[i] + (to[i] - from[i]) * e
        }

        private func apply(_ i: Int, _ f: Float) {
            shown[i] = f
            guard f >= 0.004 else {
                lights[i].isHidden = true; caps[i].isHidden = true; heads[i].isHidden = true
                return
            }
            let R = RingsBuild.radii[i]
            let a = min(f, 0.9999) * 2 * .pi
            let g = RingsBuild.arc(R: R, r: RingsBuild.pipe * 1.06, angle: a)
            g.materials = [mats[i]]
            lights[i].geometry = g
            lights[i].isHidden = false; caps[i].isHidden = false; heads[i].isHidden = false
            heads[i].position = SCNVector3(R * sin(a), R * cos(a), 0)
        }

        func renderer(_ r: SCNSceneRenderer, updateAtTime time: TimeInterval) {
            let now = CACurrentMediaTime()
            lock.lock()
            for i in 0..<3 {
                let f = current(i, now)
                if abs(f - shown[i]) > 0.0004 { apply(i, f) }
            }
            if over != overShown {
                overShown = over
                headMats[2].emission.contents = over ? UIColor(red: 1, green: 0.62, blue: 0.04, alpha: 1) : headColors[2]
                headMats[2].diffuse.contents = headMats[2].emission.contents
            }
            lock.unlock()
            // 跟着手机歪一点（平时微微往后仰，看得到环的厚度）
            roll += (Float(Tilt.rawRoll) - roll) * 0.12
            pitch += (Float(Tilt.rawPitch) - pitch) * 0.12
            let t = Float(now - t0)
            root.eulerAngles = SCNVector3(-0.36 - pitch * 0.22 + 0.025 * sin(t * 0.5), roll * 0.34 + 0.03 * sin(t * 0.37), 0)
            // 反光在金属上慢慢滑过去
            scene.lightingEnvironment.contentsTransform = SCNMatrix4MakeRotation(t * 0.16, 0, 1, 0)
        }

        func renderer(_ r: SCNSceneRenderer, didRenderScene scene: SCNScene, atTime time: TimeInterval) {
            guard !ready else { return }
            ready = true
            // 第一帧画出来了：光从 0 开始沿着轨道走（平面的三环同时淡出）
            lock.lock(); from = [0, 0, 0]; animStart = CACurrentMediaTime(); lock.unlock()
            DispatchQueue.main.async { [weak self] in
                self?.boost()
                self?.onReady()
            }
        }
    }
}

/// 首页的三环：钛与光 + 立体效果开着时是 3D，别的时候是平面的。外到内：蛋白、热量、钱
struct Rings3D: View {
    let pro: Double
    let kcal: Double
    let money: Double
    var over = false
    var size: CGFloat = 280
    @State private var ready = false
    @AppStorage(Depth.key) private var depthPref = true
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        let live = Look.ti && depthPref && !reduce && !Depth.flatArg
        ZStack {
            // 平面的先顶上（和 3D 的大小、位置对齐）；3D 画出来以后淡出
            ZStack {
                HSRing(frac: pro, color: PS.pro, line: size * 0.06).frame(width: size * 0.87, height: size * 0.87)
                HSRing(frac: kcal, color: PS.kcal, line: size * 0.06).frame(width: size * 0.665, height: size * 0.665)
                HSRing(frac: money, color: over ? PS.warn : PS.money, line: size * 0.06).frame(width: size * 0.46, height: size * 0.46)
            }
            .opacity(live && ready ? 0 : 1)
            if live {
                // 第一帧画出来之前它是透明的，所以一直放在上面
                Rings3DView(fracs: [pro, kcal, money], over: over) {
                    withAnimation(.easeOut(duration: 0.3)) { ready = true }
                }
                .frame(width: size, height: size)
                .allowsHitTesting(false)
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("蛋白 \(Int(pro * 100))%，热量 \(Int(kcal * 100))%，饭钱 \(Int(money * 100))%")
    }
}
