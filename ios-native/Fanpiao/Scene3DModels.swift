import SceneKit

/// 6.22 场景里的代码物件换成 Blender 模型（零件分开命名，能单独动）。
/// 后台读 USDZ（同步读会在模拟器上卡死），读好前先显示代码拼的，读好了当场换上。
enum Scene3DModels {
    private static let lock = NSLock()
    private static var cache: [String: SCNNode] = [:]
    private static var pending: Set<String> = []

    private static func cached(_ f: String) -> SCNNode? { lock.lock(); defer { lock.unlock() }; return cache[f] }

    /// 读好后在主线程回调：模型（已复制）按 height 归一化、底部中心放在 bottom
    static func request(_ file: String, height: Float, bottom: SCNVector3, done: @escaping (_ model: SCNNode, _ scale: Float) -> Void) {
        lock.lock(); let busy = pending.contains(file); pending.insert(file); lock.unlock()
        DispatchQueue.global(qos: .userInitiated).async {
            if !busy, cached(file) == nil, let url = Bundle.main.url(forResource: file, withExtension: "usdz"),
               let sc = try? SCNScene(url: url, options: [.checkConsistency: false]) {
                let n = SCNNode()
                for c in sc.rootNode.childNodes where c.camera == nil && c.light == nil { n.addChildNode(c) }
                lock.lock(); cache[file] = n; lock.unlock()
            }
            var tries = 0
            while cached(file) == nil && tries < 100 { Thread.sleep(forTimeInterval: 0.1); tries += 1 }
            DispatchQueue.main.async {
                guard let base = cached(file) else { return }
                let m = base.clone()
                let (mn, mx) = bounds(m)
                let h = mx.y - mn.y
                guard h > 0 else { return }
                let k = height / h
                let wrap = SCNNode()
                m.scale = SCNVector3(k, k, k)
                m.position = SCNVector3(bottom.x - (mn.x + mx.x) / 2 * k, bottom.y - mn.y * k, bottom.z - (mn.z + mx.z) / 2 * k)
                wrap.addChildNode(m)
                done(wrap, k)
            }
        }
    }

    /// 读好后按宽度（x 方向）归一化，先去掉 drop 里的零件再量；最高点放在 topY
    static func requestWidth(_ file: String, width: Float, topY: Float, drop: [String] = [], done: @escaping (_ model: SCNNode, _ scale: Float) -> Void) {
        request(file, height: 1, bottom: SCNVector3(0, 0, 0)) { wrap, _ in
            parts(wrap, drop).forEach { $0.removeFromParentNode() }
            guard let m = wrap.childNodes.first else { return }
            m.scale = SCNVector3(1, 1, 1); m.position = SCNVector3(0, 0, 0)
            let (mn, mx) = bounds(m)
            let w = mx.x - mn.x
            guard w > 0 else { return }
            let k = width / w
            m.scale = SCNVector3(k, k, k)
            m.position = SCNVector3(-(mn.x + mx.x) / 2 * k, topY - mx.y * k, -(mn.z + mx.z) / 2 * k)
            done(wrap, k)
        }
    }

    /// 名字里含某段文字的零件
    static func parts(_ root: SCNNode, _ keys: [String]) -> [SCNNode] {
        root.childNodes { n, _ in
            guard let name = n.name else { return false }
            return keys.contains { name.contains($0) }
        }
    }

    /// 把零件挪到一个新节点下，保持它们在世界里的位置不变
    static func regroup(_ nodes: [SCNNode], under parent: SCNNode, named: String) -> SCNNode {
        let g = SCNNode(); g.name = named
        parent.addChildNode(g)
        for n in nodes {
            let t = n.worldTransform
            n.removeFromParentNode()
            g.addChildNode(n)
            n.setWorldTransform(t)
        }
        return g
    }

    static func bounds(_ root: SCNNode) -> (SCNVector3, SCNVector3) {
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
        return (mn, mx)
    }
}
