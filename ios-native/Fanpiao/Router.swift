import SwiftUI

/// 从 Norg 框架的按钮弹出来的页面
enum Route: Identifiable, Hashable {
    case addFood(String, Bool)
    case foods, plans, records, dietDetail, profile, importAI
    case school, achievements, level, themes, settings, weight, notice
    case stock, value, tea, snap, aiSettings, cycle, shareCard, skin, backup, whatsNew
    case article(Int)
    // 5.4 喝水、咖啡因、补剂（0/1/2 是哪一页）；打卡；导出；Apple 健康；桌面小组件
    case drinks(Int)
    case habits, export, health, widgets, gym
    // 5.5 首页样式（四选一）
    case homeStyle
    // 5.6 饭票人格、提醒预览
    case persona, pushPreview
    // 6.9 钱的场景
    case money
    // 6.10 女生专项「这几天」
    case herDays
    // 6.33 AI 排饭
    case aiPlan
    // 6.38 AI 连接：让 Claude、豆包这些帮着记、排饭、改设置
    case aiLink

    var id: String {
        switch self {
        case .addFood(let s, let d): return "add-\(s)-\(d)"
        case .drinks(let t): return "drinks-\(t)"
        case .article(let i): return "article-\(i)"
        default: return String(describing: self)
        }
    }

    /// 截图用：-fpRoute foods
    static func named(_ s: String) -> Route? {
        let all: [String: Route] = [
            "add": .addFood("l", false), "foods": .foods, "plans": .plans, "records": .records, "diet": .dietDetail,
            "profile": .profile, "ai": .importAI, "school": .school, "badges": .achievements, "level": .level,
            "themes": .themes, "settings": .settings, "weight": .weight, "notice": .notice, "article": .article(0),
            "stock": .stock, "value": .value, "tea": .tea, "snap": .snap, "aiset": .aiSettings, "cycle": .cycle, "share": .shareCard, "skin": .skin, "backup": .backup, "new": .whatsNew,
            "drinks": .drinks(0), "caf": .drinks(1), "supp": .drinks(2), "habits": .habits, "export": .export, "health": .health, "gym": .gym, "widgets": .widgets, "homeStyle": .homeStyle,
            "persona": .persona, "pushPreview": .pushPreview, "money": .money, "herDays": .herDays, "aiPlan": .aiPlan, "aiLink": .aiLink
        ]
        return all[s]
    }

    /// 按现在几点猜是哪一餐
    static func guessSlot() -> String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
        let h = Double(c.hour ?? 0) + Double(c.minute ?? 0) / 60
        let t = times
        return h < t.l - 2 ? "b" : h < t.l + 3 ? "l" : h < t.d + 2 ? "d" : "s"
    }

    /// 自己设的三餐时间（4.5.2，我的 → 设置 → 钱和饭点）
    static var times = MealTimes(b: 7, l: 12, d: 18)
}

struct RouteView: View {
    let route: Route
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        content
            .tint(Accent.of(model.accent).tint)
            .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private var content: some View {
        switch route {
        case .addFood(let slot, let done): AddFoodSheet(slot: slot, done: done)
        case .foods: FoodsView()
        case .plans: PlansSheet()
        case .records: RecordsView()
        case .dietDetail:
            NavigationStack {
                DietDetailView()
                    .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(L.done) { dismiss() } } }
            }
        case .profile: ProfileForm(isFirst: false)
        case .importAI: ImportSheet()
        case .school: SchoolSheet()
        case .achievements: BadgesSheet()
        case .level: LevelSheet()
        case .themes: ThemeSheet()
        case .settings: SettingsSheet()
        case .weight: WeightSheet()
        case .notice: NoticeSheet()
        case .stock: StockSheet()
        case .value: ValueSheet()
        case .tea: TeaSheet()
        case .snap: SnapSheet()
        case .aiSettings: AISettingsSheet()
        case .aiPlan: AIPlanSheet()
        case .aiLink: AICloudSheet()
        case .cycle: CycleSheet()
        case .shareCard: ShareCardSheet()
        case .skin: SkinSheet()
        case .backup: BackupSheet()
        case .whatsNew: WhatsNewSheet()
        case .article(let i): NavigationStack { ArticleView(a: Lore.articles[min(max(0, i), Lore.articles.count - 1)], closable: true) }
        case .drinks(let t): DrinksSheet(tab: t)
        case .habits: HabitsSheet()
        case .export: ExportSheet()
        case .health: HealthSheet()
        case .gym: GymLinkSheet()
        case .widgets: WidgetsSheet()
        case .homeStyle: HomeStyleSheet()
        case .persona: PersonaSheet()
        case .pushPreview: PushPreview()
        case .money: MoneySheet()
        case .herDays: HerDaysSheet()
        }
    }
}

/// 顶上弹一下的提示
struct ToastView: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 18).padding(.vertical, 12)
            .glassCapsule(interactive: false)
            .padding(.top, 8)
    }
}

// MARK: - 新页面从点的那个框里长出来

extension EnvironmentValues {
    @Entry var zoomNS: Namespace.ID? = nil
}

private struct ZoomSource: ViewModifier {
    let id: String
    @Environment(\.zoomNS) private var ns
    @ViewBuilder func body(content: Content) -> some View {
        if let ns { content.matchedTransitionSource(id: id, in: ns) } else { content }
    }
}

extension View {
    /// 点这个框打开 route 时，新页面从这个框放大出来；关掉时缩回这个框
    func zoomSource(_ route: Route) -> some View { modifier(ZoomSource(id: route.id)) }
}
