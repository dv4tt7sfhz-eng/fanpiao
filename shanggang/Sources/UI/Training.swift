import SwiftUI
import UserNotifications

// 训练中：一屏只放现在这个动作。上面一排小图跳着做，中间看片、看倒计时，下面改重量和次数
struct TrainingPage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    enum Sheet: String, Identifiable { case add, swap, tip, memo, buds, belt; var id: String { rawValue } }
    @State private var sheet: Sheet?
    @State private var ending = false
    @State private var typing = false
    @State private var typed = ""
    @State private var pick: Int?              // 正在改第几组，nil 就是现在这组
    @State private var count: Int?             // 倒数
    @State private var buds = Buds.shared
    @State private var heart = Heart.shared
    @State private var flash = ""

    var body: some View {
        ZStack {
            if let s = nav.finished { FinishPage(s: s) { nav.finished = nil; dismiss() } }
            else if let a = store.active, a.session.items.indices.contains(a.index), let e = store.ex(a.session.items[a.index].ex) {
                page(a, a.session.items[a.index], e)
                if a.pausedAt != nil { paused(a).transition(.opacity).zIndex(1) }
                if let count { CountDown(n: count) { begin() }.transition(.opacity).zIndex(2) }
            }
            else { Color.ink.ignoresSafeArea().onAppear { dismiss() } }
        }
        .foregroundStyle(Color.chalk).preferredColorScheme(.dark)
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true; listen(); heart.start(nil, outdoors: false, store)
            if let a = store.active, a.session.setCount == 0, a.elapsed(store.clock()) < 3, store.data.settings.count { count = 3 }
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false; buds.stop(); heart.stop(); if store.active == nil { Live.end() } }
        .onChange(of: store.active, initial: true) { _, _ in Live.train(store) }
        .onChange(of: store.active?.index) { _, _ in pick = nil }
        .onChange(of: store.active?.pausedAt) { _, p in if p != nil { RestNotice.cancel() } }
        .onChange(of: store.data.settings.nod) { _, _ in listen() }
        .sheet(item: $sheet, onDismiss: listen) { s in
            if let a = store.active, a.session.items.indices.contains(a.index), let e = store.ex(a.session.items[a.index].ex) {
                switch s {
                case .add: PickSheet { xs in withAnimation(.snappy) { store.addToActive(xs.map(\.id)) } }
                case .swap: PickSheet(one: true, part: e.part, title: "换成哪个") { xs in if let x = xs.first { withAnimation(.snappy) { store.swap(a.index, x.id) } } }
                case .tip: HowSheet(e: e)
                case .memo: SetMemo(old: a.session.items[a.index].memo ?? "", last: store.last(e.id)?.memo) { t in store.edit { $0.session.items[$0.index].memo = t.isEmpty ? nil : t } }
                case .buds: BudsPage(sheet: true)
                case .belt: BeltPage(sheet: true)
                }
            }
        }
        .overlay(alignment: .top) { if !flash.isEmpty { Text(flash).font(.system(size: 17, weight: .bold)).foregroundStyle(Color.ink).padding(.horizontal, 20).frame(height: 44).background(Color.chalk, in: Capsule()).padding(.top, 52).transition(.move(edge: .top).combined(with: .opacity)) } }
        // 歇够了：前台响一下震一下，后台由通知来提醒
        .task(id: store.active?.restUntil) {
            guard let a = store.active, let u = a.restUntil, a.pausedAt == nil else { RestNotice.cancel(); return }
            RestNotice.plan(u, now: store.clock(), next: nextLine)
            let s = u.timeIntervalSince(store.clock())
            if s > 0 { try? await Task.sleep(for: .seconds(s)) }
            guard !Task.isCancelled, store.active?.restUntil == u, store.active?.pausedAt == nil else { return }
            if s > -2, phase == .active { Feel.restOver(store.data.settings) }
            withAnimation(.snappy) { store.afterRest() }
            if s > -2, phase == .active, store.data.settings.voice { Voice.say("歇够了，" + nextLine) }
        }
    }
    // 倒数完，从零开始计时
    private func begin() { let n = store.clock(); store.edit { $0.session.start = n; $0.session.end = n }; Feel.restOver(store.data.settings); withAnimation(.easeOut(duration: 0.3)) { count = nil } }

    // 戴着 AirPods：连点两下头记一组，连摇两下头撤回
    private func listen() {
        buds.stop(); guard store.data.settings.nod else { return }
        buds.start(.sets) { k in
            guard nav.finished == nil, count == nil, let a = store.active, a.pausedAt == nil, a.session.items.indices.contains(a.index), sheet == nil, !ending else { return }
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
    private var nextLine: String {
        guard let a = store.active, a.session.items.indices.contains(a.index), let e = store.ex(a.session.items[a.index].ex) else { return "" }
        let l = a.session.items[a.index]
        return l.full ? "去做下一个动作" : "\(e.name)第 \(l.done.count + 1) 组" + (l.kg > 0 ? "，\(Engine.num(l.kg)) 公斤" : "")
    }

    private func page(_ a: Active, _ l: ExLog, _ e: Exercise) -> some View {
        let rest = a.restUntil != nil
        return GeometryReader { g in
            let small = g.size.height < 700
            ZStack {
                ZStack {
                    if rest { Backdrop(name: "between", video: "clip06", lift: 40, stops: [stop(0.62, 0), stop(0.45, 0.14), stop(0.62, 0.3), stop(0.93, 0.46), stop(1, 0.56)]).transition(.opacity) }
                    else { Backdrop(name: "barbell", stops: [stop(0.62, 0), stop(0.45, 0.18), stop(0.94, 0.36), stop(1, 0.48)]).transition(.opacity) }
                }.animation(.easeInOut(duration: 0.5), value: rest)
                VStack(alignment: .leading, spacing: 0) {
                    bar(a, l, e)
                    strip(a).padding(.horizontal, -20).padding(.top, small ? 2 : 6)
                    HStack(alignment: .firstTextBaseline) {
                        Text(e.name).font(.hei(small ? 34 : 42)).kerning(-0.5).lineLimit(1).minimumScaleFactor(0.5)
                        Spacer(minLength: 4)
                        Button { sheet = .tip } label: { Image(systemName: "questionmark.circle").font(.system(size: 22)).frame(width: 44, height: 44) }.accessibilityLabel("这个动作怎么做").padding(.trailing, -10)
                    }.padding(.top, small ? 4 : 12)
                    Text(subLine(a, l, e)).font(.system(size: 15)).foregroundStyle(Color(hex: 0xC3C9CD)).lineLimit(2).minimumScaleFactor(0.85)
                    sets(l, e).padding(.top, small ? 10 : 14)
                    Spacer(minLength: 4)
                    if rest { clock(a, l, e, small) } else if l.full, pick == nil { doneWords(a, l, e) } else { gear(l, e, small) }
                    Spacer(minLength: 4)
                    if !(l.full && pick == nil) { controls(l, e, small) }
                    else if rest, let n = store.nextIndex, let x = store.ex(a.session.items[n].ex) { nextUp(a.session.items[n], x) }
                    bottom(a, l, e, rest)
                }.padding(.horizontal, 20).padding(.bottom, 10)
            }
        }
        .background(Color.ink.ignoresSafeArea())
        .alert(e.gear == .body ? "挂多少公斤" : "多少公斤", isPresented: $typing) {
            TextField("公斤", text: $typed).keyboardType(.decimalPad)
            Button("好了") { if let v = Double(typed.replacingOccurrences(of: ",", with: ".").replacingOccurrences(of: "。", with: ".")), v >= 0, v <= 500 { let i = at(l); store.setPlan(i) { $0.kg = v } } }
            Button("取消", role: .cancel) {}
        }
        .confirmationDialog(a.session.setCount == 0 ? "一组都没做，直接离开？" : "练到这里？做了 \(a.session.setCount) 组。", isPresented: $ending, titleVisibility: .visible) {
            if a.session.setCount > 0 { Button("练到这里，记下来") { end() } }
            Button(a.session.setCount == 0 ? "离开" : "不记了，直接退出", role: .destructive) { RestNotice.cancel(); store.cancel(); dismiss() }
            Button("接着练", role: .cancel) {}
        }
    }
    private func at(_ l: ExLog) -> Int { min(pick ?? l.done.count, max(l.sets, l.done.count) - 1) }
    private func end() { RestNotice.cancel(); if let s = store.finish(hr: heart.average) { nav.finished = s } else { dismiss() } }

    // 最上面一行：练了多久、心率、放歌、更多、完成
    private func bar(_ a: Active, _ l: ExLog, _ e: Exercise) -> some View {
        HStack(spacing: 2) {
            Button { dismiss() } label: { Image(systemName: "chevron.down").font(.system(size: 20, weight: .semibold)).frame(width: 40, height: 44).contentShape(Rectangle()) }.accessibilityLabel("先回去，训练还留着").padding(.leading, -8)
            TimelineView(.periodic(from: .now, by: 1)) { _ in Text(clockText(a.elapsed(store.clock()))).font(.num(30)).monospacedDigit().accessibilityLabel("练了 \(Int(a.elapsed(store.clock()) / 60)) 分钟") }
            if let h = heart.now { HStack(spacing: 4) { Image(systemName: "heart.fill").font(.system(size: 13)).foregroundStyle(Color(hex: 0xD2342D)); Text(whole(h)).font(.num(24)) }.padding(.leading, 12).accessibilityElement(children: .ignore).accessibilityLabel("心率 \(whole(h))") }
            Spacer(minLength: 4)
            MusicButton()
            Menu {
                Button("暂停", systemImage: "pause.fill") { withAnimation { store.pause() } }
                Section(e.name) {
                    if l.done.isEmpty { Button("换成别的动作", systemImage: "arrow.triangle.2.circlepath") { sheet = .swap } }
                    Button("再加一组", systemImage: "plus") { store.edit { $0.session.items[$0.index].sets = max($0.session.items[$0.index].sets, $0.session.items[$0.index].done.count) + 1 } }
                    if l.sets > max(1, l.done.count) { Button("少做一组", systemImage: "minus") { store.edit { $0.session.items[$0.index].sets -= 1 }; pick = nil } }
                    Button("再加几个动作", systemImage: "plus") { sheet = .add }
                    if a.index < a.session.items.count - 1 { Button(l.link == true ? "和下一个拆开" : "和下一个连着做", systemImage: l.link == true ? "link.badge.minus" : "link") { withAnimation(.snappy) { store.toggleLink(a.index) } } }
                    Button(l.memo == nil ? "写备注" : "改备注", systemImage: "square.and.pencil") { sheet = .memo }
                    if a.session.setCount > 0 { Button("撤回上一组", systemImage: "arrow.uturn.backward") { withAnimation(.snappy) { _ = store.undoSet() } } }
                    if a.session.items.count > 1 { Button("这个不做了", systemImage: "trash", role: .destructive) { withAnimation(.snappy) { store.removeFromActive(a.index) } } }
                }
                Section("设备和提示") {
                    Button("AirPods 点头记组", systemImage: "airpodspro") { sheet = .buds }
                    Button("蓝牙心率", systemImage: "heart") { sheet = .belt }
                    Button(store.data.settings.voice ? "关掉说话提醒" : "打开说话提醒", systemImage: "speaker.wave.2") { store.change { $0.settings.voice.toggle() } }
                }
            } label: { Image(systemName: "ellipsis").font(.system(size: 20, weight: .bold)).frame(width: 44, height: 44).contentShape(Rectangle()) }.accessibilityLabel("更多")
            Button { ending = true } label: { Text("完成").font(.system(size: 16, weight: .bold)).foregroundStyle(Color.ink).padding(.horizontal, 16).frame(height: 38).background(Color.chalk, in: Capsule()) }.buttonStyle(Press())
        }.frame(height: 46)
    }
    // 这次的全部动作：小图下面几格就是几组，做完一组亮一格
    private func strip(_ a: Active) -> some View {
        ScrollViewReader { p in
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(Array(a.session.items.enumerated()), id: \.element.id) { i, x in
                        if let e = store.ex(x.ex) {
                            Button { Feel.tick(store.data.settings); withAnimation(.snappy) { store.go(i) } } label: {
                                VStack(spacing: 5) {
                                    Thumb(name: "gear-" + e.photo, size: 50).overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Color.chalk, lineWidth: i == a.index ? 2.5 : 0) }.opacity(x.full && i != a.index ? 0.45 : 1)
                                        .overlay { if x.full { Image(systemName: "checkmark").font(.system(size: 18, weight: .black)).shadow(color: .black, radius: 4) } }
                                    HStack(spacing: 2.5) { ForEach(0..<max(x.sets, x.done.count), id: \.self) { k in Capsule().fill(k < x.done.count ? Color.chalk : Color.chalk.opacity(0.28)).frame(height: 3) } }.frame(width: 50)
                                }.overlay(alignment: .trailing) { if x.link == true, i < a.session.items.count - 1 { Image(systemName: "link").font(.system(size: 10, weight: .black)).foregroundStyle(Color.ink).frame(width: 18, height: 18).background(Color.tired, in: Circle()).offset(x: 14, y: -5) } }
                            }.buttonStyle(Press()).id(x.id).accessibilityLabel("第 \(i + 1) 个动作，\(e.name)，做了 \(x.done.count) 组，共 \(x.sets) 组").accessibilityAddTraits(i == a.index ? .isSelected : [])
                        }
                    }
                    Button { sheet = .add } label: { Image(systemName: "plus").font(.system(size: 19, weight: .bold)).frame(width: 50, height: 50).background(Color.slate, in: RoundedRectangle(cornerRadius: 12)).padding(.bottom, 8) }.buttonStyle(Press()).accessibilityLabel("加动作")
                }.padding(.horizontal, 20)
            }.scrollIndicators(.hidden).frame(height: 62)
                .onChange(of: a.index, initial: true) { _, i in if a.session.items.indices.contains(i) { withAnimation(.snappy) { p.scrollTo(a.session.items[i].id, anchor: .center) } } }
        }
    }
    private func subLine(_ a: Active, _ l: ExLog, _ e: Exercise) -> String {
        let g = Store.group(a.session.items, a.index)
        if g.count > 1 { return "超级组：" + g.compactMap { store.ex(a.session.items[$0].ex)?.name }.joined(separator: "、") + "连着做，一轮完了再歇" }
        if let m = l.memo { return "备注：" + m }
        if let m = store.last(e.id)?.memo { return "上次写的：" + m }
        if let n = store.data.note[e.id] { return n }
        if Engine.best(e.id, in: store.data.sessions) == nil {
            return e.gear == .body ? "第一次做，做到还能再做两个就停" : e.gear == .barbell && l.kg <= store.data.settings.bar ? "第一次做，先用空杆试，轻松再加" : "第一次做，先轻一点，轻松再加"
        }
        return dose(l.sets, l.reps, e)
    }

    // 每一组一格：做完的是白的；没做的写着打算做多少。点哪格就改哪组
    private func sets(_ l: ExLog, _ e: Exercise) -> some View {
        let n = max(l.sets, l.done.count), sel = l.full && pick == nil ? -1 : at(l)
        return HStack(spacing: n > 5 ? 4 : 7) {
            ForEach(0..<n, id: \.self) { i in
                let d = i < l.done.count, p = d ? SetPlan(kg: l.done[i].kg, reps: l.done[i].reps) : l.plan(i)
                Button { Feel.tick(store.data.settings); withAnimation(.snappy) { pick = i == pick || i == l.done.count ? nil : i } } label: {
                    VStack(spacing: 0) {
                        Text(p.kg == 0 ? "自重" : Engine.num(p.kg)).font(p.kg == 0 ? .system(size: 14, weight: .bold) : .num(n > 5 ? 19 : 23)).lineLimit(1).minimumScaleFactor(0.6).frame(height: 24)
                        Text("\(p.reps)\(n > 5 ? "" : e.seconds ? " 秒" : " 次")").font(.system(size: 13, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7)
                    }.foregroundStyle(d ? Color.ink : i == l.done.count ? Color.chalk : Color.mute).frame(maxWidth: .infinity).frame(height: 50)
                        .background(d ? Color.chalk : Color(hex: 0x14181B).opacity(0.9), in: RoundedRectangle(cornerRadius: 11))
                        .overlay { if i == sel { RoundedRectangle(cornerRadius: 11).strokeBorder(pick == nil ? Color.chalk : Color.tired, lineWidth: 2) } }
                }.buttonStyle(Press()).accessibilityLabel("第 \(i + 1) 组，\(p.kg == 0 ? "" : "\(Engine.num(p.kg)) 公斤，")\(p.reps) \(e.seconds ? "秒" : "次")\(d ? "，做完了" : "")").accessibilityHint("点一下改这组")
            }
        }
    }

    // 改重量和次数：平时改的是现在这组，点了上面哪格就改哪组
    @ViewBuilder private func controls(_ l: ExLog, _ e: Exercise, _ small: Bool) -> some View {
        let i = at(l), d = i < l.done.count, p = d ? SetPlan(kg: l.done[i].kg, reps: l.done[i].reps) : l.plan(i), r = e.seconds ? 5 : 1
        if pick != nil { Text(d ? "改第 \(i + 1) 组（做完的）" : "改第 \(i + 1) 组").font(.system(size: 15, weight: .bold)).foregroundStyle(Color.tired).frame(maxWidth: .infinity).padding(.bottom, 2) }
        if e.gear == .body {
            bigRow(value: "\(p.reps)", unit: e.seconds ? "秒" : "次", small: small, minus: { change(i) { $0.reps = max(1, $0.reps - r) } }, plus: { change(i) { $0.reps = min(600, $0.reps + r) } }, tap: nil)
            if e.step > 0 { smallRow(value: p.kg == 0 ? "不挂重" : "挂 \(Engine.num(p.kg)) 公斤", minus: { change(i) { $0.kg = max(0, $0.kg - e.step) } }, plus: { change(i) { $0.kg = min(200, $0.kg + e.step) } }) }
        } else {
            let s = e.gear == .barbell ? 2.5 : max(0.5, e.step), low = e.gear == .barbell ? store.data.settings.bar : 0.5
            bigRow(value: Engine.num(p.kg), unit: "公斤", small: small, minus: { change(i) { $0.kg = max(min(low, $0.kg), $0.kg - s) } }, plus: { change(i) { $0.kg = min(500, $0.kg + s) } }, tap: { typed = ""; typing = true })
            smallRow(value: "\(p.reps) \(e.seconds ? "秒" : "次")", minus: { change(i) { $0.reps = max(1, $0.reps - r) } }, plus: { change(i) { $0.reps = min(600, $0.reps + r) } })
        }
    }
    private func change(_ i: Int, _ f: @escaping (inout SetPlan) -> Void) { Feel.tick(store.data.settings); withAnimation(.spring(duration: 0.32, bounce: 0.28)) { store.setPlan(i, f) } }
    @ViewBuilder private func bottom(_ a: Active, _ l: ExLog, _ e: Exercise, _ rest: Bool) -> some View {
        Group {
            if pick != nil { BigButton(title: "改好了", height: 60) { withAnimation(.snappy) { pick = nil } } }
            else if rest { BigButton(title: "不歇了", height: 60) { Feel.tap(store.data.settings); withAnimation(.snappy) { store.afterRest() } } }
            else if l.full {
                HStack(spacing: 10) {
                    BigButton(title: "再加一组", main: false, height: 60) { store.edit { $0.session.items[$0.index].sets = $0.session.items[$0.index].done.count + 1 } }
                    if let n = store.nextIndex { BigButton(title: "去做下一个", height: 60) { withAnimation(.snappy) { store.go(n) } } } else { BigButton(title: "练完了", height: 60) { end() } }
                }
            } else { BigButton(title: "第 \(l.done.count + 1) 组做完了", height: 60) { log() } }
        }.padding(.top, 12)
    }
    private func log() {
        Feel.tap(store.data.settings)
        RestNotice.ask()
        let i = store.active?.index
        withAnimation(.snappy) { _ = store.logSet() }
        guard let a = store.active else { return }
        if a.session.items.allSatisfy(\.full) { end(); return }
        if a.index != i, a.restUntil == nil, let e = store.ex(a.session.items[a.index].ex) { tell("接着做\(e.name)") }       // 超级组
    }
    private func bigRow(value: String, unit: String, small: Bool, minus: @escaping () -> Void, plus: @escaping () -> Void, tap: (() -> Void)?) -> some View {
        HStack {
            RoundButton(icon: "minus", label: "少一点", action: minus)
            Spacer()
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(value).font(.num(small ? 72 : 92)).monospacedDigit().contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.6)
                Text(unit).font(.system(size: 19, weight: .medium))
            }.frame(height: small ? 70 : 88).contentShape(Rectangle()).onTapGesture { tap?() }
                .accessibilityElement(children: .ignore).accessibilityLabel("\(value) \(unit)").accessibilityHint(tap == nil ? "" : "点一下直接输入").accessibilityAddTraits(tap == nil ? [] : .isButton)
            Spacer()
            RoundButton(icon: "plus", label: "多一点", action: plus)
        }
    }
    private func smallRow(value: String, minus: @escaping () -> Void, plus: @escaping () -> Void) -> some View {
        HStack {
            RoundButton(icon: "minus", label: "次数少一点", h: 46, action: minus)
            Spacer()
            Text(value).font(.system(size: 24, weight: .bold)).monospacedDigit().contentTransition(.numericText())
            Spacer()
            RoundButton(icon: "plus", label: "次数多一点", h: 46, action: plus)
        }.padding(.top, 8)
    }
    @ViewBuilder private func gear(_ l: ExLog, _ e: Exercise, _ small: Bool) -> some View {
        let h: CGFloat = small ? 78 : 116, i = at(l), kg = i < l.done.count ? l.done[i].kg : l.plan(i).kg
        switch e.gear {
        case .barbell:
            let p = Engine.plates(kg, bar: store.data.settings.bar)
            VStack(spacing: 8) {
                BarbellView(plates: p.side, h: h).padding(.horizontal, -20)
                Text(plateText(kg, p)).font(.system(size: 15)).foregroundStyle(Color(hex: 0xC3C9CD)).lineLimit(2).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity)
            }
        case .dumbbell:
            VStack(spacing: 8) { DumbbellView(kg: kg).frame(height: h); caption(e.id == "sumo" || e.id == "overhead" ? "两手一起拿一个" : e.perSide ? "每只的重量，一边做完换另一边" : "每只的重量") }
        case .machine:
            VStack(spacing: 8) { StackView(kg: kg, step: max(1, e.step)).frame(height: h); caption("插销插到这个重量") }
        case .body:
            VStack(spacing: 8) { Image("gear-" + e.photo).resizable().scaledToFill().frame(width: h * 1.5, height: h, alignment: e.photo == "pull" ? .top : .center).clipShape(RoundedRectangle(cornerRadius: 14)); caption(e.seconds ? "撑住，腰一塌就停" : "用自己的体重") }.frame(maxWidth: .infinity)
        }
    }
    private func caption(_ s: String) -> some View { Text(s).font(.system(size: 15)).foregroundStyle(Color(hex: 0xC3C9CD)).frame(maxWidth: .infinity) }
    private func plateText(_ kg: Double, _ p: (side: [Plate], left: Double)) -> String {
        let bar = store.data.settings.bar
        if kg < bar { return "比 \(Engine.num(bar)) 公斤的杆还轻，换短杆" }
        let t = p.side.isEmpty ? "只用空杆，\(Engine.num(bar)) 公斤" : "杆 \(Engine.num(bar)) 公斤，每边放 " + p.side.map { Engine.num($0.kg) }.joined(separator: " + ")
        return p.left > 0 ? t + "，还差 \(Engine.num(p.left))" : t
    }

    // 歇着：大倒计时在中间，下面照样能改下一组
    private func clock(_ a: Active, _ l: ExLog, _ e: Exercise, _ small: Bool) -> some View {
        VStack(spacing: small ? 0 : 4) {
            Text(l.full ? "\(e.name)做完了" : "第 \(a.restAfter) 组记好了，歇一会儿").font(.system(size: 17, weight: .bold))
            HStack(spacing: 6) {
                step("−15", "少歇 15 秒", -15)
                TimelineView(.periodic(from: .now, by: 0.2)) { _ in
                    let left = max(0, (a.restUntil ?? store.clock()).timeIntervalSince(a.pausedAt ?? store.clock())), s = Int(left.rounded(.up))
                    VStack(spacing: 4) {
                        Text(String(format: "%d:%02d", s / 60, s % 60)).font(.num(small ? 88 : 128)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5).frame(height: small ? 82 : 122).accessibilityLabel("还剩 \(s) 秒")
                        GeometryReader { g in Capsule().fill(Color.slate).overlay(alignment: .leading) { Capsule().fill(Color.chalk).frame(width: g.size.width * min(1, left / max(1, a.restTotal))) } }.frame(height: 6)
                    }
                }
                step("+15", "多歇 15 秒", 15)
            }
        }.frame(maxWidth: .infinity)
    }
    private func step(_ t: String, _ l: String, _ s: Double) -> some View {
        Button { Feel.tick(store.data.settings); withAnimation(.snappy) { store.moreRest(s) } } label: { Text(t).font(.num(24)).frame(width: 60, height: 50).background(Color.slate, in: Capsule()) }.buttonStyle(Press()).accessibilityLabel(l)
    }
    private func nextUp(_ l: ExLog, _ e: Exercise) -> some View {
        HStack(spacing: 14) { Thumb(name: "gear-" + e.photo, size: 60); VStack(alignment: .leading, spacing: 3) { Text("下一个").font(.system(size: 14)).foregroundStyle(Color.mute); Text(e.name).font(.system(size: 20, weight: .bold)); Text((l.kg > 0 ? "\(Engine.num(l.kg)) 公斤，" : "") + dose(l.sets, l.doing, e)).font(.system(size: 15)).foregroundStyle(Color.soft) }; Spacer() }
            .padding(12).background(Color(hex: 0x101417).opacity(0.9), in: RoundedRectangle(cornerRadius: 18))
    }
    private func doneWords(_ a: Active, _ l: ExLog, _ e: Exercise) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("\(e.name)做完了").font(.hei(34)).lineLimit(1).minimumScaleFactor(0.6)
            Text("\(l.done.count) 组一共 \(l.done.reduce(0) { $0 + $1.reps }) \(e.seconds ? "秒" : "次")。" + (store.nextIndex.flatMap { store.ex(a.session.items[$0].ex) }.map { "下一个动作是\($0.name)。" } ?? "全都做完了。")).font(.system(size: 18)).foregroundStyle(Color(hex: 0xC3C9CD)).lineSpacing(5)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    private func paused(_ a: Active) -> some View {
        ZStack {
            Color.ink.opacity(0.97).ignoresSafeArea()
            VStack(spacing: 14) {
                Text("暂停了").font(.hei(64)); Text("练了 \(clockText(a.elapsed(store.clock())))，做了 \(a.session.setCount) 组").font(.system(size: 18)).foregroundStyle(Color.soft)
                BigButton(title: "接着练", height: 64) { withAnimation { store.unpause() } }.padding(.top, 24)
            }.padding(.horizontal, 24)
        }
    }
}
// 倒数：三片杠铃片，红 25、蓝 20、黄 15。点一下就跳过
struct CountDown: View {
    var n: Int
    var done: () -> Void
    @Environment(Store.self) private var store
    @State private var k: Int
    @State private var on = false
    @State private var over = false
    init(n: Int, done: @escaping () -> Void) { self.n = n; self.done = done; _k = State(initialValue: n) }
    private var c: Color { Color(hex: k >= 3 ? 0xD2342D : k == 2 ? 0x2F6FE4 : 0xE9B51E) }
    var body: some View {
        ZStack {
            Color.ink.ignoresSafeArea()
            VStack(spacing: 34) {
                ZStack {
                    Circle().fill(c); Circle().strokeBorder(.black.opacity(0.28), lineWidth: 14).padding(12); Circle().fill(.black.opacity(0.16)).padding(66)
                    LinearGradient(colors: [.white.opacity(0.28), .white.opacity(0), .black.opacity(0.32)], startPoint: .topLeading, endPoint: .bottomTrailing).clipShape(Circle())
                    Text("\(max(1, k))").font(.num(190)).foregroundStyle(k == 1 ? Color.ink : Color.chalk)
                }.frame(width: 280, height: 280).scaleEffect(on ? 1 : 1.35).opacity(on ? 1 : 0).id(k)
                Text("点一下直接开始").font(.system(size: 16)).foregroundStyle(Color.mute)
            }
        }
        .contentShape(Rectangle()).onTapGesture { finish() }
        .task {
            for i in stride(from: n, through: 1, by: -1) {
                k = i; on = false; Feel.tap(store.data.settings); withAnimation(.spring(duration: 0.34, bounce: 0.3)) { on = true }
                try? await Task.sleep(for: .seconds(0.85)); if Task.isCancelled || over { return }
            }
            finish()
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("倒数 \(k)，点一下直接开始").accessibilityAddTraits(.isButton).accessibilityAction { finish() }
    }
    private func finish() { guard !over else { return }; over = true; done() }
}
struct SetMemo: View {
    @State var old: String
    var last: String?
    var save: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @FocusState private var on: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("备注").font(.hei(30))
            TextField("比如：座椅调到第 4 格，握宽一点", text: $old, axis: .vertical).font(.system(size: 18)).lineLimit(2...4).padding(16).background(Color.slate, in: RoundedRectangle(cornerRadius: 16)).focused($on)
            Text(last.map { "上次写的：\($0)" } ?? "下次练这个动作的时候会显示出来。").font(.system(size: 15)).foregroundStyle(Color.mute).lineSpacing(4)
            Spacer(minLength: 0)
            BigButton(title: "存下来", height: 56) { save(String(old.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))); dismiss() }
        }.padding(24).foregroundStyle(Color.chalk).presentationDetents([.height(330)]).presentationBackground(Color(hex: 0x0E1113)).presentationDragIndicator(.visible).onAppear { on = true }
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
    @Environment(Nav.self) private var nav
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
                Text("\(s.name)，\(s.setCount) 组，用了 \(s.minutes) 分钟" + (s.hr.map { "，平均心率 \(whole($0))" } ?? "")).font(.system(size: 17)).foregroundStyle(Color.soft).padding(.top, 6)
                Text(nextTime).font(.system(size: 17)).foregroundStyle(Color.soft).lineSpacing(4).padding(.top, 4)
                Text("这次感觉怎么样").font(.system(size: 17, weight: .bold)).padding(.top, 18).padding(.bottom, 10)
                EffortPick(value: $effort).onChange(of: effort) { _, e in store.setEffort(s.id, e) }
                BigButton(title: "好了", height: 64, action: close).padding(.top, 20)
                Button("再来一段有氧") { close(); nav.path.append(.cardio) }.font(.system(size: 16)).foregroundStyle(Color.mute).frame(maxWidth: .infinity).frame(height: 44)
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
