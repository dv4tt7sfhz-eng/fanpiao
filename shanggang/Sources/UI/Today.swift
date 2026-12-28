import SwiftUI

struct TodayPage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var picking = false
    @State private var drop = false
    @State private var want: Template?

    private var done: Session? { store.todayDone }
    private var look: String { store.active?.session.look ?? store.data.cardio?.photo ?? done?.look ?? store.todayPlan?.look ?? "rest" }
    private var date: String {
        let n = store.clock(), c = Engine.cal.dateComponents([.month, .day], from: n)
        return "\(c.month ?? 1) 月 \(c.day ?? 1) 日，\(Engine.dayNames[store.today])"
    }
    var body: some View {
        GeometryReader { g in
        ScrollView {
          ZStack(alignment: .top) {
            Backdrop(name: photo(look), video: nav.training ? nil : video(look), stops: [stop(0.7, 0), stop(0, 0.16), stop(0, 0.33), stop(0.8, 0.52), stop(1, 0.68)], flat: true).frame(height: g.size.height + g.safeAreaInsets.top).scaleEffect(nav.training ? 1.28 : 1, anchor: .init(x: 0.5, y: 0.25))
            VStack(alignment: .leading, spacing: 0) {
             VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(date).font(.system(size: 17, weight: .medium))
                    Spacer()
                }.frame(height: 44)
                ForgotCard().padding(.top, 8).padding(.horizontal, -8)
                Spacer(minLength: 20)
                main
                next.padding(.top, 26)
             }.padding(.bottom, 14).frame(height: g.size.height)
             WidgetBoard().padding(.top, 10).padding(.bottom, 24)
            }.foregroundStyle(Color.chalk).padding(.horizontal, 24).padding(.top, g.safeAreaInsets.top)
          }.contentShape(Rectangle()).turns()
        }.scrollIndicators(.hidden).defaultScrollAnchor(arg("widgets") ? .bottom : .top).topFade().ignoresSafeArea(edges: .top)
        }
        .confirmationDialog("今天想练哪套", isPresented: $picking, titleVisibility: .visible) {
            ForEach(store.data.templates.prefix(8)) { t in Button(t.name) { begin(t) } }
            Button("随便练，做什么记什么") { Feel.tap(store.data.settings); store.startLoose(); nav.training = true }
            Button("做有氧") { nav.path.append(.cardio) }
        }
        .starter($want)
        .confirmationDialog("不要这次训练了？已经记的组也会没有。", isPresented: $drop, titleVisibility: .visible) {
            Button("不要了", role: .destructive) { store.undoable("这次训练不要了") { store.cancel() } }
            Button("留着", role: .cancel) {}
        }
    }
    private func begin(_ t: Template) { Feel.tap(store.data.settings); want = t }

    @ViewBuilder private var main: some View {
        if let a = store.active {
            title(a.session.name)
            line("练到一半，已经做了 \(a.session.setCount) 组")
            line(nav.asking ? "\(store.quiet) 分钟没动静了，还在练吗？过几分钟会自己结束" : a.session.items.isEmpty ? "拿起来就练，做什么记什么" : "接着做\(store.ex(a.session.items[min(a.index, a.session.items.count - 1)].ex)?.name ?? "下一个动作")")
            BigButton(title: "接着练") { if nav.asking { store.stay(); nav.asking = false }; nav.training = true }.glide("home", .button, "接着练").padding(.top, 20)
            Button("不要这次训练了") { drop = true }.font(.system(size: 16)).foregroundStyle(Color.mute).frame(maxWidth: .infinity).frame(height: 44)
        } else if let c = store.data.cardio {
            title(c.name)
            line("做到一半，用了 \(clockText(c.elapsed(store.clock())))")
            BigButton(title: "接着来") { nav.cardio = true }.padding(.top, 20)
        } else if let s = done {
            title("练完了")
            line(s.run == nil ? "\(s.name)，\(s.setCount) 组，用了 \(s.minutes) 分钟" : "\(s.name)，用了 \(s.minutes) 分钟")
            line(s.records.isEmpty ? "今天够了，好好吃饭睡觉" : "\(s.records.compactMap { store.ex($0)?.name }.prefix(2).joined(separator: "、"))破了纪录")
            BigButton(title: "看这次练了什么", main: false) { nav.path.append(.session(s.id)) }.door(.session(s.id), 30).padding(.top, 20)
        } else if case .t(let t)? = store.todayPlan {
            let it = store.items(t)
            Button { Glide.shared.next = "home"; nav.path.append(.template(t.id)) } label: { title(t.name) }.door(.template(t.id), 18).buttonStyle(Press()).accessibilityHint("看动作")
            line("\(it.count) 个动作，大约 \(store.minutes(t)) 分钟" + (store.turning ? "，轮到第 \(store.turnNow + 1) 套" : ""))
            if let m = moved(t) { line(m) } else if let f = it.first, let e = store.ex(f.ex) { line(firstLine(e)) }
            BigButton(title: "开始训练") { begin(t) }.glide("home", .button, "开始训练").padding(.top, 20)
        } else if case .c(let c)? = store.todayPlan {
            Button { nav.path.append(.course(c.id)) } label: { title(c.name) }.door(.course(c.id), 18).buttonStyle(Press()).accessibilityHint("看这节课")
            line("\(c.isTest ? "大约 " : "")\(c.minutes) 分钟，\(effortNames[c.effort - 1])")
            line(c.about)
            BigButton(title: "去看这节课") { nav.path.append(.course(c.id)) }.door(.course(c.id), 30).padding(.top, 20)
        } else {
            title("休息")
            line(store.trainingDays == 0 ? "这周还没安排训练" : "今天不练，让肌肉长一长")
            line(store.trainingDays == 0 ? "去「计划」里排一周" : "想动一动，可以慢跑或者散步")
            BigButton(title: store.trainingDays == 0 ? "去排一周" : "今天还是想练", main: store.trainingDays == 0) {
                if store.trainingDays == 0 { nav.path.append(.aiPlan) } else { picking = true }
            }.padding(.top, 20)
        }
    }
    // 会变的课表挪到今天的，说一声
    private func moved(_ t: Template) -> String? {
        guard Flow.isLesson(t.id), let a = store.arcs.first(where: { $0.to == store.today && store.flow?.from[t.id] == Store.key(store.week(0)[$0.from]) }) else { return nil }
        return Engine.dayNames[a.from] + (a.from < store.today ? "没来，挪到今天练" : "的，挪到今天练")
    }
    private func firstLine(_ e: Exercise) -> String {
        let k = store.kg(e.id)
        if e.gear == .body { return "先做\(e.name)" }
        if store.data.next[e.id] == nil { return e.gear == .barbell && k <= store.data.settings.bar ? "先做\(e.name)，从空杆开始" : "先做\(e.name)，从 \(Engine.num(k)) 公斤开始" }
        return "先做\(e.name)，从 \(Engine.num(k)) 公斤开始"
    }
    private func title(_ s: String) -> some View {
        Text(s).font(.hei(s.count <= 2 ? 92 : s.count == 3 ? 84 : 66)).kerning(-2).lineLimit(1).minimumScaleFactor(0.5).glide("home", .title, s).padding(.bottom, s.count <= 3 ? -8 : -4)
    }
    private func line(_ s: String) -> some View { Text(s).font(.system(size: 17)).foregroundStyle(Color.soft).lineSpacing(3).padding(.top, 2) }

    @ViewBuilder private var next: some View {
        let up = store.upcoming(3)
        if !up.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("接下来").font(.system(size: 15, weight: .medium)).foregroundStyle(Color(hex: 0xB4BBC0))
                HStack(spacing: 8) {
                    ForEach(up, id: \.date) { u in
                        Button { nav.path.append(u.p.route) } label: { NextCard(day: store.turning ? ["下次", "再下次", "第三次"][min(2, max(0, Engine.days(store.clock(), u.date) - 1))] : Engine.days(store.clock(), u.date) == 1 ? "明天" : Engine.dayNames[Engine.weekday(u.date)], name: u.p.name, look: u.p.look) }.door(u.p.route, 18).buttonStyle(Press())
                    }
                }
            }
        }
    }
}
extension Planned { var route: Route { switch self { case .t(let t): .template(t.id); case .c(let c): .course(c.id) } } }
struct NextCard: View {
    var day: String, name: String, look: String
    var body: some View {
        Color.slate.frame(height: 84).overlay {
            if ["legs", "push", "pull"].contains(look) {
                GeometryReader { g in
                    Pic(photo(look)).scaledToFill().frame(width: g.size.width * 1.3).brightness(0.09).contrast(1.15)
                        .offset(x: -g.size.width * 0.15, y: -g.size.width * (look == "legs" ? 0.18 : look == "push" ? 0.36 : 0.12))
                }
            } else { Cover(name: photo(look)).brightness(0.05) }
        }
        .overlay { LinearGradient(colors: [Color.ink.opacity(0), Color.ink.opacity(0.85)], startPoint: UnitPoint(x: 0.5, y: 0.2), endPoint: .bottom) }
        .overlay(alignment: .bottomLeading) {
            VStack(alignment: .leading, spacing: 1) { Text(day); Text(name).lineLimit(1).minimumScaleFactor(0.7) }.font(.system(size: 14, weight: .bold)).padding(.horizontal, 10).padding(.bottom, 8)
        }
        .clipShape(RoundedRectangle(cornerRadius: 12)).foregroundStyle(Color.chalk).accessibilityElement(children: .combine)
    }
}
