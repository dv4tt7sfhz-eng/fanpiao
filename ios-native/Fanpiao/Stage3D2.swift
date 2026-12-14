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
        torus.materials = [EmblemBuild.material(UIColor(red: 1, green: 0.86, blue: 0.45, alpha: 1), emission: 0.2, rough: 0.18, metal: 0.9)]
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
            // 签头一点红（像真的签）
            let tip = SCNBox(width: 0.125, height: 0.18, length: 0.032, chamferRadius: 0.01)
            let red = SCNMaterial(); red.lightingModel = .physicallyBased; red.diffuse.contents = UIColor(red: 0.85, green: 0.2, blue: 0.15, alpha: 1)
            tip.materials = [red]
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
                let up = SCNAction.moveBy(x: 0, y: CGFloat.random(in: 0.05...0.18), z: 0, duration: 0.1)
                st.runAction(.sequence([.wait(duration: Double.random(in: 0...0.2)), up, up.reversed()]))
            }
        }
        if pop != c.pop {
            c.pop = pop
            // 上一根落回去，再跳出一根新的
            if let old = c.raised {
                let down = SCNAction.moveBy(x: 0, y: -1.3, z: 0, duration: 0.2); down.timingMode = .easeIn
                old.runAction(down)
            }
            guard let st = c.sticks.randomElement() else { return }
            let up = SCNAction.moveBy(x: 0, y: 1.3, z: 0, duration: 0.32); up.timingMode = .easeOut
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
    }
}
