import SwiftUI

// 4.7 分享卡片：今天吃了什么 / 这一周 / 浅色状态卡，左右滑选一张，直接存图或发出去。
// 卡片是用 ImageRenderer 画成 3 倍大小的图片，所以里面的数据都直接传进去（画图时拿不到 App 的环境）。

extension L {
    static let shareTodayTag = "今天这样吃"
    static let shareWeekTag = "这一周"
    static let shareStats = ["热量", "蛋白", "花了"]
    static let shareWeekStats = ["好好吃饭", "平均每天花", "连续打卡"]
    static func shareDays(_ n: Double) -> String { "\(Fmt.n(n)) 天" }
    static let shareSlogan = "吃够蛋白，也不乱花钱"
    static let shareNoMeal = "这一顿还没排"
    static let shareRendering = "正在画卡片…"
    static let shareThis = "分享这张"
    static let shareToday = "分享今天"
    static let shareWeekBtn = "这周的分享卡"
}

/// 分享卡片页
struct ShareCardSheet: View {
    @Environment(AppModel.self) private var model
    @State private var page = Int(LaunchArgs.value("-fpSharePage") ?? "") ?? ShareCardSheet.startPage
    /// 从哪一张开始（周日收尾页点「这周的分享卡」时是 1）
    static var startPage = 0
    @State private var images: [Int: Image] = [:]
    @State private var days: [DayRecord] = []

    var body: some View {
        SheetFrame(title: L.shareCardTitle) {
            // 6.1.3 每个功能页顶上都有自己的金色立体标志
            EmblemHeader(kind: .perks, glyph: "享", height: 150)
            Text(L.shareCardSub).font(.footnote).foregroundStyle(Palette.ink2)
            TabView(selection: $page) {
                ForEach(0..<3, id: \.self) { i in
                    card(i)
                        .frame(width: 330, height: 500)
                        .shadow(color: .black.opacity(0.45), radius: 20, y: 10)
                        .scaleEffect(page == i ? 1 : 0.92)
                        .animation(.spring(response: 0.45, dampingFraction: 0.84), value: page)
                        .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .frame(height: 560)
            if let img = images[page] {
                ShareLink(item: img, preview: SharePreview(L.shareCardTitle, image: img)) {
                    Label(L.shareThis, systemImage: "square.and.arrow.up")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.white)
                .glassCard(cornerRadius: 25, tint: hx(0xe5404a).opacity(0.55), interactive: true)
                .transition(.opacity)
            } else {
                Text(L.shareRendering).font(.footnote).foregroundStyle(Palette.ink3).frame(maxWidth: .infinity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: images.count)
        .onDisappear { ShareCardSheet.startPage = 0 }
        .task {
            days = await model.records(7)?.days ?? []
            for i in 0..<3 {
                let r = ImageRenderer(content: card(i).frame(width: 330, height: 500).environment(\.colorScheme, .dark))
                r.scale = 3
                if let ui = r.uiImage { images[i] = Image(uiImage: ui) }
            }
        }
    }

    @ViewBuilder private func card(_ i: Int) -> some View {
        switch i {
        case 0: TodayShareCard(home: model.home)
        case 1: WeekShareCard(days: days, streak: model.home?.streak ?? 0, avg: model.stats?.monthAvg ?? 0, nonum: model.home?.nonum ?? false)
        default: LightCard(week: model.home?.week ?? model.stats?.week ?? 0, protein: model.stats?.monthProtein ?? 0, avg: model.stats?.monthAvg ?? 0)
        }
    }
}

/// 深色背景 + 红色柔光，和 App 一样的样子
private struct ShareBackdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [hx(0x1c1012), hx(0x0c0a0b)], startPoint: .top, endPoint: .bottom)
            Circle().fill(hx(0xe5404a).opacity(0.45)).frame(width: 300).blur(radius: 70).offset(x: 120, y: -190)
            Circle().fill(hx(0x8a2a8a).opacity(0.25)).frame(width: 240).blur(radius: 70).offset(x: -130, y: 210)
        }
    }
}

private struct ShareHeader: View {
    let tag: String
    var body: some View {
        HStack(spacing: 7) {
            NI.logoSplash().frame(width: 16, height: 18)
            Text(L.brand).font(.system(size: 15, weight: .heavy)).foregroundStyle(.white)
            Spacer()
            Text(tag)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(hx(0xffb0b4))
                .padding(.horizontal, 10).frame(height: 22)
                .background(Capsule().fill(hx(0xe5404a).opacity(0.18)))
        }
    }
}

private struct ShareFooter: View {
    var body: some View {
        HStack {
            Text(dateText()).font(.system(size: 11, weight: .semibold)).foregroundStyle(hx(0x8a8285))
            Spacer()
            Text(L.shareSlogan).font(.system(size: 11, weight: .semibold)).foregroundStyle(hx(0x8a8285))
        }
    }

    private func dateText() -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "zh_CN"); f.dateFormat = "M月d日"
        let d = AppModel.anchor
        let wd = Calendar(identifier: .gregorian).component(.weekday, from: d) - 1
        return f.string(from: d) + " " + L.scWeek[max(0, min(6, wd))]
    }
}

/// 今天吃了什么
struct TodayShareCard: View {
    let home: HomeVM?

    var body: some View {
        let h = home
        let anyDone = h?.meals.contains { $0.items.contains(where: \.done) } ?? false
        let t = anyDone ? h?.eaten : h?.planned
        let nonum = h?.nonum ?? false
        ZStack(alignment: .topLeading) {
            ShareBackdrop()
            VStack(alignment: .leading, spacing: 0) {
                ShareHeader(tag: L.shareTodayTag)
                Text(h?.planName ?? L.brand)
                    .font(.system(size: 34, weight: .black))
                    .foregroundStyle(.white)
                    .padding(.top, 22)
                if !nonum, let t {
                    HStack(spacing: 0) {
                        stat(L.shareStats[0], Fmt.k(t.kcal), "kcal")
                        stat(L.shareStats[1], Fmt.n(t.p), "g")
                        stat(L.shareStats[2], "¥" + Fmt.yuan(t.cost), "")
                    }
                    .padding(.top, 16)
                }
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(h?.meals ?? []) { m in
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: slotIcon(m.slot))
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(hx(0xff8a90))
                                .frame(width: 26, height: 26)
                                .background(Circle().fill(hx(0xe5404a).opacity(0.16)))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(m.name).font(.system(size: 12, weight: .bold)).foregroundStyle(hx(0xd8cccc))
                                Text(m.items.isEmpty ? L.shareNoMeal : m.items.map(\.n).joined(separator: "、"))
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.88))
                                    .lineLimit(2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                .padding(.top, 22)
                Spacer(minLength: 10)
                if let sk = h?.skin, !(h?.meals.allSatisfy { $0.items.isEmpty } ?? true) {
                    let d = anyDone ? sk.eaten : sk.plan
                    HStack(spacing: 10) {
                        pill(L.skinAcne + " " + (nonum ? L.skinAcneLv[min(2, max(0, d.level))] : Fmt.n(d.acne)), d.level >= 2 ? hx(0xff6b73) : d.level == 1 ? hx(0xe8cf8f) : hx(0x8fcaa5))
                        pill(L.skinInfl + " " + L.skinInflLv(d.infl), d.infl > 62 ? hx(0xff6b73) : d.infl >= 45 ? hx(0xe8cf8f) : hx(0x8fcaa5))
                    }
                    .padding(.bottom, 14)
                }
                ShareFooter()
            }
            .padding(24)
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
    }

    private func stat(_ k: String, _ v: String, _ u: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(k).font(.system(size: 11, weight: .semibold)).foregroundStyle(hx(0x9a8e90))
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(v).font(.system(size: 22, weight: .black)).foregroundStyle(.white).monospacedDigit()
                if !u.isEmpty { Text(u).font(.system(size: 10, weight: .semibold)).foregroundStyle(hx(0x9a8e90)) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func pill(_ s: String, _ c: Color) -> some View {
        Text(s)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(c)
            .padding(.horizontal, 10).frame(height: 24)
            .background(Capsule().fill(c.opacity(0.14)))
    }
}

/// 这一周：七根柱子 + 三个数
struct WeekShareCard: View {
    let days: [DayRecord]
    let streak: Double
    let avg: Double
    let nonum: Bool

    var body: some View {
        let maxK = max(1, days.map { max($0.e.kcal, $0.T.kcal) }.max() ?? 1)
        let good = days.filter { $0.e.kcal > 0 && $0.e.p >= $0.T.protein * 0.85 }.count
        ZStack(alignment: .topLeading) {
            ShareBackdrop()
            VStack(alignment: .leading, spacing: 0) {
                ShareHeader(tag: L.shareWeekTag)
                Text(L.shareLine)
                    .font(.system(size: 24, weight: .black))
                    .foregroundStyle(.white)
                    .padding(.top, 22)
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(days) { d in
                        let hit = d.e.kcal > 0 && d.e.p >= d.T.protein * 0.85
                        VStack(spacing: 6) {
                            ZStack(alignment: .bottom) {
                                Capsule().fill(Color.white.opacity(0.06)).frame(width: 22, height: 150)
                                Capsule()
                                    .fill(LinearGradient(colors: hit ? [hx(0x8a1a22), hx(0xff5a64)] : [hx(0x3a2a2c), hx(0x6a5a5c)], startPoint: .bottom, endPoint: .top))
                                    .frame(width: 22, height: max(8, 150 * d.e.kcal / maxK))
                            }
                            Text(label(d.d)).font(.system(size: 10, weight: .semibold)).foregroundStyle(hx(0x9a8e90))
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(.top, 26)
                HStack(spacing: 0) {
                    stat(L.shareWeekStats[0], "\(good) / \(max(days.count, 1))")
                    stat(L.shareWeekStats[1], nonum ? "—" : "¥" + Fmt.yuan(avg))
                    stat(L.shareWeekStats[2], L.shareDays(streak))
                }
                .padding(.top, 24)
                Spacer(minLength: 10)
                ShareFooter()
            }
            .padding(24)
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
    }

    private func stat(_ k: String, _ v: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(k).font(.system(size: 11, weight: .semibold)).foregroundStyle(hx(0x9a8e90))
            Text(v).font(.system(size: 20, weight: .black)).foregroundStyle(.white).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func label(_ s: String) -> String {
        if s == AppModel.today { return L.todayShort }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        guard let d = f.date(from: s) else { return "" }
        return L.weekdays[Calendar(identifier: .gregorian).component(.weekday, from: d) - 1]
    }
}
