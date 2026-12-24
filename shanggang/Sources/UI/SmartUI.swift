import SwiftUI
import UserNotifications

// 1.6：开始以前问要不要先补上次的、器械被占了换一个、忘了点结束

// 把要开始的训练放进 t：上次有没练到的就先问一句，没有就直接开始
struct Starter: ViewModifier {
    @Binding var t: Template?
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var ask = false
    @State private var left: [PlanItem] = []
    func body(content: Content) -> some View {
        content.onChange(of: t) { _, x in
            guard let x, store.active == nil else { t = nil; return }
            left = store.left(for: x); if left.isEmpty { go(x, []) } else { ask = true }
        }
        .confirmationDialog(title, isPresented: $ask, titleVisibility: .visible) {
            Button("先补上") { if let t { go(t, left) } }
            Button("不补了，直接开始") { if let t { go(t, []) } }
            Button("先不练", role: .cancel) { t = nil }
        }
        .onChange(of: ask) { _, on in if !on { Task { try? await Task.sleep(for: .seconds(0.4)); if !ask { t = nil } } } }       // 点了别的地方关掉的
    }
    private var title: String { let n: [String] = left.compactMap { store.ex($0.ex)?.name }; return "上次的" + (store.leftFrom?.name ?? "训练") + "，" + n.joined(separator: "、") + "没练到。先补上吗？" }
    private func go(_ x: Template, _ lead: [PlanItem]) { if !left.isEmpty { store.leftAsked() }; store.start(x, lead: lead); t = nil; nav.training = true }
}
extension View { func starter(_ t: Binding<Template?>) -> some View { modifier(Starter(t: t)) } }

// 器械被占了：给三个练同一块肉的
struct SwapSheet: View {
    var i: Int
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var all = false
    var body: some View {
        if let a = store.active, a.session.items.indices.contains(i), let e = store.ex(a.session.items[i].ex) {
            let l = a.session.items[i], xs = store.others(i), left = l.sets - l.done.count
            let part: String = "都练" + Catalog.flesh(e).main.map { $0.name }.joined(separator: "、") + "。"
            let later: Exercise? = store.nextIndex.flatMap { store.ex(a.session.items[$0].ex) }, rows = xs.count + (later == nil ? 0 : 1)
            let keep: String = l.done.isEmpty ? "" : "做过的 \(l.done.count) 组留着，剩下 \(left) 组用新的做。"
            if all { PickSheet(one: true, part: e.part, title: "换成哪个") { p in if let x = p.first { pick(x) } } }
            else {
                VStack(alignment: .leading, spacing: 0) {
                    Text("换一个动作").font(.hei(30)).padding(.top, 28)
                    Text(xs.isEmpty ? "动作库里没有更像的了，可以先做后面的。" + keep : part + keep).font(.system(size: 16)).foregroundStyle(Color.soft).lineSpacing(4).padding(.top, 6).padding(.bottom, 12)
                    ForEach(xs) { x in
                        Hair()
                        Button { pick(x.e) } label: {
                            HStack(spacing: 14) {
                                Fig(e: x.e, h: 92)
                                VStack(alignment: .leading, spacing: 4) { Text(x.e.name).font(.system(size: 19, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7); Text(x.why).font(.system(size: 15)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.8) }
                                Spacer(minLength: 0); Image(systemName: "arrow.right").font(.system(size: 16, weight: .semibold)).foregroundStyle(Color.mute)
                            }.frame(height: 104).contentShape(Rectangle())
                        }.buttonStyle(Press()).accessibilityElement(children: .ignore).accessibilityLabel("换成\(x.e.name)，\(x.why)").accessibilityAddTraits(.isButton)
                    }
                    // 也可以不换：先做后面的，这个等会儿再回来做
                    if let later {
                        Hair()
                        Button { Feel.tap(store.data.settings); if let n = store.nextIndex { withAnimation(.snappy) { store.go(n) } }; dismiss() } label: {
                            HStack(spacing: 14) {
                                Fig(e: later, h: 92)
                                VStack(alignment: .leading, spacing: 4) { Text("先做\(later.name)").font(.system(size: 19, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7); Text("不换，这个等会儿再做").font(.system(size: 15)).foregroundStyle(Color.mute) }
                                Spacer(minLength: 0); Image(systemName: "arrow.uturn.down").font(.system(size: 16, weight: .semibold)).foregroundStyle(Color.mute)
                            }.frame(height: 104).contentShape(Rectangle())
                        }.buttonStyle(Press()).accessibilityElement(children: .ignore).accessibilityLabel("先做\(later.name)，这个等会儿再做").accessibilityAddTraits(.isButton)
                    }
                    Hair()
                    Button { withAnimation(.snappy) { all = true } } label: { Text(xs.isEmpty ? "自己找一个" : "都不合适，自己找").font(.system(size: 16, weight: .semibold)).foregroundStyle(Color.soft).frame(maxWidth: .infinity).frame(height: 56).contentShape(Rectangle()) }.buttonStyle(Press())
                    Spacer(minLength: 0)
                }.padding(.horizontal, 24).foregroundStyle(Color.chalk).presentationDetents([.height(CGFloat(rows) * 105 + 226), .large]).presentationBackground(Color(hex: 0x0E1113)).presentationDragIndicator(.visible)
            }
        } else { Color.clear.onAppear { dismiss() } }
    }
    private func pick(_ x: Exercise) { Feel.tap(store.data.settings); withAnimation(.snappy) { store.replace(i, x.id) }; dismiss() }
}

// 还在练吗：四十五分钟没动静，盖在训练页上问一句
struct QuietPage: View {
    var stay: () -> Void
    var end: () -> Void
    @Environment(Store.self) private var store
    var body: some View {
        ZStack {
            Color.ink.opacity(0.97).ignoresSafeArea()
            VStack(spacing: 14) {
                Text("还在练吗").font(.hei(64)).lineLimit(1).minimumScaleFactor(0.6)
                Text(store.active?.session.setCount == 0 ? "一组都还没记。" : "上一组是 \(store.quiet) 分钟以前。").font(.system(size: 18)).foregroundStyle(Color.soft)
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    if case .ask(let u) = store.idle { let s = max(0, Int(u.timeIntervalSince(store.clock()).rounded(.up))); Text("再过 \(s / 60):\(String(format: "%02d", s % 60)) 自己结束，记到最后一组").font(.system(size: 16)).foregroundStyle(Color.mute).multilineTextAlignment(.center).monospacedDigit() }
                }
                BigButton(title: "还在练", height: 64, action: stay).padding(.top, 22)
                Button(store.active?.session.setCount == 0 ? "不练了" : "结束，记到最后一组", action: end).font(.system(size: 17, weight: .semibold)).foregroundStyle(Color.soft).frame(maxWidth: .infinity).frame(height: 52)
            }.padding(.horizontal, 24)
        }.foregroundStyle(Color.chalk)
    }
}
// 今天页最上面：上次忘了点结束，帮你收工了
struct ForgotCard: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    var body: some View {
        if let f = store.data.forgot, store.canReopen, let s = store.data.sessions.last {
            let c = Engine.cal.dateComponents([.hour, .minute], from: s.end), d = Engine.days(s.end, store.clock())
            let when: String = String(format: "%d:%02d", c.hour ?? 0, c.minute ?? 0), whose: String = (d == 1 ? "昨天的" : "") + f.active.session.name
            VStack(alignment: .leading, spacing: 12) {
                Text("\(whose)忘了点结束。已经帮你记好 \(s.setCount) 组，时间算到最后一组，\(when)。").font(.system(size: 16)).lineSpacing(4).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    Button { Feel.tap(store.data.settings); if store.reopen() { nav.training = true } } label: { Text("接着练").font(.system(size: 16, weight: .bold)).foregroundStyle(Color.ink).frame(maxWidth: .infinity).frame(height: 46).background(Color.chalk, in: Capsule()) }
                    Button { withAnimation(.snappy) { store.forgotSeen() } } label: { Text("知道了").font(.system(size: 16, weight: .bold)).frame(maxWidth: .infinity).frame(height: 46).background(Color.white.opacity(0.14), in: Capsule()) }
                }.buttonStyle(Press())
            }.padding(16).glass(RoundedRectangle(cornerRadius: 22))
        }
    }
}
// App 关着的时候靠通知来问
enum ForgetNotice {
    static let id = "forget"
    @MainActor static func plan(_ s: Store) {
        let c = UNUserNotificationCenter.current(); c.removePendingNotificationRequests(withIdentifiers: [id])
        guard let a = s.active, a.session.setCount > 0, s.data.settings.forget > 0 else { c.removeDeliveredNotifications(withIdentifiers: [id]); return }
        let t = a.touched.addingTimeInterval(Double(s.data.settings.forget) * 60).timeIntervalSince(s.clock()); guard t > 1 else { return }
        let m = UNMutableNotificationContent(); m.title = "还在练吗"; m.body = "\(s.data.settings.forget) 分钟没动静了。点开接着练；不管它，就记到最后一组。"; m.sound = .default
        c.add(UNNotificationRequest(identifier: id, content: m, trigger: UNTimeIntervalNotificationTrigger(timeInterval: t, repeats: false)))
    }
}
