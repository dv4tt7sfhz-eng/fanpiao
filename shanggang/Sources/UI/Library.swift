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
            }.padding(.horizontal, 16).frame(height: 50).knob(RoundedRectangle(cornerRadius: 14))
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
        return all.filter { e in (part == nil || e.part == part) && (k.isEmpty || (e.name + e.what + e.shelf.name).localizedCaseInsensitiveContains(k)) }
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
        let hits = Finder.hits(store.exercises, q, from).filter { gear == nil || $0.shelf == gear }
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.hei(30)).padding(.top, 26)
            Finder(q: $q, part: $from)
            ScrollView(.horizontal) { HStack(spacing: 18) { ForEach(Gear.allCases, id: \.self) { g in Button { withAnimation(.snappy) { gear = gear == g ? nil : g } } label: { Text(g.name).font(.system(size: 16, weight: gear == g ? .bold : .regular)).foregroundStyle(gear == g ? Color.chalk : Color.mute).frame(height: 34).contentShape(Rectangle()) }.buttonStyle(Press()).accessibilityAddTraits(gear == g ? .isSelected : []) } } }.scrollIndicators(.hidden)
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
        }.padding(.horizontal, 24).foregroundStyle(Color.chalk).presentationBackground(Color.sheet).presentationDragIndicator(.visible)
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
            TextField("动作名字", text: $name).font(.system(size: 18)).padding(.horizontal, 16).frame(height: 52).sunk(RoundedRectangle(cornerRadius: 14))
            Text("练哪里").font(.system(size: 17, weight: .bold))
            ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(Part.allCases, id: \.self) { p in Chip(title: p.rawValue, on: part == p) { part = p } } } }.scrollIndicators(.hidden)
            Text("用什么").font(.system(size: 17, weight: .bold))
            ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(Gear.allCases, id: \.self) { g in Chip(title: g.name, on: gear == g) { gear = g } } } }.scrollIndicators(.hidden)
            Spacer(minLength: 0)
            let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
            BigButton(title: "加进动作库", height: 56) {
                let m: [Part: Muscle] = [.leg: .leg, .chest: .chest, .back: .back, .shoulder: .shoulder, .arm: .arm, .core: .core]
                let look: [Gear: String] = [.barbell: "bar", .dumbbell: "db", .machine: part == .leg ? "legext" : "lat", .cable: "lat", .body: "gym"]
                store.change { $0.custom.append(Exercise(id: "my-\(UUID().uuidString.prefix(8))", name: String(n.prefix(12)), part: part, what: part.rawValue, main: [m[part]!], gear: gear, photo: look[gear]!, start: gear == .barbell ? 20 : gear == .body ? 0 : 5, step: gear == .body ? 0 : gear == .dumbbell ? 1 : 2.5, custom: true)) }
                dismiss()
            }.disabled(n.isEmpty).opacity(n.isEmpty ? 0.4 : 1)
        }.padding(24).foregroundStyle(Color.chalk).presentationDetents([.height(440)]).presentationBackground(Color.sheet).presentationDragIndicator(.visible)
    }
}
