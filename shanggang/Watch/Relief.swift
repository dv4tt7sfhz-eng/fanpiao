import SwiftUI
import SceneKit
import ImageIO

// 手表上的立体照片：和手机同一种文件，图小一点。手指左右拖会转，手腕歪一点也跟着转
@MainActor enum Relief {
    private struct Head: Decodable {
        struct L: Decodable { var c: [Int], d: [Int], a: [Int]?, lo: Float, hi: Float, g: [Int], r: [Float] }
        var w: Float, h: Float, a: Float, b: Float, f: Float, p: Float, lim: [Float], layers: [L]
    }
    private static var kept: [String: ReliefTurn] = [:]
    static func open(_ n: String) -> ReliefTurn? {
        if let t = kept[n] { return t }
        guard let u = Bundle.main.url(forResource: "w-" + n, withExtension: "s3d"), let data = try? Data(contentsOf: u), data.count > 8, data.prefix(4) == Data("S3D1".utf8) else { return nil }
        let len = Int(data[4]) | Int(data[5]) << 8 | Int(data[6]) << 16 | Int(data[7]) << 24, at = 8 + len
        guard data.count >= at, let q = try? JSONDecoder().decode(Head.self, from: data.subdata(in: 8..<at)), q.lim.count == 2 else { return nil }
        func img(_ r: [Int]) -> CGImage? { guard r.count == 2, at + r[0] + r[1] <= data.count, let s = CGImageSourceCreateWithData(data.subdata(in: at + r[0]..<at + r[0] + r[1]) as CFData, nil) else { return nil }; return CGImageSourceCreateImageAtIndex(s, 0, nil) }
        let scene = SCNScene(), spin = SCNNode(); scene.background.contents = UIColor.black; spin.position = SCNVector3(0, 0, -q.p); scene.rootNode.addChildNode(spin)
        for (i, l) in q.layers.enumerated() {
            guard l.r.count == 4, let c = img(l.c), let d = img(l.d).flatMap(gray) else { return nil }
            var pic = c; if let a = l.a { guard let m = img(a), let x = cut(c, m) else { return nil }; pic = x }
            let gw = min(d.w, 84), gh = min(d.h, 84); var v: [SCNVector3] = [], t: [CGPoint] = [], e: [Int32] = []
            for y in 0...gh { for x in 0...gw {
                let u = Float(x) / Float(gw), s = Float(y) / Float(gh), z = 1 / ((d.at(u, s) * (l.hi - l.lo) + l.lo) * q.a + q.b); var X = (l.r[0] + u * (l.r[2] - l.r[0]) - 0.5) / q.f * z, Y = ((l.r[1] + s * (l.r[3] - l.r[1]) - 0.5) * q.h / q.w) / q.f * z
                if l.a == nil { if x == 0 || x == gw { X *= 2.5 }; if y == 0 || y == gh { Y *= 2.5 } }      // 墙和地往外多铺一点，转过去才不会露底
                v.append(SCNVector3(X, -Y, q.p - z)); t.append(CGPoint(x: CGFloat(u), y: CGFloat(s)))
            } }
            for y in 0..<gh { for x in 0..<gw { let o = Int32(y * (gw + 1) + x), b = o + Int32(gw + 1); e += [o, b, b + 1, o, b + 1, o + 1] } }
            let g = SCNGeometry(sources: [SCNGeometrySource(vertices: v), SCNGeometrySource(textureCoordinates: t)], elements: [SCNGeometryElement(indices: e, primitiveType: .triangles)]), m = SCNMaterial()
            m.lightingModel = .constant; m.diffuse.contents = UIImage(cgImage: pic); m.isDoubleSided = true; m.writesToDepthBuffer = false; m.readsFromDepthBuffer = false; m.blendMode = .alpha; g.materials = [m]
            let k = SCNNode(geometry: g); k.renderingOrder = i; spin.addChildNode(k)
        }
        let cam = SCNNode(), c = SCNCamera(); c.projectionDirection = .horizontal; c.fieldOfView = CGFloat(2 * atan(0.5 / q.f) * 180 / .pi); c.zNear = 0.05; c.zFar = 60; cam.camera = c; scene.rootNode.addChildNode(cam)
        let r = ReliefTurn(scene: scene, eye: cam, spin: spin, lim: q.lim[1]); if kept.count > 3 { kept.removeAll() }; kept[n] = r; return r
    }
    private struct Gray { var w: Int, h: Int, b: [UInt8]
        func at(_ u: Float, _ v: Float) -> Float { let x = max(0, min(Float(w - 1), u * Float(w) - 0.5)), y = max(0, min(Float(h - 1), v * Float(h) - 0.5)), i = Int(x), j = Int(y), i1 = min(w - 1, i + 1), j1 = min(h - 1, j + 1), p = x - Float(i), q = y - Float(j); func g(_ a: Int, _ c: Int) -> Float { Float(b[c * w + a]) / 255 }; return (g(i, j) * (1 - p) + g(i1, j) * p) * (1 - q) + (g(i, j1) * (1 - p) + g(i1, j1) * p) * q }
    }
    private static func gray(_ im: CGImage) -> Gray? {
        let cs = CGColorSpaceCreateDeviceGray(), w = im.width, h = im.height; var b = [UInt8](repeating: 0, count: w * h); let i = im.copy(colorSpace: cs) ?? im
        let ok = b.withUnsafeMutableBytes { p -> Bool in guard let c = CGContext(data: p.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: cs, bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }; c.interpolationQuality = .none; c.draw(i, in: CGRect(x: 0, y: 0, width: w, height: h)); return true }
        return ok ? Gray(w: w, h: h, b: b) : nil
    }
    // 人的照片按边剪下来，旁边是透明的
    private static func cut(_ c: CGImage, _ a: CGImage) -> CGImage? {
        let w = c.width, h = c.height; guard let g = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
        g.draw(a.copy(colorSpace: CGColorSpaceCreateDeviceGray()) ?? a, in: CGRect(x: 0, y: 0, width: w, height: h)); guard let m = g.makeImage() else { return nil }
        guard let o = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let box = CGRect(x: 0, y: 0, width: w, height: h); o.clip(to: box, mask: m); o.draw(c, in: box); return o.makeImage()
    }
}
// 每一格往想去的角度靠一点
final class ReliefTurn: NSObject, SCNSceneRendererDelegate, @unchecked Sendable {
    let scene: SCNScene, eye: SCNNode, spin: SCNNode, lim: Float
    var drag: Float = 0, hold = false
    private var now: Float = 0, last: TimeInterval = 0, rest = SIMD2<Float>(0, 0), known = false
    private let fixed: Float? = { let a = ProcessInfo.processInfo.arguments; return a.firstIndex(of: "-sgTurn").flatMap { $0 + 1 < a.count ? Float(a[$0 + 1].trimmingCharacters(in: .whitespaces)) : nil } }()
    init(scene: SCNScene, eye: SCNNode, spin: SCNNode, lim: Float) { self.scene = scene; self.eye = eye; self.spin = spin; self.lim = lim }
    func renderer(_ r: SCNSceneRenderer, updateAtTime t: TimeInterval) {
        let dt = Float(min(0.1, max(0.001, t - last))); last = t
        if let fixed { spin.eulerAngles = SCNVector3(0, fixed * lim * .pi / 180, 0); return }
        let g = WristLean.now; if !known, g != .zero { rest = g; known = true }; rest += (g - rest) * min(1, dt * 0.5)
        if !hold { drag *= exp(-dt * 1.6) }
        let want = max(-1, min(1, drag + (g.x - rest.x) * 1.6)); now += (want - now) * min(1, dt * 9); spin.eulerAngles = SCNVector3(max(-0.09, min(0.09, (g.y - rest.y) * 0.2)), now * lim * .pi / 180, 0)
    }
}
enum WristLean { nonisolated(unsafe) static var now = SIMD2<Float>(0, 0) }
struct ReliefPic: View {
    var id: String
    @State private var from: Float?
    var body: some View {
        if let r = Relief.open(id) {
            SceneView(scene: r.scene, pointOfView: r.eye, options: [.rendersContinuously], preferredFramesPerSecond: 30, antialiasingMode: .none, delegate: r).aspectRatio(1.5, contentMode: .fit).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 6).onChanged { g in if from == nil { from = r.drag; r.hold = true }; r.drag = max(-1, min(1, (from ?? 0) - Float(g.translation.width) / 70)) }.onEnded { _ in from = nil; r.hold = false })
                .accessibilityHidden(true)
        } else { Image("m-" + id).resizable().scaledToFit() }
    }
}
