import SwiftUI

// MARK: - 5.2「这周」：每天吃够没有、花了多少钱；体重、皮肤、分享都在这里

struct WeekPage: View {
    @Environment(AppModel.self) private var model
    @State private var rec: RecordsVM?
    /// 5.3 打开这一页时：数字从 0 滚上来，每天的进度条一根根长出来
    @State private var grown = false
    @State private var pos = ScrollPosition(edge: .top)

    /// 6.34 这周换成真材料：深色钢板 + 7 根旧铜管（只在钛银界面；老界面不变）
    private var warm: Bool { Warm.tex }
    private var C: WarmInk { WarmInk(on: warm) }
    /// 每根管子是星期几，最右边是今天
    private var weekLabels: [String] {
        let ds = (rec?.days ?? []).suffix(7).map { d -> String in
            guard let x = StockWords.date(d.d) else { return "" }
            return ["日", "一", "二", "三", "四", "五", "六"][Calendar.current.component(.weekday, from: x) - 1]
        }
        return Array(repeating: "", count: max(0, 7 - ds.count)) + ds
    }

    private var days: [DayRecord] { (rec?.days ?? []).filter { $0.e.kcal > 0 } }
    /// 6.8 顶上 7 根钛柱：最近 7 天每天蛋白吃了目标的多少（还没读出来是 nil）
    private var weekBars: [Double]? {
        guard let rec else { return nil }
        let v = rec.days.suffix(7).map { $0.T.protein > 0 ? $0.e.p / $0.T.protein : 0 }
        return Array(repeating: 0, count: max(0, 7 - v.count)) + v
    }
    private var okDays: Int { days.filter { $0.T.protein > 0 && $0.e.p >= $0.T.protein * 0.9 }.count }
    private var spent: Double { days.reduce(0) { $0 + $1.e.cost } }
    private var avgP: Double { days.isEmpty ? 0 : days.reduce(0) { $0 + $1.e.p } / Double(days.count) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("这周").font(.system(size: 34, weight: .black)).foregroundStyle(C.ink).padding(.top, 8)
                    // 6.33 顶上那张底图会盖住标题
                    .zIndex(1)
                // 6.0 金黄立体标志（照着 Msats 教练页：从整屏黄色拉出来）
                EmblemHeader(kind: .week, height: warm ? 200 : 170, bars: weekBars, labels: weekLabels)
                    .background(alignment: .top) { if !warm { PageTopArt(name: "bg_week").frame(height: 420).padding(.horizontal, -16).offset(y: -90) } }
                summary
                // 5.4 今天的心情、打卡
                TodayCheckCard()
                if !days.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(Array(days.reversed().enumerated()), id: \.element.id) { i, d in
                            dayRow(d, i: i)
                        }
                    }
                    .solidCard(20)
                    .transition(.opacity)
                } else {
                    Text("这周还没有记录。吃完一顿点一下「吃了」，这里就会有了。")
                        .font(.system(size: 14)).foregroundStyle(C.ink2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(18)
                        .solidCard(20)
                }
                VStack(spacing: 8) {
                    link("scalemass.fill", "体重", weightText, .weight)
                    link("face.smiling", "皮肤（会不会长痘）", "看看哪些吃的容易长痘", .skin)
                    link("square.and.arrow.up", "这周的分享卡", "发给朋友看看这周吃得怎么样", .shareCard, zoom: false)
                    link("calendar", "全部记录", "每一天吃了什么", .records)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 40)
            .environment(\.warmUI, warm)
            .environment(\.warmTex, warm ? "tx_steel" : nil)
            // 6.9.2 钛与光里整页不转（会动的只有光）

        }
        .scrollPosition($pos)
        .scrollIndicators(.hidden)
        .softEdges()
        .background { if warm { WarmPageBG(top: "bg_week_w") } else { PageBG() } }
        .modifier(WarmScrollFade(on: warm))
        .task {
            rec = await model.records(7)
            try? await Task.sleep(for: .milliseconds(60))
            withAnimation(.spring(response: 0.9, dampingFraction: 0.86)) { grown = true }
            // 截图用：-fpWeekScroll 往下滑多少
            if let y = Double(LaunchArgs.value("-fpWeekScroll") ?? "") { try? await Task.sleep(for: .seconds(1)); pos.scrollTo(y: y) }
        }
        .onChange(of: model.home?.eaten.kcal) { Task { let r = await model.records(7); withAnimation(.spring(response: 0.6, dampingFraction: 0.86)) { rec = r } } }
    }

    private var weightText: String {
        if let w = model.stats?.w.last { return "最近 \(Fmt.one(w.kg)) kg" }
        return "记一下，看看有没有长"
    }

    private var summary: some View {
        HStack(spacing: 0) {
            stat("\(grown ? okDays : 0)/\(max(days.count, 1))", Double(grown ? okDays : 0), "天蛋白吃够了", C.pro)
            stat("\(Fmt.n(grown ? avgP : 0))g", grown ? avgP : 0, "平均每天蛋白", C.ink)
            stat("¥\(Fmt.n(grown ? spent : 0))", grown ? spent : 0, "这周花的饭钱", C.ink)
        }
        .padding(.vertical, 18)
        .solidCard(22)
    }

    private func stat(_ v: String, _ n: Double, _ l: String, _ c: Color) -> some View {
        VStack(spacing: 6) {
            Text(v).font(.system(size: 24, weight: .black)).foregroundStyle(c).lineLimit(1).minimumScaleFactor(0.7)
                .contentTransition(.numericText(value: n))
            Text(l).font(.system(size: 12, weight: .medium)).foregroundStyle(C.ink2)
        }
        .frame(maxWidth: .infinity)
    }

    private func dayRow(_ d: DayRecord, i: Int) -> some View {
        let f = d.T.protein > 0 ? min(1, d.e.p / d.T.protein) : 0
        let ok = f >= 0.9
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(PF.date(d.d)).font(.system(size: 15, weight: .bold)).foregroundStyle(C.ink)
                Text("\(Fmt.k(d.e.kcal)) 千卡 · ¥\(Fmt.yuan(d.e.cost))").font(.system(size: 12.5)).foregroundStyle(C.ink2)
                // 5.4 喝了多少水、打了几个卡、心情
                if let x = d.x, x.w > 0 || x.m > 0 || x.h > 0 {
                    HStack(spacing: 6) {
                        if x.w > 0 {
                            Label("\(Fmt.one(x.w / 1000))L", systemImage: "drop.fill")
                                .foregroundStyle(x.w >= x.wg ? C.water : C.ink3)
                        }
                        if x.hn > 0 { Text("打卡 \(x.h)/\(x.hn)").foregroundStyle(x.h >= x.hn ? C.done : C.ink3) }
                        if x.m > 0 { Text(TodayCheckCard.faces[min(4, max(0, x.m - 1))]) }
                    }
                    .font(.system(size: 11.5, weight: .semibold))
                    .labelStyle(.titleAndIcon)
                }
            }
            .frame(width: 128, alignment: .leading)
            VStack(alignment: .leading, spacing: 5) {
                // 一根根长出来：上面那天先长，下面的晚一点点
                Bar(frac: grown ? f : 0, color: ok ? C.pro : C.half, h: 8)
                    .animation(.spring(response: 0.8, dampingFraction: 0.84).delay(Double(i) * 0.05), value: grown)
                Text("蛋白 \(Fmt.n(d.e.p)) / \(Fmt.n(d.T.protein))g").font(.system(size: 12, weight: .semibold)).foregroundStyle(ok ? C.pro : C.ink2)
            }
            Image(systemName: ok ? "checkmark.circle.fill" : "circle").font(.system(size: 18)).foregroundStyle(ok ? C.done : C.ink3)
                .scaleEffect(grown || !ok ? 1 : 0.4)
                .opacity(grown || !ok ? 1 : 0)
                .animation(.spring(response: 0.42, dampingFraction: 0.55).delay(0.25 + Double(i) * 0.05), value: grown)
        }
        .padding(.horizontal, 16).padding(.vertical, 13)
        .overlay(alignment: .bottom) { Rectangle().fill(C.line).frame(height: 1).padding(.leading, 16) }
    }

    /// zoom：从这一行放大出来。首页、通知也会打开的页面不放大（不然会从看不见的这一行里长出来）
    @ViewBuilder
    private func link(_ icon: String, _ t: String, _ s: String, _ r: Route, zoom: Bool = true) -> some View {
        let b = Button { model.route = r } label: { MyRow(icon: icon, title: t, sub: s) }.buttonStyle(.press)
        if zoom { b.zoomSource(r) } else { b }
    }
}

// MARK: - 5.2「我的」：目标、预算、饭点、计划；囤货柜、学堂这些工具都放这里

struct MyPage: View {
    @Environment(AppModel.self) private var model
    @AppStorage(UIMode.key) private var legacy = false
    @State private var pos = ScrollPosition(edge: .top)
    /// 6.35 我的 = 深咖啡色皮革 + 黄铜
    private var warm: Bool { Warm.tex }
    private var C: WarmInk { WarmInk(on: warm) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("我的").font(.system(size: 34, weight: .black)).foregroundStyle(C.ink).padding(.top, 8)
                EmblemHeader(kind: .me, height: warm ? 190 : 170)
                head
                group("吃什么、花多少") {
                    row("wand.and.stars", "AI 排饭", model.aiReady ? "每晚排好明天，也能直接跟它说" : "连上以后，每晚自动排好明天", .aiPlan)
                    row("target", "目标和身体资料", goalText, .profile)
                    row("list.bullet.rectangle", "饮食计划", model.home?.planName ?? "", .plans)
                    row("yensign.circle", "饭钱、饭点和提醒", "每月饭钱、三餐时间、食堂称重价", .settings)
                }
                group("工具") {
                    row("link", "AI 连接", linkText, .aiLink)
                    row("archivebox.fill", "囤货柜", "宿舍里还剩什么，排饭先用它", .stock)
                    row("chart.bar.xaxis", "每元蛋白", "同样的钱，哪样蛋白最多", .value)
                    row("cup.and.saucer.fill", "奶茶计算", "这杯喝了要少吃多少", .tea)
                    row("magnifyingglass", "食物库", "1700 多种常见食物，能勾选能自己加", .foods)
                    row("drop.fill", "喝水、咖啡因、补剂", "喝水目标、咖啡因上限、补剂清单", .drinks(0))
                    row("camera.viewfinder", "AI 密钥和拍照识别", "用哪个 AI 帮你排饭、估算", .aiSettings)
                }
                group("学一点") {
                    row("book.fill", "饭票学堂", "蛋白、热量、外卖怎么选", .school)
                    row("rosette", "成就", "", .achievements)
                }
                group("其他") {
                    row("square.grid.2x2.fill", "首页样式", "五种：小组件墙、一张饭票、今日小票、三个圆环、此刻场景", .homeStyle)
                    row("paintpalette.fill", "主题色", "", .themes)
                    row("externaldrive.fill", "备份和恢复", "换手机、重装前存一份", .backup)
                    row("square.and.arrow.up.on.square", "导出全部数据", "一张表，Excel、WPS 都能打开", .export)
                    row("square.grid.2x2.fill", "桌面小组件", "不打开 App 也能看下一顿吃什么", .widgets)
                    row("dumbbell.fill", "上杠", model.home?.x?.act.train == nil ? "和健身 App 互通：练得多，多排一点吃的" : "连着：练得多，多排一点吃的", .gym)
                    row("heart.fill", "Apple 健康", healthText, .health)
                    row("sparkles", "这次更新了什么", "", .whatsNew, zoom: false)
                }
                Text("饭票 \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")")
                    .font(.system(size: 12)).foregroundStyle(C.ink3).frame(maxWidth: .infinity).padding(.top, 6)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 40)
            .environment(\.warmUI, warm)
            .environment(\.warmTex, warm ? "tx_leather" : nil)
        }
        .scrollPosition($pos)
        .scrollIndicators(.hidden)
        .softEdges()
        .background { if warm { WarmPageBG(top: "bg_me_w") } else { PageBG() } }
        .modifier(WarmScrollFade(on: warm))
        .task {
            // 截图用：-fpMeScroll 滑到最下面看「用旧版界面」开关
            if LaunchArgs.has("-fpMeScroll") {
                try? await Task.sleep(for: .milliseconds(1400))
                withAnimation { pos.scrollTo(edge: .bottom) }
            }
        }
    }

    private var linkText: String {
        let l = AICloud.shared.linked
        return l.isEmpty ? "让 Claude、豆包帮你记、排饭、改设置" : "连着 " + l.map(\.app.name).joined(separator: "、")
    }

    private var healthText: String {
        UserDefaults.standard.bool(forKey: "fp.health") ? "接上了 · 吃的喝的写进健康" : "用手表的运动消耗调整吃多少"
    }

    private var goalText: String {
        guard let h = model.home else { return "" }
        return "\(h.goalName) · 每天蛋白 \(Fmt.n(h.T.protein))g · \(Fmt.k(h.T.kcal)) 千卡"
    }

    private var head: some View {
        HStack(spacing: 14) {
            OrbView(size: 46)
                .frame(width: 64, height: 64)
                // 6.35 冷白的光球在皮革上太跳：染成黄铜色的暖光
                .colorMultiply(warm ? Color(hex: 0xffcf94) : .white)
            VStack(alignment: .leading, spacing: 4) {
                Text(model.home?.goalName ?? "我").font(.system(size: 20, weight: .heavy)).foregroundStyle(C.ink)
                if let h = model.home {
                    Text("每天预算 ¥\(Fmt.n(h.budget)) · 这周记了 \(Fmt.n(h.week ?? 0)) 天").font(.system(size: 13)).foregroundStyle(C.ink2)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .solidCard(22)
    }

    private func group<V: View>(_ t: String, @ViewBuilder _ c: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(t).font(.system(size: 14, weight: .heavy)).foregroundStyle(C.ink2).padding(.leading, 4)
            VStack(spacing: 8) { c() }
        }
    }

    @ViewBuilder
    private func row(_ icon: String, _ t: String, _ s: String, _ r: Route, zoom: Bool = true) -> some View {
        let b = Button { model.route = r } label: { MyRow(icon: icon, title: t, sub: s) }.buttonStyle(.press)
        if zoom { b.zoomSource(r) } else { b }
    }
}

struct MyRow: View {
    let icon: String
    let title: String
    let sub: String
    @Environment(\.warmUI) private var warm
    var body: some View {
        let C = WarmInk(on: warm)
        HStack(spacing: 14) {
            if warm {
                BrassIcon(icon: icon)
            } else {
            Image(systemName: icon).font(.system(size: 17, weight: .bold)).foregroundStyle(PS.red)
                .frame(width: 34, height: 34).background(Look.gold ? PS.red.opacity(0.14) : hx(0x2a1417), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 16, weight: .bold)).foregroundStyle(C.ink)
                if !sub.isEmpty { Text(sub).font(.system(size: 12.5)).foregroundStyle(C.ink2).lineLimit(1) }
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(C.ink3)
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .solidCard(18)
        .contentShape(Rectangle())
    }
}
