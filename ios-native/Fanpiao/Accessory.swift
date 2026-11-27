import SwiftUI

// iOS 26 底栏上的浮窗（像音乐的迷你播放条）：显示「下一顿」。
// 往下滑页面时底栏缩小，浮窗跟着缩到底栏旁边；往上滑又展开。iOS 18 上没有这个组件，就不显示。
// 4.5.0（31）：整页（安排三餐 / 饮食）开着时把它藏起来——系统藏底栏时不会顺带藏它，之前就和整页底部的红色大按钮叠在了一起。
// 藏起来的那段时间，由一条长得一模一样的玻璃条接班：从它的位置飞到整页上面（见 MealPill.swift）。

struct TabChrome: ViewModifier {
    @Environment(TodayMotion.self) private var m
    @Environment(UIState.self) private var ui

    func body(content: Content) -> some View {
        let on = !(m.accOff && ui.tab == 0)
        if #available(iOS 26.1, *) {
            content
                .tabViewBottomAccessory(isEnabled: on) { NextMealAccessory() }
                .tabBarMinimizeBehavior(.onScrollDown)
        } else if #available(iOS 26.0, *) {
            // 26.0 没有 isEnabled：里面没东西时系统就不显示浮窗
            content
                .tabViewBottomAccessory { if on { NextMealAccessory() } }
                .tabBarMinimizeBehavior(.onScrollDown)
        } else {
            content
        }
    }
}

@available(iOS 26.0, *)
struct NextMealAccessory: View {
    @Environment(AppModel.self) private var model
    @Environment(UIState.self) private var ui
    @Environment(TodayMotion.self) private var m
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement

    var body: some View {
        let inline = placement == .inline
        let info = PillText.accessory(model, tab: ui.tab)
        PillFace(a: info, look: inline ? .inline : .full, showCheck: info.slot != nil,
                 onEat: { if let s = info.slot { Task { await model.eatMeal(s) } } },
                 onSnap: { model.route = .snap },
                 onTap: openToday)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // 量浮窗在屏幕上的位置：打开整页时，替身从这里起飞
            .background(AccessoryProbe())
            .sensoryFeedback(.success, trigger: model.home?.eaten.kcal ?? 0)
            .animation(.spring(response: 0.4, dampingFraction: 0.86), value: info.slot)
            .animation(.spring(response: 0.4, dampingFraction: 0.86), value: inline)
    }

    /// 点浮窗：不在「此刻」就回「此刻」；已经在「此刻」，就去今天页、卡片长成三餐整页
    private func openToday() {
        if ui.tab != 4 { ui.tab = 4; return }
        Task {
            if ui.tab != 0 {
                ui.tab = 0
                try? await Task.sleep(for: .milliseconds(380))
            }
            if model.dayOffset != 0 { await model.setDay(0) }
            m.openSheet()
        }
    }
}
