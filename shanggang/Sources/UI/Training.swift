import SwiftUI
import UserNotifications

// 训练中：上面是现在这个动作的照片，中间一行一组，下面是后面的动作。歇着的时候照片换成倒计时
struct TrainingPage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @Environment(\.scenePhase) private var phase
    enum Sheet: String, Identifiable { case add, swap, tip, memo, buds, belt, reps, order; var id: String { rawValue } }
    @State private var sheet: Sheet?
    @State private var ending = false
    @State private var typing = false
    @State private var aim: Int?               // 给哪个动作换：不是现在这个的时候
    @State private var typed = ""
    @State private var pick: Int?              // 正在改第几组，nil 就是现在这组
    @State private var count: Int?             // 倒数
    @State private var buds = Buds.shared
    @State private var heart = Heart.shared
    @State private var wrist = Wrist.shared
    @State private var flash = ""
    @State private var said = ""               // 刚报过的下一组，改歇多久的时候不重复念
    @Environment(\.colorScheme) private var scheme
    private var day: Bool { scheme == .light }      // 白天：样子 2，浅灰底黑字
    @State private var calm = false            // 刚歇完那一下：先不让点，免得多记一组

    var body: some View {
        ZStack {
            if let s = nav.finished { FinishPage(s: s) { dismiss(); Task { try? await Task.sleep(for: .seconds(0.45)); if !nav.training { nav.finished = nil } } } }
            else if let a = store.active, a.session.items.indices.contains(a.index), let e = store.ex(a.session.items[a.index]) {
                page(a, a.session.items[a.index], e)
                if a.pausedAt != nil { paused(a).transition(.opacity).zIndex(1) }
                if nav.asking { QuietPage(stay: { withAnimation { store.stay(); nav.asking = false } }, end: { nav.asking = false; if a.session.setCount == 0 { RestNotice.cancel(); store.undoable("这次没记", then: { nav.training = true }) { store.cancel() }; dismiss() } else { end() } }).transition(.opacity).zIndex(3) }
                if let count { CountDown(n: count) { begin() }.transition(.opacity).zIndex(2) }
            }
            else if let a = store.active, a.loose == true { LooseWait(a: a) { dismiss() } }
            else { Color.ink.ignoresSafeArea().onAppear { dismiss() } }
        }
        .foregroundStyle(Color.chalk)
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true; listen(); heart.start(nil, outdoors: false, store)
            if let a = store.active, a.session.setCount == 0, a.elapsed(store.clock()) < 3, store.data.settings.count, a.loose != true { calm = true; Task { try? await Task.sleep(for: .seconds(0.6)); calm = false; guard nav.training, store.active?.pausedAt == nil else { return }; withAnimation(.easeOut(duration: 0.25)) { count = 3 } } }
            if arg("swap") { sheet = .swap }; if arg("addsheet") { sheet = .add }; if arg("order") { sheet = .order }; if arg("reps") { sheet = .reps }
            wrist.eyes = true; if store.data.settings.hand, let a = store.active, a.session.setCount == 0, a.elapsed(store.clock()) < 3 { wrist.wake() }
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false; buds.stop(); heart.stop(); wrist.eyes = false; if store.active == nil { Live.end() } }
        .onChange(of: store.active, initial: true) { _, _ in Live.train(store) }
        .onChange(of: store.active?.index) { _, _ in pick = nil }
        .onChange(of: phase) { _, p in wrist.eyes = p == .active }
        .onChange(of: store.active?.restUntil) { a, b in if a != nil, b == nil { calm = true; Task { try? await Task.sleep(for: .seconds(0.6)); calm = false } } }
        .onChange(of: store.active?.pausedAt) { _, p in if p != nil { RestNotice.cancel() } }
        .onChange(of: store.data.settings.nod) { _, _ in listen() }
        .sheet(item: $sheet, onDismiss: { aim = nil; listen() }) { s in
            if let a = store.active, a.session.items.indices.contains(a.index), let e = store.ex(a.session.items[a.index].ex) {
                Group { switch s {
                case .add: PickSheet { xs in withAnimation(.snappy) { store.addToActive(xs.map(\.id)) } }
                case .swap: SwapSheet(i: aim.flatMap { a.session.items.indices.contains($0) ? $0 : nil } ?? a.index)
                case .order: OrderSheet()
                case .tip: HowSheet(e: e)
                case .memo: SetMemo(old: a.session.items[a.index].memo ?? "", last: store.last(e.id)?.memo) { t in store.edit { $0.session.items[$0.index].memo = t.isEmpty ? nil : t } }
                case .buds: BudsPage(sheet: true)
                case .belt: BeltPage(sheet: true)
                case .reps: if let j = store.justDone, let l = a.session.items.last(where: { $0.ex == j.ex && !$0.done.isEmpty }) { RepsPage(l: l, i: j.nth - 1) }
                }}.preferredColorScheme(day ? .light : .dark).tint(Color.chalk).environment(\.colorScheme, day ? .light : .dark)
            }
        }
        .overlay(alignment: .top) { if !flash.isEmpty { Text(flash).font(.system(size: 17, weight: .bold)).foregroundStyle(Color.ink).padding(.horizontal, 20).frame(height: 44).background(Color.chalk, in: Capsule()).padding(.top, 52).transition(.move(edge: .top).combined(with: .opacity)) } }
        // 歇够了：前台响一下震一下，后台由通知来提醒
        .task(id: store.active?.restUntil) {
            guard let a = store.active, let u = a.restUntil, a.pausedAt == nil else { RestNotice.cancel(); return }
            RestNotice.plan(u, now: store.clock(), next: nextLine)
            let s = u.timeIntervalSince(store.clock()), talk = { store.data.settings.voice && phase == .active && store.active?.restUntil == u }
            if s > 20, talk(), nextLine != said { said = nextLine; Voice.say("歇 \(long(Int((s / 5).rounded()) * 5))。" + (nextLine == "去做下一个动作" ? nextLine : "下一组，" + nextLine)) }
            if s > 25 { try? await Task.sleep(for: .seconds(s - 10)); guard !Task.isCancelled else { return }; if talk() { Voice.say("还有 10 秒") } }
            let r = u.timeIntervalSince(store.clock()); if r > 0 { try? await Task.sleep(for: .seconds(r)) }
            guard !Task.isCancelled, store.active?.restUntil == u, store.active?.pausedAt == nil else { return }
            if s > -2, phase == .active { Feel.restOver(store.data.settings) }
            withAnimation(.snappy) { store.afterRest() }
            said = ""; if s > -2, phase == .active, store.data.settings.voice { Voice.say("歇够了，" + nextLine) }
        }
    }
    private func dismiss() { nav.training = false }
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
            tell(l.warmNow != nil ? "热身第 \(l.warmDone + 1) 组好了" : "第 \(l.done.count + 1) 组记好了"); log()
        }
    }
    // 删：几秒里能撤回
    private func wipe(_ text: String, _ f: () -> Void) { store.undoable(text) { withAnimation(.snappy) { pick = nil; f() } } }
    private func tell(_ s: String) {
        if store.data.settings.voice { Voice.say(s) }
        withAnimation(.snappy) { flash = s }; Task { try? await Task.sleep(for: .seconds(1.8)); withAnimation(.snappy) { if flash == s { flash = "" } } }
    }
    private var nextLine: String {
        guard let a = store.active, a.session.items.indices.contains(a.index), let e = store.ex(a.session.items[a.index].ex) else { return "" }
        let l = a.session.items[a.index]
        if let w = l.warmNow { return "热身第 \(l.warmDone + 1) 组，\(Engine.num(w.kg)) 公斤，\(w.reps) 次" }
        return l.full ? "去做下一个动作" : "\(e.name)第 \(l.done.count + 1) 组" + (l.kg > 0 ? "，\(store.shown(l.kg, l.ex)) \(store.unit(l.ex))" : "")
    }

    private func page(_ a: Active, _ l: ExLog, _ e: Exercise) -> some View {
        let rest = a.restUntil != nil
        return GeometryReader { g in
            let top = g.safeAreaInsets.top, hero = day ? min(500, max(330, g.size.height * 0.62)) : min(392, max(270, g.size.height * 0.43)) + top - 30
            ScrollViewReader { sc in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        if day { DayHero(e: e, kg: l.kg, w: g.size.width, h: hero, top: top, rest: rest) { sheet = .tip } over: { if rest { dayClock(a, l, e) } else { dayTitle(a, l, e) } }.frame(height: hero).turns(rest ? 0 : 1).id("top") }
                        else { ZStack(alignment: .bottomLeading) {
                            ZStack {
                                if rest { Backdrop(name: "between", video: "clip06", lift: 60, stops: [stop(0.5, 0), stop(0.12, 0.2), stop(0.3, 0.55), stop(1, 1)], flat: true).contentShape(Rectangle()).transition(.opacity) }
                                else { MoveHero(e: e, w: g.size.width, h: hero, top: top).transition(.opacity).id(e.id).onTapGesture { sheet = .tip } }
                            }.animation(.easeInOut(duration: 0.45), value: rest)
                            Group { if rest { clock(a, l, e) } else { title(a, l, e) } }.padding(.horizontal, 18).padding(.bottom, 10)
                        }.frame(height: hero).turns(rest ? 0 : 1).id("top") }
                        if rest, a.restAfter > 0, let j = store.justDone, store.ex(j.ex)?.seconds == false { DoneStrip(ex: j.ex, nth: j.nth, set: j.set) { sheet = .reps }.padding(.horizontal, 18).padding(.top, day ? 12 : 0).padding(.bottom, 8).transition(.opacity) }
                        if rest, store.canDrop { Button { Feel.tap(store.data.settings); withAnimation(.snappy) { store.startDrop() } } label: { Label("不歇，减重量接着做", systemImage: "arrow.down.right").font(.system(size: 15, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 46).background(Color.veil(0.08), in: Capsule()) }.buttonStyle(Press()).padding(.horizontal, 18).padding(.bottom, 8) }
                        sets(l, e).padding(.horizontal, 18).arrive(0)
                        others(a, l).padding(.horizontal, 18).padding(.top, 6).arrive(3)
                        Color.clear.frame(height: 12)
                    }
                }.scrollIndicators(.hidden).topFade(56).ignoresSafeArea(edges: .top)
                    .onChange(of: a.index) { _, _ in withAnimation(.snappy) { sc.scrollTo("top", anchor: .top) } }
            }
        }
        .overlay(alignment: .top) { bar(a, l, e).padding(.horizontal, 14).padding(.top, 2) }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 10) {
                if rest, pick == nil { restBar(a, e).transition(.move(edge: .bottom).combined(with: .opacity)) }
                bottom(a, l, e, rest)
            }.animation(.snappy, value: rest).padding(.horizontal, day ? 20 : 16).padding(.top, day ? 12 : 14).padding(.bottom, 6)
                .background { if day { Color.ink.ignoresSafeArea() } else { LinearGradient(stops: [stop(0, 0), stop(0.9, 0.42), stop(1, 0.7)], startPoint: .top, endPoint: .bottom).ignoresSafeArea() } }
                .foregroundStyle(Color.chalk).environment(\.colorScheme, .dark)        // 白天这一条也是黑的，整条就是按钮
        }
        .background(Color.ink.ignoresSafeArea())
        .alert((e.gear == .body ? "挂多少" : "多少") + store.unit(e.id), isPresented: $typing) {
            TextField(store.unit(e.id), text: $typed).keyboardType(.decimalPad)
            Button("好了") { if let v = Double(typed.replacingOccurrences(of: ",", with: ".").replacingOccurrences(of: "。", with: ".")), v >= 0, v <= 500 { let i = at(l); store.setPlan(i) { $0.kg = store.typed(v, e.id) } } }
            Button("取消", role: .cancel) {}
        }
        .confirmationDialog(a.session.setCount == 0 ? "正式的一组都没做，直接离开？" : "练到这里？做了 \(a.session.setCount) 组。", isPresented: $ending, titleVisibility: .visible) {
            if a.session.setCount > 0 { Button("练到这里，记下来") { end() } }
            Button(a.session.setCount == 0 ? "离开" : "不记了，直接退出", role: .destructive) { RestNotice.cancel(); store.undoable("这次没记", then: { nav.training = true }) { store.cancel() }; dismiss() }
            Button("接着练", role: .cancel) {}
        }
    }
    // 手表正在数这个动作
    private func counting(_ l: ExLog) -> WristLive? { guard let x = wrist.live, x.id == l.ex, store.active?.restUntil == nil, l.warmNow == nil else { return nil }; return x }
    private func untick(_ i: Int) { Feel.tick(store.data.settings); store.undoable("第 \(i + 1) 组的勾取消了") { withAnimation(.snappy) { pick = nil; store.untick(i) } } }
    private func at(_ l: ExLog) -> Int { min(pick ?? l.done.count, max(l.sets, l.done.count) - 1) }
    private func end() { RestNotice.cancel(); Undo.shared.clear(); nav.before = store.data; if let s = store.finish(hr: heart.average) { nav.finished = s } else { dismiss() } }

    // 最上面一行：练了多久、心率、放歌、更多、完成
    private func bar(_ a: Active, _ l: ExLog, _ e: Exercise) -> some View {
        HStack(spacing: 2) {
            Button { dismiss() } label: { Image(systemName: "chevron.down").font(.system(size: 20, weight: .semibold)).frame(width: 40, height: 44).contentShape(Rectangle()) }.accessibilityLabel("先回去，训练还留着")
            TimelineView(.periodic(from: .now, by: 1)) { _ in Text(clockText(a.elapsed(store.clock()))).font(.num(30)).monospacedDigit().accessibilityLabel("练了 \(Int(a.elapsed(store.clock()) / 60)) 分钟") }
            if let h = heart.now { HStack(spacing: 4) { Image(systemName: "heart.fill").font(.system(size: 13)); Text(whole(h)).font(.num(24)) }.padding(.leading, 12).accessibilityElement(children: .ignore).accessibilityLabel("心率 \(whole(h))") }
            Spacer(minLength: 4)
            Menu {
                Button("暂停", systemImage: "pause.fill") { withAnimation { store.pause() } }
                Section(e.name) {
                    if !l.full { Button("换成别的动作", systemImage: "arrow.triangle.2.circlepath") { sheet = .swap } }
                    if l.warmNow != nil { Button("跳过热身", systemImage: "forward.end") { store.undoable("跳过热身了") { withAnimation(.snappy) { store.skipWarm() } } } }
                    Button("再加一组", systemImage: "plus") { store.edit { $0.session.items[$0.index].sets = max($0.session.items[$0.index].sets, $0.session.items[$0.index].done.count) + 1 } }
                    if l.sets > max(1, l.done.count) { Button("少做一组", systemImage: "minus") { wipe("少做一组") { store.edit { $0.session.items[$0.index].sets -= 1 } } } }
                    Button("再加几个动作", systemImage: "plus") { sheet = .add }
                    if a.index < a.session.items.count - 1 { Button(l.link == true ? "和下一个拆开" : "和下一个连着做", systemImage: l.link == true ? "link.badge.minus" : "link") { withAnimation(.snappy) { store.toggleLink(a.index) } } }
                    Button(l.memo == nil ? "写备注" : "改备注", systemImage: "square.and.pencil") { sheet = .memo }
                    if a.session.setCount > 0 || a.session.items.contains(where: { $0.warmDone > 0 }) { Button("撤回上一组", systemImage: "arrow.uturn.backward") { store.undoable("撤回了上一组") { withAnimation(.snappy) { _ = store.undoSet() } } } }
                    if a.session.items.count > 1 { Button("这个不做了", systemImage: "trash", role: .destructive) { wipe("去掉了\(store.ex(a.session.items[a.index].ex)?.name ?? "")") { store.removeFromActive(a.index) } } }
                }
                if rest(a) { Menu("更多做法", systemImage: "slider.horizontal.3") { moveMenu(a, a.index, e) } }
                if !store.data.gyms.isEmpty { Menu("在哪里练：\(store.here?.name ?? "什么都有")") { Button("什么都有") { store.go(gym: nil) }; ForEach(store.data.gyms) { g in Button(g.name) { store.go(gym: g.id) } } } }
                Section("设备和提示") {
                    Button("AirPods 点头记组", systemImage: "airpodspro") { sheet = .buds }
                    Button("蓝牙心率", systemImage: "heart") { sheet = .belt }
                    Button(store.data.settings.voice ? "关掉说话提醒" : "打开说话提醒", systemImage: "speaker.wave.2") { store.change { $0.settings.voice.toggle() } }
                }
            } label: { GlassIcon(icon: "ellipsis") }.accessibilityLabel("更多").padding(.trailing, 7)
            Button { ending = true } label: { Text("完成").font(.system(size: 16, weight: .bold)).padding(.horizontal, 18).frame(height: 44).glass(Capsule()) }.buttonStyle(Press())
        }.frame(height: 46)
    }
    private func rest(_ a: Active) -> Bool { a.restUntil != nil }
    // 名字、上次怎么样、歇多久
    private func title(_ a: Active, _ l: ExLog, _ e: Exercise) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .lastTextBaseline, spacing: 4) {
                Text(e.name).font(.hei(46)).kerning(-1).lineLimit(1).minimumScaleFactor(0.5).glide("train", .title, e.name, keep: false).accessibilityLabel("第 \(a.index + 1) 个动作，\(e.name)")
                Button { sheet = .tip } label: { Image(systemName: "questionmark.circle").font(.system(size: 19)).foregroundStyle(Color.soft).frame(width: 38, height: 40).contentShape(Rectangle()) }.accessibilityLabel("这个动作怎么做")
                Spacer(minLength: 2)
                Menu { ForEach([30, 45, 60, 90, 120, 150, 180, 240], id: \.self) { s in Button { store.edit { $0.session.items[$0.index].rest = s } } label: { if l.rest == s { Label(long(s), systemImage: "checkmark") } else { Text(long(s)) } } } } label: {
                    HStack(spacing: 5) { Text("歇 \(long(l.rest))"); Image(systemName: "chevron.down").font(.system(size: 11, weight: .bold)) }.font(.system(size: 14, weight: .medium)).foregroundStyle(Color.soft).fixedSize().frame(height: 40).contentShape(Rectangle())
                }.accessibilityLabel("每组歇 \(long(l.rest))，点一下改")
            }
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(a.drop != nil ? "一口气接着做，不歇" : subLine(a, l, e)).font(.system(size: 15)).foregroundStyle(Color.soft).lineLimit(2).minimumScaleFactor(0.85)
                Spacer(minLength: 0)
                if let o = a.over, a.drop == nil, counting(l) == nil { OverClock(from: o) }
                Menu { moveMenu(a, a.index, e) } label: { Image(systemName: "ellipsis").font(.system(size: 19, weight: .bold)).frame(width: 44, height: 30).contentShape(Rectangle().inset(by: -8)) }.accessibilityLabel("这个动作的更多做法")
            }
        }.shadow(color: .black.opacity(0.55), radius: 8)
    }
    private func long(_ s: Int) -> String { s < 60 ? "\(s) 秒" : s % 60 == 0 ? "\(s / 60) 分钟" : "\(s / 60) 分 \(s % 60) 秒" }
    // 后面的动作：接着的排最前面
    private func others(_ a: Active, _ l: ExLog) -> some View {
        let n = a.session.items.count, order = n < 2 ? [] : (1..<n).map { (a.index + $0) % n }
        return VStack(spacing: 0) {
            ForEach(order, id: \.self) { i in
                let x = a.session.items[i]
                if let e = store.ex(x) {
                    Hair()
                    Button { Feel.tick(store.data.settings); withAnimation(.snappy) { store.go(i) } } label: {
                        HStack(spacing: 12) {
                            Fig(e: e, h: 72)
                            VStack(alignment: .leading, spacing: 3) {
                                if l.full, i == store.nextIndex { Text("下一个").font(.system(size: 13)).foregroundStyle(Color.mute) }
                                Text(e.name).font(.system(size: 17, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8)
                                if x.full { Text("做完了").font(.system(size: 14)).foregroundStyle(Color.mute) }
                                else { Text((a.loose == true ? "做了 \(x.done.count) 组，" : "\(x.sets) 组，") + "\(x.doing) \(e.seconds ? "秒" : "次")" + (x.kg > 0 ? "，\(store.shown(x.kg, e.id)) \(store.unit(e.id))" : "")).font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.8) }
                                HStack(spacing: 4) { ForEach(0..<max(x.sets, x.done.count), id: \.self) { k in Capsule().fill(Color.chalk.opacity(k < x.done.count ? 1 : 0.2)).frame(width: 22, height: 3) } }.padding(.top, 3)
                            }
                            Spacer(minLength: 0)
                            if x.full { Image(systemName: "checkmark").font(.system(size: 14, weight: .bold)).foregroundStyle(Color.mute) }
                            else if x.link == true || (i > 0 && a.session.items[i - 1].link == true) { Image(systemName: "link").font(.system(size: 14, weight: .bold)).foregroundStyle(Color.mute) }
                        }.padding(.trailing, 40).frame(minHeight: 84).opacity(x.full ? 0.55 : 1).contentShape(Rectangle())
                    }.buttonStyle(Press()).accessibilityElement(children: .ignore).accessibilityLabel("第 \(i + 1) 个动作，\(e.name)，做了 \(x.done.count) 组" + (a.loose == true ? "" : "，共 \(x.sets) 组")).accessibilityAddTraits(.isButton)
                        .overlay(alignment: .trailing) { Menu { Button("现在做这个", systemImage: "play.fill") { withAnimation(.snappy) { store.go(i) } }; moveMenu(a, i, e) } label: { Image(systemName: "ellipsis").font(.system(size: 17, weight: .bold)).foregroundStyle(Color.mute).frame(width: 44, height: 60).contentShape(Rectangle()) }.accessibilityLabel("\(e.name)的更多做法") }
                }
            }
            if let t = a.tail {
                Hair()
                HStack(spacing: 14) {
                    Image(systemName: "figure.run").font(.system(size: 22, weight: .semibold)).frame(width: 60)
                    VStack(alignment: .leading, spacing: 3) { Text(t.name).font(.system(size: 17, weight: .bold)); Text("力量练完接着做").font(.system(size: 14)).foregroundStyle(Color.mute) }
                    Spacer(minLength: 0)
                    Button { store.undoable("有氧去掉了") { withAnimation(.snappy) { store.setTail(nil) } } } label: { Image(systemName: "xmark").font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.mute).frame(width: 44, height: 60).contentShape(Rectangle()) }.accessibilityLabel("去掉有氧")
                }.frame(minHeight: 76)
            }
        }
    }
    // 每个动作的「…」。都能撤回
    @ViewBuilder private func moveMenu(_ a: Active, _ i: Int, _ e: Exercise) -> some View {
        let l = a.session.items[i], cur = i == a.index, p = cur ? (pick.map { $0 < l.done.count ? SetPlan(kg: l.done[$0].kg, reps: l.done[$0].reps) : l.plan($0) } ?? SetPlan(kg: l.kg, reps: l.doing)) : SetPlan(kg: l.kg, reps: l.doing)
        let g = Store.group(a.session.items, i), word = e.seconds ? "秒" : "次", others = a.session.items.indices.filter { !g.contains($0) && !a.session.items[$0].full }
        if a.session.items.count > 1 {
            ControlGroup {
                Button("排序", systemImage: "arrow.up.arrow.down") { sheet = .order }
                Button("删除", systemImage: "trash", role: .destructive) { wipe("去掉了\(e.name)") { store.cut(i) } }
            }
        }
        if !l.full {
            Section("按 " + (p.kg > 0 ? "\(store.shown(p.kg, e.id)) \(store.unit(e.id)) × " : "") + "\(p.reps) \(word)同步") {
                Button("同步到全部组", systemImage: "equal.circle") { wipe("后面的组都一样了") { store.syncSets(i, p) } }
                if a.session.items.count > 1 { Button("次数同步到所有动作", systemImage: "square.stack.3d.up") { wipe("所有动作都做 \(p.reps) \(word)") { store.syncAll(i, reps: p.reps) } } }
                if store.before(l) != nil { Button("沿用上次", systemImage: "clock.arrow.circlepath") { wipe("照着上次做") { store.likeLast(i) } } }
            }
            Section {
                if store.canTime(i) { Button(l.timed == true ? "改回按次数记" : "按时间记", systemImage: "timer") { wipe(l.timed == true ? "按次数记" : "按时间记") { store.setTimed(i, l.timed != true) } } }
                if !e.seconds, p.kg > 0 {
                    Menu(l.fall.map { "递减组：−\($0.cut)%，减 \($0.times) 次" } ?? "递减组", systemImage: "arrow.down.circle") {
                        Section("最后一组做完，马上减重量接着做") {
                            Menu("每次减多少") { ForEach([10, 20, 30], id: \.self) { k in tick("−\(k)%", l.fall?.cut == k) { wipe("递减组 −\(k)%") { store.setFall(i, Fall(cut: k, times: l.fall?.times ?? 1)) } } } }
                            Menu("减几次") { ForEach(1...3, id: \.self) { k in tick("减 \(k) 次", l.fall?.times == k) { wipe("递减组减 \(k) 次") { store.setFall(i, Fall(cut: l.fall?.cut ?? 20, times: k)) } } } }
                            if l.fall == nil { Button("加上，−20%", systemImage: "plus") { wipe("递减组 −20%") { store.setFall(i, Fall()) } } } else { Button("不要递减组", systemImage: "xmark") { wipe("不要递减组了") { store.setFall(i, nil) } } }
                        }
                    }
                    if l.done.count + 1 < l.sets { Menu("递增组", systemImage: "arrow.up.circle") { Section("后面每组比前一组重") {
                        Button("每组加 2.5 公斤") { wipe("每组加 2.5 公斤") { store.climb(i, add: 2.5) } }; Button("每组加 5 公斤") { wipe("每组加 5 公斤") { store.climb(i, add: 5) } }; Button("每组加 10%") { wipe("每组加 10%") { store.climb(i, add: 10, percent: true) } }
                    } } }
                }
                if a.loose != true, !others.isEmpty || g.count > 1 { Menu("超级组", systemImage: "link") { Section("挑一个连着做，一轮完了再歇") {
                    ForEach(others, id: \.self) { j in Button(store.ex(a.session.items[j].ex)?.name ?? "") { wipe("连着做了") { store.pair(i, j) } } }
                    if g.count > 1 { Button("拆开", systemImage: "link.badge.minus") { wipe("拆开了") { store.unpair(i) } } }
                } } }
            }
        }
        Section {
            if !l.full { Button("替换动作", systemImage: "arrow.left.arrow.right") { aim = i; sheet = .swap } }
            if e.gear != .body || p.kg > 0 { Menu("重量显示：\(store.unit(e.id))", systemImage: "scalemass") { tick("公斤", !store.pound(e.id)) { store.setPound(e.id, false) }; tick("磅", store.pound(e.id)) { store.setPound(e.id, true) } } }
        }
        Section {
            Menu(a.tail.map { "有氧：\($0.name)" } ?? "添加有氧", systemImage: "figure.run") { Section("力量练完接着做") {
                ForEach([Tail(kind: .run), Tail(kind: .run, out: true), Tail(kind: .walk), Tail(kind: .bike), Tail(kind: .stairs), Tail(kind: .rope)], id: \.self) { t in tick(t.name, a.tail == t) { wipe("练完接着\(t.name)") { store.setTail(t) } } }
                if a.tail != nil { Button("不做有氧了", systemImage: "xmark") { wipe("有氧去掉了") { store.setTail(nil) } } }
            } }
            Button("添加动作", systemImage: "plus.circle") { sheet = .add }
        }
    }
    @ViewBuilder private func tick(_ t: String, _ on: Bool, _ f: @escaping () -> Void) -> some View { Button(action: f) { if on { Label(t, systemImage: "checkmark") } else { Text(t) } } }
    private func subLine(_ a: Active, _ l: ExLog, _ e: Exercise) -> String {
        let g = Store.group(a.session.items, a.index)
        if g.count > 1 { return "超级组：" + g.compactMap { store.ex(a.session.items[$0].ex)?.name }.joined(separator: "、") + "连着做，一轮完了再歇" }
        if let m = l.memo { return "备注：" + m }
        if let f = l.fall { return "最后一组做完，减 \(f.cut)% 接着做" + (f.times > 1 ? "，减 \(f.times) 次" : "") }
        if l.timed == true { return "按时间记，\(l.sets) 组，每组 \(l.doing) 秒" }
        if let m = store.last(e.id)?.memo { return "上次写的：" + m }
        if let n = store.data.note[e.id] { return n }
        if Engine.best(e.id, in: store.data.sessions) == nil {
            return e.gear == .body ? "第一次做，做到还能再做两个就停" : e.gear == .barbell && l.kg <= store.data.settings.bar ? "第一次做，先用空杆试，轻松再加" : "第一次做，先轻一点，轻松再加"
        }
        return a.loose == true ? dose(l.sets, l.reps, e).replacingOccurrences(of: "\(l.sets) 组，", with: "做几组都行，") : dose(l.sets, l.reps, e)
    }

    // 每一组一行：做完的打勾；现在这组展开，能改重量和次数。点哪行就改哪组
    private func sets(_ l: ExLog, _ e: Exercise) -> some View {
        let n = max(l.sets, l.done.count), sel = store.active?.drop != nil ? -1 : pick == nil && (l.full || l.warmNow != nil) ? -1 : at(l), old = store.before(l)?.done ?? []
        return VStack(spacing: 0) {
            if l.warm != nil { warm(l, e) }
            ForEach(0..<n, id: \.self) { i in
                let d = i < l.done.count, p = d ? SetPlan(kg: l.done[i].kg, reps: l.done[i].reps) : l.plan(i), was = old.isEmpty ? nil : old[min(i, old.count - 1)]
                if i == l.done.count, let x = counting(l) { LiveCard(x: x, nth: i + 1, goal: p.reps).padding(.horizontal, -8).padding(.vertical, 5).transition(.opacity) }
                else if i == sel { if day { dayEditor(i, p, d, e, l).transition(.opacity) } else { editor(i, p, d, e, l).padding(.horizontal, -8).padding(.vertical, 5).transition(.opacity) } }
                else {
                    if i > 0, i - 1 != sel { Hair() }
                    SwipeRow(hint: i == (sel == 0 ? 1 : 0), copy: { withAnimation(.snappy) { pick = nil; store.againSet(i) } }, cut: n > 1 ? { wipe("删掉了第 \(i + 1) 组") { store.removeSet(i) } } : nil) {
                    Button { Feel.tick(store.data.settings); withAnimation(.snappy) { pick = i == l.done.count && l.warmNow == nil ? nil : i } } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 0) {
                            Text("\(i + 1)").font(.num(20)).foregroundStyle(Color.mute).frame(width: 29, alignment: .leading)
                            Group { if p.kg == 0 { Text("自重").font(.system(size: 17, weight: .medium)) } else { unit(store.shown(p.kg, e.id), store.unit(e.id)) } }.frame(width: day && !(d && l.done[i].sides != nil) ? 150 : 112, alignment: .leading)
                            if d, let s = l.done[i].sides { HStack(alignment: .firstTextBaseline, spacing: 4) { Text("左").font(.system(size: 13)).foregroundStyle(Color.mute); Text("\(s[0])").font(.num(26)); Text("右").font(.system(size: 13)).foregroundStyle(Color.mute).padding(.leading, 4); Text("\(s[1])").font(.num(26)) }.monospacedDigit().fixedSize() } else { unit("\(p.reps)", e.seconds ? "秒" : "次") }
                            Spacer(minLength: 4)
                            if let was {
                                let v = d ? Engine.versus(l.done[i], was) : nil
                                if let v { Image(systemName: v > 0 ? "arrow.up" : v < 0 ? "arrow.down" : "equal").font(.system(size: 12, weight: .black)).foregroundStyle(v > 0 ? Color.chalk : Color.mute).padding(.trailing, 6).accessibilityHidden(true) }
                                Text("上次 " + (was.kg > 0 && (abs(was.kg - p.kg) > 0.01 || v == 0 || !d) ? store.shown(was.kg, e.id) : "\(was.reps) \(e.seconds ? "秒" : "次")")).font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.6)
                            }
                            ZStack { Circle().fill(d ? Color.chalk : .clear).overlay { Circle().strokeBorder(Color.chalk.opacity(d ? 1 : 0.34), lineWidth: 1.6) }; if d { Image(systemName: "checkmark").font(.system(size: 12, weight: .black)).foregroundStyle(Color.ink) } }.frame(width: 26, height: 26).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 6 }.padding(.leading, 14)
                        }.foregroundStyle(d ? Color.chalk : Color.soft.opacity(0.75)).frame(height: 46).contentShape(Rectangle())
                    }.buttonStyle(Press()).contextMenu { Button("改这一组", systemImage: "pencil") { withAnimation(.snappy) { pick = i } }; Button("照着再来一组", systemImage: "plus.square.on.square") { withAnimation(.snappy) { store.againSet(i) } }; if n > 1 { Button("删掉这一组", systemImage: "trash", role: .destructive) { wipe("删掉了第 \(i + 1) 组") { store.removeSet(i) } } } }
                    .accessibilityElement(children: .ignore).accessibilityLabel("第 \(i + 1) 组，\(p.kg == 0 ? "" : "\(store.shown(p.kg, e.id)) \(store.unit(e.id))，")\(p.reps) \(e.seconds ? "秒" : "次")\(d ? "，做完了" + (was.map { w in let v = Engine.versus(l.done[i], w); return v > 0 ? "，比上次多" : v < 0 ? "，比上次少" : "，和上次一样" } ?? "") : "")").accessibilityHint("点一下改这组").accessibilityAddTraits(.isButton)
                        .overlay(alignment: .trailing) { if d, store.active?.drop == nil { Button { untick(i) } label: { Color.clear.frame(width: 52, height: 46).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityLabel("取消第 \(i + 1) 组的勾") } }
                    }
                    if d, let ds = l.done[i].drops { Text("接着减到 " + ds.map { "\(Engine.num($0.kg)) 公斤 \($0.reps) 次" }.joined(separator: "，")).font(.system(size: 14)).foregroundStyle(Color.soft).frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 29).padding(.bottom, 9) }
                }
            }
            if let p = store.active?.drop { DropCard(p: p, e: e).padding(.horizontal, -8).padding(.vertical, 6).transition(.opacity) }
            if let h = store.harder(l) { Button { if let k = store.active?.index { store.undoable("换成了\(h.name)") { withAnimation(.snappy) { store.swap(k, h.id) } } } } label: { Label("上次很轻松，换更难的\(h.name)", systemImage: "arrow.up.forward").font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.chalk).frame(maxWidth: .infinity).frame(height: 46).knob(Capsule()) }.buttonStyle(Press()).padding(.top, 8) }
            if !l.full, store.active?.drop == nil { Button { sheet = .swap } label: { Label("器械被占了，换一个", systemImage: "arrow.triangle.2.circlepath").font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.soft).frame(maxWidth: .infinity).frame(height: 46).contentShape(Rectangle()) }.buttonStyle(Press()) }
            if l.full, pick == nil, store.active?.drop == nil { Button { store.edit { $0.session.items[$0.index].sets = $0.session.items[$0.index].done.count + 1 } } label: { Label("再加一组", systemImage: "plus").font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.soft).frame(maxWidth: .infinity).frame(height: 46).contentShape(Rectangle()) }.buttonStyle(Press()) }
        }
    }
    private func after(_ l: ExLog, _ all: [SetPlan]) -> String {
        let more: [String] = all.dropFirst(l.warmDone + 1).map { "\(store.shown($0.kg, l.ex)) \(store.unit(l.ex)) \($0.reps) 次" }
        return more.isEmpty ? "热完就上正式的 \(store.shown(l.kg, l.ex)) \(store.unit(l.ex))。热身不算成绩。" : "接着 " + more.joined(separator: "，")
    }
    // 热身：现在这组放大，后面的写成一行；做完收成一条
    @ViewBuilder private func warm(_ l: ExLog, _ e: Exercise) -> some View {
        if let w = l.warmNow, let all = l.warm {
            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .firstTextBaseline) { Text("热身第 \(l.warmDone + 1) 组").font(.system(size: 15, weight: .bold)); Text("一共 \(all.count) 组").font(.system(size: 14)).foregroundStyle(Color.mute); Spacer(minLength: 8); Text(tip(w.kg, e)).font(.system(size: 14)).foregroundStyle(Color.soft).lineLimit(2).multilineTextAlignment(.trailing).minimumScaleFactor(0.8) }
                HStack(alignment: .firstTextBaseline, spacing: 18) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) { Text(store.shown(w.kg, e.id)).font(.num(42)).monospacedDigit(); Text(store.unit(e.id)).font(.system(size: 13)).foregroundStyle(Color.soft) }
                    HStack(alignment: .firstTextBaseline, spacing: 4) { Text("\(w.reps)").font(.num(42)).monospacedDigit(); Text("次").font(.system(size: 13)).foregroundStyle(Color.soft) }
                    Spacer(minLength: 4)
                    Button { Feel.tick(store.data.settings); store.undoable("跳过热身了") { withAnimation(.snappy) { store.skipWarm() } } } label: { Text("跳过热身").font(.system(size: 15, weight: .semibold)).padding(.horizontal, 14).frame(height: 40).knob(Capsule()) }.buttonStyle(Press())
                }.lineLimit(1)
                Text(after(l, all)).font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.75)
            }.padding(.horizontal, 12).padding(.top, 11).padding(.bottom, 12).raised(RoundedRectangle(cornerRadius: 20)).padding(.horizontal, -8).padding(.vertical, 5).transition(.opacity)
        } else {
            Button { store.undoable("退回一组热身") { withAnimation(.snappy) { store.unwarm() } } } label: {
                HStack { Text("热身 \(l.warmDone) 组").font(.system(size: 15)).foregroundStyle(Color.mute); Spacer(); Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(Color.mute).frame(width: 26) }.frame(height: 34).contentShape(Rectangle()).accessibilityElement(children: .ignore).accessibilityLabel("热身做完了，\(l.warmDone) 组")
            }.buttonStyle(.plain).disabled(!l.done.isEmpty)
        }
    }
    private func unit(_ v: String, _ u: String) -> some View { HStack(alignment: .firstTextBaseline, spacing: 4) { Text(v).font(.num(26)).monospacedDigit(); Text(u).font(.system(size: 13)).foregroundStyle(Color.mute) }.fixedSize() }
    // 展开的那一组
    private func editor(_ i: Int, _ p: SetPlan, _ d: Bool, _ e: Exercise, _ now: ExLog) -> some View {   // now 要传进来：收工的那一下 store.active 已经空了，这里还会再算一遍
        let r = e.seconds ? 5 : 1, body = e.gear == .body, two = e.perSide && !e.seconds, s = d && now.done.indices.contains(i) ? now.done[i].sides ?? [p.reps, p.reps] : [p.reps, store.active?.right ?? p.reps]
        return VStack(alignment: .leading, spacing: 8) {
            HStack { Text(pick == nil ? "第 \(i + 1) 组" : d ? "改第 \(i + 1) 组，做完的" : "改第 \(i + 1) 组").font(.system(size: 15, weight: .bold)); Spacer(minLength: 8); Text(tip(p.kg, e)).font(.system(size: 14)).foregroundStyle(Color.soft).lineLimit(2).multilineTextAlignment(.trailing).minimumScaleFactor(0.8)
                // 勾：没做的点一下记好，做完的点一下取消
                if d || i == now.done.count { Button { if d { untick(i) } else { pick = nil; log() } } label: { ZStack { Circle().fill(d ? Color.chalk : .clear).overlay { Circle().strokeBorder(Color.chalk.opacity(d ? 1 : 0.5), lineWidth: 1.6) }; Image(systemName: "checkmark").font(.system(size: 12, weight: .black)).foregroundStyle(d ? Color.ink : Color.chalk.opacity(0.5)) }.frame(width: 26, height: 26).padding(.leading, 8).contentShape(Rectangle().inset(by: -9)) }.buttonStyle(.plain).disabled(calm).accessibilityLabel(d ? "取消第 \(i + 1) 组的勾" : "勾上第 \(i + 1) 组") } }
            HStack(spacing: 12) {
                if !body || e.step > 0 {
                    stepper(p.kg == 0 && body ? "不挂" : store.shown(p.kg, e.id), p.kg == 0 && body ? "" : store.unit(e.id), "少一点", "多一点", tap: { typed = ""; typing = true }, minus: { change(i) { $0.kg = store.nudge($0.kg, e, up: false) } }, plus: { change(i) { $0.kg = store.nudge($0.kg, e, up: true) } })
                }
                if !two { stepper("\(p.reps)", e.seconds ? "秒" : "次", "次数少一点", "次数多一点", tap: nil, minus: { change(i) { $0.reps = max(1, $0.reps - r) } }, plus: { change(i) { $0.reps = min(600, $0.reps + r) } }).frame(width: !body || e.step > 0 ? 152 : nil) }
            }
            if two, d || i == now.done.count {
                HStack(spacing: 10) {
                    side("左", s[0], minus: { left(i, d, s, -1) }, plus: { left(i, d, s, 1) }); side("右", s[1], minus: { right(i, d, s, -1) }, plus: { right(i, d, s, 1) })
                }
                if let w = store.weak(e.id) { Text("最近\(w.side == 0 ? "左" : "右")边平均少做 \(Engine.num((w.gap * 10).rounded() / 10)) 次，先做\(w.side == 0 ? "左" : "右")边，另一边不要多做").font(.system(size: 14)).foregroundStyle(Color.soft).fixedSize(horizontal: false, vertical: true) }
            } else if two { stepper("\(p.reps)", "次", "次数少一点", "次数多一点", tap: nil, minus: { change(i) { $0.reps = max(1, $0.reps - 1) } }, plus: { change(i) { $0.reps = min(600, $0.reps + 1) } }) }
            if pick != nil {
                HStack(spacing: 10) {
                    small("照着再来一组", "plus.square.on.square") { withAnimation(.snappy) { pick = nil; store.againSet(i) } }
                    if max(now.sets, now.done.count) > 1 { small("删掉这一组", "trash") { wipe("删掉了第 \(i + 1) 组") { store.removeSet(i) } } }
                }.padding(.top, 2)
            }
        }.padding(.horizontal, 12).padding(.top, 11).padding(.bottom, 13).raised(RoundedRectangle(cornerRadius: 20))
    }
    // 白天：名字竖着站在左边，人在右边，下面一行小字
    private func dayTitle(_ a: Active, _ l: ExLog, _ e: Exercise) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            DayName(name: e.name).accessibilityElement(children: .ignore).accessibilityLabel("第 \(a.index + 1) 个动作，\(e.name)")
            Spacer(minLength: 0)
            HStack(alignment: .center, spacing: 2) {
                if let o = a.over, a.drop == nil, counting(l) == nil, store.clock().timeIntervalSince(o) < 1800 { OverClock(from: o) }
                else { Text(a.drop != nil ? "一口气接着做，不歇" : subLine(a, l, e)).font(.system(size: 14)).foregroundStyle(Color.soft).lineLimit(2).minimumScaleFactor(0.8) }
                Spacer(minLength: 6)
                Menu { ForEach([30, 45, 60, 90, 120, 150, 180, 240], id: \.self) { s in Button { store.edit { $0.session.items[$0.index].rest = s } } label: { if l.rest == s { Label(long(s), systemImage: "checkmark") } else { Text(long(s)) } } } } label: {
                    HStack(spacing: 4) { Text("歇 \(long(l.rest))"); Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold)) }.font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.chalk).fixedSize().frame(height: 44).contentShape(Rectangle())
                }.accessibilityLabel("每组歇 \(long(l.rest))，点一下改")
                Button { sheet = .tip } label: { Image(systemName: "questionmark.circle").font(.system(size: 18, weight: .medium)).frame(width: 38, height: 44).contentShape(Rectangle()) }.accessibilityLabel("这个动作怎么做")
                Menu { moveMenu(a, a.index, e) } label: { Image(systemName: "ellipsis").font(.system(size: 18, weight: .bold)).frame(width: 34, height: 44).contentShape(Rectangle()) }.accessibilityLabel("这个动作的更多做法")
            }.foregroundStyle(Color.chalk).padding(.trailing, -6)
        }
    }
    private func dayClock(_ a: Active, _ l: ExLog, _ e: Exercise) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(l.full ? "\(e.name)做完了" : a.restAfter == 0 ? "热身第 \(l.warmDone) 组好了，歇一会儿" : "第 \(a.restAfter) 组记好了，歇一会儿").font(.system(size: 18, weight: .bold))
            Spacer(minLength: 0)
            TimelineView(.periodic(from: .now, by: 0.2)) { _ in
                let left = max(0, (a.restUntil ?? store.clock()).timeIntervalSince(a.pausedAt ?? store.clock())), s = Int(left.rounded(.up))
                VStack(alignment: .leading, spacing: 12) {
                    Menu { ForEach([30, 60, 90, 120, 150, 180, 240, 300], id: \.self) { k in Button("歇 \(long(k))") { withAnimation(.snappy) { store.rest(for: Double(k)) } } } } label: { Text(String(format: "%d:%02d", s / 60, s % 60)).font(.num(196)).monospacedDigit().kerning(-3).lineLimit(1).minimumScaleFactor(0.4).frame(maxWidth: .infinity, alignment: .leading).frame(height: 142).foregroundStyle(Color.chalk).contentShape(Rectangle()) }.accessibilityLabel("还剩 \(s) 秒").accessibilityHint("点一下直接选歇多久")
                    GeometryReader { g in Rectangle().fill(Color.veil(0.16)).overlay(alignment: .leading) { Rectangle().fill(Color.chalk).frame(width: g.size.width * min(1, left / max(1, a.restTotal))) } }.frame(height: 5)
                }
            }
            HStack(spacing: 8) {
                Text(l.full || l.warmNow != nil ? nextLine : subLine(a, l, e)).font(.system(size: 15)).foregroundStyle(Color.soft).lineLimit(2); Spacer(minLength: 6)
                skip("−15", "少歇 15 秒", -15); skip("+15", "多歇 15 秒", 15)
            }.padding(.top, 10)
        }
    }
    // 白天：正在做的这组放得很大，上面压一条粗线，不用框
    private func dayEditor(_ i: Int, _ p: SetPlan, _ d: Bool, _ e: Exercise, _ now: ExLog) -> some View {
        let r = e.seconds ? 5 : 1, body = e.gear == .body, two = e.perSide && !e.seconds, load = !body || e.step > 0, s = d && now.done.indices.contains(i) ? now.done[i].sides ?? [p.reps, p.reps] : [p.reps, store.active?.right ?? p.reps]
        let split = two && (d || i == now.done.count)
        return VStack(alignment: .leading, spacing: 0) {
            Rectangle().fill(Color.chalk).frame(height: 3)
            HStack(alignment: .top, spacing: 0) {
                Text("\(i + 1)").font(.num(26)).frame(width: 29, alignment: .leading).padding(.top, 12).accessibilityLabel(pick == nil ? "第 \(i + 1) 组" : "改第 \(i + 1) 组")
                if load { huge(p.kg == 0 && body ? "不挂" : store.shown(p.kg, e.id), p.kg == 0 && body ? "" : store.unit(e.id), "少一点", "多一点", tap: { typed = ""; typing = true }, minus: { change(i) { $0.kg = store.nudge($0.kg, e, up: false) } }, plus: { change(i) { $0.kg = store.nudge($0.kg, e, up: true) } }).frame(width: split ? nil : 150, alignment: .leading) }
                if !split { huge("\(p.reps)", e.seconds ? "秒" : "次", "次数少一点", "次数多一点", tap: nil, minus: { change(i) { $0.reps = max(1, $0.reps - r) } }, plus: { change(i) { $0.reps = min(600, $0.reps + r) } }).frame(width: load ? 132 : nil, alignment: .leading) }
                Spacer(minLength: 0)
                if d || i == now.done.count { Button { if d { untick(i) } else { pick = nil; log() } } label: { ZStack { Circle().fill(d ? Color.chalk : .clear).overlay { Circle().strokeBorder(Color.chalk.opacity(d ? 1 : 0.6), lineWidth: 1.8) }; Image(systemName: "checkmark").font(.system(size: 13, weight: .black)).foregroundStyle(d ? Color.ink : Color.chalk.opacity(0.6)) }.frame(width: 28, height: 28).contentShape(Rectangle().inset(by: -10)) }.buttonStyle(.plain).disabled(calm).padding(.top, 14).accessibilityLabel(d ? "取消第 \(i + 1) 组的勾" : "勾上第 \(i + 1) 组") }
            }
            if split {
                HStack(spacing: 14) { side("左", s[0], minus: { left(i, d, s, -1) }, plus: { left(i, d, s, 1) }); side("右", s[1], minus: { right(i, d, s, -1) }, plus: { right(i, d, s, 1) }) }.padding(.bottom, 10)
                if let w = store.weak(e.id) { Text("最近\(w.side == 0 ? "左" : "右")边平均少做 \(Engine.num((w.gap * 10).rounded() / 10)) 次，先做\(w.side == 0 ? "左" : "右")边，另一边不要多做").font(.system(size: 14)).foregroundStyle(Color.soft).fixedSize(horizontal: false, vertical: true).padding(.bottom, 8) }
            }
            Text(tip(p.kg, e)).font(.system(size: 14)).foregroundStyle(Color.mute).padding(.leading, 29).padding(.bottom, 12)
            if pick != nil {
                HStack(spacing: 10) {
                    small("照着再来一组", "plus.square.on.square") { withAnimation(.snappy) { pick = nil; store.againSet(i) } }
                    if max(now.sets, now.done.count) > 1 { small("删掉这一组", "trash") { wipe("删掉了第 \(i + 1) 组") { store.removeSet(i) } } }
                }.padding(.bottom, 12)
            }
            Hair()
        }
    }
    private func huge(_ v: String, _ u: String, _ less: String, _ more: String, tap: (() -> Void)?, minus: @escaping () -> Void, plus: @escaping () -> Void) -> some View {
        func b(_ i: String, _ l: String, _ f: @escaping () -> Void) -> some View { Button(action: f) { Image(systemName: i).font(.system(size: 22, weight: .medium)).frame(width: 40, height: 38).contentShape(Rectangle()) }.buttonStyle(Press()).buttonRepeatBehavior(.enabled).accessibilityLabel(l) }
        return HStack(alignment: .bottom, spacing: 3) {
            Text(v).font(v == "不挂" ? .hei(46) : .num(v.count > 4 ? 78 : v.count > 3 ? 92 : 104)).monospacedDigit().contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.45).frame(height: 92).contentShape(Rectangle()).onTapGesture { tap?() }
                .accessibilityElement(children: .ignore).accessibilityLabel("\(v) \(u)").accessibilityHint(tap == nil ? "" : "点一下直接输入").accessibilityAddTraits(tap == nil ? [] : .isButton)
            VStack(alignment: .leading, spacing: 0) { b("plus", more, plus); b("minus", less, minus); Text(u.isEmpty ? " " : u).font(.system(size: 14)).padding(.leading, 6).padding(.bottom, 9).fixedSize() }
        }.padding(.top, 6)
    }
    // 左右分开：先改左边，右边跟着；单独改右边就分开记
    private func left(_ i: Int, _ d: Bool, _ s: [Int], _ k: Int) { Feel.tick(store.data.settings); withAnimation(.snappy) { if d { store.setSide(i, 0, s[0] + k) } else { let r = store.active?.right; store.setPlan(i) { $0.reps = max(1, $0.reps + k) }; if let r { store.setRight(r) } } } }
    private func right(_ i: Int, _ d: Bool, _ s: [Int], _ k: Int) { Feel.tick(store.data.settings); withAnimation(.snappy) { if d { store.setSide(i, 1, s[1] + k) } else { let n = s[1] + k; store.setRight(n == s[0] ? nil : n) } } }
    private func side(_ t: String, _ n: Int, minus: @escaping () -> Void, plus: @escaping () -> Void) -> some View {
        HStack(spacing: 2) { step("minus", "\(t)边少一次", minus); Spacer(minLength: 0); HStack(alignment: .firstTextBaseline, spacing: 4) { Text(t).font(.system(size: 14, weight: .bold)).foregroundStyle(Color.soft); Text("\(n)").font(.num(34)).monospacedDigit().contentTransition(.numericText()) }.lineLimit(1).fixedSize().accessibilityElement(children: .ignore).accessibilityLabel("\(t)边 \(n) 次"); Spacer(minLength: 0); step("plus", "\(t)边多一次", plus) }.frame(maxWidth: .infinity)
    }
    private func small(_ t: String, _ i: String, _ f: @escaping () -> Void) -> some View { Button { Feel.tick(store.data.settings); f() } label: { Label(t, systemImage: i).font(.system(size: 14, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 40).knob(Capsule()) }.buttonStyle(Press()) }
    private func stepper(_ v: String, _ u: String, _ less: String, _ more: String, tap: (() -> Void)?, minus: @escaping () -> Void, plus: @escaping () -> Void) -> some View {
        HStack(spacing: 2) {
            step("minus", less, minus); Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 3) { Text(v).font(.num(42)).monospacedDigit().contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.55); if !u.isEmpty { Text(u).font(.system(size: 13)).foregroundStyle(Color.soft).fixedSize() } }.frame(height: 46).contentShape(Rectangle()).onTapGesture { tap?() }
                .accessibilityElement(children: .ignore).accessibilityLabel("\(v) \(u)").accessibilityHint(tap == nil ? "" : "点一下直接输入").accessibilityAddTraits(tap == nil ? [] : .isButton)
            Spacer(minLength: 0); step("plus", more, plus)
        }.frame(maxWidth: .infinity)
    }
    private func step(_ i: String, _ l: String, _ f: @escaping () -> Void) -> some View { Button(action: f) { Image(systemName: i).font(.system(size: 17, weight: .bold)).frame(width: 44, height: 44).knob(Circle()) }.buttonStyle(Press()).buttonRepeatBehavior(.enabled).accessibilityLabel(l) }
    private func tip(_ kg: Double, _ e: Exercise) -> String {
        if store.pound(e.id), kg > 0 { return "合 \(Engine.num((kg * 10).rounded() / 10)) 公斤" }
        return switch e.gear {
        case .barbell: plateText(kg, Engine.plates(kg, bar: store.data.settings.bar, stock: store.here))
        case .dumbbell: e.id == "sumo" || e.id == "overhead" ? "两手一起拿一个" : e.perSide ? "每只的重量，换边再做" : "每只的重量"
        case .machine: Catalog.smith.contains(e.id) ? "两边的片加起来挂这么多，杠不算" : Catalog.plated.contains(e.id) ? "两边的片加起来挂这么多" : "插销插到这个重量"
        case .cable: ["cablehigh", "cablemid", "cablelow", "cablerear"].contains(e.id) ? "每一边都插到这个重量" : "插销插到这个重量"
        case .body: Catalog.helped.contains(e.id) ? "能做 12 次，就少放一片" : e.seconds ? "撑住，腰一塌就停" : "用自己的体重"
        }
    }
    private func change(_ i: Int, _ f: @escaping (inout SetPlan) -> Void) { Feel.tick(store.data.settings); withAnimation(.spring(duration: 0.32, bounce: 0.28)) { store.setPlan(i, f) } }
    private func bottom(_ a: Active, _ l: ExLog, _ e: Exercise, _ rest: Bool) -> some View {
        HStack(spacing: 9) {
            if counting(l) != nil { MusicButton(size: 60); GlassButton(icon: "plus", label: "加动作", size: 60) { sheet = .add }; Text("放下就记好，不用点").font(.system(size: 17, weight: .bold)).foregroundStyle(Color.chalk).frame(maxWidth: .infinity).frame(height: 62).knob(Capsule()) }
            else if pick != nil { main("改好了") { withAnimation(.snappy) { pick = nil } } }
            else {
                if !day { tools(a) }
                if a.drop != nil { main("这一段做完了") { Feel.tap(store.data.settings); withAnimation(.snappy) { store.logDrop() }; if let a = store.active, a.loose != true, a.drop == nil, a.session.items.allSatisfy(\.full) { end() } } }
                else if rest { main("不歇了") { Feel.tap(store.data.settings); store.undoable("不歇了") { withAnimation(.snappy) { store.afterRest() } } }.glide("train", .button, "不歇了", keep: false) }
                else if l.full { if let n = store.nextIndex { main("去做下一个") { withAnimation(.snappy) { store.go(n) } } } else { main("练完了") { end() } } }
                else { main(l.warmNow != nil ? "热身第 \(l.warmDone + 1) 组做完了" : "第 \(l.done.count + 1) 组做完了") { log() }.disabled(calm).glide("train", .button, l.warmNow != nil ? "热身第 \(l.warmDone + 1) 组做完了" : "第 \(l.done.count + 1) 组做完了", keep: false) }
                if day { tools(a) }
            }
        }
    }
    @ViewBuilder private func tools(_ a: Active) -> some View {
        let n: CGFloat = day ? 48 : 60
        MusicButton(size: n)
        if a.drop != nil { GlassButton(icon: "xmark", label: "不减了", size: n) { store.undoable("不减了") { withAnimation(.snappy) { store.noDrop() } } } } else { GlassButton(icon: "plus", label: "加动作", size: n) { sheet = .add } }
    }
    // 主要的那个按钮：黑的那套是白色长条；白天那套整条黑底就是它
    @ViewBuilder private func main(_ t: String, _ f: @escaping () -> Void) -> some View {
        if day { Button(action: f) { Text(t).font(.system(size: 22, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(Color.chalk).frame(maxWidth: .infinity, alignment: .leading).frame(height: 62).contentShape(Rectangle()) }.buttonStyle(Press()) }
        else { BigButton(title: t, height: 62, action: f) }
    }
    private func log() {
        Feel.tap(store.data.settings)
        RestNotice.ask()
        let i = store.active?.index
        if let a = store.active, a.session.items.indices.contains(a.index), a.session.items[a.index].warmNow != nil { store.undoable("热身第 \(a.session.items[a.index].warmDone + 1) 组记好了") { withAnimation(.snappy) { _ = store.logSet() } } }
        else { withAnimation(.snappy) { _ = store.logSet() } }
        guard let a = store.active else { return }
        if a.drop != nil { tell("减重量，接着做"); return }
        if a.session.items.allSatisfy(\.full) { end(); return }
        if a.index != i, a.restUntil == nil, let e = store.ex(a.session.items[a.index].ex) { tell("接着做\(e.name)") }       // 超级组
    }
    private func plateText(_ kg: Double, _ p: (side: [Plate], left: Double)) -> String {
        let bar = store.data.settings.bar
        if kg < bar { return "比 \(Engine.num(bar)) 公斤的杆还轻，换短杆" }
        let t = p.side.isEmpty ? "只用空杆，\(Engine.num(bar)) 公斤" : "杆 \(Engine.num(bar))，每边放 " + p.side.map { Engine.num($0.kg) }.joined(separator: " + ")
        return p.left > 0 ? t + "，还差 \(Engine.num(p.left))" : t
    }

    // 歇着：大倒计时，下面照样能改下一组
    private func clock(_ a: Active, _ l: ExLog, _ e: Exercise) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(l.full ? "\(e.name)做完了" : a.restAfter == 0 ? "热身第 \(l.warmDone) 组好了，歇一会儿" : "第 \(a.restAfter) 组记好了，歇一会儿").font(.system(size: 17, weight: .bold))
            TimelineView(.periodic(from: .now, by: 0.2)) { _ in
                let left = max(0, (a.restUntil ?? store.clock()).timeIntervalSince(a.pausedAt ?? store.clock())), s = Int(left.rounded(.up))
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .center, spacing: 8) {
                        Menu { ForEach([30, 60, 90, 120, 150, 180, 240, 300], id: \.self) { k in Button("歇 \(long(k))") { withAnimation(.snappy) { store.rest(for: Double(k)) } } } } label: { Text(String(format: "%d:%02d", s / 60, s % 60)).font(.num(116)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5).frame(height: 104).foregroundStyle(Color.chalk).contentShape(Rectangle()) }.accessibilityLabel("还剩 \(s) 秒").accessibilityHint("点一下直接选歇多久")
                        Spacer(minLength: 2); skip("−15", "少歇 15 秒", -15); skip("+15", "多歇 15 秒", 15)
                    }
                    GeometryReader { g in Capsule().fill(Color.veil(0.18)).overlay(alignment: .leading) { Capsule().fill(Color.chalk).frame(width: g.size.width * min(1, left / max(1, a.restTotal))) } }.frame(height: 4)
                }
            }
            Text(l.full || l.warmNow != nil ? nextLine : subLine(a, l, e)).font(.system(size: 15)).foregroundStyle(Color.soft).lineLimit(2).padding(.top, 9)
        }.shadow(color: .black.opacity(0.5), radius: 8)
    }
    // 悬在底下的那条倒计时：往下翻看别的动作时也看得到
    private func restBar(_ a: Active, _ e: Exercise) -> some View {
        HStack(spacing: 8) {
            Menu { ForEach([30, 60, 90, 120, 150, 180, 240, 300], id: \.self) { k in Button("歇 \(long(k))") { withAnimation(.snappy) { store.rest(for: Double(k)) } } } } label: {
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 4) { Text("组间休息").font(.system(size: 13, weight: .semibold)); Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold)) }.foregroundStyle(Color.soft)
                    Text(e.name).font(.system(size: 16, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
                }.foregroundStyle(Color.chalk).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }
            TimelineView(.periodic(from: .now, by: 0.2)) { _ in
                let s = Int(max(0, (a.restUntil ?? store.clock()).timeIntervalSince(a.pausedAt ?? store.clock())).rounded(.up))
                Text(String(format: "%d:%02d", s / 60, s % 60)).font(.num(32)).monospacedDigit().accessibilityLabel("底部倒计时还有 \(s) 秒")
            }
            small15("−15", "底部减 15 秒", -15); small15("+15", "底部加 15 秒", 15)
        }.padding(.leading, 20).padding(.trailing, 7).frame(height: 60).glass(Capsule())
    }
    private func small15(_ t: String, _ l: String, _ s: Double) -> some View {
        Button { Feel.tick(store.data.settings); withAnimation(.snappy) { store.moreRest(s) } } label: { Text(t).font(.num(20)).frame(width: 50, height: 46).contentShape(Rectangle()) }.buttonStyle(Press()).accessibilityLabel(l)
    }
    private func skip(_ t: String, _ l: String, _ s: Double) -> some View {
        Button { Feel.tick(store.data.settings); withAnimation(.snappy) { store.moreRest(s) } } label: { Text(t).font(.num(22)).frame(width: 56, height: 50).glass(Capsule()) }.buttonStyle(Press()).accessibilityLabel(l)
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
// 歇过头了多久：到点接着往上数
struct OverClock: View {
    var from: Date
    @Environment(Store.self) private var store
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let s = Int(store.clock().timeIntervalSince(from))
            if s >= 5, s < 1800 { Text("多歇了 \(clockText(Double(s)))").font(.system(size: 14, weight: .bold)).monospacedDigit().foregroundStyle(s >= 60 ? Color.tired : Color.soft).lineLimit(1).fixedSize() }
        }
    }
}
// 减重量接着做的那一段
struct DropCard: View {
    var p: SetPlan, e: Exercise
    @Environment(Store.self) private var store
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack { Text("减重量，接着做").font(.system(size: 15, weight: .bold)); Spacer(minLength: 8); Text(e.gear == .barbell ? "拆两片就行" : e.gear == .cable || (e.gear == .machine && !Catalog.plated.contains(e.id)) ? "插销往上挪" : Catalog.plated.contains(e.id) ? "拆一片" : "换轻一点的").font(.system(size: 14)).foregroundStyle(Color.soft) }
            HStack(spacing: 12) {
                part(store.shown(p.kg, e.id), store.unit(e.id), "重量") { up in store.editDrop { $0.kg = store.nudge($0.kg, e, up: up) } }
                part("\(p.reps)", "次", "次数") { up in store.editDrop { $0.reps += up ? 1 : -1 } }.frame(width: 152)
            }
        }.padding(.horizontal, 12).padding(.top, 11).padding(.bottom, 13).raised(RoundedRectangle(cornerRadius: 20))
    }
    private func part(_ v: String, _ u: String, _ l: String, _ f: @escaping (Bool) -> Void) -> some View {
        HStack(spacing: 2) {
            RoundButton(icon: "minus", label: "\(l)少一点", w: 44, h: 44) { Feel.tick(store.data.settings); withAnimation(.snappy) { f(false) } }; Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 3) { Text(v).font(.num(42)).monospacedDigit().contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.55); Text(u).font(.system(size: 13)).foregroundStyle(Color.soft).fixedSize() }.accessibilityElement(children: .combine)
            Spacer(minLength: 0); RoundButton(icon: "plus", label: "\(l)多一点", w: 44, h: 44) { Feel.tick(store.data.settings); withAnimation(.snappy) { f(true) } }
        }.frame(maxWidth: .infinity)
    }
}
// 倒数：三片真的杠铃片，红 25、蓝 20、黄 15。点一下就跳过
struct CountDown: View {
    var n: Int
    var done: () -> Void
    @Environment(Store.self) private var store
    @State private var k: Int
    @State private var on = false
    @State private var over = false
    init(n: Int, done: @escaping () -> Void) { self.n = n; self.done = done; _k = State(initialValue: n) }
    var body: some View {
        ZStack {
            Color.ink.ignoresSafeArea()
            VStack(spacing: 34) {
                ZStack {
                    if ThingGPU.shared != nil { Thing(kind: .plate(max(1, min(3, k)))) } else { Image("plate-\(max(1, min(3, k)))").resizable() }
                    Text("\(max(1, k))").font(.num(190)).foregroundStyle(Color.white).shadow(color: .black.opacity(0.75), radius: 16)
                }.frame(width: 310, height: 310).scaleEffect(on ? 1 : 1.35).opacity(on ? 1 : 0).id(k)
                Text("点一下直接开始").font(.system(size: 16)).foregroundStyle(Color.mute)
            }
        }
        .contentShape(Rectangle()).onTapGesture { finish() }.turns(free: true)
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
            TextField("比如：座椅调到第 4 格，握宽一点", text: $old, axis: .vertical).font(.system(size: 18)).lineLimit(2...4).padding(16).sunk(RoundedRectangle(cornerRadius: 16)).focused($on)
            Text(last.map { "上次写的：\($0)" } ?? "下次练这个动作的时候会显示出来。").font(.system(size: 15)).foregroundStyle(Color.mute).lineSpacing(4)
            Spacer(minLength: 0)
            BigButton(title: "存下来", height: 56) { save(String(old.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))); dismiss() }
        }.padding(24).foregroundStyle(Color.chalk).presentationDetents([.height(330)]).presentationBackground(Color.sheet).presentationDragIndicator(.visible).onAppear { on = true }
    }
}

// 动作的大照片：站着的放大一点，躺着趴着的放宽一点，头和脚都看得到
struct Pose: View {
    var e: Exercise, w: CGFloat, h: CGFloat, top: CGFloat
    static let flat: Set<String> = ["bench", "closebench", "dbbench", "fly", "hipthrust", "bridge", "crunch", "plank", "sideplank", "superman", "climber", "pushup", "narrowpush", "liftleg", "bulgarian", "pronepull", "pronet", "pike", "invrow", "legpress", "hipthrustm", "pronecurl", "smithbench", "backext"]
    var body: some View {
        let mine = Catalog.map[e.id] == nil, room = h - top + 18, iw = mine ? max(w, room * 1.5) : min(w * (Self.flat.contains(e.id) ? 1.16 : 1.5), room * 1.5), ih = iw / 1.5
        ZStack(alignment: .top) {
            Color(hex: 0x07080A)
            if mine { Pic(exPhoto(e), live: true).scaledToFill().frame(width: w, height: h).clipped() }
            else { Pic(exPhoto(e), live: true).frame(width: iw, height: ih).mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.12), .init(color: .black, location: 0.86), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom)).offset(y: top - 6 + max(0, (room - ih) * 0.3)) }
            LinearGradient(stops: [stop(0.45, 0), stop(0, 0.2), stop(0, 0.56), stop(0.86, 0.84), stop(1, 1)], startPoint: .top, endPoint: .bottom)
        }.frame(width: w, height: h).clipped().accessibilityHidden(true)
    }
}

// 白天那套的上半页：浅灰的棚，人站在里面，杠铃片是这个重量真的会用的颜色
struct DayHero<V: View>: View {
    var e: Exercise, kg: Double, w: CGFloat, h: CGFloat, top: CGFloat, rest: Bool
    var tap: () -> Void
    @ViewBuilder var over: V
    @Environment(Store.self) private var store
    @State private var stage: FigStage?
    static var rack: Set<String> { ["pullup", "chinup", "legraise", "pulldown", "closepull", "pushdown", "facepull", "cablerow", "legpress",
        "smithsquat", "pronecurl", "hipabd", "hipadd", "hipthrustm", "kickbackm", "standcalf", "cablekick", "cableabd", "pullthrough", "chestpress", "inclinepress", "pecdeck", "smithbench", "smithincline", "cablehigh", "cablemid", "cablelow", "assistdip", "assistpull", "isopulldown", "straightpull", "kneelpull", "machinerow", "cablerow1", "shoulderpress", "smithpress", "latraisem", "cablelat", "cablefront", "reversepec", "cablerear", "curlmachine", "cablecurl", "ropehammer", "ropepush", "onepush", "cableover", "dipmachine", "crunchm", "cablecrunch", "rotarym", "cabletwist", "pallof"] }      // 架子比人高，缩小一点
    static func tint(_ kg: Double) -> V3 { switch kg { case 25: V3(0.55, 0.012, 0.015); case 20: V3(0.012, 0.10, 0.42); case 15: V3(0.74, 0.40, 0.01); case 10: V3(0.008, 0.20, 0.065); case 5: V3(0.62, 0.62, 0.60); case 2.5: V3(0.24, 0.01, 0.012); default: V3(0.28, 0.29, 0.30) } }
    private var plate: V3? { guard e.gear == .barbell else { return nil }; return Engine.plates(kg, bar: store.data.settings.bar, stock: store.here).side.map(\.kg).max().map(Self.tint) }
    private var head: CGFloat { top + (DayName.tall(e.name) ? 50 : 102) }      // 人的头顶最多到这里，不碰上面的按钮和长名字
    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.ink
            if !rest {
                Group {
                    if let stage { FigView(stage: stage, fps: 30, high: (head + (h - 52 - head) * 0.52) / h, day: true, plate: plate, side: DayName.tall(e.name) ? 0.06 : 0) }
                    else if !FigStage.has(e.id) { Pic(exPhoto(e), live: true).scaledToFill().frame(width: w - 40, height: max(80, h - top - 170)).clipShape(RoundedRectangle(cornerRadius: 20)).padding(.leading, 20).padding(.top, top + 104) }
                }.contentShape(Rectangle()).onTapGesture(perform: tap).transition(.opacity)
            }
            over.padding(.horizontal, 20).padding(.top, top + (rest ? 64 : 58)).padding(.bottom, 4)
        }.frame(width: w, height: h).clipped().animation(.easeInOut(duration: 0.35), value: rest)
            .task(id: e.id) {
                guard FigStage.has(e.id) else { stage = nil; return }
                let s = FigStage(e.id, .page); s.zoom = Float((h - 52 - head) / h) * (Self.rack.contains(e.id) ? 1.02 : Pose.flat.contains(e.id) ? 1.4 : DayName.tall(e.name) ? 1.32 : 1.2); if e.id == "squat" || e.id == "frontsquat" { s.back = 18 }
                if !store.data.settings.alive { s.playing = false }; stage = s
            }
            .onChange(of: store.data.settings.alive) { _, on in stage?.playing = on; stage?.wake() }
    }
}
// 四个字以内的中文名竖着写，长的横着写
struct DayName: View {
    var name: String
    static func tall(_ n: String) -> Bool { n.count <= 4 && n.unicodeScalars.allSatisfy { $0.value > 0x2E80 } }
    var body: some View {
        if Self.tall(name) { VStack(spacing: 0) { ForEach(Array(name.enumerated()), id: \.offset) { _, c in let z: CGFloat = name.count <= 2 ? 66 : name.count == 3 ? 58 : 50; Text(String(c)).font(.hei(z)).fixedSize().frame(width: z, height: z * 1.02) } }.fixedSize() }
        else { Text(name).font(.hei(38)).kerning(-0.5).lineLimit(1).minimumScaleFactor(0.5).frame(height: 42) }
    }
}

// 训练中的大图：3D 人一直在做这个动作；自己加的动作还是照片
struct MoveHero: View {
    var e: Exercise, w: CGFloat, h: CGFloat, top: CGFloat
    @Environment(Store.self) private var store
    @State private var stage: FigStage
    init(e: Exercise, w: CGFloat, h: CGFloat, top: CGFloat) { self.e = e; self.w = w; self.h = h; self.top = top; _stage = State(initialValue: FigStage(e.id, .page)) }
    var body: some View {
        if FigStage.has(e.id) {
            ZStack {
                FigView(stage: stage, fps: 30, high: min(0.62, (top + 20 + (h - top - 100) * 0.5) / h))
                LinearGradient(stops: [stop(0.7, 0), stop(0.45, 0.2), stop(0, 0.36), stop(0, 0.6), stop(0.8, 0.86), stop(1, 1)], startPoint: .top, endPoint: .bottom).allowsHitTesting(false)
            }.frame(width: w, height: h).clipped().onAppear { if !store.data.settings.alive { stage.playing = false } }.onChange(of: store.data.settings.alive) { _, on in stage.playing = on; stage.wake() }
        } else { Pose(e: e, w: w, h: h, top: top) }
    }
}
struct HowSheet: View {
    var e: Exercise
    @State private var teach = false
    @State private var feel = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HowList(e: e)
                if FeelGuide.map[e.id] != nil { BigButton(title: "找发力感，一步一步来", main: false, height: 58) { feel = true } }
                if FigStage.has(e.id) { Button { teach = true } label: { Label("看教程", systemImage: "play.fill").font(.system(size: 18, weight: .bold)).foregroundStyle(Color.ink).frame(maxWidth: .infinity).frame(height: 58).background(Color.chalk, in: Capsule()) }.buttonStyle(Press()) }
            }.padding(24).padding(.top, 8)
        }.fullScreenCover(isPresented: $teach) { FilmPage(e: e) }.fullScreenCover(isPresented: $feel) { FeelPage(e: e) }.foregroundStyle(Color.chalk).presentationDetents([.medium, .large]).presentationBackground(Color.sheet).presentationDragIndicator(.visible)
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
    var body: some View { if store.flow != nil, Flow.isLesson(s.template) { lesson } else { plain } }
    // 会变的课表：直接看下次怎么变。说了感觉，下次的数字马上跟着变
    private var lesson: some View {
        let pr = !s.records.isEmpty
        return GeometryReader { g in
            ScrollView {
                ZStack(alignment: .top) {
                    Pic(pr ? "record" : "done", live: true).scaledToFill().frame(width: g.size.width, height: 300).clipped().overlay(LinearGradient(stops: [stop(0.3, 0), stop(0, 0.26), stop(0.1, 0.46), stop(1, 0.96)], startPoint: .top, endPoint: .bottom)).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 0) {
                        Color.clear.frame(height: g.safeAreaInsets.top + (pr ? 40 : 62))
                        Text(pr ? "破纪录了" : "练完了").font(.hei(62)).kerning(-2).lineLimit(1).minimumScaleFactor(0.6)
                        Text("\(s.name)，\(s.setCount) 组，用了 \(s.minutes) 分钟" + (s.hr.map { "，平均心率 \(whole($0))" } ?? "")).font(.system(size: 16)).foregroundStyle(Color.soft).padding(.top, 6)
                        if let e = first, let l = s.items.first(where: { $0.ex == e.id }) { Text(e.name + (l.top > 0 ? "做到 \(Engine.num(l.top)) 公斤" : "做到一组 \(l.topReps) \(e.seconds ? "秒" : "次")") + (s.records.count > 1 ? "，还有 \(s.records.count - 1) 个动作也破了" : "")).font(.system(size: 16, weight: .bold)).padding(.top, 4) }
                        NextList(s: s).padding(.top, 18)
                        Text("这次感觉怎么样").font(.system(size: 16, weight: .bold)).padding(.top, 12)
                        Text("说了以后，下次的重量会跟着变").font(.system(size: 13)).foregroundStyle(Color.mute).padding(.top, 2).padding(.bottom, 9)
                        EffortPick(value: $effort).onChange(of: effort) { _, e in withAnimation(.snappy) { store.setEffort(s.id, e) } }
                        MealRow().padding(.top, 16)
                        tail; wrong
                        Button("再来一段有氧") { close(); nav.path.append(.cardio) }.font(.system(size: 16)).foregroundStyle(Color.mute).frame(maxWidth: .infinity).frame(height: 50).padding(.top, 6)
                    }.padding(.horizontal, 18)
                }
            }.scrollIndicators(.hidden).ignoresSafeArea(edges: .top)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { BigButton(title: "好了", action: close).padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 8).background(Color.ink.ignoresSafeArea()) }
        .foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea()).turns(330)
    }
    // 排好的有氧：练完直接接着做
    @ViewBuilder private var tail: some View {
        if let t = nav.before?.active?.tail, nav.before?.active?.session.id == s.id { Button { Feel.tap(store.data.settings); close(); Task { try? await Task.sleep(for: .seconds(0.6)); if store.data.cardio == nil { store.startCardio(nil, kind: t.kind, outdoors: t.out) }; nav.cardio = true } } label: { Label("接着做\(t.name)", systemImage: "figure.run").font(.system(size: 17, weight: .bold)).frame(maxWidth: .infinity).frame(height: 54).knob(Capsule()) }.buttonStyle(Press()).padding(.top, 10) }
    }
    @ViewBuilder private var wrong: some View {
        if let b = nav.before, b.active?.session.id == s.id { Button { Feel.tap(store.data.settings); withAnimation(.snappy) { store.unfinish(b); nav.before = nil; nav.finished = nil } } label: { Label("点错了，接着练", systemImage: "arrow.uturn.backward").font(.system(size: 16, weight: .semibold)).foregroundStyle(Color.chalk).frame(maxWidth: .infinity).frame(height: 46).contentShape(Rectangle()) }.buttonStyle(Press()) }
    }
    private var plain: some View {
        let pr = !s.records.isEmpty
        return ZStack(alignment: .bottomLeading) {
            Backdrop(name: pr ? "record" : "done", video: pr ? "clip08" : "clip07", loop: false, sound: store.data.settings.sound, stops: [stop(0.25, 0), stop(0, 0.14), stop(0, 0.34), stop(0.88, 0.52), stop(1, 0.66)])
            VStack(alignment: .leading, spacing: 0) {
                Text(pr ? "破纪录了" : "练完了").font(.hei(pr ? 72 : 84)).kerning(-2).lineLimit(1).minimumScaleFactor(0.6)
                if let e = first, let l = s.items.first(where: { $0.ex == e.id }) {
                    Text("\(e.name)" + (l.top > 0 ? "做到 \(Engine.num(l.top)) 公斤" : "做到一组 \(l.topReps) \(e.seconds ? "秒" : "次")") + (s.records.count > 1 ? "，还有 \(s.records.count - 1) 个动作也破了" : "")).font(.system(size: 18, weight: .bold)).padding(.top, 6)
                }
                Text("\(s.name)，\(s.setCount) 组，用了 \(s.minutes) 分钟" + (s.hr.map { "，平均心率 \(whole($0))" } ?? "")).font(.system(size: 17)).foregroundStyle(Color.soft).padding(.top, 6)
                Text(nextTime).font(.system(size: 17)).foregroundStyle(Color.soft).lineSpacing(4).padding(.top, 4)
                DriftRow(s: s).padding(.top, 14)
                MealRow().padding(.top, 10)
                Text("这次感觉怎么样").font(.system(size: 17, weight: .bold)).padding(.top, 18).padding(.bottom, 10)
                EffortPick(value: $effort).onChange(of: effort) { _, e in store.setEffort(s.id, e) }
                BigButton(title: "好了", height: 64, action: close).padding(.top, 20)
                tail; wrong
                Button("再来一段有氧") { close(); nav.path.append(.cardio) }.font(.system(size: 16)).foregroundStyle(Color.mute).frame(maxWidth: .infinity).frame(height: 44)
            }.padding(.horizontal, 24).padding(.bottom, 16)
        }.background(Color.ink.ignoresSafeArea()).turns()
    }
    private var nextTime: String {
        let up = s.items.compactMap { l -> String? in guard let e = store.ex(l.ex), let n = store.data.next[l.ex], n > l.top + 0.001 else { return nil }; return "\(e.name) \(Engine.num(n)) 公斤" }
        return up.isEmpty ? "下次还用这个重量，稳了再加" : "下次加重：" + up.prefix(3).joined(separator: "，")
    }
}

// 练完吃什么：饭票里排好的下一顿，点一下去饭票
struct MealRow: View {
    @Environment(Store.self) private var store
    var body: some View {
        if let m = store.meal {
            Button { Bridge.open() } label: {
                HStack(spacing: 12) {
                    Image(systemName: "fork.knife").font(.system(size: 17, weight: .semibold)).frame(width: 26)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("练完吃这个" + (m.yuan.map { "，大约 \(Engine.num($0.rounded())) 块" } ?? "")).font(.system(size: 14)).foregroundStyle(Color.mute)
                        Text(m.text).font(.system(size: 16, weight: .bold)).lineLimit(2).multilineTextAlignment(.leading)
                    }
                    Spacer(minLength: 0); Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(Color.mute)
                }.padding(.horizontal, 14).padding(.vertical, 11).grouped(RoundedRectangle(cornerRadius: 18)).contentShape(Rectangle())
            }.buttonStyle(Press()).accessibilityElement(children: .combine).accessibilityHint("去饭票")
        }
    }
}
// 随便练，还没做第一个动作
struct LooseWait: View {
    var a: Active
    var back: () -> Void
    @Environment(Store.self) private var store
    @State private var pick = false
    @State private var stage = FigStage("stand", .card)
    @State private var wrist = Wrist.shared
    private var auto: Bool { (wrist.installed && store.data.settings.hand && store.data.settings.know) || arg("loosewatch") }
    var body: some View {
        ZStack(alignment: .bottom) {
            Color.ink.ignoresSafeArea()
            VStack { FigView(stage: stage, fps: 30).frame(maxWidth: .infinity).frame(height: 520).mask(LinearGradient(stops: [stop0(0.0, 0), stop0(1, 0.12), stop0(1, 0.74), stop0(0, 1)], startPoint: .top, endPoint: .bottom)); Spacer(minLength: 0) }.ignoresSafeArea(edges: .top).allowsHitTesting(false).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(auto ? "拿起来就练" : "先做哪个").font(.hei(58)).kerning(-2).lineLimit(1).minimumScaleFactor(0.6)
                Text(auto ? "手表自己认是什么动作、做了几次。认不准会问你，认错了点一下就改。" : "选一个动作，做完一组点一下。换动作的时候点加号。").font(.system(size: 17)).foregroundStyle(Color.soft).lineSpacing(5).padding(.top, 6)
                BigButton(title: "选一个动作", main: !auto, height: 62) { pick = true }.padding(.top, 22)
                Button("不练了") { store.cancel(); back() }.font(.system(size: 16)).foregroundStyle(Color.mute).frame(maxWidth: .infinity).frame(height: 48)
            }.padding(.horizontal, 22).padding(.bottom, 6)
        }
        .overlay(alignment: .top) {
            HStack(spacing: 2) {
                Button(action: back) { Image(systemName: "chevron.down").font(.system(size: 20, weight: .semibold)).frame(width: 40, height: 44).contentShape(Rectangle()) }.accessibilityLabel("先回去，训练还留着")
                TimelineView(.periodic(from: .now, by: 1)) { _ in Text(clockText(a.elapsed(store.clock()))).font(.num(30)).monospacedDigit() }; Spacer()
            }.frame(height: 46).padding(.horizontal, 14).padding(.top, 2)
        }
        .sheet(isPresented: $pick) { PickSheet(one: true, title: "先做哪个") { xs in if let e = xs.first { withAnimation(.snappy) { store.addLoose(e.id) } } } }
        .onAppear { stage.playing = true }
    }
    private func stop0(_ o: Double, _ at: Double) -> Gradient.Stop { .init(color: .black.opacity(o), location: at) }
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

// 按住拖着换前后
struct OrderSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack { Text("换前后").font(.hei(30)); Spacer(); Button("好了") { dismiss() }.font(.system(size: 17, weight: .bold)).frame(width: 60, height: 44) }.padding(.horizontal, 24).padding(.top, 24)
            Text("按住右边的三条线拖").font(.system(size: 15)).foregroundStyle(Color.mute).padding(.horizontal, 24).padding(.bottom, 8)
            if let a = store.active {
                List {
                    ForEach(Array(a.session.items.enumerated()), id: \.element.id) { i, x in
                        HStack(spacing: 12) {
                            if let e = store.ex(x) { Fig(e: e, h: 56); Text(e.name).font(.system(size: 17, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7) }
                            Spacer(minLength: 0)
                            if i == a.index { Text("正在做").font(.system(size: 13)).foregroundStyle(Color.mute) } else if x.full { Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).foregroundStyle(Color.mute) }
                        }.listRowBackground(Color.clear).listRowSeparatorTint(.veil(0.12))
                    }.onMove { f, t in if let k = f.first { store.undoable("换了前后") { store.move(from: k, to: t) } } }
                }.listStyle(.plain).scrollContentBackground(.hidden).environment(\.editMode, .constant(.active))
            }
        }.foregroundStyle(Color.chalk).presentationDetents([.large]).presentationBackground(Color.sheet).presentationDragIndicator(.visible)
    }
}
