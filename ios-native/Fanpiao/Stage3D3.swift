import SwiftUI
import SceneKit

// MARK: - 6.4 第五批功能用的 3D 小场景
//
// Table3D    聚餐圆桌：转盘上一盘盘菜，加一盘就从上面落下来一盘
// Podium3D   领奖台：金、银、铜三块台子升起来，这周上榜就在那块上面放一顶金冠
// JoyJar3D   小确幸罐子：玻璃罐，每放一件开心的小事就掉进去一颗金色星星（真的物理，会堆起来）

enum Kit3D {
    @MainActor static func view() -> SCNView {
        let v = SCNView(frame: .zero, options: [SCNView.Option.preferredRenderingAPI.rawValue: SCNRenderingAPI.metal.rawValue])
        v.backgroundColor = .clear
        v.isOpaque = false
        v.antialiasingMode = .multisampling4X
        v.rendersContinuously = true
        v.isPlaying = true
        v.isUserInteractionEnabled = false
        return v
    }

    static func metal(_ c: UIColor, rough: CGFloat = 0.22, metal: CGFloat = 0.88) -> SCNMaterial {
        EmblemBuild.material(c, emission: 0.02, rough: rough, metal: metal)
    }

    static func plain(_ c: UIColor, rough: CGFloat = 0.35, metal: CGFloat = 0.1) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = c
        m.roughness.contents = rough
        m.metalness.contents = metal
        return m
    }

    static func camera(_ s: SCNScene, pos: SCNVector3, look: SCNVector3, fov: CGFloat, parent: SCNNode? = nil) -> SCNNode {
        let cam = SCNNode()
        cam.camera = SCNCamera()
        cam.camera!.fieldOfView = fov
        cam.position = pos
        (parent ?? s.rootNode).addChildNode(cam)
        cam.look(at: look)
        return cam
    }

    static let silver = UIColor(white: 0.8, alpha: 1)
    static let bronze = UIColor(red: 0.74, green: 0.46, blue: 0.22, alpha: 1)

    /// 五角星的轮廓（小确幸罐子里的星星）
    static func starPath(_ r: CGFloat, _ inner: CGFloat) -> UIBezierPath {
        let p = UIBezierPath()
        for i in 0..<10 {
            let a = CGFloat(i) * .pi / 5 - .pi / 2
            let rr = i % 2 == 0 ? r : inner
            let pt = CGPoint(x: cos(a) * rr, y: sin(a) * rr)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.close()
        p.flatness = 0.002
        return p
    }
}

// MARK: 聚餐圆桌

struct Table3D: UIViewRepresentable {
    var plates: Int

    func makeCoordinator() -> Coord { Coord() }

    func makeUIView(context: Context) -> SCNView {
        let v = Kit3D.view()
        let s = EmblemBuild.scene()
        let c = context.coordinator
        let top = SCNCylinder(radius: 2.0, height: 0.12)
        top.radialSegmentCount = 96
        top.materials = [Kit3D.plain(UIColor(white: 0.1, alpha: 1), rough: 0.3, metal: 0.25)]
        let topN = SCNNode(geometry: top); topN.name = "proc"
        s.rootNode.addChildNode(topN)
        let rim = SCNTorus(ringRadius: 2.0, pipeRadius: 0.05)
        rim.ringSegmentCount = 96
        rim.materials = [Kit3D.metal(EmblemBuild.gold)]
        let rimN = SCNNode(geometry: rim); rimN.name = "proc"
        s.rootNode.addChildNode(rimN)
        // 转盘：深色玻璃 + 一圈金边，慢慢转
        let susan = SCNNode()
        let disc = SCNCylinder(radius: 1.3, height: 0.05)
        disc.radialSegmentCount = 96
        disc.materials = [Kit3D.plain(UIColor(white: 0.17, alpha: 1), rough: 0.12, metal: 0.4)]
        let discN = SCNNode(geometry: disc); discN.name = "proc"
        susan.addChildNode(discN)
        let srim = SCNTorus(ringRadius: 1.3, pipeRadius: 0.025)
        srim.materials = [Kit3D.metal(EmblemBuild.gold)]
        let srimN = SCNNode(geometry: srim); srimN.name = "proc"
        susan.addChildNode(srimN)
        susan.position = SCNVector3(0, 0.09, 0)
        susan.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 26)))
        s.rootNode.addChildNode(susan)
        c.susan = susan
        _ = Kit3D.camera(s, pos: SCNVector3(0, 2.7, 4.1), look: SCNVector3(0, -0.1, 0), fov: 38)
        v.scene = s
        c.set(plates, animated: false)
        // 6.22 换成 Blender 转盘桌（钛底座 + 磨砂转盘）：模型自带的碗拿掉，盘子还是按人数一个个落下来
        let root = s.rootNode
        Scene3DModels.requestWidth("ti_table", width: 4.1, topY: 0.1, drop: ["_Bowl_"]) { [weak susan] m, _ in
            guard let susan else { return }
            root.childNodes(passingTest: { n, _ in n.name == "proc" }).forEach { $0.removeFromParentNode() }
            root.addChildNode(m)
            let rotor = Scene3DModels.parts(m, ["Frosted_Rotor", "Walnut_Inlay"])
            if !rotor.isEmpty { _ = Scene3DModels.regroup(rotor, under: susan, named: "rotor") }
        }
        return v
    }

    func updateUIView(_ v: SCNView, context: Context) {
        context.coordinator.set(plates, animated: true)
    }

    final class Coord {
        var susan: SCNNode?
        var dishes: [SCNNode] = []
        static let foods: [UIColor] = [
            UIColor(red: 0.55, green: 0.23, blue: 0.08, alpha: 1), UIColor(red: 0.85, green: 0.55, blue: 0.2, alpha: 1),
            UIColor(red: 0.35, green: 0.52, blue: 0.22, alpha: 1), UIColor(red: 0.72, green: 0.22, blue: 0.12, alpha: 1),
            UIColor(red: 0.93, green: 0.86, blue: 0.66, alpha: 1), UIColor(red: 0.8, green: 0.4, blue: 0.15, alpha: 1),
        ]

        func spot(_ i: Int, _ n: Int) -> SCNVector3 {
            let outer = min(n, 8)
            if i < outer {
                let a = Float(i) / Float(outer) * .pi * 2
                return SCNVector3(cos(a) * 0.92, 0.05, sin(a) * 0.92)
            }
            let k = n - outer
            let a = Float(i - outer) / Float(max(1, k)) * .pi * 2 + 0.4
            return SCNVector3(cos(a) * (k == 1 ? 0 : 0.38), 0.05, sin(a) * (k == 1 ? 0 : 0.38))
        }

        func plate(_ i: Int) -> SCNNode {
            let n = SCNNode()
            let p = SCNCylinder(radius: 0.27, height: 0.035)
            p.radialSegmentCount = 48
            p.materials = [Kit3D.plain(UIColor(white: 0.93, alpha: 1), rough: 0.25, metal: 0)]
            n.addChildNode(SCNNode(geometry: p))
            let gr = SCNTorus(ringRadius: 0.27, pipeRadius: 0.012)
            gr.materials = [Kit3D.metal(EmblemBuild.gold)]
            n.addChildNode(SCNNode(geometry: gr))
            // 6.30 菜换成写实的一堆（贴真实菜照片）；贴图缺了就还用原来的彩色扁球
            if let mat = DishTex.material(i) {
                let g = DishTex.mound(radius: 0.2, height: 0.09, seed: i)
                g.materials = [mat]
                let fn = SCNNode(geometry: g)
                fn.position = SCNVector3(0, 0.017, 0)
                fn.eulerAngles.y = Float(i) * 1.3
                n.addChildNode(fn)
                return n
            }
            let f = SCNSphere(radius: 0.19)
            f.segmentCount = 32
            f.materials = [Kit3D.plain(Self.foods[i % Self.foods.count], rough: 0.55, metal: 0)]
            let fn = SCNNode(geometry: f)
            fn.scale = SCNVector3(1, 0.42, 1)
            fn.position = SCNVector3(0, 0.04, 0)
            n.addChildNode(fn)
            return n
        }

        func set(_ want: Int, animated: Bool) {
            guard let susan else { return }
            let n = max(0, min(want, 16))
            guard n != dishes.count else { return }
            while dishes.count > n {
                let d = dishes.removeLast()
                d.runAction(.sequence([.group([.scale(to: 0.01, duration: 0.22), .fadeOut(duration: 0.22)]), .removeFromParentNode()]))
            }
            while dishes.count < n {
                let i = dishes.count
                let d = plate(i)
                susan.addChildNode(d)
                dishes.append(d)
                if animated {
                    let p = spot(i, n)
                    d.position = SCNVector3(p.x, p.y + 1.3, p.z)
                    d.opacity = 0
                    let fall = SCNAction.move(to: p, duration: 0.34); fall.timingMode = .easeIn
                    let up = SCNAction.moveBy(x: 0, y: 0.06, z: 0, duration: 0.08); up.timingMode = .easeOut
                    let dn = SCNAction.moveBy(x: 0, y: -0.06, z: 0, duration: 0.08); dn.timingMode = .easeIn
                    d.runAction(.group([.fadeIn(duration: 0.2), .sequence([fall, up, dn])]))
                }
            }
            for (i, d) in dishes.enumerated() {
                let p = spot(i, n)
                if animated && d.opacity > 0.99 { d.runAction(.move(to: p, duration: 0.3)) } else if !animated { d.position = p }
            }
        }
    }
}

// MARK: 领奖台

struct Podium3D: UIViewRepresentable {
    /// 这周排在第几（0 = 第一），不在前三是 -1
    var crown: Int
    /// 改了就重新升一次
    var token: Int

    func makeCoordinator() -> Coord { Coord() }

    func makeUIView(context: Context) -> SCNView {
        let v = Kit3D.view()
        let s = EmblemBuild.scene()
        let c = context.coordinator
        let turn = SCNNode()
        s.rootNode.addChildNode(turn)
        // 左 2、中 1、右 3
        let order = [1, 0, 2]
        let heights: [CGFloat] = [1.45, 1.0, 0.72]
        // 钛与光：第一名亮白金属、第二名钛灰、第三名石墨（不用金、铜）
        let mats = Look.tiNow
            ? [Kit3D.metal(UIColor(white: 0.95, alpha: 1), rough: 0.12, metal: 0.92), Kit3D.metal(UIColor(white: 0.6, alpha: 1), rough: 0.26, metal: 0.9), Kit3D.metal(UIColor(white: 0.3, alpha: 1), rough: 0.32, metal: 0.85)]
            : [Kit3D.metal(EmblemBuild.gold, rough: 0.2), Kit3D.metal(Kit3D.silver, rough: 0.24, metal: 0.9), Kit3D.metal(Kit3D.bronze, rough: 0.3, metal: 0.85)]
        for (slot, place) in order.enumerated() {
            let h = heights[place]
            let base = SCNNode()
            base.position = SCNVector3(Float(slot - 1) * 1.06, 0, 0)
            let box = SCNBox(width: 1.0, height: h, length: 0.9, chamferRadius: 0.05)
            box.materials = [mats[place]]
            let bn = SCNNode(geometry: box)
            bn.position = SCNVector3(0, Float(h / 2), 0)
            base.addChildNode(bn)
            let t = SCNText(string: "\(place + 1)", extrusionDepth: 1.2)
            t.font = UIFont.systemFont(ofSize: 10, weight: .black)
            t.flatness = 0.1
            t.chamferRadius = 0.3
            t.materials = [Kit3D.plain(UIColor(white: 0.08, alpha: 1), rough: 0.4, metal: 0.2)]
            let tn = SCNNode(geometry: t)
            let (mn, mx) = tn.boundingBox
            tn.pivot = SCNMatrix4MakeTranslation((mn.x + mx.x) / 2, (mn.y + mx.y) / 2, 0)
            tn.scale = SCNVector3(0.052, 0.052, 0.052)
            tn.position = SCNVector3(0, Float(h) * 0.62, 0.45)
            base.addChildNode(tn)
            turn.addChildNode(base)
            c.bases.append((base, place, Float(h)))
        }
        turn.runAction(.repeatForever(.sequence([
            .rotateTo(x: 0, y: 0.32, z: 0, duration: 4.5, usesShortestUnitArc: true),
            .rotateTo(x: 0, y: -0.32, z: 0, duration: 4.5, usesShortestUnitArc: true),
        ])))
        c.turn = turn
        _ = Kit3D.camera(s, pos: SCNVector3(0, 1.9, 5.3), look: SCNVector3(0, 0.62, 0), fov: 34)
        v.scene = s
        c.rise(crown)
        c.token = token
        // 6.25 换成 Blender 领奖台（三块台子是分开的零件）：每块挪到对应的台座下面，照样一块块升起来
        Scene3DModels.request("ti_podium", height: 1.45, bottom: SCNVector3(0, 0, 0)) { [weak c, weak turn] m, _ in
            guard let c, let turn else { return }
            turn.addChildNode(m)
            var nb: [(SCNNode, Int, Float)] = []
            for b in c.bases {
                let parts = Scene3DModels.parts(m, ["Rank\(b.1 + 1)_"])
                guard !parts.isEmpty else { m.removeFromParentNode(); return }
                b.0.removeAllActions()
                b.0.scale = SCNVector3(1, 1, 1)
                b.0.childNodes.forEach { $0.removeFromParentNode() }
                let g = Scene3DModels.regroup(parts, under: b.0, named: "rank")
                let (_, mx) = Scene3DModels.bounds(g)
                nb.append((b.0, b.1, mx.y + g.position.y))
            }
            m.removeFromParentNode()
            c.bases = nb
            c.rise(c.crowned)
        }
        return v
    }

    func updateUIView(_ v: SCNView, context: Context) {
        let c = context.coordinator
        if c.token != token || c.crowned != crown { c.token = token; c.rise(crown) }
    }

    final class Coord {
        var turn: SCNNode?
        var bases: [(SCNNode, Int, Float)] = []
        var token = 0
        var crowned = -2
        var crownNode: SCNNode?

        func rise(_ crown: Int) {
            crowned = crown
            crownNode?.removeFromParentNode()
            crownNode = nil
            for (k, b) in bases.enumerated() {
                b.0.removeAllActions()
                b.0.scale = SCNVector3(1, 0.001, 1)
                let up = SCNAction.customAction(duration: 0.7) { n, e in
                    let x = Float(e / 0.7)
                    let ease = 1 - pow(1 - x, 3)
                    n.scale = SCNVector3(1, max(0.001, ease), 1)
                }
                b.0.runAction(.sequence([.wait(duration: 0.15 + Double([1, 0, 2].firstIndex(of: b.1) ?? k) * 0.18), up]))
                if b.1 == crown { crownOn(b.0, top: b.2) }
            }
        }

        private func crownOn(_ base: SCNNode, top: Float) {
            let cn = SCNNode()
            let ring = SCNTorus(ringRadius: 0.26, pipeRadius: 0.05)
            ring.materials = [Kit3D.metal(EmblemBuild.gold, rough: 0.16)]
            cn.addChildNode(SCNNode(geometry: ring))
            for i in 0..<5 {
                let a = Float(i) / 5 * .pi * 2
                let s = SCNSphere(radius: 0.065)
                s.materials = [Kit3D.metal(EmblemBuild.bright, rough: 0.14)]
                let sn = SCNNode(geometry: s)
                sn.position = SCNVector3(cos(a) * 0.26, 0.16, sin(a) * 0.26)
                cn.addChildNode(sn)
                let spike = SCNCone(topRadius: 0, bottomRadius: 0.07, height: 0.16)
                spike.materials = [Kit3D.metal(EmblemBuild.gold, rough: 0.16)]
                let kn = SCNNode(geometry: spike)
                kn.position = SCNVector3(cos(a) * 0.26, 0.08, sin(a) * 0.26)
                cn.addChildNode(kn)
            }
            cn.position = SCNVector3(0, top + 0.9, 0)
            cn.opacity = 0
            cn.eulerAngles = SCNVector3(0.25, 0, 0)
            base.addChildNode(cn)
            crownNode = cn
            let drop = SCNAction.move(to: SCNVector3(0, top + 0.2, 0), duration: 0.45); drop.timingMode = .easeIn
            let bob = SCNAction.repeatForever(.sequence([.moveBy(x: 0, y: 0.06, z: 0, duration: 0.9), .moveBy(x: 0, y: -0.06, z: 0, duration: 0.9)]))
            cn.runAction(.sequence([.wait(duration: 1.0), .group([.fadeIn(duration: 0.25), drop]), bob]))
            cn.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 5)))
        }
    }
}

// MARK: 小确幸罐子

struct JoyJar3D: UIViewRepresentable {
    var count: Int
    var drop: Int
    var shake: Int

    func makeCoordinator() -> Coord { Coord() }

    func makeUIView(context: Context) -> SCNView {
        let v = Kit3D.view()
        let s = EmblemBuild.scene()
        s.physicsWorld.gravity = SCNVector3(0, -7, 0)
        let c = context.coordinator
        c.scene = s
        let jar = SCNNode()
        s.rootNode.addChildNode(jar)
        // 6.5.2 真的透明的玻璃：正面几乎看穿，只有边上（斜着看的地方）反光，像真的玻璃罐
        // （6.5.0 用的 PBR 玻璃整面反射环境光，看起来是一个灰色的不透明桶，里面的星星都被挡住了）
        let glass = SCNMaterial()
        glass.lightingModel = .blinn
        glass.diffuse.contents = UIColor(white: 1, alpha: 0.03)
        glass.specular.contents = UIColor(white: 1, alpha: 0.9)
        glass.shininess = 0.92
        glass.reflective.contents = EmblemBuild.env
        glass.fresnelExponent = 2.6
        glass.transparencyMode = .dualLayer
        glass.isDoubleSided = true
        glass.writesToDepthBuffer = false
        let tube = SCNTube(innerRadius: 0.95, outerRadius: 1.0, height: 2.1)
        tube.radialSegmentCount = 72
        tube.materials = [glass]
        jar.addChildNode(SCNNode(geometry: tube))
        let bottom = SCNCylinder(radius: 1.0, height: 0.06)
        bottom.materials = [glass]
        let bn = SCNNode(geometry: bottom); bn.position = SCNVector3(0, -1.05, 0)
        jar.addChildNode(bn)
        for (y, r) in [(Float(1.05), CGFloat(0.05)), (Float(-1.05), CGFloat(0.03))] {
            let rim = SCNTorus(ringRadius: 0.99, pipeRadius: r)
            rim.ringSegmentCount = 72
            rim.materials = [Kit3D.metal(EmblemBuild.gold)]
            let rn = SCNNode(geometry: rim); rn.position = SCNVector3(0, y, 0)
            jar.addChildNode(rn)
        }
        // 罐子的物理：一圈看不见的墙 + 底（转不动、不会被星星推开）
        for i in 0..<18 {
            let a = Float(i) / 18 * .pi * 2
            let w = SCNNode()
            // 6.5.1 墙做厚（往外长 0.4），星星掉得快也穿不过去
            // 6.5.3 看不见的墙往上多高一截（摇罐子时星星跳得再高也会落回罐子里，不会飞出去）
            w.position = SCNVector3(cos(a) * 1.17, 1.4, sin(a) * 1.17)
            w.eulerAngles = SCNVector3(0, -a + .pi / 2, 0)
            w.physicsBody = SCNPhysicsBody(type: .static, shape: SCNPhysicsShape(geometry: SCNBox(width: 0.5, height: 5.2, length: 0.4, chamferRadius: 0), options: nil))
            s.rootNode.addChildNode(w)
        }
        let floor = SCNNode()
        // 6.5.1 底做成 1 个单位厚（顶面还在 -1.02），以前 0.08 太薄，星星直接穿过去掉没了
        floor.position = SCNVector3(0, -1.52, 0)
        floor.physicsBody = SCNPhysicsBody(type: .static, shape: SCNPhysicsShape(geometry: SCNBox(width: 2.6, height: 1.0, length: 2.6, chamferRadius: 0), options: nil))
        s.rootNode.addChildNode(floor)
        c.jar = jar
        let rig = SCNNode()
        s.rootNode.addChildNode(rig)
        _ = Kit3D.camera(s, pos: SCNVector3(0, 1.5, 5.0), look: SCNVector3(0, -0.15, 0), fov: 38, parent: rig)
        rig.runAction(.repeatForever(.sequence([
            .rotateTo(x: 0, y: 0.3, z: 0, duration: 5, usesShortestUnitArc: true),
            .rotateTo(x: 0, y: -0.3, z: 0, duration: 5, usesShortestUnitArc: true),
        ])))
        v.scene = s
        c.lastDrop = drop
        c.lastShake = shake
        c.known = min(count, 60)
        c.fill(c.known)
        return v
    }

    func updateUIView(_ v: SCNView, context: Context) {
        let c = context.coordinator
        if drop != c.lastDrop { c.lastDrop = drop; c.known += 1; c.spawn(sparkle: true) }
        // 6.5.2 页面打开时记录还没读出来（count 先是 0），读出来以后把差的星星补上
        let want = min(count, 60)
        if want > c.known { c.fill(want - c.known); c.known = want }
        if shake != c.lastShake { c.lastShake = shake; c.shakeAll() }
    }

    final class Coord {
        var scene: SCNScene?
        var jar: SCNNode?
        var stars: [SCNNode] = []
        var lastDrop = 0, lastShake = 0
        /// 已经放进去（或排着队要放）的星星数
        var known = 0
        lazy var star: SCNGeometry = {
            let g = SCNShape(path: Kit3D.starPath(0.17, 0.075), extrusionDepth: 0.07)
            g.chamferRadius = 0.015
            // 钛与光：星星是会发一点光的白金属
            g.materials = [Look.tiNow ? EmblemBuild.material(UIColor(white: 0.96, alpha: 1), emission: 0.12, rough: 0.16, metal: 0.85) : Kit3D.metal(EmblemBuild.gold, rough: 0.2)]
            return g
        }()

        func fill(_ n: Int) {
            guard let root = scene?.rootNode, n > 0 else { return }
            var steps: [SCNAction] = []
            // .run 在 SceneKit 的渲染线程上跑；星星数组只在主线程改
            for _ in 0..<n { steps.append(.wait(duration: 0.05)); steps.append(.run { [weak self] _ in DispatchQueue.main.async { self?.spawn(sparkle: false) } }) }
            root.runAction(.sequence(steps))
        }

        func spawn(sparkle: Bool) {
            guard let s = scene else { return }
            if stars.count >= 80, let old = stars.first { old.removeFromParentNode(); stars.removeFirst() }
            let n = SCNNode(geometry: star)
            n.position = SCNVector3(Float.random(in: -0.45...0.45), 1.5, Float.random(in: -0.45...0.45))
            n.eulerAngles = SCNVector3(Float.random(in: 0...6), Float.random(in: 0...6), Float.random(in: 0...6))
            let b = SCNPhysicsBody(type: .dynamic, shape: SCNPhysicsShape(geometry: SCNBox(width: 0.3, height: 0.3, length: 0.08, chamferRadius: 0.02), options: nil))
            b.mass = 0.05
            b.friction = 0.8
            b.restitution = 0.15
            b.angularDamping = 0.35
            b.continuousCollisionDetectionThreshold = 0.05
            n.physicsBody = b
            s.rootNode.addChildNode(n)
            stars.append(n)
            b.applyTorque(SCNVector4(Float.random(in: -1...1), 1, Float.random(in: -1...1), 0.02), asImpulse: true)
            guard sparkle else { return }
            let ps = SCNParticleSystem()
            ps.birthRate = 160
            ps.emissionDuration = 0.15
            ps.loops = false
            ps.particleLifeSpan = 0.7
            ps.particleSize = 0.035
            ps.particleColor = Look.tiNow ? UIColor(white: 1, alpha: 1) : UIColor(red: 1, green: 0.85, blue: 0.35, alpha: 1)
            ps.particleVelocity = 1.4
            ps.spreadingAngle = 180
            ps.blendMode = .additive
            ps.isLightingEnabled = false
            n.addParticleSystem(ps)
        }

        func shakeAll() {
            jar?.runAction(.sequence([
                .rotateTo(x: 0, y: 0, z: 0.08, duration: 0.07), .rotateTo(x: 0, y: 0, z: -0.08, duration: 0.1),
                .rotateTo(x: 0, y: 0, z: 0.05, duration: 0.1), .rotateTo(x: 0, y: 0, z: 0, duration: 0.08),
            ]))
            for n in stars {
                n.physicsBody?.applyForce(SCNVector3(Float.random(in: -0.06...0.06), Float.random(in: 0.12...0.28), Float.random(in: -0.06...0.06)), asImpulse: true)
            }
        }
    }
}
