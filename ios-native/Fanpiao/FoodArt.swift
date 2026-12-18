import SwiftUI
import UIKit

// MARK: - 6.15 食物图片（ChatGPT 画的）
//
// 两套图，都在 Assets.xcassets 里，按食物 id 取：
// - Foods3D/f3d_<id>：3D 小物件（透明底，216px @3x = 72pt），放在每一行食物名前面
// - FoodsPhoto/fph_<id>：黑底真实摄影（600px），垫在首页「下一顿」大卡片的玻璃下面
// 没有图的食物（用户自己加的）什么都不画，排版和以前一样。

enum FoodArt {
    private static var cache: [String: UIImage?] = [:]

    /// 只有食物库里的 77 种（和几个喝的）有图，用户自己加的返回 nil
    static func icon(_ id: String) -> UIImage? { load("f3d_" + id) }
    static func photo(_ id: String) -> UIImage? { load("fph_" + id) }

    private static func load(_ name: String) -> UIImage? {
        if let hit = cache[name] { return hit }
        let img = UIImage(named: name)
        cache[name] = img
        return img
    }

    /// 一顿里挑一样当「主角」放大图：有照片的里面热量最高的那样（油、水、咖啡这些不当主角）
    static func hero(_ items: [MealItem]) -> String? {
        let skip: Set<String> = ["oil", "x_water", "x_coffee", "x_creatine", "x_fishoil", "dried_veg"]
        return items
            .filter { !skip.contains($0.id) && photo($0.id) != nil }
            .max { $0.kcal < $1.kcal }?.id
    }
}

/// 食物名前面的 3D 小图。没有图时不占位置
struct FoodIcon: View {
    let id: String
    var size: CGFloat = 34
    var body: some View {
        if let img = FoodArt.icon(id) {
            Image(uiImage: img)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: size, height: size)
                // 一点点影子，让小物件「放」在玻璃上
                .shadow(color: .black.opacity(0.45), radius: 3, x: 0, y: 2)
                .accessibilityHidden(true)
        }
    }
}

/// 垫在「下一顿」大卡片玻璃下面的照片：
/// 整张图虚化铺满（玻璃把后面的颜色透出来），右上角再放一张清楚的、往左往下慢慢淡掉，字压在暗的那一边。
struct HeroPhoto<S: Shape>: View {
    let id: String?
    let shape: S
    @Environment(\.accessibilityReduceTransparency) private var reduceT

    var body: some View {
        if let id, let img = FoodArt.photo(id), !reduceT {
            GeometryReader { g in
                let w = g.size.width, h = g.size.height
                let side = min(w * 0.54, max(h * 0.5, 160))
                ZStack(alignment: .topTrailing) {
                    // 玻璃后面：同一张图放大、很虚，只留颜色
                    Image(uiImage: img)
                        .resizable().scaledToFill()
                        .frame(width: w, height: h)
                        .blur(radius: 34, opaque: true)
                        .saturation(1.25)
                        .opacity(0.42)
                    // 压暗左下，让字更清楚
                    LinearGradient(colors: [.black.opacity(0.0), .black.opacity(0.55)],
                                   startPoint: .topTrailing, endPoint: .bottomLeading)
                    // 主角：右上角清楚的一张，往左、往下淡掉
                    Image(uiImage: img)
                        .resizable().scaledToFill()
                        .frame(width: side, height: side)
                        .mask {
                            RadialGradient(stops: [
                                .init(color: .black, location: 0),
                                .init(color: .black.opacity(0.75), location: 0.36),
                                .init(color: .clear, location: 0.66),
                            ], center: UnitPoint(x: 0.6, y: 0.42), startRadius: 0, endRadius: side * 0.62)
                        }
                        .offset(x: side * 0.16, y: -side * 0.12)
                        .opacity(0.78)
                }
                .frame(width: w, height: h, alignment: .topTrailing)
            }
            .clipShape(shape)
            .allowsHitTesting(false)
            .transition(.opacity)
            .id(id)
        }
    }
}

extension View {
    /// 卡片里垫一张食物照片（放在 glassCard / glassIn 前面用：照片在玻璃上面、字下面）
    func heroPhoto<S: Shape>(_ items: [MealItem], in shape: S) -> some View {
        self.background { HeroPhoto(id: FoodArt.hero(items), shape: shape) }
    }
}

// MARK: - 6.17 首页卡片底图（GPT 画的）：压在卡片底色上、字下面，只在右下角露出来，左上放字的地方保持暗
struct CardArt: View {
    let name: String
    let r: CGFloat
    var strength: Double = 1
    var body: some View {
        if let ui = UIImage(named: name) {
            let shape = RoundedRectangle(cornerRadius: r, style: .continuous)
            // 6.18.4 图贴着右下角铺（又宽又矮的卡片不会把右下角的钛币、水波裁掉），提亮一点，左上只压暗一半
            GeometryReader { g in
                Image(uiImage: ui).resizable().scaledToFill()
                    .frame(width: g.size.width, height: g.size.height, alignment: .bottomTrailing)
                    .clipped()
            }
            .contrast(1.25).brightness(0.05).saturation(1.15)
            .clipShape(shape)
            .mask(LinearGradient(stops: [.init(color: .black.opacity(0.5), location: 0), .init(color: .black.opacity(0.9), location: 0.5), .init(color: .black, location: 1)],
                                 startPoint: .topLeading, endPoint: .bottomTrailing))
            .opacity(strength)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

extension View {
    /// 放在 .glassCard 前面：图就在卡片底色之上、内容之下（钛银、黑金两种界面都看得到）
    func cardArt(_ name: String?, r: CGFloat, strength: Double = 1) -> some View {
        self.background { if let name { CardArt(name: name, r: r, strength: strength) } }
    }
}
