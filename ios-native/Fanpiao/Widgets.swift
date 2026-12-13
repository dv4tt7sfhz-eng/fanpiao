import SwiftUI
import WidgetKit

// MARK: - 5.4 桌面小组件：App 这边算好数据写给小组件；「我的 → 桌面小组件」看看长什么样、怎么加

extension AppModel {
    /// 桌面小组件要的数据（从首页算好的数据里挑）
    func widgetSnap(_ h: HomeVM) -> WidgetSnap {
        let d = DayPlan(h, hour: hour)
        let f = d.focus
        let left = f?.left ?? []
        var t = Totals()
        for it in left { t.kcal += it.kcal; t.p += it.p; t.cost += it.cost }
        return WidgetSnap(date: h.date, slot: f?.id ?? "", name: f?.name ?? "", time: f.map { PF.time($0.time) } ?? "",
                          hour: f?.time ?? 0, items: left.map { "\($0.n) \(PF.amount($0).0)" },
                          kcal: t.kcal, p: t.p, cost: t.cost, allDone: f == nil && !d.meals.isEmpty,
                          pLeft: d.proteinLeft, pEaten: h.eaten.p, pGoal: h.T.protein,
                          water: h.x?.water.ml ?? 0, waterGoal: h.x?.water.goal ?? 0, nonum: h.nonum)
    }
}

struct WidgetsSheet: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let s = model.home.map { model.widgetSnap($0) } ?? .demo
        SheetFrame(title: "桌面小组件") {
            // 6.1.3 每个功能页顶上都有自己的金色立体标志
            EmblemHeader(kind: .perks, glyph: "件", height: 150)
            Text("不打开饭票，在桌面上就能看下一顿吃什么、还差多少蛋白。中号的上面有「吃了」，点一下打开饭票直接记上。")
                .font(.footnote).foregroundStyle(Palette.ink2)
                .fixedSize(horizontal: false, vertical: true)
            Text("长这样（用的是你今天的数据）").font(.subheadline.weight(.bold)).padding(.top, 4)
            HStack(alignment: .top, spacing: 14) {
                preview(FPWidgetSmall(s: s), w: 158, h: 158)
                VStack(alignment: .leading, spacing: 10) {
                    lock(FPWidgetRect(s: s), w: 160, h: 64)
                    lock(FPWidgetCircle(s: s), w: 64, h: 64)
                    Text("锁屏上也能放").font(.caption).foregroundStyle(Palette.ink3)
                }
            }
            preview(FPWidgetMedium(s: s), w: nil, h: 158)
            VStack(alignment: .leading, spacing: 10) {
                Text("怎么加到桌面").font(.subheadline.weight(.bold))
                step(1, "在桌面空白的地方长按，等图标开始晃。")
                step(2, "点左上角的「编辑」，再点「添加小组件」。")
                step(3, "搜「饭票」，左右滑选大小，点「添加小组件」。")
                Text("锁屏：长按锁屏 →「自定」→ 锁定屏幕 → 点时间下面的方框 → 选饭票。")
                    .font(.caption).foregroundStyle(Palette.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .glassCard(cornerRadius: 22)
            Text("小组件每半小时自己更新一次；在饭票里记了什么，它马上跟着变。如果搜不到「饭票」，可能是安装包的签名不带小组件，换个签名方式试试。")
                .font(.caption).foregroundStyle(Palette.ink3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// 桌面上的样子：饭票红的底、大圆角（只是预览，点了不会跳）
    private func preview<V: View>(_ v: V, w: CGFloat?, h: CGFloat) -> some View {
        v.padding(16)
            .frame(width: w, height: h)
            .frame(maxWidth: w == nil ? .infinity : nil)
            .background(FPWidgetBG())
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .shadow(color: PS.red.opacity(0.25), radius: 14, y: 6)
            .allowsHitTesting(false)
    }

    /// 锁屏上的样子：半透明的白字
    private func lock<V: View>(_ v: V, w: CGFloat, h: CGFloat) -> some View {
        v.padding(8)
            .frame(width: w, height: h)
            .foregroundStyle(.white)
            .background(Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .allowsHitTesting(false)
    }

    private func step(_ n: Int, _ t: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(n)").font(.system(size: 13, weight: .heavy)).foregroundStyle(Color.black)
                .frame(width: 22, height: 22).background(Color.white, in: Circle())
            Text(t).font(.subheadline).fixedSize(horizontal: false, vertical: true)
        }
    }
}
