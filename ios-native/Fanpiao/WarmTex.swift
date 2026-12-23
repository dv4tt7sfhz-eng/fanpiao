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

/// 整页是真材料的标签页：往下滑了以后状态栏下面压暗，卡片上的字不和时间叠在一起
struct WarmScrollFade: ViewModifier {
    let on: Bool
    @State private var scrolled = false
    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Bool.self) { g in g.contentOffset.y + g.contentInsets.top > 24 } action: { _, v in
                withAnimation(.easeOut(duration: 0.2)) { scrolled = v }
            }
            .overlay { if on { WarmTopFade().opacity(scrolled ? 1 : 0) } }
    }
}

/// 食物的小图：有图用图；没图的用名字猜一张对得上的；再没有就是一块刻着第一个字的小木牌
struct FoodThumb: View {
    let id: String
    let name: String
    var size: CGFloat = 40
    var body: some View {
        if let img = FoodArt.icon(id) ?? FoodArt.guess(name) {
            Image(uiImage: img).resizable().interpolation(.high).scaledToFit().frame(width: size, height: size)
                .shadow(color: .black.opacity(0.5), radius: 3, x: -1, y: 2)
                .accessibilityHidden(true)
        } else {
            let s = RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
            Text(String(name.prefix(1))).font(.system(size: size * 0.42, weight: .heavy)).foregroundStyle(Color(hex: 0xe6c48a).opacity(0.85))
                .frame(width: size * 0.9, height: size * 0.9)
                .background { Image("sh_plank").resizable().scaledToFill().frame(width: size * 0.9, height: size * 0.9).brightness(-0.12).clipShape(s) }
                .overlay { s.strokeBorder(Color(hex: 0xe6c48a).opacity(0.28), lineWidth: 0.8) }
                .frame(width: size, height: size)
                .accessibilityHidden(true)
        }
    }
}

/// 一块木板当底（记一笔、食物库的每一行）
struct WarmPlank: View {
    var r: CGFloat = 16
    var name = "tx_shelfback"
    var body: some View {
        let s = RoundedRectangle(cornerRadius: r, style: .continuous)
        WarmTexFill(name: name).clipShape(s)
            .overlay { s.strokeBorder(LinearGradient(colors: [Color(hex: 0xffdfb4).opacity(0.22), Color(hex: 0xffdfb4).opacity(0.05)], startPoint: .topTrailing, endPoint: .bottomLeading), lineWidth: 0.8) }
    }
}

/// 牛皮纸价签：数字印在纸上
struct KraftTag: View {
    let value: String
    let unit: String
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(value).font(.system(size: 19, weight: .black)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            Text(unit).font(.system(size: 10.5, weight: .bold)).opacity(0.75).lineLimit(1).fixedSize()
        }
        .foregroundStyle(Warm.inkOnPaper)
        .padding(.leading, 22).padding(.trailing, 9)
        .frame(width: 112, height: 44)
        .background { Image("tx_tag").resizable().accessibilityHidden(true) }
        .shadow(color: .black.opacity(0.5), radius: 4, x: -2, y: 3)
    }
}

/// 名次：前三名是旧铜币，后面的只写数字
struct CoinRank: View {
    let n: Int
    var body: some View {
        Text("\(n)").font(.system(size: n <= 3 ? 16 : 15, weight: .black)).monospacedDigit()
            .foregroundStyle(n <= 3 ? Color(hex: 0x3a1a0a) : Warm.ink3)
            .shadow(color: n <= 3 ? Color(hex: 0xffd3ab).opacity(0.7) : .clear, radius: 0, y: 0.8)
            .frame(width: 30, height: 30)
            .background {
                if n <= 3 {
                    ZStack {
                        WarmTexFill(name: "m_copper").clipShape(Circle())
                        Circle().fill(LinearGradient(colors: [.white.opacity(0.28), .black.opacity(0.35)], startPoint: .topTrailing, endPoint: .bottomLeading))
                        Circle().strokeBorder(LinearGradient(colors: [Color(hex: 0xffd9b5), Color(hex: 0x6b3a20)], startPoint: .topTrailing, endPoint: .bottomLeading), lineWidth: 1.6)
                    }
                    .shadow(color: .black.opacity(0.5), radius: 2.5, x: -1, y: 2)
                }
            }
    }
}

// MARK: - 小票、饭票：真的纸

private struct OnPaperKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    /// 这一块是印在旧纸上的：字、记号、虚线都用深褐色的墨
    var onPaper: Bool {
        get { self[OnPaperKey.self] }
        set { self[OnPaperKey.self] = newValue }
    }
}

/// 纸上的墨色（钱、热量、蛋白在米色纸上也看得清）
enum Paper {
    static var on: Bool { Warm.tex }
    static let ink = Color(hex: 0x33200f)
    static let ink2 = Color(hex: 0x33200f).opacity(0.74)
    static let ink3 = Color(hex: 0x33200f).opacity(0.56)
    static let money = Color(hex: 0x9a5200)
    static let kcal = Color(hex: 0x55661f)
    static let pro = Color(hex: 0xb0381a)
    static let warn = Color(hex: 0xa8321a)
}

/// 旧小票纸：上边平、下边撕成锯齿
struct PaperReceiptBG: View {
    var body: some View {
        ZStack {
            WarmTexFill(name: "tx_receipt")
            // 右上那盏灯：左下暗一点
            LinearGradient(colors: [.white.opacity(0.05), Color(hex: 0x3a2208).opacity(0.28)], startPoint: .topTrailing, endPoint: .bottomLeading)
        }
        .clipShape(Zigzag())
        .overlay { Zigzag().stroke(Color(hex: 0x7a5a34).opacity(0.5), lineWidth: 0.6) }
        .compositingGroup()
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
    var shade = true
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
        .shadow(color: .black.opacity(shade ? (pressed ? 0.35 : 0.55) : 0), radius: pressed ? 3 : 9, x: -2, y: pressed ? 1 : 6)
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
                .frame(height: 38)
                .padding(.horizontal, -8)
                .padding(.top, -15)
                .shadow(color: .black.opacity(0.85), radius: 5, x: -2, y: 6)
                .shadow(color: .black.opacity(0.6), radius: 14, x: -4, y: 14)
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
            // 绘境画的旧纸：整张铺，毛边留着（图是透明底）
            .background { Image("tx_paper").resizable().padding(-1.5).accessibilityHidden(true) }
            .rotationEffect(.degrees(tilt))
            .shadow(color: .black.opacity(0.55), radius: 2.5, x: -1, y: 2)
    }
}

// MARK: - 3D 物件换贴图

enum WarmObj {
    /// 换过材料的物件：这周 = 铜管，囤货 = 旧木架，我的 = 黄铜陀螺仪，设置 = 铸铁齿轮，每元蛋白 = 旧铜币（模型文件里已经换好贴图），水杯本来就是玻璃
    static func has(_ o: TiObj) -> Bool { [.week, .stock, .me, .settings, .value, .water].contains(o) }

    /// 水杯：模型里的水在 SceneKit 里是全透明的（看着像空杯子），在杯子里加半杯看得见的水：暖灯透过来是琥珀色
    static func water(_ n: SCNNode) {
        guard let cup = n.childNodes.first, cup.childNode(withName: "clearWater", recursively: false) == nil else { return }
        // 模型自带的那份水几乎看不见，还会盖在新的水前面：藏掉
        cup.enumerateHierarchy { x, _ in
            guard let g = x.geometry, !g.materials.isEmpty else { return }
            if g.materials.allSatisfy({ ($0.name ?? "").hasPrefix("Water") }) { x.isHidden = true }
        }
        let none = SCNMaterial(); none.lightingModel = .constant; none.colorBufferWriteMask = []; none.writesToDepthBuffer = false
        // 水身：贴着杯子内壁，下窄上宽。写深度，杯子后壁就不会再给水蒙一层白
        let body = SCNCone(topRadius: 0.63, bottomRadius: 0.60, height: 0.91); body.radialSegmentCount = 96
        let side = waterMat(waterSide); side.writesToDepthBuffer = true
        body.materials = [side, none, none]
        let w = SCNNode(geometry: body); w.position = SCNVector3(0, -0.33, 0); w.name = "clearWater"; w.renderingOrder = -2
        cup.addChildNode(w)
        // 水面：几乎透明，只有边上一圈亮线
        let top = SCNCylinder(radius: 0.63, height: 0.004); top.radialSegmentCount = 96
        let face = waterMat(waterTop); face.writesToDepthBuffer = false
        top.materials = [none, face, none]
        let t = SCNNode(geometry: top); t.position = SCNVector3(0, 0.127, 0); t.renderingOrder = -1
        cup.addChildNode(t)
    }

    /// 水后面的压花玻璃（缩小一点，线条挤在一起时不会闪）
    private static let waterBack: UIImage? = {
        guard let i = UIImage(named: "bg_drink_w") else { return nil }
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = true
        let z = CGSize(width: 603, height: 663)
        return UIGraphicsImageRenderer(size: z, format: f).image { _ in i.draw(in: CGRect(origin: .zero, size: z)) }
    }()

    private static func waterMat(_ code: String) -> SCNMaterial {
        let m = SCNMaterial(); m.lightingModel = .constant
        m.diffuse.contents = UIColor.white
        m.shaderModifiers = [.fragment: code]
        if code == waterSide, let i = waterBack { m.setValue(SCNMaterialProperty(contents: i), forKey: "backTex") }
        return m
    }

    /// 6.36 水会把背后的灯光弯过来：左右颠倒、越靠边挤得越紧，两边暗、杯底聚一片光。
    /// 颜色按眼睛看到的（伽马）算，最后再转回线性；画面底是透明的，要先乘好透明度
    private static let waterSide = """
    #pragma arguments
    texture2d<float> backTex;
    #pragma transparent
    #pragma body
    constexpr sampler bs(filter::linear, address::clamp_to_edge);
    float4 lp = scn_node.inverseModelViewTransform * float4(_surface.position, 1.0);
    float x = normalize((scn_node.modelViewTransform * float4(lp.x, 0.0, lp.z, 0.0)).xyz).x;
    float h = clamp(lp.y / 0.91 + 0.5, 0.0, 1.0);
    float2 uv = float2(0.64 - (x * 0.22 + x * x * x * 0.176), 0.40 - h * 0.26);
    float3 c = pow(max(backTex.sample(bs, uv).rgb, float3(0.0)), float3(1.0 / 2.2));
    float l = dot(c, float3(0.3, 0.6, 0.1));
    c = mix(l * float3(1.0, 0.97, 0.91), c, 0.66) * 1.25 + 0.03 * float3(1.0, 0.94, 0.84);
    c *= 1.0 - 0.62 * smoothstep(0.70, 1.0, abs(x));
    float a1 = (x - 0.70) / 0.03, a2 = (x + 0.78) / 0.022, a3 = (x + 0.25) / 0.34, a4 = h / 0.13;
    c += (exp(-a1 * a1) * smoothstep(0.0, 0.15, h) * 0.6 + exp(-a2 * a2) * 0.35) * float3(1.0, 0.95, 0.86);
    c += exp(-a3 * a3) * exp(-a4 * a4) * 0.34 * float3(1.0, 0.90, 0.72);
    float a = 0.9;
    _output.color = float4(pow(clamp(c, 0.0, 1.0) * a, float3(2.2)), a);
    """

    private static let waterTop = """
    #pragma transparent
    #pragma body
    float4 lp = scn_node.inverseModelViewTransform * float4(_surface.position, 1.0);
    float rr = length(lp.xz) / 0.63;
    float cz = (scn_node.modelViewTransform * float4(0.0, 0.0, 0.0, 1.0)).z;
    float far = clamp((cz - _surface.position.z) / 0.63, -1.0, 1.0);
    float ring = smoothstep(0.95, 0.985, rr) * (0.45 + 0.4 * smoothstep(-1.0, 0.2, -far));
    float a = clamp(0.06 + 0.26 * smoothstep(-0.1, 1.0, far) + ring, 0.0, 0.9);
    float3 c = mix(float3(1.0, 0.93, 0.82), float3(1.0, 0.96, 0.88), ring);
    _output.color = float4(pow(c * a, float3(2.2)), a);
    """

    /// 别的物件形状不动，整个染成旧黄铜（冷白的光也变暖）
    static func brass(_ n: SCNNode) {
        let c = UIColor(red: 1, green: 0.76, blue: 0.45, alpha: 1)
        n.enumerateHierarchy { x, _ in x.geometry?.materials.forEach { $0.multiply.contents = c } }
    }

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

    /// 金属反光用的环境：暗的暖色房间 + 几块竖着的灯箱，竖着的铜管上才会有一条条亮光（以前上下一个样，看着像陶土）
    static let env: UIImage? = UIImage(named: "m_env")

    /// 右上一盏暖灯，左后一点点轮廓光
    static func scene() -> SCNScene {
        let s = SCNScene()
        s.lightingEnvironment.contents = env ?? EmblemBuild.envTi
        s.lightingEnvironment.intensity = 1.6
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
        let brass = mat("m_brass", rough: 0.22, sx: 2, sy: 0.3)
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
            let cu = mat("m_copper", rough: 0.23, sx: 1, sy: max(0.2, h * 0.7))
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
                let halo = SCNPlane(width: 0.36, height: 0.36)
                let hm = SCNMaterial(); hm.lightingModel = .constant; hm.diffuse.contents = glow; hm.blendMode = .alpha
                hm.writesToDepthBuffer = false; hm.readsFromDepthBuffer = false; hm.isDoubleSided = true
                let n = TiObjBuild.node(halo, hm, SCNVector3(x, ty + 0.03, 0))
                n.constraints = [SCNBillboardConstraint()]; n.renderingOrder = 10
                root.addChildNode(n)
            }
        }
        // 低一点头，看得见管口
        let holder = SCNNode(); root.position = SCNVector3(0, -0.02, 0); holder.addChildNode(root)
        root.eulerAngles = SCNVector3(0.34, 0, 0)
        root.scale = SCNVector3(1.26, 1.26, 1.26)
        return (holder, any ? lit : nil)
    }

    /// 管口的光晕：边上是全透明的（画面底是透明的，用「加亮」混合会露出黑方块）
    private static let glow: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 96, height: 96)).image { ctx in
        let cs = CGColorSpaceCreateDeviceRGB()
        func c(_ a: CGFloat) -> CGColor { UIColor(red: 1, green: 0.66, blue: 0.24, alpha: a).cgColor }
        let g = CGGradient(colorsSpace: cs, colors: [c(0.5), c(0.17), c(0.04), c(0)] as CFArray, locations: [0, 0.3, 0.62, 1])!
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
