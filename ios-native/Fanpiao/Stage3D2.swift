import SwiftUI
import SceneKit

// MARK: - 6.3 专属功能里的真 3D 小场景（和金色标志用同一套金属材质、同一个「摄影棚」打光）

/// 1 分钟正念吃饭：金属金球 + 一圈斜着的光环，跟着呼吸变大变小、慢慢转
struct GoldOrb3D: UIViewRepresentable {
    var scale: Double

    func makeCoordinator() -> Coord { Coord() }

    func makeUIView(context: Context) -> SCNView {
        let v = SCNView(frame: .zero, options: [SCNView.Option.preferredRenderingAPI.rawValue: SCNRenderingAPI.metal.rawValue])
        v.backgroundColor = .clear
        v.isOpaque = false
        v.antialiasingMode = .multisampling4X
        v.rendersContinuously = true
        v.isPlaying = true
        v.isUserInteractionEnabled = false
        let s = EmblemBuild.scene()
        let sphere = SCNSphere(radius: 1)
        sphere.segmentCount = 96
        sphere.materials = [EmblemBuild.material(EmblemBuild.gold, emission: 0.04, rough: 0.16, metal: 0.88)]
        let ball = SCNNode(geometry: sphere)
        ball.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 14)))
        s.rootNode.addChildNode(ball)
        let torus = SCNTorus(ringRadius: 1.42, pipeRadius: 0.028)
        torus.materials = [EmblemBuild.material(EmblemBuild.bright, emission: 0.2, rough: 0.18, metal: 0.9)]
        let tilt = SCNNode()
        tilt.eulerAngles = SCNVector3(1.15, 0, 0.28)
        let ring = SCNNode(geometry: torus)
        ring.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 9)))
        tilt.addChildNode(ring)
        s.rootNode.addChildNode(tilt)
        let cam = SCNNode()
        cam.camera = SCNCamera()
        cam.camera!.fieldOfView = 40
        cam.position = SCNVector3(0, 0, 5.4)
        s.rootNode.addChildNode(cam)
        v.scene = s
        v.pointOfView = cam
        context.coordinator.ball = ball
        context.coordinator.tilt = tilt
        return v
    }

    func updateUIView(_ v: SCNView, context: Context) {
        let k = Float(scale)
        context.coordinator.ball?.scale = SCNVector3(k, k, k)
        context.coordinator.tilt?.scale = SCNVector3(k, k, k)
    }

    final class Coord {
        var ball: SCNNode?
        var tilt: SCNNode?
    }
}

/// 抽签：黑漆签筒 + 金边，里面一把签。摇的时候筒会晃，签会「噌」地跳出来一根
struct LotTube3D: UIViewRepresentable {
    var shake: Int
    var pop: Int

    func makeCoordinator() -> Coord { Coord() }

    func makeUIView(context: Context) -> SCNView {
        let v = SCNView(frame: .zero, options: [SCNView.Option.preferredRenderingAPI.rawValue: SCNRenderingAPI.metal.rawValue])
        v.backgroundColor = .clear
        v.isOpaque = false
        v.antialiasingMode = .multisampling4X
        v.rendersContinuously = true
        v.isPlaying = true
        v.isUserInteractionEnabled = false
        let s = EmblemBuild.scene()
        let gold = EmblemBuild.material(EmblemBuild.gold, emission: 0.04, rough: 0.2, metal: 0.85)
        let lacquer = SCNMaterial()
        lacquer.lightingModel = .physicallyBased
        lacquer.diffuse.contents = UIColor(white: 0.1, alpha: 1)
        lacquer.metalness.contents = 0.25
        lacquer.roughness.contents = 0.3
        let wood = SCNMaterial()
        wood.lightingModel = .physicallyBased
        wood.diffuse.contents = UIColor(red: 0.93, green: 0.8, blue: 0.52, alpha: 1)
        wood.roughness.contents = 0.55

        let holder = SCNNode()
        holder.eulerAngles = SCNVector3(0.2, 0, 0)
        let tube = SCNTube(innerRadius: 0.6, outerRadius: 0.7, height: 2)
        tube.radialSegmentCount = 64
        tube.materials = [lacquer]
        holder.addChildNode(SCNNode(geometry: tube))
        let bottom = SCNCylinder(radius: 0.7, height: 0.06)
        bottom.materials = [lacquer]
        let bn = SCNNode(geometry: bottom); bn.position = SCNVector3(0, -1, 0)
        holder.addChildNode(bn)
        for (y, r) in [(Float(1), CGFloat(0.06)), (Float(0.25), CGFloat(0.035)), (Float(-0.95), CGFloat(0.05))] {
            let t = SCNTorus(ringRadius: 0.68, pipeRadius: r)
            t.materials = [gold]
            let n = SCNNode(geometry: t); n.position = SCNVector3(0, y, 0)
            holder.addChildNode(n)
        }
        // 签
        var sticks: [SCNNode] = []
        for i in 0..<9 {
            let b = SCNBox(width: 0.12, height: 2.3, length: 0.03, chamferRadius: 0.012)
            b.materials = [wood]
            let n = SCNNode(geometry: b)
            let a = Float(i) / 9 * .pi * 2
            n.position = SCNVector3(cos(a) * 0.32, 0.3, sin(a) * 0.32)
            n.eulerAngles = SCNVector3(Float.random(in: -0.08...0.08), a, Float.random(in: -0.1...0.1))
            // 签头一圈金
            let tip = SCNBox(width: 0.125, height: 0.18, length: 0.032, chamferRadius: 0.01)
            tip.materials = [gold]
            let tn = SCNNode(geometry: tip); tn.position = SCNVector3(0, 1.08, 0)
            n.addChildNode(tn)
            holder.addChildNode(n)
            sticks.append(n)
        }
        s.rootNode.addChildNode(holder)
        let cam = SCNNode()
        cam.camera = SCNCamera()
        cam.camera!.fieldOfView = 38
        cam.position = SCNVector3(0, 1.0, 6.2)
        cam.look(at: SCNVector3(0, 0.35, 0))
        s.rootNode.addChildNode(cam)
        v.scene = s
        v.pointOfView = cam
        let c = context.coordinator
        c.holder = holder
        c.sticks = sticks
        c.shake = shake
        c.pop = pop
        holder.runAction(.repeatForever(.sequence([.rotateBy(x: 0, y: 0.25, z: 0, duration: 2.5), .rotateBy(x: 0, y: -0.25, z: 0, duration: 2.5)])), forKey: "idle")
        // 6.22 换成 Blender 签筒（17 根签是分开的零件，照样能一根根跳出来）
        Scene3DModels.request("ti_lottery", height: 2.6, bottom: SCNVector3(0, -1.05, 0)) { [weak c, weak holder] m, k in
            guard let c, let holder else { return }
            let ss = Scene3DModels.parts(m, ["Bamboo_"])
            guard !ss.isEmpty else { return }
            holder.childNodes.forEach { $0.removeFromParentNode() }
            holder.addChildNode(m)
            c.sticks = ss
            c.raised = nil
            c.unit = CGFloat(1 / k)
        }
        return v
    }

    func updateUIView(_ v: SCNView, context: Context) {
        let c = context.coordinator
        if shake != c.shake {
            c.shake = shake
            let w: [CGFloat] = [-0.28, 0.32, -0.26, 0.22, -0.12, 0]
            var acts: [SCNAction] = []
            for (k, z) in w.enumerated() {
                let prev: CGFloat = k == 0 ? 0 : w[k - 1]
                let a = SCNAction.rotateBy(x: 0, y: 0, z: z - prev, duration: 0.08)
                a.timingMode = .easeInEaseOut
                acts.append(a)
            }
            c.holder?.runAction(.sequence(acts))
            for st in c.sticks {
                let up = SCNAction.moveBy(x: 0, y: CGFloat.random(in: 0.05...0.18) * c.unit, z: 0, duration: 0.1)
                st.runAction(.sequence([.wait(duration: Double.random(in: 0...0.2)), up, up.reversed()]))
            }
        }
        if pop != c.pop {
            c.pop = pop
            // 上一根落回去，再跳出一根新的
            if let old = c.raised {
                let down = SCNAction.moveBy(x: 0, y: -1.3 * c.unit, z: 0, duration: 0.2); down.timingMode = .easeIn
                old.runAction(down)
            }
            guard let st = c.sticks.randomElement() else { return }
            let up = SCNAction.moveBy(x: 0, y: 1.3 * c.unit, z: 0, duration: 0.32); up.timingMode = .easeOut
            let wob = SCNAction.sequence([.rotateBy(x: 0.18, y: 0, z: 0, duration: 0.12), .rotateBy(x: -0.18, y: 0, z: 0, duration: 0.2)])
            st.runAction(.group([up, wob]))
            c.raised = st
        }
    }

    final class Coord {
        var holder: SCNNode?
        var sticks: [SCNNode] = []
        var raised: SCNNode?
        var shake = 0
        var pop = 0
        /// 换成模型后，签在模型里的 1 个单位 = 场景里多少（模型被缩放过）
        var unit: CGFloat = 1
    }
}

/// 6.3.4 电锅：黑漆锅身 + 金边 + 金色锅盖，煮的时候盖子一跳一跳、冒白气
struct CookPot3D: UIViewRepresentable {
    var cooking: Bool

    func makeCoordinator() -> Coord { Coord() }

    func makeUIView(context: Context) -> SCNView {
        let v = SCNView(frame: .zero, options: [SCNView.Option.preferredRenderingAPI.rawValue: SCNRenderingAPI.metal.rawValue])
        v.backgroundColor = .clear
        v.isOpaque = false
        v.antialiasingMode = .multisampling4X
        v.rendersContinuously = true
        v.isPlaying = true
        v.isUserInteractionEnabled = false
        let s = EmblemBuild.scene()
        let gold = EmblemBuild.material(EmblemBuild.gold, emission: 0.04, rough: 0.2, metal: 0.85)
        let lacquer = SCNMaterial()
        lacquer.lightingModel = .physicallyBased
        lacquer.diffuse.contents = UIColor(white: 0.11, alpha: 1)
        lacquer.metalness.contents = 0.3
        lacquer.roughness.contents = 0.28
        let holder = SCNNode()
        holder.eulerAngles = SCNVector3(0.22, 0, 0)
        let body = SCNCylinder(radius: 1, height: 1.1)
        body.radialSegmentCount = 72
        body.materials = [lacquer]
        holder.addChildNode(SCNNode(geometry: body))
        for (y, r) in [(Float(0.3), CGFloat(0.045)), (Float(-0.55), CGFloat(0.06)), (Float(0.55), CGFloat(0.05))] {
            let t = SCNTorus(ringRadius: 1.0, pipeRadius: r)
            t.materials = [gold]
            let n = SCNNode(geometry: t); n.position = SCNVector3(0, y, 0)
            holder.addChildNode(n)
        }
        for x in [Float(-1.08), Float(1.08)] {
            let hb = SCNBox(width: 0.22, height: 0.12, length: 0.36, chamferRadius: 0.05)
            hb.materials = [gold]
            let n = SCNNode(geometry: hb); n.position = SCNVector3(x, 0.38, 0)
            holder.addChildNode(n)
        }
        let lid = SCNNode()
        let dome = SCNSphere(radius: 1.02)
        dome.segmentCount = 64
        dome.materials = [EmblemBuild.material(UIColor(white: 0.16, alpha: 1), emission: 0, rough: 0.25, metal: 0.4)]
        let dn = SCNNode(geometry: dome); dn.scale = SCNVector3(1, 0.3, 1)
        lid.addChildNode(dn)
        let knob = SCNSphere(radius: 0.14)
        knob.materials = [gold]
        let kn = SCNNode(geometry: knob); kn.position = SCNVector3(0, 0.34, 0)
        lid.addChildNode(kn)
        lid.position = SCNVector3(0, 0.56, 0)
        holder.addChildNode(lid)
        let steam = SCNNode(); steam.position = SCNVector3(0, 1.0, 0)
        holder.addChildNode(steam)
        s.rootNode.addChildNode(holder)
        let cam = SCNNode()
        cam.camera = SCNCamera()
        cam.camera!.fieldOfView = 36
        cam.position = SCNVector3(0, 1.5, 5.6)
        cam.look(at: SCNVector3(0, 0.15, 0))
        s.rootNode.addChildNode(cam)
        v.scene = s
        v.pointOfView = cam
        holder.runAction(.repeatForever(.sequence([.rotateBy(x: 0, y: 0.3, z: 0, duration: 3), .rotateBy(x: 0, y: -0.3, z: 0, duration: 3)])))
        let c = context.coordinator
        c.lid = lid
        c.steam = steam
        c.apply(cooking)
        // 6.22 换成 Blender 电锅（玻璃锅盖、钛锅身、底座）：锅盖的几个零件并成一个节点，照样一跳一跳
        Scene3DModels.request("ti_cooker", height: 1.7, bottom: SCNVector3(0, -0.75, 0)) { [weak c, weak holder] m, _ in
            guard let c, let holder else { return }
            holder.childNodes.filter { $0 !== c.steam }.forEach { $0.removeFromParentNode() }
            holder.addChildNode(m)
            let lidParts = Scene3DModels.parts(m, ["Tempered_Glass", "Rolled_Lid_Rim", "Lid_Knob", "Lid_Seal", "Knob_Collar", "Knob_Seal", "Steam_Vent"])
            if !lidParts.isEmpty {
                let g = Scene3DModels.regroup(lidParts, under: holder, named: "lid")
                let (_, mx) = Scene3DModels.bounds(holder)
                c.steam?.position = SCNVector3(0, mx.y + 0.15, 0)
                c.lid = g
                let was = c.on; c.on = nil; c.apply(was ?? false)
            }
        }
        return v
    }

    func updateUIView(_ v: SCNView, context: Context) {
        context.coordinator.apply(cooking)
    }

    final class Coord {
        var lid: SCNNode?
        var steam: SCNNode?
        var on: Bool?
        func apply(_ cooking: Bool) {
            guard cooking != on else { return }
            on = cooking
            lid?.removeAction(forKey: "bob")
            steam?.removeAllParticleSystems()
            guard cooking else { return }
            let up = SCNAction.moveBy(x: 0, y: 0.08, z: 0, duration: 0.12); up.timingMode = .easeOut
            let down = SCNAction.moveBy(x: 0, y: -0.08, z: 0, duration: 0.14); down.timingMode = .easeIn
            lid?.runAction(.repeatForever(.sequence([up, down, .wait(duration: 0.5)])), forKey: "bob")
            let sp = SCNParticleSystem()
            sp.birthRate = 14
            sp.particleLifeSpan = 1.6
            sp.particleSize = 0.22
            sp.particleColor = UIColor.white.withAlphaComponent(0.14)
            sp.emitterShape = SCNSphere(radius: 0.2)
            sp.birthLocation = .volume
            sp.blendMode = .additive
            sp.isLightingEnabled = false
            sp.particleVelocity = 0.6
            sp.particleVelocityVariation = 0.2
            sp.emittingDirection = SCNVector3(0, 1, 0)
            sp.spreadingAngle = 18
            sp.propertyControllers = [.size: SCNParticlePropertyController(animation: {
                let a = CAKeyframeAnimation(); a.values = [0.15, 0.6]; a.duration = 1.6; return a
            }()), .opacity: SCNParticlePropertyController(animation: {
                let a = CAKeyframeAnimation(); a.values = [0.0, 0.8, 0.0]; a.keyTimes = [0, 0.25, 1]; a.duration = 1.6; return a
            }())]
            steam?.addParticleSystem(sp)
        }
    }
}

/// 6.3.4 立体金币（里程碑金牌）：转的时候看得到厚度的边
struct Coin3D<Face: View>: View, Animatable {
    var angle: Double
    let size: CGFloat
    var thickness: CGFloat = 10
    var lit: Bool = true
    @ViewBuilder var face: Face

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    var body: some View {
        let r = angle * .pi / 180
        let c = CGFloat(cos(r)), s = CGFloat(sin(r))
        let sx = max(0.02, abs(c))
        ZStack {
            ForEach(0..<9, id: \.self) { k in
                Circle()
                    .fill(lit ? hx(k % 2 == 0 ? 0x9a6a00 : 0xb98200) : hx(0x2a2a2c))
                    .frame(width: size, height: size)
                    .scaleEffect(x: sx, y: 1)
                    .offset(x: s * thickness * (CGFloat(k) / 8 - 0.5))
            }
            Group {
                if c >= 0 { face } else {
                    Circle().fill(lit ? hx(0xc99400) : hx(0x2c2c2e))
                        .overlay(Image(systemName: "star.fill").font(.system(size: size * 0.32, weight: .black)).foregroundStyle(lit ? hx(0xfff1b0) : PS.ink3))
                }
            }
            .frame(width: size, height: size)
            .scaleEffect(x: sx, y: 1)
            .offset(x: s * thickness * 0.5 * (c >= 0 ? 1 : -1))
        }
        .frame(width: size + thickness, height: size)
    }
}
