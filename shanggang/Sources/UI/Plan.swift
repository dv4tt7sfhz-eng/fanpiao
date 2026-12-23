import SwiftUI

struct PlanPage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var editing = false
    var body: some View {
        ZStack(alignment: .topTrailing) {
            ScrollView {
                ZStack(alignment: .top) {
                    GeometryReader { g in
                        Image("plates").resizable().scaledToFill().frame(width: g.size.width, height: g.size.width * 4 / 3).offset(y: -g.size.width * 0.1)
                            .overlay(LinearGradient(stops: [stop(0.1, 0), stop(0, 0.3), stop(1, 0.86)], startPoint: .top, endPoint: .bottom))
                    }.accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 0) {
                        Color.clear.frame(height: 232)
                        Text(store.trainingDays == 0 ? "这周还没排" : "这周练 \(store.trainingDays) 天").font(.hei(42)).kerning(-0.5)
                        HStack(spacing: 8) {
                            pill("让 AI 重排") { nav.path.append(.aiPlan) }
                            pill("恢复") { nav.path.append(.recovery) }
                            pill("动作库") { nav.path.append(.library) }
                        }.padding(.top, 14)
                        VStack(spacing: 0) { ForEach(0..<7, id: \.self) { row($0) } }.padding(.top, 14)
                        if let a = store.data.avoid {
                            HStack {
                                Text("现在避开会压到\(a.rawValue)的动作").font(.system(size: 15)).foregroundStyle(Color.mute)
                                Spacer()
                                Button("已经好了") { store.change { $0.avoid = nil } }.font(.system(size: 15, weight: .medium)).frame(height: 44)
                            }.padding(.top, 6)
                        }
                        mine.padding(.top, 26)
                    }.padding(.horizontal, 24).padding(.bottom, 24)
                }
            }.scrollIndicators(.hidden).ignoresSafeArea(edges: .top)
            Button(editing ? "改好了" : "改安排") { withAnimation(.snappy) { editing.toggle() } }
                .font(.system(size: 16, weight: .medium)).padding(.horizontal, 16).frame(height: 40).background(Color.ink.opacity(0.62), in: Capsule()).padding(.trailing, 16).padding(.top, 4)
        }.foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
    }
    private func pill(_ t: String, _ f: @escaping () -> Void) -> some View {
        Button(action: f) { Text(t).font(.system(size: 16, weight: .medium)).lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity).frame(height: 48).background(Color.slate, in: Capsule()) }.buttonStyle(Press())
    }
    @ViewBuilder private func row(_ d: Int) -> some View {
        let t = store.template(store.data.week[d]), now = d == store.today
        let done = d <= store.today ? store.finished(on: store.dateOf(weekday: d)) : nil, did = done != nil
        let dim = (t == nil || did) && !now
        let color: Color = now ? .ink : dim ? Color(hex: 0x9AA3AB) : .chalk
        let label = HStack(spacing: 0) {
            Text(Engine.dayNames[d]).frame(width: 62, alignment: .leading)
            Text(editing ? t?.name ?? "休息" : done?.name ?? t?.name ?? "休息").fontWeight(.bold)
            Spacer()
            if editing { Image(systemName: "chevron.up.chevron.down").font(.system(size: 13, weight: .semibold)) }
            else { Text(did ? "练完了" : now ? "今天" : t.map { "\(store.items($0).count) 个动作" } ?? "").font(.system(size: 15)).foregroundStyle(now ? Color.ink : Color.mute) }
        }.font(.system(size: 17)).foregroundStyle(color).padding(.horizontal, 16).frame(height: 54).background(now ? Color.chalk : .clear, in: RoundedRectangle(cornerRadius: 14)).contentShape(Rectangle())
        Group {
            if editing {
                Menu {
                    ForEach(store.data.templates) { x in Button(x.name) { store.change { $0.week[d] = x.id } } }
                    Button("休息") { store.change { $0.week[d] = nil } }
                } label: { label }
            } else if let done { Button { nav.path.append(.session(done.id)) } label: { label }.buttonStyle(Press())
            } else if let t { Button { nav.path.append(.template(t.id)) } label: { label }.buttonStyle(Press()) } else { label }
        }.padding(.horizontal, -16)
    }
    private var mine: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("我的训练").font(.system(size: 18, weight: .bold)).padding(.bottom, 6)
            ForEach(store.data.templates) { t in
                Button { nav.path.append(.template(t.id)) } label: {
                    HStack(spacing: 14) {
                        Thumb(name: photo(t.look), size: 60, top: true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(t.name).font(.system(size: 18, weight: .bold))
                            Text("\(store.items(t).count) 个动作，大约 \(store.minutes(t)) 分钟").font(.system(size: 15)).foregroundStyle(Color.mute)
                        }
                        Spacer()
                    }.frame(height: 74).contentShape(Rectangle())
                }.buttonStyle(Press())
            }
            BigButton(title: "新建一套训练", main: false, height: 54) {
                let id = "my-\(UUID().uuidString.prefix(8))"
                store.change { $0.templates.append(Template(id: id, name: "新的训练", look: "push", items: [])) }
                nav.path.append(.template(id))
            }.padding(.top, 8)
        }
    }
}
struct Thumb: View {
    var name: String
    var size: CGFloat
    var top = false
    var body: some View {
        Color.slate.frame(width: size, height: size).overlay(alignment: top ? .top : .center) {
            Image(name).resizable().scaledToFill().frame(width: size * (top ? 1.25 : 1), height: size * (top ? 2.22 : 1)).offset(y: top ? -size * 0.16 : 0).brightness(top ? 0.08 : 0)
        }.clipShape(RoundedRectangle(cornerRadius: 12)).accessibilityHidden(true)
    }
}

// 一套训练里有哪些动作
struct TemplatePage: View {
    var id: String
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var name = ""
    @State private var pick: PlanItem?
    @State private var adding = false
    @State private var remove = false
    @State private var swap = false
    var body: some View {
        if let t = store.template(id) { page(t).onAppear { if ProcessInfo.processInfo.arguments.contains("edit") { name = t.name; editing = true } } } else { Color.ink.ignoresSafeArea().onAppear { dismiss() } }
    }
    private func page(_ t: Template) -> some View {
        let shown = editing ? t.items.filter { store.ex($0.ex) != nil } : store.items(t)
        return ZStack(alignment: .bottom) {
            Backdrop(name: photo(t.look), lift: 60, stops: [stop(0.35, 0), stop(0.1, 0.12), stop(0.95, 0.3), stop(1, 0.36)])
            List {
                VStack(alignment: .leading, spacing: 4) {
                    Color.clear.frame(height: 66)
                    if editing {
                        TextField("名字", text: $name).font(.hei(44)).submitLabel(.done).onSubmit(rename)
                    } else { Text(t.name).font(.hei(t.name.count <= 3 ? 60 : 48)).kerning(-1.5).lineLimit(1).minimumScaleFactor(0.6) }
                    Text(shown.isEmpty ? "还没有动作，点下面加几个" : "\(shown.count) 个动作，大约 \(Engine.minutes(shown, store.ex)) 分钟").font(.system(size: 16)).foregroundStyle(Color.soft)
                }.plain()
                ForEach(shown) { i in
                    if let e = store.ex(i.ex) {
                        Button { pick = i } label: { ItemRow(e: e, i: i, kg: store.kg(e.id)) }.buttonStyle(.plain).plain()
                    }
                }
                .onMove(perform: editing ? { a, b in change { $0.items.move(fromOffsets: a, toOffset: b) } } : nil)
                .onDelete(perform: editing ? { a in change { $0.items.remove(atOffsets: a) } } : nil)
                if editing || shown.isEmpty {
                    BigButton(title: "加动作", main: false, height: 54) { adding = true }.padding(.top, 10).plain()
                }
                if editing {
                    VStack(spacing: 0) {
                        Button("换一张照片") { swap = true }.frame(maxWidth: .infinity).frame(height: 50)
                        Button("删掉这套训练") { remove = true }.foregroundStyle(Color(hex: 0xFF7A70)).frame(maxWidth: .infinity).frame(height: 50)
                    }.buttonStyle(.plain).font(.system(size: 16)).plain()
                }
                Color.clear.frame(height: 110).plain()
            }
            .listStyle(.plain).scrollContentBackground(.hidden).scrollIndicators(.hidden).environment(\.editMode, .constant(editing ? .active : .inactive)).environment(\.defaultMinListRowHeight, 1)
            if !editing, !shown.isEmpty {
                BigButton(title: store.active == nil ? "开始训练" : "先接着练刚才那套") {
                    if store.active == nil { store.start(t) }; Feel.tap(store.data.settings); nav.training = true
                }.padding(.horizontal, 24).padding(.bottom, 12).padding(.top, 40)
                    .background(LinearGradient(colors: [Color.ink.opacity(0), Color.ink], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.5)).ignoresSafeArea())
            }
        }
        .overlay(alignment: .top) {
            HStack {
                BackButton(); Spacer()
                Button(editing ? "改好了" : "改") { if editing { rename() } else { name = t.name }; withAnimation(.snappy) { editing.toggle() } }.font(.system(size: 17, weight: .medium)).padding(.horizontal, 14).frame(height: 44)
            }.padding(.horizontal, 12)
        }
        .foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
        .sheet(item: $pick) { i in ItemSheet(item: i, saved: t.items.contains { $0.id == i.id && $0.ex == i.ex }) { n in change { x in if let k = x.items.firstIndex(where: { $0.id == n.id }) { x.items[k] = n } } } }
        .sheet(isPresented: $adding) { PickSheet { e in change { $0.items.append(PlanItem(ex: e.id, sets: 3, reps: e.seconds ? 30 : 10, rest: 60)) } } }
        .confirmationDialog("删掉「\(t.name)」？练过的记录还在。", isPresented: $remove, titleVisibility: .visible) {
            Button("删掉", role: .destructive) { store.change { d in d.templates.removeAll { $0.id == id }; d.week = d.week.map { $0 == id ? nil : $0 } }; dismiss() }
        }
        .confirmationDialog("用哪张照片", isPresented: $swap, titleVisibility: .visible) {
            Button("扛杠铃") { change { $0.look = "legs" } }; Button("举哑铃") { change { $0.look = "push" } }; Button("引体向上") { change { $0.look = "pull" } }
        }
    }
    private func rename() { let n = name.trimmingCharacters(in: .whitespacesAndNewlines); if !n.isEmpty { change { $0.name = String(n.prefix(10)) } } }
    private func change(_ f: (inout Template) -> Void) { store.change { d in if let k = d.templates.firstIndex(where: { $0.id == id }) { f(&d.templates[k]) } } }
}
extension View {
    func plain() -> some View { listRowBackground(Color.clear).listRowSeparator(.hidden).listRowInsets(EdgeInsets(top: 0, leading: 24, bottom: 0, trailing: 24)) }
}
func dose(_ sets: Int, _ reps: Int, _ e: Exercise) -> String { "\(sets) 组，\(e.perSide ? "每边" : "每组") \(reps) \(e.seconds ? "秒" : "次")" }
struct ItemRow: View {
    var e: Exercise, i: PlanItem, kg: Double
    var body: some View {
        HStack(spacing: 14) {
            Thumb(name: "gear-" + e.photo, size: 60)
            VStack(alignment: .leading, spacing: 2) {
                Text(e.name).font(.system(size: 18, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8)
                Text(dose(i.sets, i.reps, e)).font(.system(size: 15)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.75)
            }
            Spacer(minLength: 4)
            Weight(e: e, kg: kg)
        }.frame(height: 76).contentShape(Rectangle())
    }
}
struct Weight: View {
    var e: Exercise, kg: Double
    var body: some View {
        if e.gear == .body, kg == 0 { Text("自重").font(.system(size: 15)).foregroundStyle(Color.mute) }
        else { HStack(alignment: .firstTextBaseline, spacing: 4) { Text(Engine.num(kg)).font(.num(28)); Text("公斤").font(.system(size: 14)).foregroundStyle(Color.mute) }.fixedSize() }
    }
}
struct StepRow: View {
    var title: String, value: String
    var minus: () -> Void
    var plus: () -> Void
    var body: some View {
        HStack(spacing: 10) {
            Text(title).font(.system(size: 17)).lineLimit(1).minimumScaleFactor(0.8); Spacer(minLength: 4)
            RoundButton(icon: "minus", label: "\(title)减少", w: 48, h: 44, action: minus)
            Text(value).font(.num(26)).frame(minWidth: 62).lineLimit(1).minimumScaleFactor(0.7).monospacedDigit()
            RoundButton(icon: "plus", label: "\(title)增加", w: 48, h: 44, action: plus)
        }.frame(height: 60)
    }
}
// 改一个动作的组数、次数、休息、重量
struct ItemSheet: View {
    @State var item: PlanItem
    var saved: Bool
    var save: (PlanItem) -> Void
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        let e = store.ex(item.ex) ?? Catalog.all[0]
        let r = e.seconds ? 5 : 1, k = max(1, e.step)
        VStack(alignment: .leading, spacing: 4) {
            Text(e.name).font(.hei(32)).padding(.bottom, 2)
            if let n = store.data.note[e.id] { Text(n).font(.system(size: 15)).foregroundStyle(Color.mute).padding(.bottom, 4) }
            if saved {
                StepRow(title: "几组", value: "\(item.sets)", minus: { set { $0.sets = max(1, $0.sets - 1) } }, plus: { set { $0.sets = min(10, $0.sets + 1) } })
                StepRow(title: e.seconds ? "每组几秒" : e.perSide ? "每边几次" : "每组几次", value: "\(item.reps)", minus: { set { $0.reps = max(1, $0.reps - r) } }, plus: { set { $0.reps = min(300, $0.reps + r) } })
                StepRow(title: "组间歇几秒", value: "\(item.rest)", minus: { set { $0.rest = max(15, $0.rest - 15) } }, plus: { set { $0.rest = min(300, $0.rest + 15) } })
            } else { Text("这是为了避开不舒服的地方换上来的动作，组数次数跟着原来的走。").font(.system(size: 15)).foregroundStyle(Color.mute) }
            if e.gear != .body || e.step > 0 {
                StepRow(title: e.gear == .body ? "挂多重（公斤）" : e.gear == .dumbbell ? "每只多重（公斤）" : "下次多重（公斤）", value: Engine.num(store.kg(e.id)), minus: { store.setKg(e.id, store.kg(e.id) - k) }, plus: { store.setKg(e.id, store.kg(e.id) + k) })
            }
            Spacer(minLength: 8)
            BigButton(title: "好了", height: 56) { dismiss() }
        }.padding(24).foregroundStyle(Color.chalk).presentationDetents([.height(470)]).presentationBackground(Color(hex: 0x0E1113)).presentationDragIndicator(.visible)
    }
    private func set(_ f: (inout PlanItem) -> Void) { f(&item); save(item) }
}
