import SwiftUI

// 1.11 改以前的训练、补忘了记的：一组一组改，改完一起存
struct EditSession: View {
    var fresh: Bool                    // 补记的，还没存过
    @State var s: Session
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var pick: UUID?     // 展开的是哪一组
    @State private var add = false
    @State private var leave = false
    @State private var touched = false
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { if touched { leave = true } else { dismiss() } } label: { Text("取消").font(.system(size: 17)).foregroundStyle(Color.soft).frame(minWidth: 60, minHeight: 44, alignment: .leading) }
                Spacer(); Text(fresh ? "补记" : "改这次训练").font(.system(size: 17, weight: .bold)); Spacer()
                Color.clear.frame(width: 60, height: 44)
            }.padding(.horizontal, 20).padding(.top, 8)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text(s.name).font(.hei(40)).kerning(-1).lineLimit(1).minimumScaleFactor(0.6).padding(.top, 6)
                    HStack {
                        DatePicker("哪天", selection: Binding(get: { s.end }, set: move), in: ...store.clock(), displayedComponents: [.date, .hourAndMinute]).font(.system(size: 17)).environment(\.locale, Locale(identifier: "zh_CN"))
                    }.frame(height: 58)
                    Hair()
                    StepRow(title: "练了几分钟", value: "\(s.minutes)", minus: { long(-5) }, plus: { long(5) })
                    ForEach($s.items) { $l in if let e = store.ex(l.ex) { one($l, e) } }
                    Button { add = true } label: { Label("加一个动作", systemImage: "plus").font(.system(size: 16, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 52).background(Color.white.opacity(0.09), in: Capsule()) }.buttonStyle(Press()).padding(.top, 18)
                    Text(s.items.isEmpty ? "先加动作，再改每一组的重量和次数。" : fresh ? "重量先按那天以前练的填好了，不对的点一下改。" : "改完以后，破纪录和下次的重量会重新算。").font(.system(size: 14)).foregroundStyle(Color.mute).padding(.top, 14)
                }.padding(.horizontal, 20).padding(.bottom, 24)
            }.scrollIndicators(.hidden)
            BigButton(title: "存下来") { store.keep(s); dismiss() }.disabled(s.setCount == 0).opacity(s.setCount == 0 ? 0.4 : 1).padding(.horizontal, 20).padding(.vertical, 10)
        }.foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea()).interactiveDismissDisabled(touched)
            .sheet(isPresented: $add) { PickSheet { xs in for e in xs { let k = store.last(e.id)?.top ?? store.kg(e.id), n = e.seconds ? 30 : 10; change { $0.items.append(ExLog(ex: e.id, sets: 3, reps: n, rest: 60, kg: k, doing: n, done: (0..<3).map { _ in SetLog(kg: k, reps: n, at: s.end) })) } } } }
            .confirmationDialog("改的还没存，不要了吗？", isPresented: $leave, titleVisibility: .visible) { Button("不要了", role: .destructive) { dismiss() }; Button("接着改", role: .cancel) {} }
            .onAppear { if arg("editpick") { pick = s.items.first?.done.first?.id } }
    }
    private func change(_ f: (inout Session) -> Void) { touched = true; f(&s) }
    private func move(_ d: Date) { change { x in let k = d.timeIntervalSince(x.end); x.end = d; x.start = x.start.addingTimeInterval(k); for i in x.items.indices { for j in x.items[i].done.indices { x.items[i].done[j].at = x.items[i].done[j].at.addingTimeInterval(k) } } } }
    private func long(_ m: Int) { change { x in let n = max(5, min(360, x.minutes + m)); x.paused = nil; x.start = x.end.addingTimeInterval(Double(-n) * 60) } }
    private func one(_ l: Binding<ExLog>, _ e: Exercise) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Fig(e: e, h: 58); Text(e.name).font(.system(size: 18, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7); Spacer(minLength: 4)
                Button { change { x in x.items.removeAll { $0.id == l.wrappedValue.id } } } label: { Image(systemName: "trash").font(.system(size: 16)).foregroundStyle(Color.mute).frame(width: 44, height: 44) }.accessibilityLabel("去掉\(e.name)")
            }.padding(.top, 14)
            ForEach(Array(l.wrappedValue.done.enumerated()), id: \.element.id) { i, d in
                if pick == d.id { editor(l, i, d, e) } else {
                    if i > 0 { Hair() }
                    Button { Feel.tick(store.data.settings); withAnimation(.snappy) { pick = d.id } } label: {
                        HStack(alignment: .firstTextBaseline) {
                            Text("\(i + 1)").font(.num(20)).foregroundStyle(Color.mute).frame(width: 29, alignment: .leading)
                            Text(line(d, e)).font(.system(size: 17)).lineLimit(1).minimumScaleFactor(0.7); Spacer(); Text("改").font(.system(size: 14)).foregroundStyle(Color.mute)
                        }.frame(height: 44).contentShape(Rectangle())
                    }.buttonStyle(Press()).accessibilityElement(children: .ignore).accessibilityLabel("\(e.name)第 \(i + 1) 组，\(line(d, e))").accessibilityAddTraits(.isButton)
                }
            }
            Button { touched = true; var v = l.wrappedValue; var d = v.done.last ?? SetLog(kg: v.kg, reps: v.reps, at: s.end); d.id = UUID(); d.note = nil; d.spare = nil; d.drops = nil; v.done.append(d); v.sets = max(v.sets, v.done.count); l.wrappedValue = v } label: { Label("加一组", systemImage: "plus").font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.soft).frame(maxWidth: .infinity).frame(height: 44).contentShape(Rectangle()) }.buttonStyle(Press()).accessibilityLabel("\(e.name)加一组")
            Hair()
        }
    }
    private func line(_ d: SetLog, _ e: Exercise) -> String { (d.kg > 0 ? "\(Engine.num(d.kg)) 公斤，" : "") + (d.sides.map { "左 \($0[0]) 次，右 \($0[1]) 次" } ?? "\(d.reps) \(e.seconds ? "秒" : "次")") }
    private func editor(_ l: Binding<ExLog>, _ i: Int, _ d: SetLog, _ e: Exercise) -> some View {
        VStack(spacing: 2) {
            if e.gear != .body || e.step > 0 { StepRow(title: "第 \(i + 1) 组几公斤", value: Engine.num(d.kg), minus: { set(l, i) { $0.kg = store.nudge($0.kg, e, up: false) } }, plus: { set(l, i) { $0.kg = store.nudge($0.kg, e, up: true) } }) }
            StepRow(title: e.seconds ? "第 \(i + 1) 组几秒" : e.perSide ? "每边几次" : "第 \(i + 1) 组几次", value: "\(d.reps)", minus: { set(l, i) { $0.reps = max(1, $0.reps - (e.seconds ? 5 : 1)); $0.sides = nil } }, plus: { set(l, i) { $0.reps = min(600, $0.reps + (e.seconds ? 5 : 1)); $0.sides = nil } })
            HStack(spacing: 10) {
                pill("好了") { withAnimation(.snappy) { pick = nil } }
                pill("删掉这一组") { withAnimation(.snappy) { pick = nil; touched = true; var v = l.wrappedValue; if v.done.indices.contains(i) { v.done.remove(at: i) }; v.sets = max(1, v.done.count); l.wrappedValue = v } }
            }.padding(.top, 4)
        }.padding(.horizontal, 12).padding(.vertical, 10).background(Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 20)).padding(.vertical, 5)
    }
    private func pill(_ t: String, _ f: @escaping () -> Void) -> some View { Button { Feel.tick(store.data.settings); f() } label: { Text(t).font(.system(size: 15, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 42).background(Color.white.opacity(0.1), in: Capsule()) }.buttonStyle(Press()) }
    private func set(_ l: Binding<ExLog>, _ i: Int, _ f: (inout SetLog) -> Void) { touched = true; withAnimation(.snappy) { f(&l.wrappedValue.done[i]) } }
}
// 补记力量训练：先选哪天、哪一套
struct PastSheet: View {
    var go: (Session) -> Void
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var day = Date()
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("补记力量训练").font(.hei(30))
            DatePicker("哪天练的", selection: $day, in: ...store.clock(), displayedComponents: [.date]).font(.system(size: 17)).frame(height: 56).environment(\.locale, Locale(identifier: "zh_CN"))
            Text("练的哪一套").font(.system(size: 15)).foregroundStyle(Color.mute).padding(.bottom, 4)
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(store.data.templates) { t in row(t.name, "\(t.items.count) 个动作", store.ex(t.items.first?.ex ?? "")) { pick(t) }; Hair() }
                    row("都不是", "自己一个一个加", nil) { pick(nil) }
                }
            }.scrollIndicators(.hidden)
        }.padding(.horizontal, 24).padding(.top, 26).foregroundStyle(Color.chalk).presentationDetents([.large]).presentationBackground(Color(hex: 0x0E1113)).presentationDragIndicator(.visible).onAppear { day = Engine.cal.date(byAdding: .day, value: -1, to: store.clock()) ?? store.clock() }
    }
    private func pick(_ t: Template?) { let s = store.blank(t, on: day); dismiss(); go(s) }
    private func row(_ t: String, _ d: String, _ e: Exercise?, _ f: @escaping () -> Void) -> some View {
        Button(action: f) { HStack(spacing: 14) { if let e { Fig(e: e, h: 60) } else { Image(systemName: "square.and.pencil").font(.system(size: 20)).frame(width: 73, height: 60) }; VStack(alignment: .leading, spacing: 2) { Text(t).font(.system(size: 18, weight: .bold)); Text(d).font(.system(size: 14)).foregroundStyle(Color.mute) }; Spacer(); Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold)).foregroundStyle(Color.mute) }.frame(height: 72).contentShape(Rectangle()) }.buttonStyle(Press()).accessibilityElement(children: .combine)
    }
}
// 练完：今天和计划不一样，要不要存进去
struct DriftRow: View {
    var s: Session
    @Environment(Store.self) private var store
    @State private var d: Store.Drift?
    @State private var kept = false
    @State private var no = false
    var body: some View {
        VStack(spacing: 0) {           // 里面空着的时候也要有个壳，不然下面的 onAppear 不会来
            if let d, !no {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(kept ? "存好了，下次练「\(d.name)」就这样" : "要存进「\(d.name)」吗").font(.system(size: 16, weight: .bold)).lineLimit(2)
                        if !kept { Text(d.lines.joined(separator: "，")).font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(2) }
                    }
                    Spacer(minLength: 0)
                    if !kept {
                        Button("不用") { withAnimation(.snappy) { no = true } }.font(.system(size: 15)).foregroundStyle(Color.soft).frame(minWidth: 40, minHeight: 44)
                        Button { store.keep(d); Feel.tap(store.data.settings); withAnimation(.snappy) { kept = true } } label: { Text("存").font(.system(size: 16, weight: .bold)).foregroundStyle(Color.ink).padding(.horizontal, 18).frame(height: 42).background(Color.chalk, in: Capsule()) }.buttonStyle(Press()).accessibilityLabel("存进计划")
                    }
                }.padding(.horizontal, 14).padding(.vertical, 11).background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 18))
            }
        }.onAppear { if d == nil { d = store.drift(s) } }
    }
}

// MARK: 你那里有什么
struct GymsPage: View {
    @Environment(Store.self) private var store
    @State private var edit: Gym?
    var body: some View {
        PhotoPage(name: "plates", head: 250, ratio: 16.0 / 9, back: true, bottom: false) {
            VStack(alignment: .leading, spacing: 0) {
                Text("你那里有什么").font(.hei(40)).kerning(-1)
                Text("填好有哪些杠铃片和哑铃，就只推荐凑得出来的重量。换个地方练，点一下就换。").font(.system(size: 16)).foregroundStyle(Color.soft).lineSpacing(5).padding(.top, 6).padding(.bottom, 12)
                row("什么都有", "重量随便加", store.data.gym == nil) { store.go(gym: nil) }
                ForEach(store.data.gyms) { g in Hair(); row(g.name, words(g), store.data.gym == g.id, edit: { edit = g }) { store.go(gym: g.id) } }
                BigButton(title: store.data.gyms.isEmpty ? "填我这里的" : "再加一个地方", main: store.data.gyms.isEmpty, height: 56) { var g = Gym(); g.bar = store.data.settings.bar; if !store.data.gyms.isEmpty { g.name = "第 \(store.data.gyms.count + 1) 个地方" }; edit = g }.padding(.top, 18)
            }
        }.sheet(item: $edit) { g in GymEdit(g: g) }.onAppear { if arg("gymedit") { edit = store.data.gyms.first } }
    }
    private func words(_ g: Gym) -> String {
        let p = Engine.plateKinds.filter { g.pairs($0) > 0 }.count, a = g.weights(.barbell)?.last ?? g.bar
        return (p == 0 ? "没有杠铃片" : "杠铃最重 \(Engine.num(a)) 公斤") + "，" + (g.bells.isEmpty ? "哑铃没填" : "哑铃 \(Engine.num(g.bells.min()!)) 到 \(Engine.num(g.bells.max()!)) 公斤")
    }
    private func row(_ t: String, _ d: String, _ on: Bool, edit: (() -> Void)? = nil, _ f: @escaping () -> Void) -> some View {
        HStack(spacing: 6) {
            Button { Feel.tick(store.data.settings); withAnimation(.snappy) { f() } } label: {
                HStack(spacing: 14) {
                    ZStack { Circle().strokeBorder(Color.chalk.opacity(on ? 1 : 0.34), lineWidth: 1.6); if on { Circle().fill(Color.chalk).padding(6) } }.frame(width: 26, height: 26)
                    VStack(alignment: .leading, spacing: 2) { Text(t).font(.system(size: 18, weight: .bold)); Text(d).font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(2).multilineTextAlignment(.leading) }; Spacer(minLength: 0)
                }.frame(minHeight: 74).contentShape(Rectangle())
            }.buttonStyle(Press()).accessibilityElement(children: .combine).accessibilityAddTraits(on ? .isSelected : [])
            if let edit { Button(action: edit) { Text("改").font(.system(size: 16, weight: .semibold)).frame(width: 52, height: 44) }.accessibilityLabel("改\(t)") }
        }
    }
}
struct GymEdit: View {
    @State var g: Gym
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var remove = false
    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    TextField("名字", text: $g.name).font(.hei(34)).padding(.top, 28).submitLabel(.done)
                    StepRow(title: "杆多重（公斤）", value: Engine.num(g.bar), minus: { g.bar = max(5, g.bar - 2.5) }, plus: { g.bar = min(30, g.bar + 2.5) })
                    Text("杠铃片，有几对").font(.system(size: 17, weight: .bold)).padding(.top, 14)
                    ForEach(Engine.plateKinds, id: \.self) { k in
                        StepRow(title: "\(Engine.num(k)) 公斤", value: g.pairs(k) == 0 ? "没有" : "\(g.pairs(k)) 对", minus: { set(k, -1) }, plus: { set(k, 1) })
                    }
                    Text("哑铃，点亮有的").font(.system(size: 17, weight: .bold)).padding(.top, 18)
                    HStack(spacing: 8) { quick("一整排") { g.bells = Gym.rack }; quick("都没有") { g.bells = [] } }.padding(.vertical, 10)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 8) {
                        ForEach(Gym.allBells, id: \.self) { k in
                            let on = g.bells.contains(k)
                            Button { Feel.tick(store.data.settings); if on { g.bells.removeAll { $0 == k } } else { g.bells.append(k); g.bells.sort() } } label: { Text(Engine.num(k)).font(.num(22)).foregroundStyle(on ? Color.ink : Color.soft).frame(maxWidth: .infinity).frame(height: 44).background(on ? Color.chalk : Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 13)) }.buttonStyle(Press()).accessibilityLabel("\(Engine.num(k)) 公斤哑铃").accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                    if store.data.gyms.contains(where: { $0.id == g.id }) { Button("删掉这个地方") { remove = true }.font(.system(size: 16)).foregroundStyle(Color(hex: 0xFF7A70)).frame(maxWidth: .infinity).frame(height: 56).padding(.top, 10) }
                }.padding(.horizontal, 24).padding(.bottom, 20)
            }.scrollIndicators(.hidden)
            BigButton(title: "存下来") { let n = g.name.trimmingCharacters(in: .whitespacesAndNewlines); g.name = n.isEmpty ? "健身房" : String(n.prefix(12)); store.save(g); store.go(gym: g.id); dismiss() }.padding(.horizontal, 24).padding(.vertical, 10)
        }.foregroundStyle(Color.chalk).background(Color(hex: 0x0E1113).ignoresSafeArea()).presentationDetents([.large]).presentationDragIndicator(.visible)
            .confirmationDialog("删掉「\(g.name)」？", isPresented: $remove, titleVisibility: .visible) { Button("删掉", role: .destructive) { store.remove(gym: g.id); dismiss() } }
    }
    private func set(_ k: Double, _ d: Int) { let n = max(0, min(10, g.pairs(k) + d)); g.plates[Engine.num(k)] = n == 0 ? nil : n }
    private func quick(_ t: String, _ f: @escaping () -> Void) -> some View { Button { Feel.tick(store.data.settings); f() } label: { Text(t).font(.system(size: 15, weight: .semibold)).padding(.horizontal, 16).frame(height: 40).background(Color.white.opacity(0.1), in: Capsule()) }.buttonStyle(Press()) }
}

// MARK: 轮着练
struct TurnPage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @Environment(\.dismiss) private var dismiss
    @State private var xs: [String] = []
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BackButton().padding(.leading, -12)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("轮着练").font(.hei(44)).kerning(-1).padding(.top, 4)
                    Text("不看星期几。哪天有空，就练下一套，歇几天都不会乱。").font(.system(size: 17)).foregroundStyle(Color.soft).lineSpacing(5).padding(.top, 4)
                    if store.data.flow != nil || store.data.program != nil { Text("开了以后，\(store.data.flow != nil ? "会变的课表" : "正在跟的计划")会停掉，里面的训练都还在。").font(.system(size: 15)).foregroundStyle(Color.mute).lineSpacing(4).padding(.top, 8) }
                    Text("按顺序点一遍").font(.system(size: 17, weight: .bold)).padding(.top, 22).padding(.bottom, 4)
                    ForEach(store.data.templates) { t in
                        let k = xs.firstIndex(of: t.id)
                        Button { Feel.tick(store.data.settings); withAnimation(.snappy) { if let k { xs.remove(at: k) } else { xs.append(t.id) } } } label: {
                            HStack(spacing: 14) {
                                if let e = store.ex(t.items.first?.ex ?? "") { Fig(e: e, h: 66) }
                                VStack(alignment: .leading, spacing: 2) { Text(t.name).font(.system(size: 19, weight: .bold)).lineLimit(1); Text("\(t.items.count) 个动作，大约 \(store.minutes(t)) 分钟").font(.system(size: 14)).foregroundStyle(Color.mute) }; Spacer(minLength: 0)
                                if let k { Text("\(k + 1)").font(.num(22)).foregroundStyle(Color.ink).frame(width: 34, height: 34).background(Color.chalk, in: Circle()) } else { Circle().strokeBorder(Color.chalk.opacity(0.34), lineWidth: 1.6).frame(width: 34, height: 34) }
                            }.frame(height: 80).contentShape(Rectangle())
                        }.buttonStyle(Press()).accessibilityElement(children: .combine).accessibilityAddTraits(k != nil ? .isSelected : [])
                        Hair()
                    }
                }.padding(.bottom, 20)
            }.scrollIndicators(.hidden)
            BigButton(title: store.turning ? "改好了" : xs.isEmpty ? "先点一套" : "就这样轮着练") { let now = store.turnNext()?.id; store.startTurn(xs); if let now, let k = store.data.turn?.firstIndex(of: now) { store.change { $0.turnAt = k } }; Feel.tap(store.data.settings); nav.path = []; nav.tab = .plan; nav.planTab = .week }.disabled(xs.isEmpty).opacity(xs.isEmpty ? 0.4 : 1)
            if store.turning { Button("不轮了，回到按星期几练") { store.stopTurn(); dismiss() }.font(.system(size: 16)).foregroundStyle(Color.mute).frame(maxWidth: .infinity).frame(height: 48) }
        }.padding(.horizontal, 24).padding(.bottom, 8).foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea()).onAppear { xs = store.data.turn ?? [] }
    }
}
// 计划页上：轮到哪一套
struct TurnRow: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    var body: some View {
        let xs = (store.data.turn ?? []).compactMap(store.template), now = store.turnNow, did = store.todayDone != nil
        VStack(alignment: .leading, spacing: 10) {
            HStack { Text("轮着练").font(.system(size: 17, weight: .bold)); Text(did ? "下次练\(store.turnNext()?.name ?? "")" : "今天轮到\(store.turnNext()?.name ?? "")").font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(1); Spacer(); if !did, xs.count > 1 { Button("跳过这套") { Feel.tick(store.data.settings); withAnimation(.snappy) { store.skipTurn() } }.font(.system(size: 15, weight: .semibold)).frame(height: 40) } }
            ScrollView(.horizontal) {
                HStack(spacing: 8) { ForEach(Array(xs.enumerated()), id: \.offset) { i, t in
                    HStack(spacing: 7) { Text("\(i + 1)").font(.num(18)); Text(t.name).font(.system(size: 15, weight: .semibold)).lineLimit(1) }.foregroundStyle(i == now ? Color.ink : Color.soft).padding(.horizontal, 15).frame(height: 40).background(i == now ? Color.chalk : Color.white.opacity(0.08), in: Capsule())
                } }
            }.scrollIndicators(.hidden)
        }.padding(14).background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 22)).contentShape(Rectangle()).onTapGesture { nav.path.append(.turn) }.accessibilityElement(children: .contain)
    }
}

// MARK: 力量水平
struct StrongRow: View {
    var e: Exercise
    var most: Double
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    static let names = ["squat", "bench", "deadlift"]
    var body: some View {
        let kg = store.data.weighs.last?.kg ?? store.data.body?.kg
        if let kg, let b = store.data.body, let s = Strong.spot(e.id, most: most, body: kg, male: b.male) {
            VStack(alignment: .leading, spacing: 10) {
                Text(s.beat == 0 ? "是体重的 \(Engine.num((s.ratio * 100).rounded() / 100)) 倍" : "参加比赛的人，10 个里能比过 \(s.beat) 个").font(.hei(24))
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.13)).frame(height: 8)
                        Capsule().fill(Color.chalk).frame(width: max(8, g.size.width * s.share), height: 8)
                        ForEach(0..<9, id: \.self) { i in Rectangle().fill(Color.ink).frame(width: 2, height: 8).offset(x: g.size.width * (0.3 + 0.7 * CGFloat(i) / 8) - 2) }
                        Circle().fill(Color.chalk).frame(width: 20, height: 20).overlay(Circle().strokeBorder(Color.ink, lineWidth: 3)).offset(x: min(g.size.width - 20, max(0, g.size.width * s.share - 10)))
                    }
                }.frame(height: 20)
                HStack { Text("刚开始"); Spacer(); Text("比赛里最强的一成") }.font(.system(size: 13)).foregroundStyle(Color.mute)
                if let n = s.next { Text(s.beat == 0 ? "最多能举 \(Engine.num(n.rounded())) 公斤，就到比赛里最轻的那一成，还差 \(Engine.num((n - most).rounded(.up))) 公斤。" : "再多 \(Engine.num((n - most).rounded(.up))) 公斤，就再比过一个。").font(.system(size: 16)).foregroundStyle(Color.soft).lineSpacing(4) }
                Text("这些人是专门练力量举、去比赛的，比平时去健身房的人强很多，排在后面很正常。18 到 35 岁\(b.male ? "男" : "女")生，和体重比。数据：van den Hoek 等 2024，80 万条比赛成绩，CC BY 4.0。").font(.system(size: 13)).foregroundStyle(Color.mute).lineSpacing(4)
            }.padding(18).frame(maxWidth: .infinity, alignment: .leading).background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 22)).padding(.bottom, 10).accessibilityElement(children: .combine)
        } else {
            Button { nav.path.append(.person) } label: { HStack { VStack(alignment: .leading, spacing: 2) { Text("看看练到什么水平").font(.system(size: 17, weight: .bold)); Text("要先填男女和体重").font(.system(size: 14)).foregroundStyle(Color.mute) }; Spacer(); Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold)).foregroundStyle(Color.mute) }.padding(18).background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 22)) }.buttonStyle(Press()).padding(.bottom, 10)
        }
    }
}
// 目标体重
struct GoalSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var kg = 65.0
    var body: some View {
        let low = store.leanest
        VStack(alignment: .leading, spacing: 6) {
            Text("目标体重").font(.hei(30))
            HStack { RoundButton(icon: "minus", label: "少半公斤") { set(-0.5) }; Spacer(); HStack(alignment: .firstTextBaseline, spacing: 6) { Text(Engine.num(kg)).font(.num(84)).contentTransition(.numericText()).monospacedDigit(); Text("公斤").font(.system(size: 18)) }; Spacer(); RoundButton(icon: "plus", label: "多半公斤") { set(0.5) } }.frame(height: 104)
            Text(low.map { kg <= $0 + 0.01 ? "按你的身高，\(Engine.num($0)) 公斤是健康体重的下限，不能再低了。" : "一周变 0.25 到 0.5 公斤就很好，太快会掉肌肉。" } ?? "填了身高，就能帮你看这个目标健不健康。").font(.system(size: 15)).foregroundStyle(Color.mute).lineSpacing(4).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            BigButton(title: "就这个", height: 56) { store.aim(kg); dismiss() }
            if store.data.goalKg != nil { Button("不要目标了") { store.aim(nil); dismiss() }.font(.system(size: 16)).foregroundStyle(Color.mute).frame(maxWidth: .infinity).frame(height: 40) }
        }.padding(24).foregroundStyle(Color.chalk).presentationDetents([.height(360)]).presentationBackground(Color(hex: 0x0E1113)).presentationDragIndicator(.visible)
            .onAppear { kg = store.data.goalKg ?? ((store.data.weighs.last?.kg ?? 65) * 2).rounded() / 2 }
    }
    private func set(_ d: Double) { withAnimation(.snappy) { kg = min(200, max(store.leanest ?? 35, kg + d)) } }
}
