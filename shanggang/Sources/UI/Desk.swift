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
        let x = s.snap; x.write(); WidgetCenter.shared.reloadAllTimelines(); Wrist.shared.send(s, x)
    }
    // 小组件上点过的水，打开 App 时补进来
    static func take(_ s: Store) {
        let a = Snap.sips(); guard !a.isEmpty else { return }
        Snap.set([]); s.eat(a.map { Intake(at: $0.at, meal: .at($0.at), name: "水", amount: "\(Engine.num($0.ml)) 毫升", ml: $0.ml) })
    }
    static func open(_ u: URL, _ nav: Nav) {
        nav.path = []
        switch u.host() { case "eat": nav.tab = .eat; case "plan": nav.tab = .plan; nav.planTab = .month; default: nav.tab = .today }
    }
}
extension Store {
    var snap: Snap {
        var x = Snap(); let n = clock(), e = sum(todayEats)
        x.at = n
        x.days = (0..<7).compactMap { k in
            guard let d = Engine.cal.date(byAdding: .day, value: k, to: n) else { return nil }
            switch plan(on: d) {
            case .t(let t)?: return .init(key: Self.key(d), name: t.name, line: "\(items(t).count) 个动作，大约 \(minutes(t)) 分钟", look: t.look)
            case .c(let c)?: return .init(key: Self.key(d), name: c.name, line: "\(c.minutes) 分钟，\(effortNames[c.effort - 1])", look: c.photo)
            case nil: return .init(key: Self.key(d), name: "休息", line: "让肌肉长一长", look: "rest", rest: true)
            }
        }
        x.done = todayDone.map { "\($0.name)，用了 \($0.minutes) 分钟" }; x.streak = streak; x.week = week(0).map { finished(on: $0) != nil }
        x.k = data.goals.k; x.eat = e.k; x.p = e.p; x.pGoal = data.goals.p; x.ml = e.ml; x.mlGoal = data.goals.ml; x.cup = data.goals.cup
        x.move = Double(data.sessions.filter { Engine.days($0.end, n) == 0 }.reduce(0) { $0 + $1.minutes })
        return x
    }
}
// 灵动岛和锁屏
@MainActor enum Live {
    private static var now: Activity<LiftAttributes>? { Activity<LiftAttributes>.activities.first }
    static func show(_ name: String, _ s: LiftAttributes.ContentState) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled, !arg("-sgDemo") else { return }
        let c = ActivityContent(state: s, staleDate: s.until?.addingTimeInterval(120) ?? Date().addingTimeInterval(3600 * 3))
        if let a = now { Task { await a.update(c) } } else { _ = try? Activity.request(attributes: LiftAttributes(name: name), content: c) }
    }
    static func end() { for a in Activity<LiftAttributes>.activities { Task { await a.end(nil, dismissalPolicy: .immediate) } } }
    // 训练：歇着就倒计时，练着就写第几组
    static func train(_ s: Store) {
        guard let a = s.active, a.session.items.indices.contains(a.index), let e = s.ex(a.session.items[a.index].ex) else { end(); return }
        let l = a.session.items[a.index], load = l.kg > 0 ? "\(Engine.num(l.kg)) 公斤，" : ""
        if let u = a.restUntil, u > Date() { show(a.session.name, .init(title: "歇一会儿", sub: l.full ? "\(e.name)做完了" : "下一组：\(e.name) \(load)\(l.doing) \(e.seconds ? "秒" : "次")", from: u.addingTimeInterval(-a.restTotal), until: u)) }
        else { show(a.session.name, .init(title: e.name, sub: "\(load)\(l.doing) \(e.seconds ? "秒" : "次")", big: "\(min(l.done.count + 1, max(l.sets, 1)))/\(l.sets)")) }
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
                        ZStack { WaterBack(); WaterFace(snap: s, now: n) { PlusDot() }.padding(16) }.frame(maxWidth: .infinity).frame(height: 158).clipShape(RoundedRectangle(cornerRadius: 24))
                        ZStack { DayBack(); DayFace(snap: s, now: n) }.frame(maxWidth: .infinity).frame(height: 158).clipShape(RoundedRectangle(cornerRadius: 24))
                    }.padding(.top, 12)
                    HStack(spacing: 12) {
                        ZStack { Look.c(0x101417); RingsFace(snap: s, now: n) }.frame(maxWidth: .infinity).frame(height: 158).clipShape(RoundedRectangle(cornerRadius: 24))
                        ZStack { TodayBack(snap: s, now: n); TodayFace(snap: s, now: n).padding(16) }.frame(maxWidth: .infinity).frame(height: 158).clipShape(RoundedRectangle(cornerRadius: 24))
                    }.padding(.top, 12)
                    Text("怎么放").font(.system(size: 20, weight: .bold)).padding(.top, 26).padding(.bottom, 6)
                    ForEach(Array(["在手机桌面空白的地方按住不放。", "点左上角「编辑」，再点「添加小组件」。", "搜「上杠」，挑一个，点「添加小组件」。", "锁屏也能放：按住锁屏，点「自定」。"].enumerated()), id: \.offset) { i, t in
                        HStack(alignment: .firstTextBaseline, spacing: 14) { Text("\(i + 1)").font(.num(24)).frame(width: 16); Text(t).font(.system(size: 17)).lineSpacing(5) }.padding(.vertical, 7)
                    }
                    if Snap.dir == nil { Text("这次安装的签名里没有「共用文件夹」这个权限，小组件放得上去，但是看不到你的数据。要换一个带 App Groups 权限的证书重新签名。").font(.system(size: 16)).foregroundStyle(Color.tired).lineSpacing(5).padding(.top, 14) }
                    Text("训练和跑步的时候，锁屏和灵动岛会自己显示还要歇多久、跑了多久，不用设置。").font(.system(size: 15)).foregroundStyle(Color.mute).lineSpacing(5).padding(.top, 14)
                }.padding(.bottom, 30)
            }.scrollIndicators(.hidden)
        }.padding(.horizontal, 24).foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
    }
}
