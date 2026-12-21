import SceneKit
import UIKit

// MARK: - 6.30「吃了」动画的写实贴图
// food3d.usdz 里每个网格一个材质（f_bowl、f_bun…），SceneKit 读不出 USDZ 里的贴图（和管饭猫一样），
// 所以按材质名把 Models3D/FoodTex 里的照片贴图挂上：碗是青花蓝边白瓷，蛋壳、馒头皮、烤鸡皮、西兰花是生图模型生成的写实照片，
// 牛奶盒印着「饭票牛奶」。饭票（ticket）还是原来的红金材质，不动。

enum FoodTex {
    struct Spec { let tex: String; let rough: CGFloat; let normal: CGFloat; let coat: CGFloat }
    static let specs: [String: Spec] = [
        "f_bowl": Spec(tex: "ftex_bowl", rough: 0.14, normal: 0, coat: 0.6),
        "f_bun": Spec(tex: "ftex_bun", rough: 0.8, normal: 0.6, coat: 0),
        "f_egg": Spec(tex: "ftex_egg", rough: 0.6, normal: 0.4, coat: 0),
        "f_chicken": Spec(tex: "ftex_chicken", rough: 0.34, normal: 0.6, coat: 0.3),
        "f_bone": Spec(tex: "ftex_bone", rough: 0.5, normal: 0, coat: 0),
        "f_broc": Spec(tex: "ftex_broc", rough: 0.75, normal: 0.9, coat: 0),
        "f_stem": Spec(tex: "ftex_stem", rough: 0.55, normal: 0, coat: 0),
        "f_milk": Spec(tex: "ftex_milk", rough: 0.42, normal: 0, coat: 0),
    ]
    /// 材质名没读出来时，按物体名找（按顺序，先长的）
    static let byNode: [(String, String)] = [
        ("broc_crown", "f_broc"), ("broc_branch", "f_stem"), ("broccoli", "f_stem"), ("drum_", "f_bone"), ("drumstick", "f_chicken"),
        ("bowl", "f_bowl"), ("rice", "f_bun"), ("egg", "f_egg"), ("milk", "f_milk"),
    ]

    static func image(_ name: String, _ ext: String = "jpg") -> UIImage? {
        Bundle.main.path(forResource: name, ofType: ext).flatMap { UIImage(contentsOfFile: $0) }
    }

    static func key(for m: SCNMaterial, node: SCNNode) -> String? {
        let raw = m.name ?? ""
        if let k = specs.keys.first(where: { raw.contains($0) }) { return k }
        let names = [node.name ?? "", node.parent?.name ?? ""]
        for (prefix, k) in byNode where names.contains(where: { $0.hasPrefix(prefix) }) { return k }
        return nil
    }

    static func apply(_ root: SCNNode) {
        var hit = 0
        root.enumerateHierarchy { n, _ in
            guard let g = n.geometry else { return }
            for m in g.materials {
                guard let k = key(for: m, node: n), let sp = specs[k], let img = image(sp.tex) else { continue }
                m.lightingModel = .physicallyBased
                m.diffuse.contents = img
                m.diffuse.wrapS = .repeat; m.diffuse.wrapT = .repeat
                m.diffuse.mipFilter = .linear
                m.metalness.contents = 0.0
                if k == "f_bowl", let r = image("ftex_bowl_r", "png") {
                    m.roughness.contents = r
                } else {
                    m.roughness.contents = sp.rough
                }
                if sp.normal > 0, let nm = image(sp.tex + "_n") {
                    m.normal.contents = nm
                    m.normal.intensity = sp.normal
                    m.normal.wrapS = .repeat; m.normal.wrapT = .repeat
                }
                if sp.coat > 0 {
                    m.clearCoat.contents = sp.coat
                    m.clearCoatRoughness.contents = 0.06
                }
                hit += 1
            }
        }
        NSLog("fp3d: food textures %d", hit)
    }
}

// MARK: - 6.30 聚餐圆桌：盘子里的菜换成写实的一堆菜
// 以前是一个压扁的彩色球。现在是一堆有起伏的菜（顶上平着贴图，不会像球那样在顶上挤成一点），
// 贴的是生图模型生成的真实菜照片：红烧肉、番茄炒蛋、蒜蓉青菜、宫保鸡丁、白米饭、糖醋排骨。
enum DishTex {
    static let names = ["pork", "tomegg", "greens", "kungpao", "rice", "ribs"]
    static let rough: [CGFloat] = [0.28, 0.4, 0.3, 0.3, 0.55, 0.26]
    private static var cache: [Int: SCNMaterial] = [:]

    static func material(_ i: Int) -> SCNMaterial? {
        let k = i % names.count
        if let m = cache[k] { return m }
        guard let img = FoodTex.image("dtex_" + names[k]) else { return nil }
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = img
        m.diffuse.mipFilter = .linear
        m.metalness.contents = 0.0
        m.roughness.contents = rough[k]
        if let n = FoodTex.image("dtex_" + names[k] + "_n") { m.normal.contents = n; m.normal.intensity = 0.7 }
        if k != 4 { m.clearCoat.contents = 0.35; m.clearCoatRoughness.contents = 0.12 }   // 酱汁的光
        cache[k] = m
        return m
    }

    /// 一堆菜：圆底、中间鼓、边上有点不平；贴图从正上方平着投下来
    static func mound(radius r: Float, height h: Float, seed: Int) -> SCNGeometry {
        let rings = 14, segs = 40
        var pos: [SCNVector3] = [], uv: [CGPoint] = [], idx: [Int32] = []
        func bump(_ a: Float, _ t: Float) -> Float {
            let s = Float(seed) * 1.7
            return 1 + 0.07 * sin(a * 5 + s) * t + 0.05 * sin(a * 9 + s * 2.3) * t + 0.04 * cos(a * 3 - s) * t
        }
        func height(_ t: Float, _ a: Float) -> Float {
            let dome = pow(max(0, 1 - t * t), 0.55)
            let lumps = 1 + 0.12 * sin(a * 6 + Float(seed)) * sin(t * 7) + 0.08 * cos(a * 11 + Float(seed) * 3) * sin(t * 5)
            return h * dome * lumps
        }
        pos.append(SCNVector3(0, height(0, 0), 0)); uv.append(CGPoint(x: 0.5, y: 0.5))
        for i in 1...rings {
            let t = Float(i) / Float(rings)
            for j in 0..<segs {
                let a = Float(j) / Float(segs) * .pi * 2
                let rr = r * t * bump(a, t)
                let x = cos(a) * rr, z = sin(a) * rr
                pos.append(SCNVector3(x, height(t, a), z))
                uv.append(CGPoint(x: CGFloat(0.5 + x / (r * 2.4)), y: CGFloat(0.5 + z / (r * 2.4))))
            }
        }
        for j in 0..<segs { idx += [0, Int32(1 + (j + 1) % segs), Int32(1 + j)] }
        for i in 0..<(rings - 1) {
            let a0 = 1 + i * segs, b0 = 1 + (i + 1) * segs
            for j in 0..<segs {
                let j2 = (j + 1) % segs
                idx += [Int32(a0 + j), Int32(a0 + j2), Int32(b0 + j2), Int32(a0 + j), Int32(b0 + j2), Int32(b0 + j)]
            }
        }
        // 法线：按相邻三角形平均
        var nrm = [SCNVector3](repeating: SCNVector3(0, 0, 0), count: pos.count)
        func sub(_ a: SCNVector3, _ b: SCNVector3) -> SCNVector3 { SCNVector3(a.x - b.x, a.y - b.y, a.z - b.z) }
        var k = 0
        while k < idx.count {
            let i0 = Int(idx[k]), i1 = Int(idx[k + 1]), i2 = Int(idx[k + 2])
            let u = sub(pos[i1], pos[i0]), v = sub(pos[i2], pos[i0])
            let c = SCNVector3(u.y * v.z - u.z * v.y, u.z * v.x - u.x * v.z, u.x * v.y - u.y * v.x)
            for q in [i0, i1, i2] { nrm[q] = SCNVector3(nrm[q].x + c.x, nrm[q].y + c.y, nrm[q].z + c.z) }
            k += 3
        }
        nrm = nrm.map { (n: SCNVector3) -> SCNVector3 in
            let l = max(sqrt(n.x * n.x + n.y * n.y + n.z * n.z), 1e-6)
            let o = SCNVector3(n.x / l, n.y / l, n.z / l)
            return o.y < 0 ? SCNVector3(-o.x, -o.y, -o.z) : o
        }
        let g = SCNGeometry(sources: [SCNGeometrySource(vertices: pos), SCNGeometrySource(normals: nrm), SCNGeometrySource(textureCoordinates: uv)],
                            elements: [SCNGeometryElement(indices: idx, primitiveType: .triangles)])
        return g
    }
}
