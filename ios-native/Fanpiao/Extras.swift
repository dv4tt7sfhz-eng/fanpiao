import SwiftUI
import Charts

// 今日页五个入口、我的页按钮弹出来的页面：饭票学堂、成就、段位、主题市场、设置、体重、通知，还有第一次打开的欢迎页。

struct SheetFrame<Content: View>: View {
    let title: String
    /// 6.21 页面最上面垫一张科幻底图（PageBG 里的 bg_*）
    var bg: String? = nil
    /// 6.35 所有弹页默认都是暖色真材料：卡片铺哪张材料图（不写就是深咖啡色皮革）、顶上哪张大图
    var tex: String? = nil
    /// 专属功能的页面（自己画了很多科幻的光）保持原来的样子
    var cold = false
    private var warm: Bool { Warm.tex && !cold }
    private var card: String? { warm ? (tex ?? "tx_leather") : nil }
    private var topArt: String {
        switch bg ?? "" {
        case "": return tex == "tx_shelfback" ? "bg_stock_w" : "bg_me_w"
        case "bg_drinks": return "bg_drink_w"
        case "bg_settings": return "bg_set_w"
        case "bg_value": return "bg_value_w"
        case "bg_stock": return "bg_stock_w"
        default: return bg ?? ""
        }
    }
    @ViewBuilder var content: Content
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) { content }
                    .padding(16)
                    .padding(.bottom, 30)
                    .modifier(DepthAppear())
                    .environment(\.warmUI, warm)
                    .environment(\.warmTex, card)
            }
            .defaultScrollAnchor(LaunchArgs.has("-fpBottom") ? .bottom : .top)
            .background {
                if warm {
                    WarmPageBG(top: topArt)
                } else {
                    ZStack(alignment: .top) {
                        Backdrop(accent: Accent.of(model.accent), cold: cold)
                        if let bg { PageTopArt(name: bg) }
                    }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(L.done) { dismiss() }.tint(warm ? Warm.ink : PS.red) } }
            .navigationDestination(for: Article.self) { ArticleView(a: $0) }
        }
        // 6.1.2 「完成」等按钮跟着配色走（黑金是金黄），不再有的页红、有的页金
        .tint(warm ? Warm.amber : PS.red)
        // 6.3 黑金：弹页第一帧就是黑底（以前先滑上来一块灰的，再变黑）
        .modifier(BlackSheet())
    }
}

// MARK: - 饭票学堂

struct SchoolSheet: View {
    var body: some View {
        SheetFrame(title: Lore.schoolTitle) {
            // 6.20 顶上换成一张写实照片头图（鸡蛋、牛奶、鸡胸、米饭和一本空白笔记本）
            PhotoBleedCard(photo: "ph_school", height: 200) {
                VStack(alignment: .leading, spacing: 8) {
                    PhotoPill(text: "\(Lore.articles.count) 篇 · 几分钟看完")
                    Text(Lore.schoolTitle).font(.system(size: 32, weight: .black)).foregroundStyle(.white)
                    Spacer(minLength: 0)
                    PhotoDashLine(text: "吃饭的小常识，不是医疗建议")
                }
                .frame(maxWidth: 210, alignment: .leading)
            }
            Text(Lore.schoolSub).font(.subheadline).foregroundStyle(Palette.ink2)
            ForEach(Lore.articles) { a in
                NavigationLink(value: a) { ArticleRow(a: a) }
                    .buttonStyle(PressScale())
                    .appear(a.id)
            }
        }
    }
}

struct ArticleRow: View {
    let a: Article
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text(a.tag).font(.caption.weight(.bold)).foregroundStyle(.tint)
                Text(a.title).font(.headline)
                Text(a.summary).font(.caption).foregroundStyle(Palette.ink2).multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").foregroundStyle(Palette.ink3).padding(.top, 4)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 22)
        .contentShape(Rectangle())
    }
}

struct ArticleView: View {
    let a: Article
    var closable = false
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(a.tag).font(.subheadline.weight(.bold)).foregroundStyle(.tint)
                Text(a.title).font(.system(size: 28, weight: .heavy))
                Text(a.summary).font(.headline).foregroundStyle(Palette.ink2)
                ForEach(Array(a.body.enumerated()), id: \.offset) { _, p in
                    Text(p).font(.body).lineSpacing(5).fixedSize(horizontal: false, vertical: true)
                }
                Text(Lore.schoolSub).font(.caption).foregroundStyle(Palette.ink3).padding(.top, 10)
            }
            .padding(20)
            .padding(.bottom, 30)
        }
        .background(Backdrop(accent: Accent.of(model.accent)))
        .navigationTitle(Lore.schoolTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if closable { Button(L.done) { dismiss() } }
            }
        }
    }
}

// MARK: - 成就

struct BadgesSheet: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let list = Lore.badges(model.stats)
        let got = list.filter(\.got).count
        SheetFrame(title: L.meBadgesN(got) + " / \(list.count)") {
            // 6.1.3 每个功能页顶上都有自己的金色立体标志
            EmblemHeader(kind: .perks, glyph: "章", height: 150)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(Array(list.enumerated()), id: \.element.id) { i, b in BadgeCell(b: b).appear(i) }
            }
        }
    }
}

private struct BadgeCell: View {
    let b: Lore.Badge
    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                if b.got && Warm.tex {
                    // 6.35 拿到的成就是一枚旧黄铜奖章，图案刻在上面
                    ZStack {
                        WarmTexFill(name: "m_brass").clipShape(Circle())
                        Circle().fill(LinearGradient(colors: [.white.opacity(0.3), Color(hex: 0x3a2008).opacity(0.5)], startPoint: .topTrailing, endPoint: .bottomLeading))
                        Circle().strokeBorder(LinearGradient(colors: [Color(hex: 0xffe9bf), Color(hex: 0x6b4419)], startPoint: .topTrailing, endPoint: .bottomLeading), lineWidth: 2)
                        Circle().strokeBorder(Color(hex: 0x3a2008).opacity(0.35), lineWidth: 1).padding(5)
                    }
                    .shadow(color: .black.opacity(0.5), radius: 4, x: -2, y: 3)
                } else {
                    Circle().fill(b.got ? AnyShapeStyle(LinearGradient(colors: [Color(hex: 0xff8a90), Color(hex: 0xc2303a)], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(Color.white.opacity(0.08)))
                }
                Image(systemName: b.got ? "rosette" : "lock.fill")
                    .font(.system(size: b.got ? 24 : 16, weight: .bold))
                    .foregroundStyle(b.got ? (Warm.tex ? Color(hex: 0x2c1a0b) : Color.white) : Palette.ink3)
            }
            .frame(width: 54, height: 54)
            Text(b.name).font(.subheadline.weight(.bold)).foregroundStyle(b.got ? Color.primary : Palette.ink2)
            Text(b.how).font(.caption2).foregroundStyle(Palette.ink3).multilineTextAlignment(.center).lineLimit(3)
        }
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .top)
        .padding(.vertical, 14).padding(.horizontal, 6)
        .glassCard(cornerRadius: 20)
    }
}

// MARK: - 段位

struct LevelSheet: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let lv = model.home?.level ?? model.stats?.level
        SheetFrame(title: L.rankTitle) {
            // 6.1.3 每个功能页顶上都有自己的金色立体标志
            EmblemHeader(kind: .perks, glyph: "Lv", height: 150)
            if let lv {
                VStack(alignment: .leading, spacing: 10) {
                    Text(L.rankTitle).font(.caption).foregroundStyle(Palette.ink2)
                    Text(lv.name).font(.system(size: 34, weight: .black))
                    ProgressBar(value: lv.need > 0 ? min(1, lv.cur / lv.need) : 0, tint: Accent.of(model.accent))
                    HStack {
                        Text(L.rankXPText(lv.cur, lv.need)).font(.caption.weight(.bold))
                        Spacer()
                        Text(L.rankHintNext(lv.need - lv.cur, lv.next)).font(.caption).foregroundStyle(Palette.ink2)
                    }
                    Text("累计 \(Fmt.n(lv.xp)) XP").font(.caption).foregroundStyle(Palette.ink3)
                }
                .padding(18)
                .glassCard(cornerRadius: 24, tint: Accent.of(model.accent).tint.opacity(0.15))
            }
            Text("七个段位").font(.title3.weight(.bold)).padding(.top, 4)
            VStack(spacing: 0) {
                ForEach(Array(Lore.tiers.enumerated()), id: \.offset) { i, t in
                    let cur = Int(lv?.tier ?? 0)
                    HStack {
                        Text("\(i + 1)").font(.caption.weight(.bold)).foregroundStyle(Palette.ink3).frame(width: 22)
                        Text(t).font(.subheadline.weight(i == cur ? .heavy : .regular))
                        Spacer()
                        if i == cur { Text(L.planCurrent).font(.caption.weight(.bold)).foregroundStyle(.tint) }
                        else if i < cur { Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(Palette.good) }
                    }
                    .padding(.horizontal, 16).padding(.vertical, 12)
                    if i < Lore.tiers.count - 1 { Divider().overlay(Color.white.opacity(0.06)).padding(.leading, 52) }
                }
            }
            .glassCard(cornerRadius: 22)
            Text("怎么得 XP").font(.title3.weight(.bold)).padding(.top, 4)
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Lore.levelRules, id: \.self) { r in
                    HStack(alignment: .top, spacing: 10) {
                        Circle().fill(Color(hex: 0xe5404a)).frame(width: 6, height: 6).padding(.top, 6)
                        Text(r).font(.subheadline)
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(cornerRadius: 22)
        }
    }
}

// MARK: - 主题市场

struct ThemeSheet: View {
    var body: some View {
        SheetFrame(title: L.themeTitle) {
            // 6.1.3 每个功能页顶上都有自己的金色立体标志
            EmblemHeader(kind: .perks, glyph: "色", height: 150)
            ThemeList()
        }
    }
}

/// 主题色列表（主题市场页、发现页的「主题市场」都用它）
struct ThemeList: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L.themeNote).font(.subheadline).foregroundStyle(Palette.ink2)
            ForEach(Accent.all) { a in
                Button {
                    Task { await model.setAccent(a.id) }
                } label: {
                    HStack(spacing: 14) {
                        Circle().fill(LinearGradient(colors: [a.hi, a.tint, a.lo], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 44, height: 44)
                            .overlay(Circle().strokeBorder(.white.opacity(a.id == model.accent ? 0.9 : 0), lineWidth: 2.5))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(a.name).font(.headline).foregroundStyle(.white)
                            Text(a.note).font(.caption).foregroundStyle(Palette.ink2)
                        }
                        Spacer()
                        if a.id == model.accent {
                            Text(L.themeUsing).font(.caption.weight(.bold)).foregroundStyle(a.tint)
                                .padding(.horizontal, 9).padding(.vertical, 4)
                                .background(a.tint.opacity(0.18), in: Capsule())
                        }
                    }
                    .padding(14)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .glassCard(cornerRadius: 22)
            }
        }
    }
}

// MARK: - 设置

struct SettingsSheet: View {
    @Environment(AppModel.self) private var model
    @State private var budget: Double = 30
    @State private var snack = true
    @State private var ready = false
    @State private var sub: Route?
    @Namespace private var subNS
    @AppStorage(UIMode.key) private var legacy = false

    var body: some View {
        let accent = Accent.of(model.accent)
        SheetFrame(title: L.setTitle, bg: "bg_settings", tex: "tx_iron") {
            // 6.1.3 每个功能页顶上都有自己的金色立体标志
            EmblemHeader(kind: .perks, glyph: "设", height: 150)
            // 5.2：新版 / 旧版界面
            Text("界面").font(.title3.weight(.bold))
            // 5.6 饭票人格
            Text("我的饭票人格").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink2)
            PersonaSettings()
            // 5.5 首页四种样式
            Text("首页样式").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink2)
            HomeStylePicker()

            Text(L.setHabits).font(.title3.weight(.bold))
            VStack(spacing: 14) {
                HStack {
                    Text(L.setBudget)
                    Spacer()
                    Stepper(budget > 0 ? "¥\(Fmt.n(budget))" : L.setNoLimit, value: $budget, in: 0...200, step: 5) { editing in
                        if !editing { Task { await model.setPrefs(["budget": budget]) } }
                    }
                    .fixedSize()
                }
                Toggle(L.setSnack, isOn: $snack)
                    .onChange(of: snack) { _, v in if ready { Task { await model.setPrefs(["snack": v]) } } }
                Toggle(isOn: Binding(get: { model.home?.prefs?.skin ?? false }, set: { v in Task { await model.setPrefs(["skin": v]) } })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L.setSkin)
                        Text(L.setSkinSub).font(.caption).foregroundStyle(Palette.ink2)
                    }
                }
            }
            .padding(16)
            .glassCard(cornerRadius: 22)

            // 4.5.2 钱和饭点
            MoneyTimesCard()

            // 4.4 女生模式
            let her = model.home?.her
            VStack(alignment: .leading, spacing: 12) {
                Toggle(isOn: Binding(get: { her?.on ?? false }, set: { v in Task { await model.herSet(["on": v]) } })) {
                    VStack(alignment: .leading, spacing: 2) { Text(L.herOnTitle); Text(L.herOnSub).font(.caption).foregroundStyle(Palette.ink2) }
                }
                Toggle(isOn: Binding(get: { her?.nonum ?? false }, set: { v in Task { await model.herSet(["nonum": v]) } })) {
                    VStack(alignment: .leading, spacing: 2) { Text(L.herNonum); Text(L.herNonumSub).font(.caption).foregroundStyle(Palette.ink2) }
                }
                if her?.on == true {
                    Divider().overlay(.white.opacity(0.08))
                    SettingRow(icon: "drop.fill", color: Color(hex: 0xff7a96), title: L.herCycleRow) { sub = .cycle }
                        .matchedTransitionSource(id: Route.cycle.id, in: subNS)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .padding(16)
            .glassCard(cornerRadius: 22)
            .animation(.spring(response: 0.45, dampingFraction: 0.86), value: her?.on)

            VStack(spacing: 0) {
                SettingRow(icon: "person.text.rectangle", color: accent.tint, title: L.setProfile) { sub = .profile }
                    .matchedTransitionSource(id: Route.profile.id, in: subNS)
                Divider().overlay(.white.opacity(0.08)).padding(.leading, 52)
                SettingRow(icon: "key.fill", color: Palette.carb, title: L.setAISettings) { sub = .aiSettings }
                    .matchedTransitionSource(id: Route.aiSettings.id, in: subNS)
                Divider().overlay(.white.opacity(0.08)).padding(.leading, 52)
                SettingRow(icon: "wand.and.stars", color: Palette.sodium, title: L.setAI) { sub = .importAI }
                    .matchedTransitionSource(id: Route.importAI.id, in: subNS)
                Divider().overlay(.white.opacity(0.08)).padding(.leading, 52)
                SettingRow(icon: "paintpalette", color: Palette.fat, title: L.setTheme) { sub = .themes }
                    .matchedTransitionSource(id: Route.themes.id, in: subNS)
                Divider().overlay(.white.opacity(0.08)).padding(.leading, 52)
                SettingRow(icon: "chart.bar", color: Palette.carb, title: L.setRecords) { sub = .records }
                    .matchedTransitionSource(id: Route.records.id, in: subNS)
                Divider().overlay(.white.opacity(0.08)).padding(.leading, 52)
                SettingRow(icon: "basket", color: Palette.protein, title: L.setFoods) { sub = .foods }
                    .matchedTransitionSource(id: Route.foods.id, in: subNS)
                Divider().overlay(.white.opacity(0.08)).padding(.leading, 52)
                SettingRow(icon: "externaldrive", color: Palette.sodium, title: L.backupRow) { sub = .backup }
                    .matchedTransitionSource(id: Route.backup.id, in: subNS)
                Divider().overlay(.white.opacity(0.08)).padding(.leading, 52)
                SettingRow(icon: "sparkles", color: Palette.fat, title: "这次更新了什么") { sub = .whatsNew }
                    .matchedTransitionSource(id: Route.whatsNew.id, in: subNS)
            }
            .glassCard(cornerRadius: 22)

            Text(L.meVersion).font(.caption).foregroundStyle(Palette.ink3)
                .frame(maxWidth: .infinity).padding(.top, 10)
        }
        .sheet(item: $sub) { RouteView(route: $0).navigationTransition(.zoom(sourceID: $0.id, in: subNS)) }
        .onAppear {
            if let h = model.home {
                budget = h.budget
                snack = h.meals.contains { $0.slot == "s" }
            }
            Task { @MainActor in ready = true }
        }
    }
}

// MARK: - 体重

struct WeightSheet: View {
    @Environment(AppModel.self) private var model
    @State private var vm: RecordsVM?
    @State private var kg = ""
    @FocusState private var focus: Bool

    var body: some View {
        let accent = Accent.of(model.accent)
        SheetFrame(title: L.weightTitle) {
            // 6.1.3 每个功能页顶上都有自己的金色立体标志
            EmblemHeader(kind: .perks, glyph: "kg", height: 150)
            VStack(alignment: .leading, spacing: 12) {
                if let last = vm?.weights.last {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(Fmt.one(last.kg)).font(.system(size: 48, weight: .black)).monospacedDigit()
                        Text(L.cardKg).font(.title3.weight(.semibold)).foregroundStyle(Palette.ink2)
                    }
                    Text(last.d).font(.caption).foregroundStyle(Palette.ink2)
                } else {
                    Text(L.weightNone).foregroundStyle(Palette.ink2)
                }
                HStack {
                    TextField(L.weightInput, text: $kg)
                        .keyboardType(.decimalPad)
                        .focused($focus)
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        .glassCapsule(interactive: false)
                    Button(L.weightSave) { save() }.glassProminentButton()
                }
            }
            .padding(16)
            .glassCard(cornerRadius: 24)

            if let vm, vm.weights.count >= 2 {
                Chart(vm.weights) { w in
                    LineMark(x: .value("日期", short(w.d)), y: .value("kg", w.kg)).interpolationMethod(.catmullRom).foregroundStyle(accent.tint)
                    PointMark(x: .value("日期", short(w.d)), y: .value("kg", w.kg)).foregroundStyle(accent.tint)
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(height: 180)
                .padding(16)
                .glassCard(cornerRadius: 24)
            }
            if let vm, !vm.weights.isEmpty {
                Text(L.weightHistory).font(.title3.weight(.bold)).padding(.top, 4)
                VStack(spacing: 0) {
                    ForEach(Array(vm.weights.reversed().prefix(14))) { w in
                        HStack {
                            Text(w.d).foregroundStyle(Palette.ink2)
                            Spacer()
                            Text("\(Fmt.one(w.kg)) kg").font(.subheadline.weight(.semibold))
                        }
                        .padding(.horizontal, 16).padding(.vertical, 11)
                    }
                }
                .glassCard(cornerRadius: 22)
            }
        }
        .task { vm = await model.records(30) }
    }

    private func save() {
        if let v = Double(kg.replacingOccurrences(of: ",", with: ".")), v > 20, v < 300 {
            Task {
                await model.addWeight(v)
                kg = ""
                focus = false
                vm = await model.records(30)
                await model.refresh()
            }
        } else {
            model.say(L.weightBad)
        }
    }

    private func short(_ s: String) -> String { String(s.suffix(5)).replacingOccurrences(of: "-", with: "/") }
}

// MARK: - 通知

struct NoticeSheet: View {
    var body: some View {
        SheetFrame(title: L.noticeTitle) {
            // 6.1.3 每个功能页顶上都有自己的金色立体标志
            EmblemHeader(kind: .perks, glyph: "铃", height: 150)
            VStack(spacing: 10) {
                EmptyArt(name: "empty_push")
                Text(L.noticeEmpty).font(.headline)
                Text(L.noticeSub).font(.caption).foregroundStyle(Palette.ink2).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 60)
        }
    }
}

// MARK: - 第一次打开

struct WelcomeView: View {
    @State private var form = false
    @State private var importing = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            // 6.20 整页一张写实照片（晚上的食堂窗口），上下压暗放字和按钮（学 Norg 的计划详情页）
            PhotoFill(name: "ph_welcome", alignment: .center).ignoresSafeArea()
            LinearGradient(stops: [.init(color: .black.opacity(0.75), location: 0), .init(color: .clear, location: 0.28),
                                   .init(color: .clear, location: 0.42), .init(color: .black.opacity(0.85), location: 0.68), .init(color: .black, location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 8) {
                    NI.logoSplash().frame(width: 28, height: 31)
                    T(L.brand, 26, .heavy, .white, track: -1)
                }
                .padding(.top, 8)
                Spacer()
                Text(L.welcomeTitle).font(.system(size: 40, weight: .black)).foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.6), radius: 12)
                Text(L.welcomeSub).foregroundStyle(.white.opacity(0.75))
                GlassGroup(spacing: 12) {
                    VStack(spacing: 12) {
                        Button { form = true } label: {
                            Text(L.welcomeSelf).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).padding(.vertical, 8)
                                .foregroundStyle(Look.gold ? Color.black : Color.white)
                        }
                        .glassProminentButton()
                        Button { importing = true } label: {
                            VStack(spacing: 3) {
                                Text(L.welcomeAI).font(.subheadline.weight(.semibold))
                                Text(L.welcomeAISub).font(.caption).foregroundStyle(Palette.ink2)
                            }
                            .frame(maxWidth: .infinity).padding(.vertical, 6)
                        }
                        .glassButton()
                    }
                }
            }
            .padding(24)
        }
        .tint(Look.gold ? hx(0xfec500) : Color(hex: 0xf04d58))
        .sheet(isPresented: $form) { ProfileForm(isFirst: true).presentationDetents([.large]) }
        .sheet(isPresented: $importing) { ImportSheet().presentationDetents([.large]) }
    }
}


/// 4.5.2 我的 → 设置 → 钱和饭点：每月饭钱、发生活费的日子、三餐时间、食堂称重单价、米饭价格、饭点提醒
struct MoneyTimesCard: View {
    @Environment(AppModel.self) private var model
    @State private var month: Double = 0
    @State private var payday = 1
    @State private var per50 = 2.86
    @State private var rice: Double = 1
    @State private var times: [Date] = []
    @State private var remind = false
    @State private var ready = false
    @State private var denied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(L.setMoney).font(.headline)
                Text(L.setMoneySub).font(.caption).foregroundStyle(Palette.ink2)
            }
            row(L.setMonth) {
                Stepper(month > 0 ? "¥\(Fmt.n(month))" : L.setMonthOff, value: $month, in: 0...3000, step: 50) { e in
                    if !e { save(["month": month]) }
                }
                .fixedSize()
            }
            if month > 0 {
                row(L.setPayday) {
                    Stepper(L.setPaydayV(payday), value: $payday, in: 1...28) { e in
                        if !e { save(["payday": payday]) }
                    }
                    .fixedSize()
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
            Divider().overlay(.white.opacity(0.08))
            Text(L.setTimes).font(.subheadline.weight(.semibold))
            if times.count == 3 {
                HStack(spacing: 8) {
                    ForEach(0..<3, id: \.self) { i in
                        VStack(spacing: 4) {
                            Text(L.setTimeNames[i]).font(.caption).foregroundStyle(Palette.ink2)
                            DatePicker("", selection: Binding(get: { times[i] }, set: { v in
                                times[i] = v
                                saveTimes()
                            }), displayedComponents: .hourAndMinute)
                            .labelsHidden()
                            .datePickerStyle(.compact)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            Divider().overlay(.white.opacity(0.08))
            row(L.setPer50) {
                Stepper(L.setPer50V(per50), value: $per50, in: 1...8, step: 0.1) { e in
                    if !e { save(["per50": (per50 * 100).rounded() / 100]) }
                }
                .fixedSize()
            }
            row(L.setRice) {
                Stepper(L.setRiceV(rice), value: $rice, in: 0...5, step: 0.5) { e in
                    if !e { save(["rice": rice]) }
                }
                .fixedSize()
            }
            Divider().overlay(.white.opacity(0.08))
            Toggle(isOn: $remind) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L.setRemind)
                    Text(denied ? L.setRemindDenied : L.setRemindSub).font(.caption).foregroundStyle(denied ? Palette.bad : Palette.ink2)
                }
            }
            .onChange(of: remind) { _, v in
                guard ready else { return }
                Task {
                    if v, !(await Reminders.ask()) {
                        denied = true
                        remind = false
                        return
                    }
                    denied = false
                    save(["remind": v])
                }
            }
        }
        .padding(16)
        .glassCard(cornerRadius: 22)
        .animation(.spring(response: 0.42, dampingFraction: 0.86), value: month > 0)
        .onAppear(perform: load)
    }

    @ViewBuilder private func row<C: View>(_ title: String, @ViewBuilder _ c: () -> C) -> some View {
        HStack {
            Text(title)
            Spacer()
            c()
        }
    }

    private func load() {
        let p = model.home?.prefs
        month = p?.month ?? 0
        payday = p?.payday ?? 1
        per50 = p?.per50 ?? 2.86
        rice = p?.rice ?? 1
        remind = p?.remind ?? false
        let t = p?.times ?? MealTimes(b: 7, l: 12, d: 18)
        times = [t.b, t.l, t.d].map(date(of:))
        Task { @MainActor in ready = true }
    }

    private func date(of h: Double) -> Date {
        var c = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        c.hour = Int(h)
        c.minute = Int((h - Double(Int(h))) * 60 + 0.5)
        return Calendar.current.date(from: c) ?? Date()
    }

    private func hours(_ d: Date) -> Double {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return Double(c.hour ?? 0) + Double(c.minute ?? 0) / 60
    }

    private func saveTimes() {
        guard ready, times.count == 3 else { return }
        save(["times": ["b": hours(times[0]), "l": hours(times[1]), "d": hours(times[2])]])
    }

    private func save(_ p: [String: Any]) {
        guard ready else { return }
        Task { await model.setPrefs(p) }
    }
}


/// 「用旧版界面」开关：打开就回到 5.1 的那一套，关掉回到新版。数据是同一份
struct LegacyToggle: View {
    @Binding var legacy: Bool
    var body: some View {
        Toggle(isOn: $legacy.animation(.easeInOut(duration: 0.35))) {
            VStack(alignment: .leading, spacing: 3) {
                Text("用旧版界面").font(.system(size: 16, weight: .semibold))
                Text(legacy
                     ? "现在是旧版：红卡片、排餐整页、打开先看场景页。关掉回到新版。"
                     : "打开就回到 5.1 的样子：红卡片、排餐整页、打开先看场景页。吃了什么、计划这些数据新旧版是同一份。")
                    .font(.caption).foregroundStyle(Palette.ink2)
            }
        }
        .tint(hx(0xe8434c))
    }
}
