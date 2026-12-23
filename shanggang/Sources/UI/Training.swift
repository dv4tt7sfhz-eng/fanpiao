import SwiftUI
import UserNotifications

struct TrainingPage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var list = false
    @State private var ending = false
    @State private var fix: SetLog?
    @State private var typing = false
    @State private var typed = ""
    @State private var tip = false
    @State private var buds = Buds.shared
    @State private var budsPage = false
    @State private var flash = ""

    var body: some View {
        ZStack {
            if let s = nav.finished { FinishPage(s: s) { nav.finished = nil; dismiss() } }
            else if let a = store.active, a.session.items.indices.contains(a.index), let e = store.ex(a.session.items[a.index].ex) { page(a, a.session.items[a.index], e) }
            else { Color.ink.ignoresSafeArea().onAppear { dismiss() } }
        }
        .foregroundStyle(Color.chalk).preferredColorScheme(.dark)
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true; listen(); Heart.shared.start(nil, outdoors: false, store) }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false; buds.stop(); Heart.shared.stop(); if store.active == nil { Live.end() } }
        .onChange(of: store.active, initial: true) { _, _ in Live.train(store) }
        .onChange(of: store.data.settings.nod) { _, _ in listen() }
        .sheet(isPresented: $budsPage, onDismiss: listen) { BudsPage(sheet: true) }
        .overlay(alignment: .top) { if !flash.isEmpty { Text(flash).font(.system(size: 17, weight: .bold)).foregroundStyle(Color.ink).padding(.horizontal, 20).frame(height: 44).background(Color.chalk, in: Capsule()).padding(.top, 6).transition(.move(edge: .top).combined(with: .opacity)) } }
        // 歇够了：前台响一下震一下，后台由通知来提醒
        .task(id: store.active?.restUntil) {
            guard let u = store.active?.restUntil else { RestNotice.cancel(); return }
            RestNotice.plan(u, now: store.clock(), next: nextLine)
            let s = u.timeIntervalSince(store.clock())
            if s > 0 { try? await Task.sleep(for: .seconds(s)) }
            guard !Task.isCancelled, store.active?.restUntil == u else { return }
            if s > -2, phase == .active { Feel.restOver(store.data.settings) }
            withAnimation(.snappy) { over() }
        }
    }
    // 戴着 AirPods：连点两下头记一组，连摇两下头撤回
    private func listen() {
        guard store.data.settings.nod else { buds.stop(); return }
        buds.stop()
        buds.start(.sets) { k in
            guard nav.finished == nil, let a = store.active, a.session.items.indices.contains(a.index), !list, !ending, fix == nil, !tip else { return }
            let l = a.session.items[a.index]
            if k == .shake { if store.undoSet() { Feel.tap(store.data.settings); tell("撤回了") }; return }
            if a.restUntil != nil { return }                       // 歇着的时候点头不算，免得多记
            if l.full { if let n = store.nextIndex { withAnimation(.snappy) { store.go(n) }; tell("下一个，" + (store.ex(a.session.items[n].ex)?.name ?? "")) }; return }
            tell("第 \(l.done.count + 1) 组记好了"); log()
        }
    }
    private func tell(_ s: String) {
        if store.data.settings.voice { Voice.say(s) }
        withAnimation(.snappy) { flash = s }; Task { try? await Task.sleep(for: .seconds(1.8)); withAnimation(.snappy) { if flash == s { flash = "" } } }
    }
    // 不歇了：这个动作做满了就直接去下一个
    private func over() {
        store.endRest()
        if let a = store.active, a.session.items.indices.contains(a.index), a.session.items[a.index].full, let n = store.nextIndex { store.go(n) }
    }
    private var nextLine: String {
        guard let a = store.active, a.session.items.indices.contains(a.index), let e = store.ex(a.session.items[a.index].ex) else { return "" }
        return a.session.items[a.index].full ? "去做下一个动作" : "\(e.name)第 \(a.session.items[a.index].done.count + 1) 组"
    }

    private func page(_ a: Active, _ l: ExLog, _ e: Exercise) -> some View {
        let rest = a.restUntil != nil
        return GeometryReader { g in
            let small = g.size.height < 700
            ZStack {
                ZStack {
                    if rest { Backdrop(name: "between", video: "clip06", lift: 40, stops: [stop(0.5, 0), stop(0.12, 0.14), stop(0.5, 0.3), stop(0.93, 0.46), stop(1, 0.56)]).transition(.opacity) }
                    else { Backdrop(name: "barbell", stops: [stop(0.5, 0), stop(0.2, 0.18), stop(0.94, 0.36), stop(1, 0.48)]).transition(.opacity) }
                }.animation(.easeInOut(duration: 0.5), value: rest)
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        BackButton(label: "先回去，训练还留着") { dismiss() }
                        Spacer()
                        MusicButton()
                        Button { budsPage = true } label: { Image(systemName: "airpodspro").font(.system(size: 19)).foregroundStyle(store.data.settings.nod && buds.worn ? Color(hex: 0x42B873) : Color.chalk).frame(width: 44, height: 44).contentShape(Rectangle()) }.accessibilityLabel("耳机，点头记组")
                        Button { list = true } label: {
                            HStack(spacing: 6) { Text("\(a.index + 1)/\(a.session.items.count)").font(.num(22)); Image(systemName: "list.bullet").font(.system(size: 16, weight: .semibold)) }
                                .font(.system(size: 16, weight: .medium)).frame(height: 44)
                        }.accessibilityLabel("第 \(a.index + 1) 个动作，共 \(a.session.items.count) 个").accessibilityHint("看全部动作")
                    }.padding(.leading, -12)
                    Spacer(minLength: 6).frame(maxHeight: small ? 20 : 92)
                    HStack(alignment: .firstTextBaseline) {
                        Text(e.name).font(.hei(e.name.count > 5 ? 40 : small ? 42 : 52)).kerning(-1).lineLimit(1).minimumScaleFactor(0.6)
                        Spacer()
                        Button { tip = true } label: { Image(systemName: "questionmark.circle").font(.system(size: 22)).frame(width: 44, height: 44) }.accessibilityLabel("这个动作怎么做").padding(.trailing, -10)
                    }
                    Text(lastLine(l, e)).font(.system(size: 16)).foregroundStyle(Color(hex: 0xC3C9CD)).lineLimit(2).minimumScaleFactor(0.85).padding(.top, 2)
                    sets(l, e).padding(.top, 16)
                    if rest { restBody(a, l, e) } else if l.full { fullBody(a, l, e) } else { liftBody(l, e, small) }
                }.padding(.horizontal, 24).padding(.bottom, 12)
            }
        }
        .background(Color.ink.ignoresSafeArea())
        .sheet(isPresented: $list) { ActiveList(end: { list = false; ending = true }) }
        .sheet(isPresented: $tip) { HowSheet(e: e) }
        .sheet(item: $fix) { s in FixSheet(log: s, e: e) }
        .alert(e.gear == .body ? "挂多少公斤" : "多少公斤", isPresented: $typing) {
            TextField("公斤", text: $typed).keyboardType(.decimalPad)
            Button("好了") { if let v = Double(typed.replacingOccurrences(of: ",", with: ".").replacingOccurrences(of: "。", with: ".")), v >= 0, v <= 500 { item { $0.kg = v } } }
            Button("取消", role: .cancel) {}
        }
        .confirmationDialog(a.session.setCount == 0 ? "一组都没做，直接离开？" : "练到这里？做过的 \(a.session.setCount) 组都会记下来。", isPresented: $ending, titleVisibility: .visible) {
            Button(a.session.setCount == 0 ? "离开" : "练到这里") { end() }
            Button("接着练", role: .cancel) {}
        }
    }
    private func item(_ f: (inout ExLog) -> Void) { store.edit { a in f(&a.session.items[a.index]) } }
    private func end() { RestNotice.cancel(); if let s = store.finish() { nav.finished = s } else { dismiss() } }
    private func lastLine(_ l: ExLog, _ e: Exercise) -> String {
        if let n = store.data.note[e.id] { return n }
        if Engine.best(e.id, in: store.data.sessions) == nil {
            return e.gear == .body ? "第一次做，做到还能再做两个就停" : e.gear == .barbell && l.kg <= store.data.settings.bar ? "第一次做，先用空杆试，轻松再加" : "第一次做，先轻一点，轻松再加"
        }
        return dose(l.sets, l.reps, e)
    }

    private func sets(_ l: ExLog, _ e: Exercise) -> some View {
        let n = max(l.sets, l.done.count)
        return HStack(spacing: n > 5 ? 5 : 8) {
            ForEach(0..<n, id: \.self) { i in
                let d = i < l.done.count ? l.done[i] : nil
                let now = i == l.done.count
                Button { if let d { fix = d } } label: {
                    Text(d.map { $0.kg == 0 ? "\($0.reps) \(e.seconds ? "秒" : "次")" : "\(Engine.num($0.kg)) × \($0.reps)" } ?? (n > 5 ? "\(i + 1)" : "第 \(i + 1) 组"))
                        .font(.system(size: 15, weight: .medium)).lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 3)
                        .foregroundStyle(d != nil ? Color.ink : now ? Color.chalk : Color.mute).frame(maxWidth: .infinity).frame(height: 48)
                        .background(d != nil ? Color.chalk : now ? Color.ink.opacity(0.4) : Color(hex: 0x14181B), in: RoundedRectangle(cornerRadius: 10))
                        .overlay { if now { RoundedRectangle(cornerRadius: 10).strokeBorder(Color.chalk, lineWidth: 1.5) } }
                }.buttonStyle(Press()).disabled(d == nil).accessibilityHint(d == nil ? "" : "点一下可以改")
            }
        }
    }

    // 正在做这一组
    @ViewBuilder private func liftBody(_ l: ExLog, _ e: Exercise, _ small: Bool) -> some View {
        let r = e.seconds ? 5 : 1
        Spacer(minLength: 4)
        gear(l, e, small)
        Spacer(minLength: 4)
        if e.gear == .body {
            bigRow(value: "\(l.doing)", unit: e.seconds ? "秒" : "次", small: small, minus: { change { $0.doing = max(1, $0.doing - r) } }, plus: { change { $0.doing = min(600, $0.doing + r) } }, tap: nil)
            if e.step > 0 {
                smallRow(value: l.kg == 0 ? "不挂重" : "挂 \(Engine.num(l.kg)) 公斤", minus: { change { $0.kg = max(0, $0.kg - e.step) } }, plus: { change { $0.kg = min(200, $0.kg + e.step) } })
            }
        } else {
            let s = e.gear == .barbell ? 2.5 : max(0.5, e.step), low = e.gear == .barbell ? store.data.settings.bar : 0.5
            bigRow(value: Engine.num(l.kg), unit: "公斤", small: small, minus: { change { $0.kg = max(min(low, $0.kg), $0.kg - s) } }, plus: { change { $0.kg = min(500, $0.kg + s) } }, tap: { typed = ""; typing = true })
            smallRow(value: "\(l.doing) \(e.seconds ? "秒" : "次")", minus: { change { $0.doing = max(1, $0.doing - r) } }, plus: { change { $0.doing = min(600, $0.doing + r) } })
        }
        Spacer(minLength: 8)
        BigButton(title: "第 \(l.done.count + 1) 组做完了", height: 64) { log() }
    }
    private func change(_ f: (inout ExLog) -> Void) { Feel.tick(store.data.settings); withAnimation(.spring(duration: 0.32, bounce: 0.28)) { item(f) } }
    private func log() {
        Feel.tap(store.data.settings)
        RestNotice.ask()
        withAnimation(.snappy) { _ = store.logSet() }
        if let a = store.active, a.session.items.allSatisfy(\.full) { end() }
    }
    private func bigRow(value: String, unit: String, small: Bool, minus: @escaping () -> Void, plus: @escaping () -> Void, tap: (() -> Void)?) -> some View {
        HStack {
            RoundButton(icon: "minus", label: "少一点", action: minus)
            Spacer()
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(value).font(.num(small ? 84 : 104)).monospacedDigit().contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.6)
                Text(unit).font(.system(size: 20, weight: .medium))
            }.frame(height: small ? 84 : 100).contentShape(Rectangle()).onTapGesture { tap?() }
                .accessibilityElement(children: .ignore).accessibilityLabel("\(value) \(unit)").accessibilityHint(tap == nil ? "" : "点一下直接输入").accessibilityAddTraits(tap == nil ? [] : .isButton)
            Spacer()
            RoundButton(icon: "plus", label: "多一点", action: plus)
        }
    }
    private func smallRow(value: String, minus: @escaping () -> Void, plus: @escaping () -> Void) -> some View {
        HStack {
            RoundButton(icon: "minus", label: "少一点", h: 48, action: minus)
            Spacer()
            Text(value).font(.system(size: 26, weight: .bold)).monospacedDigit().contentTransition(.numericText())
            Spacer()
            RoundButton(icon: "plus", label: "多一点", h: 48, action: plus)
        }.padding(.top, 14)
    }
    @ViewBuilder private func gear(_ l: ExLog, _ e: Exercise, _ small: Bool) -> some View {
        let h: CGFloat = small ? 88 : 116
        switch e.gear {
        case .barbell:
            let p = Engine.plates(l.kg, bar: store.data.settings.bar)
            VStack(spacing: 8) {
                BarbellView(plates: p.side, h: h).padding(.horizontal, -24)
                Text(plateText(l.kg, p)).font(.system(size: 16)).foregroundStyle(Color(hex: 0xC3C9CD)).lineLimit(2).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity)
            }
        case .dumbbell:
            VStack(spacing: 8) { DumbbellView(kg: l.kg).frame(height: h); caption(e.id == "sumo" || e.id == "overhead" ? "两手一起拿一个" : e.perSide ? "每只的重量，一边做完换另一边" : "每只的重量") }
        case .machine:
            VStack(spacing: 8) { StackView(kg: l.kg, step: max(1, e.step)).frame(height: h); caption("插销插到这个重量") }
        case .body:
            VStack(spacing: 8) { Image("gear-" + e.photo).resizable().scaledToFill().frame(width: h * 1.5, height: h, alignment: e.photo == "pull" ? .top : .center).clipShape(RoundedRectangle(cornerRadius: 14)); caption(e.seconds ? "撑住，腰一塌就停" : "用自己的体重") }.frame(maxWidth: .infinity)
        }
    }
    private func caption(_ s: String) -> some View { Text(s).font(.system(size: 16)).foregroundStyle(Color(hex: 0xC3C9CD)).frame(maxWidth: .infinity) }
    private func plateText(_ kg: Double, _ p: (side: [Plate], left: Double)) -> String {
        let bar = store.data.settings.bar
        if kg < bar { return "比 \(Engine.num(bar)) 公斤的杆还轻，换短杆" }
        let t = p.side.isEmpty ? "只用空杆，\(Engine.num(bar)) 公斤" : "杆 \(Engine.num(bar)) 公斤，每边放 " + p.side.map { Engine.num($0.kg) }.joined(separator: " + ")
        return p.left > 0 ? t + "，还差 \(Engine.num(p.left))" : t
    }

    // 歇着
    @ViewBuilder private func restBody(_ a: Active, _ l: ExLog, _ e: Exercise) -> some View {
        Spacer(minLength: 6)
        VStack(spacing: 0) {
            Text("第 \(a.restAfter) 组记好了，歇一会儿").font(.system(size: 20, weight: .bold))
            TimelineView(.periodic(from: .now, by: 0.2)) { _ in
                let left = max(0, (a.restUntil ?? store.clock()).timeIntervalSince(store.clock())), s = Int(left.rounded(.up))
                VStack(spacing: 6) {
                    Text(String(format: "%d:%02d", s / 60, s % 60)).font(.num(160)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5).frame(height: 160).accessibilityLabel("还剩 \(s) 秒")
                    GeometryReader { g in
                        Capsule().fill(Color.slate).overlay(alignment: .leading) { Capsule().fill(Color.chalk).frame(width: g.size.width * min(1, left / max(1, a.restTotal))) }
                    }.frame(height: 8)
                }
            }
            Text(nextText(l, e)).font(.system(size: 16)).foregroundStyle(Color(hex: 0xC3C9CD)).padding(.top, 22).lineLimit(2).multilineTextAlignment(.center)
        }.frame(maxWidth: .infinity)
        Spacer(minLength: 6)
        HStack(spacing: 12) {
            BigButton(title: "多歇 30 秒", main: false, height: 64) { Feel.tick(store.data.settings); store.moreRest(30) }
            BigButton(title: "不歇了", height: 64) { withAnimation(.snappy) { over() } }
        }
    }
    private func nextText(_ l: ExLog, _ e: Exercise) -> String {
        if !l.full { return "下一组：" + (l.kg == 0 ? "" : "\(Engine.num(l.kg)) 公斤，") + "\(l.doing) \(e.seconds ? "秒" : "次")" }
        guard let n = store.nextIndex, let a = store.active, let x = store.ex(a.session.items[n].ex) else { return "这是最后一个动作" }
        return "\(e.name)做完了，下一个是\(x.name)"
    }

    // 这个动作做完了
    @ViewBuilder private func fullBody(_ a: Active, _ l: ExLog, _ e: Exercise) -> some View {
        Spacer(minLength: 6)
        VStack(alignment: .leading, spacing: 12) {
            Text("\(e.name)做完了").font(.hei(38)).lineLimit(1).minimumScaleFactor(0.6)
            Text("\(l.done.count) 组一共 \(l.done.reduce(0) { $0 + $1.reps }) \(e.seconds ? "秒" : "次")。" + (store.nextIndex.flatMap { store.ex(a.session.items[$0].ex) }.map { "下一个动作是\($0.name)。" } ?? "全都做完了。")).font(.system(size: 18)).foregroundStyle(Color(hex: 0xC3C9CD)).lineSpacing(5)
        }
        Spacer(minLength: 6)
        BigButton(title: "再加一组", main: false, height: 56) { change { $0.sets = $0.done.count + 1 } }.padding(.bottom, 12)
        if let n = store.nextIndex { BigButton(title: "去做下一个", height: 64) { withAnimation(.snappy) { store.go(n) } } } else { BigButton(title: "练完了", height: 64) { end() } }
    }
}

// 杠铃：片的颜色和大小跟真的比赛片一样
struct BarbellView: View {
    var plates: [Plate]
    var h: CGFloat
    static let look: [Double: (UInt32, CGFloat, CGFloat)] = [25: (0xD2342D, 1, 20), 20: (0x2F6FE4, 1, 17), 15: (0xE9B51E, 0.875, 15), 10: (0x2C9A57, 0.73, 14), 5: (0xECEEEB, 0.55, 11), 2.5: (0xB93A35, 0.43, 9), 1.25: (0xAEB6BC, 0.34, 7)]
    var body: some View {
        ZStack {
            Rectangle().fill(LinearGradient(colors: [Color(hex: 0xDFE3E6), Color(hex: 0x7E878E)], startPoint: .top, endPoint: .bottom)).frame(height: 8)
            HStack(spacing: 0) {
                HStack(spacing: 3) { Spacer(minLength: 0); ForEach(plates.reversed()) { plate($0) }; collar }.frame(maxWidth: .infinity)
                Color.clear.frame(width: plates.count > 5 ? 84 : 120)
                HStack(spacing: 3) { collar; ForEach(plates) { plate($0) }; Spacer(minLength: 0) }.frame(maxWidth: .infinity)
            }
        }.frame(height: h).clipped().accessibilityElement().accessibilityLabel("杠铃图")
    }
    private var collar: some View { RoundedRectangle(cornerRadius: 2).fill(Color(hex: 0xAEB6BC)).frame(width: 7, height: 26) }
    private func plate(_ p: Plate) -> some View {
        let l = Self.look[p.kg] ?? (0xAEB6BC, 0.4, 8)
        return RoundedRectangle(cornerRadius: 4).fill(Color(hex: l.0)).frame(width: l.2, height: h * l.1)
            .overlay { LinearGradient(stops: [.init(color: .white.opacity(0.3), location: 0), .init(color: .white.opacity(0), location: 0.2), .init(color: .black.opacity(0), location: 0.7), .init(color: .black.opacity(0.45), location: 1)], startPoint: .top, endPoint: .bottom).clipShape(RoundedRectangle(cornerRadius: 4)) }
            .transition(.asymmetric(insertion: .offset(y: -h * 0.6).combined(with: .opacity), removal: .opacity))
    }
}
struct DumbbellView: View {
    var kg: Double
    var body: some View {
        GeometryReader { g in
            let s = g.size.height * (0.5 + 0.5 * min(1, kg / 30))
            HStack(spacing: -2) { head(s); Capsule().fill(LinearGradient(colors: [Color(hex: 0xE3E7EA), Color(hex: 0x79828A)], startPoint: .top, endPoint: .bottom)).frame(width: 84, height: 15).zIndex(-1); head(s) }
                .frame(width: g.size.width, height: g.size.height)
        }.accessibilityHidden(true)
    }
    private func head(_ s: CGFloat) -> some View {
        Hex().fill(LinearGradient(stops: [.init(color: Color(hex: 0x646D74), location: 0), .init(color: Color(hex: 0x32393E), location: 0.38), .init(color: Color(hex: 0x14181B), location: 1)], startPoint: .top, endPoint: .bottom)).frame(width: s * 0.74, height: s)
    }
}
// 从侧面看的六角哑铃头
struct Hex: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path(); let c = r.width * 0.2, y = r.height * 0.25
        p.move(to: .init(x: r.minX + c, y: r.minY)); p.addLine(to: .init(x: r.maxX - c, y: r.minY)); p.addLine(to: .init(x: r.maxX, y: r.minY + y)); p.addLine(to: .init(x: r.maxX, y: r.maxY - y))
        p.addLine(to: .init(x: r.maxX - c, y: r.maxY)); p.addLine(to: .init(x: r.minX + c, y: r.maxY)); p.addLine(to: .init(x: r.minX, y: r.maxY - y)); p.addLine(to: .init(x: r.minX, y: r.minY + y)); p.closeSubpath(); return p
    }
}
// 器械的配重片：亮的是现在用的
struct StackView: View {
    var kg: Double, step: Double
    var body: some View {
        GeometryReader { g in
            let n = 12, on = min(n, max(1, Int((kg / step).rounded()))), gap: CGFloat = 2.5, h = (g.size.height - gap * CGFloat(n - 1)) / CGFloat(n)
            VStack(spacing: gap) {
                ForEach(0..<n, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 2).fill(i < on ? Color.chalk : Color(hex: 0x2A3136)).frame(width: 130, height: max(2, h))
                        .overlay(alignment: .trailing) { if i == on - 1 { Capsule().fill(Color(hex: 0xD2342D)).frame(width: 30, height: 7).offset(x: 26) } }
                }
            }.frame(width: g.size.width, height: g.size.height)
        }.accessibilityHidden(true)
    }
}

// 全部动作：跳着做、加动作、提前结束
struct ActiveList: View {
    var end: () -> Void
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var adding = false
    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("全部动作").font(.hei(30)).padding(.top, 26).padding(.bottom, 8)
                    if let a = store.active {
                        ForEach(Array(a.session.items.enumerated()), id: \.element.id) { i, l in
                            if let e = store.ex(l.ex) {
                                Button { store.go(i); dismiss() } label: {
                                    HStack(spacing: 14) {
                                        Thumb(name: "gear-" + e.photo, size: 52)
                                        VStack(alignment: .leading, spacing: 2) { Text(e.name).font(.system(size: 17, weight: .bold)); Text(l.done.isEmpty ? dose(l.sets, l.reps, e) : "做了 \(l.done.count) 组，共 \(l.sets) 组").font(.system(size: 15)).foregroundStyle(Color.mute) }
                                        Spacer()
                                        if i == a.index { Text("现在").font(.system(size: 15)).foregroundStyle(Color.mute) } else if l.full { Image(systemName: "checkmark").font(.system(size: 16, weight: .bold)) }
                                    }.frame(height: 66).contentShape(Rectangle()).opacity(l.full && i != a.index ? 0.55 : 1)
                                }.buttonStyle(Press())
                            }
                        }
                    }
                }.padding(.horizontal, 24)
            }
            HStack(spacing: 12) { BigButton(title: "加动作", main: false, height: 56) { adding = true }; BigButton(title: "练到这里", height: 56) { end() } }.padding(.horizontal, 24).padding(.vertical, 12)
        }.foregroundStyle(Color.chalk).presentationBackground(Color(hex: 0x0E1113)).presentationDragIndicator(.visible).presentationDetents([.large, .medium])
            .sheet(isPresented: $adding) { PickSheet { store.addToActive($0.id) } }
    }
}
// 记错了，改一组
struct FixSheet: View {
    @State var log: SetLog
    var e: Exercise
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        let k = e.gear == .barbell ? 2.5 : max(1, e.step), r = e.seconds ? 5 : 1
        VStack(alignment: .leading, spacing: 6) {
            Text("改这一组").font(.hei(30))
            StepRow(title: "重量（公斤）", value: Engine.num(log.kg), minus: { log.kg = max(0, log.kg - k) }, plus: { log.kg += k })
            StepRow(title: e.seconds ? "几秒" : "几次", value: "\(log.reps)", minus: { log.reps = max(1, log.reps - r) }, plus: { log.reps += r })
            Spacer(minLength: 8)
            HStack(spacing: 12) {
                BigButton(title: "删掉这组", main: false, height: 56) { edit { l in l.done.removeAll { $0.id == log.id } }; dismiss() }
                BigButton(title: "改好了", height: 56) { edit { l in if let i = l.done.firstIndex(where: { $0.id == log.id }) { l.done[i] = log } }; dismiss() }
            }
        }.padding(24).foregroundStyle(Color.chalk).presentationDetents([.height(310)]).presentationBackground(Color(hex: 0x0E1113)).presentationDragIndicator(.visible)
    }
    private func edit(_ f: (inout ExLog) -> Void) { store.edit { a in for i in a.session.items.indices where a.session.items[i].done.contains(where: { $0.id == log.id }) { f(&a.session.items[i]) } } }
}
struct HowSheet: View {
    var e: Exercise
    var body: some View {
        ScrollView { HowList(e: e).padding(24).padding(.top, 8) }.foregroundStyle(Color.chalk).presentationDetents([.medium, .large]).presentationBackground(Color(hex: 0x0E1113)).presentationDragIndicator(.visible)
    }
}
struct HowList: View {
    var e: Exercise
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(e.name).font(.hei(34))
            if e.how.isEmpty { Text("这是你自己加的动作，还没写做法。").font(.system(size: 17)).foregroundStyle(Color.soft) }
            ForEach(Array(e.how.enumerated()), id: \.offset) { i, s in
                HStack(alignment: .firstTextBaseline, spacing: 14) { Text("\(i + 1)").font(.num(26)).frame(width: 16); Text(s).font(.system(size: 17)).lineSpacing(6) }
            }
            if !e.stress.isEmpty { Text("\(e.stress.map(\.rawValue).joined(separator: "、"))不舒服的时候别做这个。").font(.system(size: 16)).foregroundStyle(Color.tired) }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

// 练完
struct FinishPage: View {
    var s: Session
    var close: () -> Void
    @Environment(Store.self) private var store
    @State private var effort: Int?
    private var first: Exercise? { s.records.first.flatMap(store.ex) }
    var body: some View {
        let pr = !s.records.isEmpty
        ZStack(alignment: .bottomLeading) {
            Backdrop(name: pr ? "record" : "done", video: pr ? "clip08" : "clip07", loop: false, sound: store.data.settings.sound, stops: [stop(0.25, 0), stop(0, 0.14), stop(0, 0.34), stop(0.88, 0.52), stop(1, 0.66)])
            VStack(alignment: .leading, spacing: 0) {
                Text(pr ? "破纪录了" : "练完了").font(.hei(pr ? 72 : 84)).kerning(-2).lineLimit(1).minimumScaleFactor(0.6)
                if let e = first, let l = s.items.first(where: { $0.ex == e.id }) {
                    Text("\(e.name)" + (l.top > 0 ? "做到 \(Engine.num(l.top)) 公斤" : "做到一组 \(l.topReps) \(e.seconds ? "秒" : "次")") + (s.records.count > 1 ? "，还有 \(s.records.count - 1) 个动作也破了" : "")).font(.system(size: 18, weight: .bold)).padding(.top, 6)
                }
                Text("\(s.name)，\(s.setCount) 组，用了 \(s.minutes) 分钟").font(.system(size: 17)).foregroundStyle(Color.soft).padding(.top, 6)
                Text(nextTime).font(.system(size: 17)).foregroundStyle(Color.soft).lineSpacing(4).padding(.top, 4)
                Text("这次感觉怎么样").font(.system(size: 17, weight: .bold)).padding(.top, 18).padding(.bottom, 10)
                EffortPick(value: $effort).onChange(of: effort) { _, e in store.setEffort(s.id, e) }
                BigButton(title: "好了", height: 64, action: close).padding(.top, 20)
            }.padding(.horizontal, 24).padding(.bottom, 16)
        }.background(Color.ink.ignoresSafeArea())
    }
    private var nextTime: String {
        let up = s.items.compactMap { l -> String? in guard let e = store.ex(l.ex), let n = store.data.next[l.ex], n > l.top + 0.001 else { return nil }; return "\(e.name) \(Engine.num(n)) 公斤" }
        return up.isEmpty ? "下次还用这个重量，稳了再加" : "下次加重：" + up.prefix(3).joined(separator: "，")
    }
}

// 锁屏或者切到别的 App 时，歇够了用通知叫你
enum RestNotice {
    static let id = "rest"
    static func ask() { UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in } }
    static func plan(_ until: Date, now: Date, next: String) {
        cancel()
        let s = until.timeIntervalSince(now); guard s > 1 else { return }
        let c = UNMutableNotificationContent(); c.title = "歇够了"; c.body = next; c.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: c, trigger: UNTimeIntervalNotificationTrigger(timeInterval: s, repeats: false)))
    }
    static func cancel() {
        let c = UNUserNotificationCenter.current(); c.removePendingNotificationRequests(withIdentifiers: [id]); c.removeDeliveredNotifications(withIdentifiers: [id])
    }
}
