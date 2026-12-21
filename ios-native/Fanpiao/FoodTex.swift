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
