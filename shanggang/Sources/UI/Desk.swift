import SwiftUI
import WidgetKit
import ActivityKit
import AVFoundation

// 把「今天」交给桌面小组件和手表
@MainActor enum Desk {
    private static var job: Task<Void, Never>?
    // 改了数据以后等一小会儿再写，连着点不会写很多次
    static func changed(_ s: Store) {
        job?.cancel()
        job = Task { try? await Task.sleep(for: .seconds(0.5)); guard !Task.isCancelled else { return }; flush(s) }
    }
    static func flush(_ s: Store) {
        let x = s.snap; x.write(); Bridge.push(s); ForgetNotice.plan(s); WidgetCenter.shared.reloadAllTimelines(); Wrist.shared.send(s, x)
    }
    static func open(_ u: URL, _ nav: Nav) {
        nav.path = []
        switch u.host() { case "body": nav.tab = .records; case "plan": nav.tab = .plan; nav.planTab = .month; default: nav.tab = .today }
    }
}
extension Store {
    var snap: Snap {
        var x = Snap(); let n = clock()
        x.at = n
        x.days = (0..<7).compactMap { k in
            guard let d = Engine.cal.date(byAdding: .day, value: k, to: n) else { return nil }
            switch plan(on: d) ?? (turning && k > 0 ? turnNext().map { .t($0) } : nil) {
            case .t(let t)?: return .init(key: Self.key(d), name: t.name, line: "\(items(t).count) 个动作，大约 \(minutes(t)) 分钟", look: t.look)
            case .c(let c)?: return .init(key: Self.key(d), name: c.name, line: "\(c.minutes) 分钟，\(effortNames[c.effort - 1])", look: c.photo)
            case nil: return .init(key: Self.key(d), name: "休息", line: "让肌肉长一长", look: "rest", rest: true)
            }
        }
        x.done = todayDone.map { "\($0.name)，用了 \($0.minutes) 分钟" }; x.streak = moved; x.week = week(0).map { finished(on: $0) != nil }
        if let e = eaten, !e.nonum { x.p = e.p; x.pGoal = e.pGoal }; x.sleep = slept(on: n)?.hours
        x.move = Double(data.sessions.filter { Engine.days($0.end, n) == 0 }.reduce(0) { $0 + $1.minutes })
        return x
    }
}
// 灵动岛和锁屏
@MainActor enum Live {
    private static var now: Activity<LiftAttributes>? { Activity<LiftAttributes>.activities.first }
    static var job: Task<Void, Never>?
    static func show(_ name: String, _ s: LiftAttributes.ContentState) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled, !arg("-sgDemo") else { return }
        var s = s; s.light = UIScreen.main.traitCollection.userInterfaceStyle == .light
        let c = ActivityContent(state: s, staleDate: s.until ?? Date().addingTimeInterval(3600 * 3))     // 过了时间，岛上换成「歇够了」
        if let a = now { job = Task { await a.update(c) } } else { _ = try? Activity.request(attributes: LiftAttributes(name: name), content: c) }
    }
    static func end() { for a in Activity<LiftAttributes>.activities { Task { await a.end(nil, dismissalPolicy: .immediate) } } }
    // 训练：歇着就倒计时，练着就写第几组
    static func train(_ s: Store) {
        guard let a = s.active, a.session.items.indices.contains(a.index), let e = s.ex(a.session.items[a.index]) else { end(); return }
        if a.pausedAt != nil { show(a.session.name, .init(title: "暂停了", sub: a.session.name, big: clockText(a.elapsed(Date())))); return }
        let l = a.session.items[a.index], w = l.warmNow, kg: Double = w?.kg ?? l.kg, reps: Int = w?.reps ?? l.doing
        let load: String = (w == nil ? "" : "热身 ") + (kg > 0 ? "\(s.shown(kg, e.id)) \(s.unit(e.id))，" : ""), what: String = load + "\(reps) " + (e.seconds ? "秒" : "次")
        let nth: String = w != nil ? "\(l.warmDone + 1)/\(l.warm?.count ?? 1)" : "\(min(l.done.count + 1, max(l.sets, 1)))/\(l.sets)"
        let short: String = (kg > 0 ? "\(s.shown(kg, e.id)) \(s.unit(e.id)) × " : "") + "\(reps) " + (e.seconds ? "秒" : "次")
        if let u = a.restUntil, u > Date() { show(a.session.name, .init(title: "歇一会儿", sub: l.full ? "\(e.name)做完了" : "下一组：\(e.name) \(what)", from: u.addingTimeInterval(-a.restTotal), until: u, next: l.full ? "去做下一个动作" : "下一组 \(short)", name: e.name, look: UIImage(named: "x-" + e.id) == nil ? nil : "x-" + e.id, done: l.done.count, sets: max(l.sets, l.done.count), style: s.data.settings.lock)) }
        else { show(a.session.name, .init(title: e.name, sub: what, big: nth)) }
    }
    static func cardio(_ s: Store, km: Double) {
        guard let a = s.data.cardio else { end(); return }
        let e = a.elapsed(Date()); let sub = a.outdoors ? String(format: "%.2f 公里", km) : a.course.flatMap { Cardio.map[$0] }.map { a.phase < $0.phases.count ? $0.phases[a.phase].name : "做完了" } ?? "进行中"
        show(a.name, a.pausedAt == nil ? .init(title: a.name, sub: sub, since: Date().addingTimeInterval(-e)) : .init(title: a.name, sub: "暂停了，" + sub, big: clockText(e)))
    }
}
// 训练时说一句话
@MainActor enum Voice {
    private static let v = AVSpeechSynthesizer()
    static func say(_ s: String) { let u = AVSpeechUtterance(string: s); u.voice = AVSpeechSynthesisVoice(language: "zh-CN"); u.rate = 0.52; v.speak(u) }
    static func hush() { v.stopSpeaking(at: .immediate) }
}

// 桌面小组件：先看样子，再教怎么加
struct DeskPage: View {
    @Environment(Store.self) private var store
    var body: some View {
        let s = store.snap, n = store.clock()
        VStack(alignment: .leading, spacing: 0) {
            BackButton().padding(.leading, -12)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("放到桌面").font(.hei(42)).padding(.top, 6).padding(.bottom, 14)
                    ZStack { TodayBack(snap: s, now: n); TodayFace(snap: s, now: n, wide: true).padding(16) }.frame(height: 158).clipShape(RoundedRectangle(cornerRadius: 24))
                    HStack(spacing: 12) {
                        ZStack { DayBack(); DayFace(snap: s, now: n) }.frame(maxWidth: .infinity).frame(height: 158).clipShape(RoundedRectangle(cornerRadius: 24))
                        ZStack { Look.c(0x101417); RingsFace(snap: s, now: n) }.frame(maxWidth: .infinity).frame(height: 158).clipShape(RoundedRectangle(cornerRadius: 24))
                    }.padding(.top, 12)
                    Text("怎么放").font(.system(size: 20, weight: .bold)).padding(.top, 26).padding(.bottom, 6)
                    ForEach(Array(["在手机桌面空白的地方按住不放。", "点左上角「编辑」，再点「添加小组件」。", "搜「上杠」，挑一个，点「添加小组件」。", "锁屏也能放：按住锁屏，点「自定」。"].enumerated()), id: \.offset) { i, t in
                        HStack(alignment: .firstTextBaseline, spacing: 14) { Text("\(i + 1)").font(.num(24)).frame(width: 16); Text(t).font(.system(size: 17)).lineSpacing(5) }.padding(.vertical, 7)
                    }
                    if Link.dir == nil { Text("这次安装的签名里没有「共用文件夹」这个权限，小组件放得上去，但是看不到你的数据。要换一个带 App Groups 权限的证书重新签名。").font(.system(size: 16)).foregroundStyle(Color.tired).lineSpacing(5).padding(.top, 14) }
                    Text("训练和跑步的时候，锁屏和灵动岛会自己显示还要歇多久、跑了多久，不用设置。").font(.system(size: 15)).foregroundStyle(Color.mute).lineSpacing(5).padding(.top, 14)
                }.padding(.bottom, 30)
            }.scrollIndicators(.hidden)
        }.padding(.horizontal, 24).foregroundStyle(Color.chalk).background(Floor())
    }
}

// 锁屏倒计时：五套样子挑一套
struct LockPage: View {
    @Environment(Store.self) private var store
    @State private var light = false
    var body: some View {
        let now = store.data.settings.lock, ink: Color = light ? .black : .white, paper: Color = light ? .white : .black
        VStack(alignment: .leading, spacing: 0) {
            BackButton().padding(.leading, -12)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("锁屏倒计时").font(.hei(42)).padding(.top, 6).padding(.bottom, 6)
                    Text("歇着的时候锁屏上显示哪一套。颜色跟着手机走，浅色是白卡，深色是黑卡。").font(.system(size: 15)).foregroundStyle(Color.mute).lineSpacing(4).padding(.bottom, 14)
                    HStack(spacing: 10) { Chip(title: "看深色", on: !light) { withAnimation(.snappy) { light = false } }; Chip(title: "看浅色", on: light) { withAnimation(.snappy) { light = true } } }
                    ForEach(0..<LockFace.names.count, id: \.self) { i in
                        Button { Feel.tick(store.data.settings); withAnimation(.snappy) { store.change { $0.settings.lock = i } }; if store.active != nil { Live.train(store) } } label: {
                            VStack(alignment: .leading, spacing: 9) {
                                HStack { Text(LockFace.names[i]).font(.system(size: 18, weight: .bold)); Spacer(); Image(systemName: now == i ? "checkmark.circle.fill" : "circle").font(.system(size: 23)).foregroundStyle(now == i ? Color.chalk : Color.mute) }
                                LockFace(s: .init(title: "", sub: "", next: "下一组 60 公斤 × 8 次", name: "深蹲", look: "x-squat", done: 2, sets: 4, style: i), ink: ink, paper: paper, still: true)
                                    .padding(.horizontal, 16).padding(.vertical, 14).background(paper, in: RoundedRectangle(cornerRadius: 24)).overlay { RoundedRectangle(cornerRadius: 24).strokeBorder(.white.opacity(now == i ? 0.9 : 0.14), lineWidth: now == i ? 2 : 0.8) }
                            }.contentShape(Rectangle())
                        }.buttonStyle(Press()).accessibilityElement(children: .ignore).accessibilityLabel("样子：\(LockFace.names[i])").accessibilityAddTraits(now == i ? [.isButton, .isSelected] : .isButton).padding(.top, 22)
                    }
                }.padding(.bottom, 30)
            }.scrollIndicators(.hidden)
        }.padding(.horizontal, 18).foregroundStyle(Color.chalk).background(Floor())
    }
}
