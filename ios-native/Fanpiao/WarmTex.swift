import SwiftUI
import SceneKit
import UIKit

// MARK: - 6.34 真材料贴图（旧工业感，轻一点、干净高级）
//
// 规矩（用户 12-22 定的方向）：
// - 一页只有一种主材料：首页 = 胡桃木桌面，这周 = 深色钢板 + 铜管，我的柜子 = 旧木架
// - 光一直从右上来；字压在暗的地方；纹理淡，不抢字
// - 琥珀搪瓷只给这一页最要紧的那个按钮
// - 3D 物件一个都不删，只换贴图
// 图都在 Assets/Tex 里，名字固定：以后用绘境重画，直接换同名文件就行，代码不用动。

/// 打开的页面：卡片铺哪种材料（nil = 普通暖玻璃）
private struct WarmTexKey: EnvironmentKey { static let defaultValue: String? = nil }
extension EnvironmentValues {
    var warmTex: String? {
        get { self[WarmTexKey.self] }
        set { self[WarmTexKey.self] = newValue }
    }
}

extension Warm {
    /// 这周、我的柜子用不用真材料（只在钛银界面里换；-fpCold 看改之前）
    static var tex: Bool { on && Look.ti }
    /// 旧纸上的墨
    static let inkOnPaper = Color(hex: 0x3a2413)
    /// 铜：数据条、还没够的那天
    static let copper = Color(hex: 0xb9774a)
}

/// 同一份界面在暖色页和老页面里各用各的颜色（老页面一点不变）
struct WarmInk {
    let on: Bool
    var ink: Color { on ? Warm.ink : PS.ink }
    var ink2: Color { on ? Warm.ink2 : PS.ink2 }
    var ink3: Color { on ? Warm.ink3 : PS.ink3 }
    var pro: Color { on ? Warm.pro : PS.pro }
    var done: Color { on ? Warm.done : PS.done }
    var line: Color { on ? Warm.line : PS.line }
    var water: Color { on ? Warm.water : DrinksRow.blue }
    /// 数据条还没够：铜
    var half: Color { on ? Warm.copper : hx(0xf0a25a) }
}

/// 一张材料图铺满（不拉伸、按中间裁）
struct WarmTexFill: View {
    let name: String
    var body: some View {
        Color.clear.overlay {
            Image(name).resizable().scaledToFill()
        }
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// 整页的底：暖近黑 + 顶上一张大图，往下慢慢沉进黑里
struct WarmPageBG: View {
    let top: String
    var body: some View {
        ZStack(alignment: .top) {
            WarmBG()
            PageTopArt(name: top)
        }
        .ignoresSafeArea()
    }
}

// MARK: - 琥珀搪瓷按钮

/// 搪瓷按钮的一面：铜包边、搪瓷面、右上角一道光、底下一圈厚度；按下去往里沉
struct EnamelFace: View {
    let title: String
    var icon: String = "checkmark"
    var height: CGFloat = 54
    var size: CGFloat = 18
    /// 记好了那一面是鼠尾草绿的搪瓷
    var done = false
    var wide = true
    @Environment(\.tiPressed) private var pressed

    var body: some View {
        let depth: CGFloat = 4
        let top = height - depth
        let ink = done ? Warm.onDone : Warm.onAmber
        Label(title, systemImage: icon)
            .font(.system(size: size, weight: .heavy))
            .foregroundStyle(ink)
            .lineLimit(1)
            .padding(.horizontal, wide ? 0 : 18)
            .frame(maxWidth: wide ? .infinity : nil)
            .frame(height: top)
            .background { plate }
            .offset(y: pressed ? depth - 1 : 0)
            .frame(height: height, alignment: .top)
            // 厚度（按钮的侧面）
            .background {
                Capsule().fill(LinearGradient(colors: done ? [Color(hex: 0x6d7a48), Color(hex: 0x46502c)] : [Color(hex: 0x9a5f18), Color(hex: 0x5c360d)], startPoint: .top, endPoint: .bottom))
            }
        .shadow(color: .black.opacity(pressed ? 0.35 : 0.55), radius: pressed ? 3 : 9, x: -2, y: pressed ? 1 : 6)
        .animation(.spring(response: 0.14, dampingFraction: 0.9), value: pressed)
    }

    private var plate: some View {
        ZStack {
            Capsule().fill(done ? Warm.done : Warm.amber)
            if done {
                Image("tx_enamel").resizable().scaledToFill().saturation(0).blendMode(.softLight).opacity(0.5).clipShape(Capsule())
            } else {
                WarmTexFill(name: "tx_enamel").clipShape(Capsule())
            }
            // 上亮下暗：面是微微鼓起来的
            Capsule().fill(LinearGradient(stops: [
                .init(color: .white.opacity(0.26), location: 0),
                .init(color: .white.opacity(0.03), location: 0.42),
                .init(color: Color(hex: 0x6b3500).opacity(done ? 0.10 : 0.26), location: 1),
            ], startPoint: .top, endPoint: .bottom))
            // 右上角那盏灯的反光
            GeometryReader { g in
                Capsule().fill(.white.opacity(0.5))
                    .frame(width: g.size.width * 0.3, height: 3)
                    .blur(radius: 1.6)
                    .position(x: g.size.width * 0.74, y: 6)
            }
            // 铜包边
            Capsule().strokeBorder(LinearGradient(colors: [Color(hex: 0xffe3ab), Color(hex: 0xa8671f), Color(hex: 0x6d3f10)], startPoint: .topTrailing, endPoint: .bottomLeading), lineWidth: 1.2)
        }
        .overlay { Capsule().fill(.black.opacity(pressed ? 0.12 : 0)) }
        .compositingGroup()
    }
}

/// 行首的小铜牌：图标刻在上面
struct BrassIcon: View {
    let icon: String
    var side: CGFloat = 34
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        Image(systemName: icon).font(.system(size: side * 0.48, weight: .bold)).foregroundStyle(Color(hex: 0x2c1a0b))
            // 刻进去的：下沿一道亮边
            .shadow(color: Color(hex: 0xffe9bf).opacity(0.55), radius: 0, x: 0, y: 0.8)
            .frame(width: side, height: side)
            .background {
                ZStack {
                    WarmTexFill(name: "m_brass").saturation(0.85)
                    LinearGradient(colors: [.white.opacity(0.12), Color(hex: 0x3a2008).opacity(0.5)], startPoint: .topTrailing, endPoint: .bottomLeading)
                }
                .clipShape(shape)
                .overlay { shape.strokeBorder(LinearGradient(colors: [Color(hex: 0xffe7b8).opacity(0.8), Color(hex: 0x5a3713)], startPoint: .topTrailing, endPoint: .bottomLeading), lineWidth: 0.8) }
            }
            .shadow(color: .black.opacity(0.5), radius: 2.5, x: -1, y: 2)
            .accessibilityHidden(true)
    }
}

// MARK: - 旧木架

/// 我的柜子：一层放 3 样，东西真的站在木板上；快没了、快过期的贴一张发黄的纸
struct WarmShelf: View {
    let items: [StockItem]
    let ns: Namespace.ID
    let tap: (StockItem) -> Void
    private let per = 3

    var body: some View {
        let rows = stride(from: 0, to: items.count, by: per).map { Array(items[$0..<min($0 + per, items.count)]) }
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { i, r in
                shelf(r, first: i == 0)
            }
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 6)
        .background {
            let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
            ZStack {
                WarmTexFill(name: "tx_shelfback")
                // 右上那盏灯：右上亮、左下暗
                LinearGradient(colors: [.black.opacity(0), .black.opacity(0.45)], startPoint: .topTrailing, endPoint: .bottomLeading)
            }
            .clipShape(shape)
            // 柜子的边框（内侧有一圈影子，看着是凹进去的）
            .overlay { shape.strokeBorder(.black.opacity(0.55), lineWidth: 10).blur(radius: 8).clipShape(shape) }
            .overlay { shape.strokeBorder(LinearGradient(colors: [Color(hex: 0x8a5f3c), Color(hex: 0x3a2415)], startPoint: .topTrailing, endPoint: .bottomLeading), lineWidth: 2.5) }
            .shadow(color: .black.opacity(0.6), radius: 18, y: 12)
        }
    }

    private func shelf(_ r: [StockItem], first: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(r) { it in
                    Button { tap(it) } label: {
                        FoodIcon(id: it.id, size: 72)
                            .background(alignment: .bottom) {
                                // 东西底下的接触影子（往左下落）
                                Ellipse().fill(.black.opacity(0.7)).frame(width: 58, height: 9).blur(radius: 4).offset(x: -4, y: 2)
                            }
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.press(0.94))
                    .matchedTransitionSource(id: it.id, in: ns)
                    .accessibilityHidden(true)
                }
                fill(r.count)
            }
            .padding(.top, first ? 20 : 14)
            .zIndex(1)
            // 木板：东西的脚落在板面上
            Image("sh_plank").resizable()
                .frame(height: 34)
                .padding(.horizontal, -8)
                .padding(.top, -13)
                .shadow(color: .black.opacity(0.7), radius: 7, x: -2, y: 7)
            HStack(alignment: .top, spacing: 4) {
                ForEach(r) { it in
                    Button { tap(it) } label: { tag(it) }.buttonStyle(.press(0.96))
                }
                fill(r.count)
            }
            .padding(.top, 6).padding(.bottom, 12)
        }
    }

    @ViewBuilder
    private func fill(_ n: Int) -> some View {
        if n < per { ForEach(0..<(per - n), id: \.self) { _ in Color.clear.frame(maxWidth: .infinity).frame(height: 1) } }
    }

    private func tag(_ it: StockItem) -> some View {
        VStack(spacing: 3) {
            Text(it.n).font(.system(size: 13.5, weight: .bold)).foregroundStyle(Warm.ink).lineLimit(1).minimumScaleFactor(0.75)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(Fmt.one(it.left)).font(.system(size: 20, weight: .black)).monospacedDigit().foregroundStyle(Warm.ink)
                Text(unit(it.u)).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Warm.ink2)
            }
            if it.low || it.soon {
                WarmPaperTag(text: it.soon ? StockWords.short(it.exp ?? 0) : L.stockLow, tilt: it.id.count % 2 == 0 ? -2 : 1.5)
            } else {
                Text(L.stockLasts(it.days)).font(.system(size: 12.5, weight: .medium)).foregroundStyle(Warm.ink2).frame(height: 22)
            }
        }
        .shadow(color: .black.opacity(0.7), radius: 4)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    /// 「袋(100g)」→「袋」
    private func unit(_ u: String) -> String {
        let w = u.split(separator: "(").first.map(String.init) ?? u
        return w.split(separator: "（").first.map(String.init) ?? w
    }
}

/// 发黄的小纸条（字是深褐色的墨）
struct WarmPaperTag: View {
    let text: String
    var tilt: Double = -2
    var size: CGFloat = 12.5
    var body: some View {
        Text(text).font(.system(size: size, weight: .heavy)).foregroundStyle(Warm.inkOnPaper).lineLimit(1).minimumScaleFactor(0.8)
            .padding(.horizontal, 9).frame(height: 22)
            .background { WarmTexFill(name: "tx_paper").clipShape(RoundedRectangle(cornerRadius: 2.5)) }
            .rotationEffect(.degrees(tilt))
            .shadow(color: .black.opacity(0.55), radius: 2.5, x: -1, y: 2)
    }
}

// MARK: - 3D 物件换贴图

enum WarmObj {
    /// 换过材料的物件：这周 = 铜管，囤货 = 旧木架（模型文件里已经换好贴图）
    static func has(_ o: TiObj) -> Bool { o == .week || o == .stock }

    /// 贴图材质；tex 是 Assets/Tex 里的图，sx / sy 是横竖各平铺几次
    static func mat(_ tex: String, metal: CGFloat = 1, rough: CGFloat = 0.3, sx: Float = 1, sy: Float = 1) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = UIImage(named: tex) ?? UIColor(red: 0.76, green: 0.5, blue: 0.3, alpha: 1)
        m.diffuse.wrapS = .repeat; m.diffuse.wrapT = .repeat
        m.diffuse.contentsTransform = SCNMatrix4MakeScale(sx, sy, 1)
        m.diffuse.mipFilter = .linear
        m.metalness.contents = metal
        m.roughness.contents = rough
        return m
    }

    /// 金属反光用的暖色环境：顶上一条暖白灯、中间琥珀、夹着暗带
    static let env: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 256, height: 128)).image { ctx in
        let cs = CGColorSpaceCreateDeviceRGB()
        let w = UIColor(red: 1, green: 0.95, blue: 0.86, alpha: 1).cgColor, k = UIColor(red: 0.1, green: 0.07, blue: 0.05, alpha: 1).cgColor
        let a = UIColor(red: 0.86, green: 0.68, blue: 0.48, alpha: 1).cgColor, d = UIColor(red: 0.05, green: 0.035, blue: 0.025, alpha: 1).cgColor
        let f = UIColor(red: 0.2, green: 0.14, blue: 0.1, alpha: 1).cgColor
        let g = CGGradient(colorsSpace: cs, colors: [w, w, k, k, a, a, d, d, f, f] as CFArray, locations: [0, 0.16, 0.24, 0.35, 0.42, 0.56, 0.65, 0.8, 0.9, 1])!
        ctx.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: 128), options: [])
    }

    /// 右上一盏暖灯，左后一点点轮廓光
    static func scene() -> SCNScene {
        let s = SCNScene()
        s.lightingEnvironment.contents = env
        s.lightingEnvironment.intensity = 1.25
        let key = SCNNode(); key.light = SCNLight(); key.light!.type = .directional; key.light!.intensity = 850
        key.light!.color = UIColor(red: 1, green: 0.86, blue: 0.66, alpha: 1)
        key.eulerAngles = SCNVector3(-0.65, 0.6, 0); key.name = "key"; s.rootNode.addChildNode(key)
        let amb = SCNNode(); amb.light = SCNLight(); amb.light!.type = .ambient; amb.light!.intensity = 120
        amb.light!.color = UIColor(red: 1, green: 0.88, blue: 0.74, alpha: 1); s.rootNode.addChildNode(amb)
        let rim = SCNNode(); rim.light = SCNLight(); rim.light!.type = .directional; rim.light!.intensity = 420
        rim.light!.color = UIColor(red: 1, green: 0.72, blue: 0.42, alpha: 1)
        rim.eulerAngles = SCNVector3(Float(-0.15), Float(-2.576), Float(0)); s.rootNode.addChildNode(rim)
        return s
    }

    /// 7 根旧铜管立在铁底座上：高低 = 那天蛋白吃了目标的多少；够了的那天管口亮琥珀色。
    /// 后面那根细铜杆是「够了」的线（目标的九成）；底座上刻着星期几，最右边是今天。
    static func pipes(bars: [Double], labels: [String]) -> (SCNNode, SCNMaterial?) {
        let root = SCNNode()
        let base: Float = -0.52
        func top(_ v: Double) -> Float { base + Float(0.16 + 1.0 * min(1.18, max(0, v))) }
        let brass = mat("m_brass", rough: 0.26, sx: 2, sy: 0.3)
        let iron = SCNMaterial(); iron.lightingModel = .physicallyBased
        iron.diffuse.contents = UIColor(red: 0.15, green: 0.13, blue: 0.115, alpha: 1); iron.metalness.contents = 0.85; iron.roughness.contents = 0.42
        root.addChildNode(TiObjBuild.node(TiObjBuild.box(2.2, 0.24, 0.5, 0.045), iron, SCNVector3(0, base - 0.12, 0)))
        // 底座前面的黄铜牌：星期几
        let plate = SCNPlane(width: 2.06, height: 0.17); plate.cornerRadius = 0.02
        let pm = SCNMaterial(); pm.lightingModel = .physicallyBased; pm.diffuse.contents = plateImage(labels); pm.metalness.contents = 0.2; pm.roughness.contents = 0.5
        root.addChildNode(TiObjBuild.node(plate, pm, SCNVector3(0, base - 0.12, 0.254)))
        // 「够了」的线
        let line = top(0.9)
        let rod = TiObjBuild.node(TiObjBuild.cyl(0.012, 2.16), brass, SCNVector3(0, line, -0.17)); rod.eulerAngles.z = .pi / 2
        root.addChildNode(rod)
        for x in [Float(-1.07), 1.07] {
            let h = line - base
            root.addChildNode(TiObjBuild.node(TiObjBuild.cyl(0.018, CGFloat(h)), brass, SCNVector3(x, base + h / 2, -0.17)))
            root.addChildNode(TiObjBuild.node(TiObjBuild.sphere(0.032), brass, SCNVector3(x, line, -0.17)))
        }
        let amber = UIColor(red: 0.95, green: 0.62, blue: 0.18, alpha: 1)
        let lit = TiObjBuild.light(amber, 1.5)
        var any = false
        for i in 0..<7 {
            let v = i < bars.count ? bars[i] : 0
            let x = Float(i - 3) * 0.29
            let ty = top(v), h = ty - base
            let cu = mat("m_copper", rough: 0.3, sx: 1, sy: max(0.2, h * 0.7))
            cu.diffuse.contentsTransform = SCNMatrix4Translate(cu.diffuse.contentsTransform, Float(i) * 0.37, Float(i) * 0.21, 0)
            let tube = SCNTube(innerRadius: 0.074, outerRadius: 0.096, height: CGFloat(h)); tube.radialSegmentCount = 56
            root.addChildNode(TiObjBuild.node(tube, cu, SCNVector3(x, base + h / 2, 0)))
            // 底下的法兰、管口的一圈边
            let foot = SCNTube(innerRadius: 0.09, outerRadius: 0.132, height: 0.05); foot.radialSegmentCount = 56
            root.addChildNode(TiObjBuild.node(foot, brass, SCNVector3(x, base + 0.025, 0)))
            let lip = SCNTube(innerRadius: 0.074, outerRadius: 0.116, height: 0.045); lip.radialSegmentCount = 56
            root.addChildNode(TiObjBuild.node(lip, brass, SCNVector3(x, ty - 0.012, 0)))
            // 管子里面：没够是黑的，够了亮起来
            let ok = v >= 0.9
            let dark = SCNMaterial(); dark.lightingModel = .constant; dark.diffuse.contents = UIColor(red: 0.05, green: 0.03, blue: 0.02, alpha: 1)
            root.addChildNode(TiObjBuild.node(TiObjBuild.cyl(0.075, 0.004), ok ? lit : dark, SCNVector3(x, ty - (ok ? 0.0 : 0.05), 0)))
            if ok {
                any = true
                let halo = SCNPlane(width: 0.62, height: 0.62)
                let hm = SCNMaterial(); hm.lightingModel = .constant; hm.diffuse.contents = glow; hm.blendMode = .add
                hm.writesToDepthBuffer = false; hm.readsFromDepthBuffer = false; hm.isDoubleSided = true
                let n = TiObjBuild.node(halo, hm, SCNVector3(x, ty + 0.03, 0))
                n.constraints = [SCNBillboardConstraint()]; n.renderingOrder = 10
                root.addChildNode(n)
            }
        }
        // 低一点头，看得见管口
        let holder = SCNNode(); root.position = SCNVector3(0, -0.02, 0); holder.addChildNode(root)
        root.eulerAngles = SCNVector3(0.34, 0, 0)
        return (holder, any ? lit : nil)
    }

    private static let glow: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 96, height: 96)).image { ctx in
        let cs = CGColorSpaceCreateDeviceRGB()
        let g = CGGradient(colorsSpace: cs, colors: [UIColor(red: 0.62, green: 0.36, blue: 0.08, alpha: 1).cgColor, UIColor(red: 0.2, green: 0.1, blue: 0.02, alpha: 1).cgColor, UIColor.black.cgColor] as CFArray, locations: [0, 0.4, 1])!
        ctx.cgContext.setFillColor(UIColor.black.cgColor); ctx.cgContext.fill(CGRect(x: 0, y: 0, width: 96, height: 96))
        ctx.cgContext.drawRadialGradient(g, startCenter: CGPoint(x: 48, y: 48), startRadius: 0, endCenter: CGPoint(x: 48, y: 48), endRadius: 48, options: [])
    }

    private static func plateImage(_ labels: [String]) -> UIImage {
        let W: CGFloat = 824, H: CGFloat = 68
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: W, height: H), format: f).image { ctx in
            if let t = UIImage(named: "m_brass") { t.draw(in: CGRect(x: 0, y: -100, width: W, height: 300)) }
            UIColor(red: 0.16, green: 0.09, blue: 0.04, alpha: 0.55).setFill(); ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
            for (i, s) in labels.prefix(7).enumerated() {
                let today = i == min(6, labels.count - 1)
                let a: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 48, weight: .heavy),
                                                        .foregroundColor: today ? UIColor(red: 1, green: 0.74, blue: 0.3, alpha: 1) : UIColor(red: 1, green: 0.93, blue: 0.8, alpha: 0.92)]
                let z = (s as NSString).size(withAttributes: a)
                // 和上面的管子对齐：管子间隔 0.29，牌子宽 2.06
                let x = W / 2 + CGFloat(i - 3) * 0.29 / 2.06 * W
                (s as NSString).draw(at: CGPoint(x: x - z.width / 2, y: (H - z.height) / 2), withAttributes: a)
            }
        }
    }
}
