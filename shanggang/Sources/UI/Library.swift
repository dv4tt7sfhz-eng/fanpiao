import SwiftUI

struct Finder: View {
    @Binding var q: String
    @Binding var part: Part?
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(Color.mute)
                TextField("搜动作，比如 深蹲", text: $q).font(.system(size: 17)).submitLabel(.search).autocorrectionDisabled()
                if !q.isEmpty { Button { q = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Color.mute).frame(width: 30, height: 44) }.accessibilityLabel("清空") }
            }.padding(.horizontal, 16).frame(height: 50).background(Color.slate, in: RoundedRectangle(cornerRadius: 14))
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    Chip(title: "全部", on: part == nil) { part = nil }
                    ForEach(Part.allCases, id: \.self) { p in Chip(title: p.rawValue, on: part == p) { part = p } }
                }.padding(.horizontal, 24)
            }.scrollIndicators(.hidden).padding(.horizontal, -24)
        }
    }
    static func hits(_ all: [Exercise], _ q: String, _ part: Part?) -> [Exercise] {
        let k = q.trimmingCharacters(in: .whitespacesAndNewlines)
        return all.filter { e in (part == nil || e.part == part) && (k.isEmpty || (e.name + e.what + e.gear.name).localizedCaseInsensitiveContains(k)) }
    }
}
struct LibraryPage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var q = ""
    @State private var part: Part?
    @State private var making = false
    var body: some View {
        let list = Finder.hits(store.exercises, q, part)
        VStack(alignment: .leading, spacing: 0) {
            HStack { BackButton(); Spacer(); Button("自己加一个") { making = true }.font(.system(size: 16, weight: .medium)).padding(.horizontal, 12).frame(height: 44) }.padding(.horizontal, -12)
            Text("动作库").font(.hei(42)).padding(.vertical, 6)
            Finder(q: $q, part: $part).padding(.bottom, 16)
            ScrollView {
                if list.isEmpty { Text("没有找到这个动作。换个名字，或者点上面的「全部」。").font(.system(size: 17)).foregroundStyle(Color.soft).lineSpacing(6).padding(.top, 10).frame(maxWidth: .infinity, alignment: .leading) }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], alignment: .leading, spacing: 20) {
                    ForEach(list) { e in
                        Button { nav.path.append(.exercise(e.id)) } label: {
                            VStack(alignment: .leading, spacing: 0) {
                                Color(hex: 0x0B0D10).aspectRatio(1.32, contentMode: .fit).overlay { Image(exPhoto(e)).resizable().scaledToFill() }.clipShape(RoundedRectangle(cornerRadius: 16)).overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(.white.opacity(0.09), lineWidth: 0.8) }
                                Text(e.name).font(.system(size: 18, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8).padding(.top, 10)
                                Text("练\(e.what)").font(.system(size: 15)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.8).padding(.top, 2)
                            }.contentShape(Rectangle())
                        }.buttonStyle(Press())
                    }
                }.padding(.bottom, 40)
            }.scrollIndicators(.hidden).scrollDismissesKeyboard(.immediately)
        }.padding(.horizontal, 24).foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea()).sheet(isPresented: $making) { MakeSheet() }
    }
}
struct ExercisePage: View {
    var id: String
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var added: String?
    @State private var choose = false
    @State private var remove = false
    var body: some View {
        ZStack(alignment: .top) {
            if let e = store.ex(id) {
                GeometryReader { g in Pose(e: e, w: g.size.width, h: 372, top: 52) }.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Color.clear.frame(height: 268)
                        HowList(e: e)
                        Text("练\(e.what)").font(.system(size: 17)).foregroundStyle(Color.soft).padding(.top, 18)
                        if let b = Engine.best(e.id, in: store.data.sessions) {
                            Text(b.kg > 0 ? "你最重做过 \(Engine.num(b.kg)) 公斤" : "你一组最多做过 \(b.reps) \(e.seconds ? "秒" : "次")").font(.system(size: 17, weight: .bold)).padding(.top, 6)
                        }
                        BigButton(title: added.map { "加进「\($0)」了" } ?? "加进一套训练", main: false, height: 56) { choose = true }.padding(.top, 28)
                        if e.custom { Button("删掉这个动作") { remove = true }.font(.system(size: 16)).foregroundStyle(Color(hex: 0xFF7A70)).frame(maxWidth: .infinity).frame(height: 56) }
                    }.padding(.horizontal, 24).padding(.bottom, 30)
                }.scrollIndicators(.hidden)
                .confirmationDialog("加进哪一套", isPresented: $choose, titleVisibility: .visible) {
                    ForEach(store.data.templates.filter { t in !t.items.contains { $0.ex == id } }) { t in
                        Button(t.name) {
                            store.change { d in if let k = d.templates.firstIndex(where: { $0.id == t.id }) { d.templates[k].items.append(PlanItem(ex: id, sets: 3, reps: e.seconds ? 30 : 10, rest: 60)) } }
                            added = t.name
                        }
                    }
                } message: { if store.data.templates.allSatisfy({ t in t.items.contains { $0.ex == id } }) { Text("每一套里都已经有它了") } }
                .confirmationDialog("删掉「\(e.name)」？以前练它的记录也看不到了。", isPresented: $remove, titleVisibility: .visible) {
                    Button("删掉", role: .destructive) { dismiss(); store.change { d in d.custom.removeAll { $0.id == id }; for k in d.templates.indices { d.templates[k].items.removeAll { $0.ex == id } } } }
                }
            }
            HStack { BackButton(); Spacer() }.padding(.horizontal, 12)
        }.foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
    }
}
// 选一个动作加进去
struct PickSheet: View {
    var one = false                    // 只选一个，点了就走
    var part: Part?
    var title = "加哪些动作"
    var pick: ([Exercise]) -> Void
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var q = ""
    @State private var from: Part?
    @State private var gear: Gear?
    @State private var chosen: [String] = []
    init(one: Bool = false, part: Part? = nil, title: String = "加哪些动作", pick: @escaping ([Exercise]) -> Void) { self.one = one; self.part = part; self.title = title; self.pick = pick; _from = State(initialValue: part) }
    var body: some View {
        let hits = Finder.hits(store.exercises, q, from).filter { gear == nil || $0.gear == gear }
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.hei(30)).padding(.top, 26)
            Finder(q: $q, part: $from)
            HStack(spacing: 18) { ForEach(Gear.allCases, id: \.self) { g in Button { withAnimation(.snappy) { gear = gear == g ? nil : g } } label: { Text(g.name).font(.system(size: 16, weight: gear == g ? .bold : .regular)).foregroundStyle(gear == g ? Color.chalk : Color.mute).frame(height: 34).contentShape(Rectangle()) }.buttonStyle(Press()).accessibilityAddTraits(gear == g ? .isSelected : []) } }
            ScrollView {
                LazyVStack(spacing: 0) {
                    if hits.isEmpty { Text("没有找到。换个部位或者器材试试。").font(.system(size: 16)).foregroundStyle(Color.mute).padding(.vertical, 20) }
                    ForEach(hits) { e in
                        let k = chosen.firstIndex(of: e.id)
                        Button { if one { pick([e]); dismiss() } else { withAnimation(.snappy) { if let k { chosen.remove(at: k) } else { chosen.append(e.id) } } } } label: {
                            HStack(spacing: 14) {
                                Fig(e: e, h: 66)
                                VStack(alignment: .leading, spacing: 2) { Text(e.name).font(.system(size: 18, weight: .bold)); Text("练\(e.what)").font(.system(size: 15)).foregroundStyle(Color.mute) }
                                Spacer()
                                if let k { Text("\(k + 1)").font(.num(19)).foregroundStyle(Color.ink).frame(width: 30, height: 30).background(Color.chalk, in: Circle()) } else { Image(systemName: one ? "arrow.right" : "plus").font(.system(size: 18, weight: .semibold)).frame(width: 30) }
                            }.frame(height: 72).contentShape(Rectangle())
                        }.buttonStyle(Press()).accessibilityAddTraits(k != nil ? .isSelected : [])
                    }
                }.padding(.bottom, 20)
            }.scrollIndicators(.hidden).scrollDismissesKeyboard(.immediately)
            if !chosen.isEmpty { BigButton(title: "加上这 \(chosen.count) 个", height: 58) { pick(chosen.compactMap(store.ex)); dismiss() }.padding(.bottom, 10) }
        }.padding(.horizontal, 24).foregroundStyle(Color.chalk).presentationBackground(Color(hex: 0x0E1113)).presentationDragIndicator(.visible)
    }
}
struct MakeSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var part = Part.leg
    @State private var gear = Gear.dumbbell
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("自己加一个动作").font(.hei(30))
            TextField("动作名字", text: $name).font(.system(size: 18)).padding(.horizontal, 16).frame(height: 52).background(Color.slate, in: RoundedRectangle(cornerRadius: 14))
            Text("练哪里").font(.system(size: 17, weight: .bold))
            ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(Part.allCases, id: \.self) { p in Chip(title: p.rawValue, on: part == p) { part = p } } } }.scrollIndicators(.hidden)
            Text("用什么").font(.system(size: 17, weight: .bold))
            HStack(spacing: 8) { ForEach(Gear.allCases, id: \.self) { g in Chip(title: g.name, on: gear == g) { gear = g } } }
            Spacer(minLength: 0)
            let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
            BigButton(title: "加进动作库", height: 56) {
                let m: [Part: Muscle] = [.leg: .leg, .chest: .chest, .back: .back, .shoulder: .shoulder, .arm: .arm, .core: .core]
                let look: [Gear: String] = [.barbell: "bar", .dumbbell: "db", .machine: part == .leg ? "legext" : "lat", .body: "gym"]
                store.change { $0.custom.append(Exercise(id: "my-\(UUID().uuidString.prefix(8))", name: String(n.prefix(12)), part: part, what: part.rawValue, main: [m[part]!], gear: gear, photo: look[gear]!, start: gear == .barbell ? 20 : gear == .body ? 0 : 5, step: gear == .body ? 0 : gear == .dumbbell ? 1 : 2.5, custom: true)) }
                dismiss()
            }.disabled(n.isEmpty).opacity(n.isEmpty ? 0.4 : 1)
        }.padding(24).foregroundStyle(Color.chalk).presentationDetents([.height(440)]).presentationBackground(Color(hex: 0x0E1113)).presentationDragIndicator(.visible)
    }
}
