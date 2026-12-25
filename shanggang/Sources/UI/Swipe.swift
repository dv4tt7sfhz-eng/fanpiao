import SwiftUI

// 一行往左滑是删掉，往右滑是照着再来一组。横着滑才算，竖着滑还是翻页
struct SidePan: UIGestureRecognizerRepresentable {
    var move: (CGFloat) -> Void
    var end: (CGFloat) -> Void
    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }
    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer { let p = UIPanGestureRecognizer(); p.maximumNumberOfTouches = 1; p.delegate = context.coordinator; return p }
    func handleUIGestureRecognizerAction(_ p: UIPanGestureRecognizer, context: Context) {
        let x = p.translation(in: p.view).x
        switch p.state { case .changed: move(x); case .ended: end(x); case .cancelled, .failed: end(0); default: break }
    }
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool { guard let p = g as? UIPanGestureRecognizer else { return true }; let v = p.velocity(in: p.view); return abs(v.x) > abs(v.y) * 1.5 }
    }
}
struct SwipeRow<V: View>: View {
    var hint = false                   // 第一次用：自己露一下，让人知道能滑
    var copy: () -> Void
    var cut: (() -> Void)?
    @ViewBuilder var row: V
    @Environment(Store.self) private var store
    @State private var x: CGFloat = 0
    @State private var ready = false
    static var far: CGFloat { 84 }
    private var show: Double { min(1, Double(abs(x)) / 60.0) }
    var body: some View {
        row.offset(x: x)
            .background {
                HStack { if x > 0 { tag("再来一组", "plus.square.on.square") }; Spacer(minLength: 0); if x < 0 { tag("删掉", "trash") } }.opacity(show).accessibilityHidden(true)
            }
            .contentShape(Rectangle())
            .gesture(SidePan(move: { t in
                let long: CGFloat = abs(t), side: CGFloat = t < 0 ? -1 : 1
                var k: CGFloat = t
                if t < 0, cut == nil { k = t * 0.15 } else if long > Self.far { k = side * (Self.far + (long - Self.far) * 0.3) }
                x = k; let r = abs(k) >= Self.far; if r != ready { ready = r; if r { Feel.tick(store.data.settings) } }
            }, end: { t in
                let go = ready; ready = false; withAnimation(.spring(duration: 0.3, bounce: 0.15)) { x = 0 }
                if go { if t > 0 { copy() } else { cut?() } }
            }))
            .task(id: hint) {
                guard hint, !UserDefaults.standard.bool(forKey: "sg.swiped"), !ProcessInfo.processInfo.arguments.contains("-sgDemo") || arg("peek") else { return }
                try? await Task.sleep(for: .seconds(1.6)); guard !Task.isCancelled, x == 0 else { return }
                withAnimation(.easeInOut(duration: 0.45)) { x = -66 }; try? await Task.sleep(for: .seconds(arg("peek") ? 30 : 1.1))
                if !arg("peek") { UserDefaults.standard.set(true, forKey: "sg.swiped") }; withAnimation(.spring(duration: 0.4, bounce: 0.2)) { x = 0 }
            }
    }
    private func tag(_ t: String, _ i: String) -> some View { Label(t, systemImage: i).font(.system(size: 14, weight: .bold)).foregroundStyle(ready ? Color.chalk : Color.mute).fixedSize() }
}
