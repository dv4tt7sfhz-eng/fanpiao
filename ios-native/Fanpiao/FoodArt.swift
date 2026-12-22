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
    static func icon(_ id: String) -> UIImage? { load("f3d_" + id) ?? dish[id].flatMap { load("f3d_" + $0) } ?? (id.hasPrefix("c_") ? load("f3d_c_meat") : nil) }
    /// 6.33 食堂真菜先借用最像的那张小图（以后可以每样画一张）
    private static let dish: [String: String] = {
        var m: [String: String] = [:]
        for (img, ids) in ["chicken_leg": "lujitui zhaoshao keleji", "chicken_ready": "baiqie huaji", "o_hmj": "dapanji gongbao laziji", "duck_leg": "shaoya", "pork": "paigu shizitou huiguo hongshao",
                           "beef": "xiaochaoniu yangcongniu fanqieniu tudouniu", "fish": "qingzhengyu shaoyukuai suancaiyu", "shrimp": "baizhuoxia huadanxia xilanhuaxia", "egg": "fanqiedan jiucaidan zhengdan",
                           "tofu": "mapo jiachangdoufu doufunao", "dried_tofu": "xianggan", "broccoli": "xilanhua", "greens": "xiaobaicai youmaicai kongxincai xianggucai", "lettuce": "shengcai",
                           "cabbage": "baocai culiubaicai wawacai", "mushroom": "huluobomuer liangbanmuer", "potato": "tudousi", "cucumber": "liangbanhuanggua", "c_veg": "douya doujiao helandou donggua qiezi",
                           "c_rice": "zaliangfan xiaomizhou", "corn": "yumi", "sweetpotato": "hongshu", "baozi_frozen": "shaomai", "tea_egg": "chayedan"] {
            for i in ids.split(separator: " ") { m["c_" + i] = img }
        }
        return m
    }()
    /// 6.35 食物库里没有专门小图的：名字开头对得上才借用（对不上宁可不画，「牛油果」不能画成牛肉）
    private static let words: [(String, String)] = [
        ("鸡胸", "chicken_ready"), ("鸡腿", "chicken_leg"), ("鸡肉", "chicken"), ("鸡蛋", "egg"), ("茶叶蛋", "tea_egg"), ("鸭腿", "duck_leg"), ("鸭肉", "duck_leg"), ("牛肉", "beef"), ("牛里脊", "beef"), ("牛腩", "beef"),
        ("猪肉", "pork"), ("猪里脊", "pork"), ("排骨", "pork"), ("三文鱼", "fish"), ("鲈鱼", "fish"), ("带鱼", "fish"), ("草鱼", "fish"), ("鳕鱼", "fish"), ("虾仁", "shrimp"), ("基围虾", "shrimp"), ("对虾", "shrimp"), ("金枪鱼", "tuna"),
        ("豆腐", "tofu"), ("北豆腐", "tofu"), ("南豆腐", "tofu"), ("香干", "dried_tofu"), ("豆浆", "soymilk"), ("牛奶", "milk"), ("纯牛奶", "milk"), ("脱脂牛奶", "milk_skim"), ("酸奶", "yogurt"),
        ("米饭", "rice"), ("馒头", "bun"), ("全麦面包", "bread_ww"), ("面包", "bread_ww"), ("燕麦", "oats"), ("玉米", "corn"), ("红薯", "sweetpotato"), ("甘薯", "sweetpotato"), ("土豆", "potato"), ("马铃薯", "potato"),
        ("苹果", "apple"), ("香蕉", "banana"), ("橙", "orange"), ("梨", "pear"), ("猕猴桃", "kiwi"), ("番茄", "tomato"), ("西红柿", "tomato"), ("黄瓜", "cucumber"), ("西兰花", "broccoli"), ("胡萝卜", "carrot"),
        ("大白菜", "cabbage"), ("圆白菜", "cabbage"), ("生菜", "lettuce"), ("菠菜", "greens"), ("油菜", "greens"), ("小白菜", "greens"), ("青椒", "pepper"), ("甜椒", "pepper"), ("香菇", "mushroom"), ("蘑菇", "mushroom"), ("花生", "peanut"), ("核桃", "nuts"), ("杏仁", "nuts"), ("腰果", "nuts")]
    private static let not = ["油", "酱", "汁", "粉", "干", "片", "糖", "糕", "汤", "饮", "酥", "脆", "罐", "松", "丸", "肠", "皮", "须", "叶", "奶昔", "饼"]
    static func guess(_ name: String) -> UIImage? {
        guard let w = words.first(where: { name.hasPrefix($0.0) }), !not.contains(where: { name.dropFirst(w.0.count).contains($0) }) else { return nil }
        return load("f3d_" + w.1)
    }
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
    /// 6.26 暖色首页不画这些科幻底图
    @Environment(\.warmUI) private var warm
    var body: some View {
        if !warm, let ui = UIImage(named: name) {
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

// MARK: - 6.20 写实照片（绘境 gpt-image 画的，暗调电影感）：只穿插在几个地方，大部分还是科幻风

/// 首页「下一顿」卡：这一顿的场景照（早餐 / 午餐 / 晚餐），加餐还是用 6.15 的单样食物照
enum MealPhotoScene {
    static func name(slot: String, mode: String) -> String? {
        // 6.27 食堂餐盘照片不要了：旧版首页样式也用新的高级碗装减脂餐
        Warm.meal(slot)
    }
}

/// 场景照铺在卡片上半截、贴右边（照片左边本来就是暗的，放标题正好），往下、往左慢慢淡掉
struct MealScenePhoto<S: Shape>: View {
    let name: String
    let shape: S
    @Environment(\.accessibilityReduceTransparency) private var reduceT

    var body: some View {
        if let img = UIImage(named: name), !reduceT {
            GeometryReader { g in
                let w = g.size.width, h = g.size.height
                let bh = min(h * 0.72, w * 0.5625 * 1.12)
                Image(uiImage: img)
                    .resizable().scaledToFill()
                    .frame(width: w, height: bh, alignment: .trailing)
                    .clipped()
                    .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.5), .init(color: .clear, location: 1)],
                                         startPoint: .top, endPoint: .bottom))
                    .mask(LinearGradient(stops: [.init(color: .black.opacity(0.45), location: 0), .init(color: .black, location: 0.55)],
                                         startPoint: .leading, endPoint: .trailing))
                    .opacity(0.92)
                    .frame(width: w, height: h, alignment: .top)
            }
            .clipShape(shape)
            .allowsHitTesting(false)
            .transition(.opacity)
            .id(name)
        }
    }
}

extension View {
    /// 下一顿卡片：有场景照就垫场景照，没有（加餐）就垫单样食物照
    @ViewBuilder
    func mealScene<S: Shape>(_ meal: Meal, left: [MealItem], in shape: S) -> some View {
        self.modifier(MealSceneBG(meal: meal, left: left, shape: shape))
    }
}

/// 照片铺满（按指定的对齐方式贴边）
struct PhotoFill: View {
    let name: String
    var alignment: Alignment = .center
    var body: some View {
        if let ui = UIImage(named: name) {
            GeometryReader { g in
                Image(uiImage: ui).resizable().scaledToFill()
                    .frame(width: g.size.width, height: g.size.height, alignment: alignment)
                    .clipped()
            }
            .accessibilityHidden(true)
        } else {
            Color.black
        }
    }
}

/// Norg「记一餐」那种卡：照片从右边进来、往左慢慢变黑，左边放字
struct PhotoBleedCard<Content: View>: View {
    let photo: String
    var height: CGFloat = 196
    var radius: CGFloat = 26
    @ViewBuilder var content: Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        ZStack(alignment: .leading) {
            Color.black
            PhotoFill(name: photo, alignment: .trailing)
                .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black.opacity(0.5), location: 0.32), .init(color: .black, location: 0.62)],
                                     startPoint: .leading, endPoint: .trailing))
            LinearGradient(stops: [.init(color: .clear, location: 0.55), .init(color: .black.opacity(0.55), location: 1)], startPoint: .top, endPoint: .bottom)
            content.padding(18)
        }
        .frame(height: height)
        .clipShape(shape)
        .overlay(shape.strokeBorder(.white.opacity(0.1), lineWidth: 1))
        .contentShape(shape)
    }
}

/// Norg「热门计划」那种竖版大照片卡：标签 + 两行大字 + 短横线
struct PhotoTallCard: View {
    let photo: String
    let tag: String
    let title: String
    let line: String
    var w: CGFloat = 150
    var selected = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        ZStack(alignment: .topLeading) {
            PhotoFill(name: photo, alignment: .bottom)
            LinearGradient(stops: [.init(color: .black.opacity(0.55), location: 0), .init(color: .clear, location: 0.45),
                                   .init(color: .clear, location: 0.7), .init(color: .black.opacity(0.75), location: 1)],
                           startPoint: .top, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 8) {
                PhotoPill(text: tag)
                Text(title).font(.system(size: 30, weight: .black)).foregroundStyle(.white)
                    .lineLimit(2).minimumScaleFactor(0.7)
                    .shadow(color: .black.opacity(0.5), radius: 8)
                Spacer(minLength: 0)
                PhotoDashLine(text: line)
            }
            .padding(12)
        }
        .frame(width: w, height: w * 4 / 3)
        .clipShape(shape)
        .overlay(shape.strokeBorder(selected ? Color.white : Color.white.opacity(0.08), lineWidth: selected ? 2.5 : 1))
        .overlay(alignment: .topTrailing) {
            if selected {
                Image(systemName: "checkmark.circle.fill").font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.white, .black.opacity(0.4)).padding(10)
            }
        }
        .contentShape(shape)
    }
}

// MARK: - 6.21 页面顶上的科幻底图、空状态小图（GPT 画的，之前一直没装进来）

/// 页面最上面一张很暗的科幻底图（东西都在图的上三分之一），往下淡进黑底；3D 物件浮在它前面
struct PageTopArt: View {
    let name: String
    var body: some View {
        if let ui = UIImage(named: name) {
            GeometryReader { g in
                let w = g.size.width
                Image(uiImage: ui).resizable().scaledToFill()
                    .frame(width: w, height: w * 1.1, alignment: .top)
                    .clipped()
                    .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.45), .init(color: .clear, location: 1)],
                                         startPoint: .top, endPoint: .bottom))
                    .opacity(0.95)
            }
            .ignoresSafeArea(edges: .top)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

/// 空状态的 3D 小图（黑底正方形，边缘淡掉融进页面）
struct EmptyArt: View {
    let name: String
    var size: CGFloat = 132
    var body: some View {
        if let ui = UIImage(named: name) {
            Image(uiImage: ui).resizable().scaledToFill()
                .frame(width: size, height: size)
                .mask(RadialGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.52), .init(color: .clear, location: 0.72)],
                                     center: .center, startRadius: 0, endRadius: size * 0.72))
                .accessibilityHidden(true)
        }
    }
}

/// 下一顿卡片的照片：6.26 暖色首页整张铺满（不再只贴右上一角）；其他地方还是原来的
struct MealSceneBG<S: Shape>: ViewModifier {
    let meal: Meal
    let left: [MealItem]
    let shape: S
    @Environment(\.warmUI) private var warm
    func body(content: Content) -> some View {
        if warm, UIImage(named: Warm.meal(meal.slot)) != nil {
            // 6.35 用碗在右上角的那张，字在左边和下面的木桌上
            content.background { WarmPhoto(name: Warm.table(meal.slot), alignment: .top, scrim: .table, dark: 0.5).clipShape(shape) }
        } else if let n = MealPhotoScene.name(slot: meal.slot, mode: meal.mode), UIImage(named: n) != nil {
            content.background { MealScenePhoto(name: n, shape: shape) }
        } else {
            content.heroPhoto(left, in: shape)
        }
    }
}
