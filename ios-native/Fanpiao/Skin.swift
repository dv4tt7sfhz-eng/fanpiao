import SwiftUI

// 4.6 痘痘分 / 炎症分：今天页里一张「皮肤」卡片（两个会长出来的圆环），点开看是哪些食物、怎么算的。
// 证据弱的因素（盐、辣）按比例少算分，算法写在 core/skin.js。

extension L {
    static let skinTitle = "皮肤"
    static let skinHow = "怎么算的"
    static let skinAcne = "致痘"
    static let skinInfl = "炎症"
    static let skinByPlan = "按今天排的饭算"
    static let skinFrom = "主要来自"
    static let skinGood = "对皮肤友好"
    static func skinSwap(_ slot: String, _ a: String, _ b: String, _ n: Double) -> String {
        "\(slot.isEmpty ? "" : slotName(slot))把「\(a)」换成「\(b)」，致痘少 \(Fmt.n(n)) 分"
    }
    static let skinAcneLv = ["低", "中", "偏高"]
    static func skinInflLv(_ v: Double) -> String { v < 45 ? "抗炎" : v <= 62 ? "普通" : "偏高" }
    static let skinNoneYet = "今天还没排饭，排好就能算"
    static let skinSheetTitle = "痘痘分 · 炎症分"
    static let skinSheetSub = "看的是吃进去的东西对皮肤的影响，不是诊断。长痘还跟作息、激素、护肤有关，持续严重请看皮肤科。"
    static let skinEaten = "已经吃的"
    static let skinPlanned = "今天排的"
    static let skinFactorsTitle = "每个因素按证据强弱算分"
    static let skinFactorsSub = "证据弱的（比如盐、辣）不是不算，而是按比例少算；有帮助的因素会把分往下拉。"
    static func skinWeight(_ wa: Double, _ wi: Double) -> String {
        let a = wa == 0 ? "" : "致痘 \(wa > 0 ? "" : "−")\(Int(abs(wa) * 100))%"
        let i = wi == 0 ? "" : "炎症 \(wi > 0 ? "" : "−")\(Int(abs(wi) * 100))%"
        return [a, i].filter { !$0.isEmpty }.joined(separator: " · ")
    }
    static let skinTagHigh = "易长痘"
    static let skinTagGood = "抗炎"
    static let skinHerPre = "经前一周皮肤本来就更容易冒痘，这几天升糖快的少吃一点更值"
}

private func acneColor(_ lv: Int) -> Color { lv >= 2 ? hx(0xe5404a) : lv == 1 ? hx(0xd9c38a) : hx(0x8fcaa5) }
private func inflColor(_ v: Double) -> Color { v > 62 ? hx(0xe5404a) : v >= 45 ? hx(0xd9c38a) : hx(0x8fcaa5) }

/// 会长出来的圆环：数字在中间，下面一个字说高低
struct SkinRing: View {
    let title: String
    let value: Double
    let word: String
    let color: Color
    var size: CGFloat = 74
    var nonum = false
    @State private var shown = false

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle().stroke(Color.white.opacity(0.07), lineWidth: 7)
                Circle()
                    .trim(from: 0, to: shown ? max(0.02, min(1, value / 100)) : 0)
                    .stroke(AngularGradient(colors: [color.opacity(0.55), color], center: .center), style: StrokeStyle(lineWidth: 7, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: color.opacity(0.45), radius: 6)
                VStack(spacing: 0) {
                    if nonum {
                        T(word, 15, .heavy, color)
                    } else {
                        T(Fmt.n(value), 20, .black)
                            .contentTransition(.numericText(value: value))
                        T(word, 10, .semibold, color)
                    }
                }
            }
            .frame(width: size, height: size)
            T(title, 12, .semibold, hx(0xb8b0b0))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title) \(nonum ? word : Fmt.n(value) + " 分，" + word)")
        .animation(.spring(response: 0.9, dampingFraction: 0.82), value: shown)
        .animation(.spring(response: 0.5, dampingFraction: 0.86), value: value)
        .onAppear { shown = true }
    }
}

/// 今天页：皮肤卡片
struct SkinCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let h = model.home, let sk = h.skin {
            let d = sk.plan
            let empty = h.meals.allSatisfy { $0.items.isEmpty }
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 9) {
                    Circle().fill(hx(0xe5404a)).frame(width: 7, height: 7).shadow(color: hx(0xe5404a), radius: 4)
                    T(L.skinTitle, 18, .heavy)
                    Spacer(minLength: 0)
                    T(L.skinHow, 13, .regular, hx(0x8a8a8e))
                }
                .padding(.top, 30)
                .padding(.bottom, 10)
                Button {
                    model.route = .skin
                } label: {
                    VStack(alignment: .leading, spacing: 14) {
                        if empty {
                            T(L.skinNoneYet, 13, .regular, hx(0x8a8a8e))
                        } else {
                            HStack(spacing: 18) {
                                SkinRing(title: L.skinAcne, value: d.acne, word: L.skinAcneLv[min(2, max(0, d.level))], color: acneColor(d.level), nonum: h.nonum)
                                SkinRing(title: L.skinInfl, value: d.infl, word: L.skinInflLv(d.infl), color: inflColor(d.infl), nonum: h.nonum)
                                VStack(alignment: .leading, spacing: 6) {
                                    T(L.skinByPlan, 10.5, .regular, hx(0x7a7a7e))
                                    if !d.top.isEmpty {
                                        T(L.skinFrom, 11, .semibold, hx(0xb8b0b0))
                                        T(d.top.prefix(2).map(\.n).joined(separator: "、"), 12.5, .bold, hx(0xf2eded))
                                            .lineLimit(2)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                                Spacer(minLength: 0)
                            }
                            if h.herOn, let her = h.her, her.phase == "pre" || her.phase == "luteal", !her.pill {
                                HStack(alignment: .top, spacing: 8) {
                                    Image(systemName: "drop.fill").font(.system(size: 11, weight: .bold)).foregroundStyle(hx(0xff7a96))
                                    T(L.skinHerPre, 11.5, .medium, hx(0xd8c0c8)).fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            if let s = sk.swap {
                                HStack(alignment: .top, spacing: 8) {
                                    Image(systemName: "arrow.triangle.swap").font(.system(size: 12, weight: .bold)).foregroundStyle(hx(0x8fcaa5))
                                    T(L.skinSwap(s.slot, s.from, s.to, s.save), 12, .medium, hx(0xd8d0d0))
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(hx(0x8fcaa5).opacity(0.09)))
                            }
                        }
                    }
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: 22, style: .circular)
                            .fill(LinearGradient(colors: [hx(0x1e1e21), hx(0x151517)], startPoint: .top, endPoint: .bottom))
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressScale())
                .zoomSource(.skin)
            }
            .padding(.horizontal, 18)
        }
    }
}

/// 一行小标签：易长痘（红）/ 抗炎（绿）
struct SkinTag: View {
    let sk: Int?
    var body: some View {
        if let sk, sk == 2 || sk == -1 {
            let bad = sk == 2
            T(bad ? L.skinTagHigh : L.skinTagGood, 9.5, .semibold, bad ? (Warm.tex ? Color(hex: 0xf08a5c) : hx(0xff6b73)) : hx(0x8fcaa5))
                .lineLimit(1).fixedSize()
                .padding(.horizontal, 6).frame(height: 16)
                .background(Capsule().fill(bad ? (Warm.tex ? Color(hex: 0x3a1d10) : hx(0x2a1214)) : hx(0x12241a)))
        }
    }
}

/// 点开的详情
struct SkinSheet: View {
    @Environment(AppModel.self) private var model
    @State private var eatenOnly = false
    @State private var article: Int?

    var body: some View {
        SheetFrame(title: L.skinSheetTitle) {
            // 6.1.3 每个功能页顶上都有自己的金色立体标志
            EmblemHeader(kind: .perks, glyph: "肤", height: 150)
            Text(L.skinSheetSub).font(.footnote).foregroundStyle(Palette.ink2)
            if let h = model.home, let sk = h.skin {
                let d = eatenOnly ? sk.eaten : sk.plan
                Picker("", selection: $eatenOnly.animation(.spring(response: 0.45, dampingFraction: 0.86))) {
                    Text(L.skinPlanned).tag(false)
                    Text(L.skinEaten).tag(true)
                }
                .pickerStyle(.segmented)
                HStack(spacing: 30) {
                    SkinRing(title: L.skinAcne, value: d.acne, word: L.skinAcneLv[min(2, max(0, d.level))], color: acneColor(d.level), size: 104, nonum: h.nonum)
                    SkinRing(title: L.skinInfl, value: d.infl, word: L.skinInflLv(d.infl), color: inflColor(d.infl), size: 104, nonum: h.nonum)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .glassCard(cornerRadius: 26)
                if !d.top.isEmpty {
                    list(L.skinFrom, d.top, bad: true)
                }
                if !d.good.isEmpty {
                    list(L.skinGood, d.good, bad: false)
                }
                if let s = sk.swap {
                    Label(L.skinSwap(s.slot, s.from, s.to, s.save), systemImage: "arrow.triangle.swap")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(hx(0x8fcaa5))
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .glassCard(cornerRadius: 18)
                }
                Toggle(isOn: Binding(get: { h.prefs?.skin ?? false }, set: { v in Task { await model.setPrefs(["skin": v]); if v { await model.replan() } } })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L.setSkin).font(.headline)
                        Text(L.setSkinSub).font(.caption).foregroundStyle(Palette.ink2)
                    }
                }
                .padding(16)
                .glassCard(cornerRadius: 22)
                HStack(spacing: 10) {
                    ForEach(Lore.articles.filter { $0.tag == "皮肤" }) { a in
                        Button { article = a.id } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(a.tag).font(.caption2.weight(.bold)).foregroundStyle(hx(0xff8a90))
                                Text(a.title).font(.footnote.weight(.semibold)).foregroundStyle(.white).multilineTextAlignment(.leading).lineLimit(3)
                            }
                            .frame(maxWidth: .infinity, minHeight: 70, alignment: .topLeading)
                            .padding(12)
                            .glassCard(cornerRadius: 18, interactive: true)
                        }
                        .buttonStyle(.plain)
                    }
                }
                VStack(alignment: .leading, spacing: 10) {
                    Text(L.skinFactorsTitle).font(.headline)
                    Text(L.skinFactorsSub).font(.caption).foregroundStyle(Palette.ink2)
                    ForEach(Array(sk.factors.enumerated()), id: \.offset) { _, f in
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(f.n).font(.subheadline.weight(.semibold))
                                Text("证据：\(f.ev)").font(.caption2).foregroundStyle(Palette.ink3)
                            }
                            Spacer()
                            Text(L.skinWeight(f.wa, f.wi)).font(.caption.monospacedDigit()).foregroundStyle(f.wa < 0 || f.wi < 0 ? hx(0x8fcaa5) : Palette.ink2)
                        }
                    }
                }
                .padding(16)
                .glassCard(cornerRadius: 22)
            }
        }
        .sheet(isPresented: Binding(get: { article != nil }, set: { if !$0 { article = nil } })) {
            NavigationStack {
                ArticleView(a: Lore.articles.first { $0.id == (article ?? 0) } ?? Lore.articles[0], closable: true)
            }
            .preferredColorScheme(.dark)
        }
    }

    private func list(_ title: String, _ xs: [SkinPart], bad: Bool) -> some View {
        listBody(title, xs, bad: bad)
    }

    private func listBody(_ title: String, _ xs: [SkinPart], bad: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline)
            ForEach(xs, id: \.id) { x in
                HStack {
                    Text(x.n).font(.subheadline)
                    if bad, !x.why.isEmpty { Text(x.why).font(.caption2).foregroundStyle(Palette.ink3) }
                    Spacer()
                    Text(bad ? "+\(Fmt.n(x.a))" : "\(Fmt.n(x.i))")
                        .font(.subheadline.monospacedDigit().weight(.semibold))
                        .foregroundStyle(bad ? hx(0xff6b73) : hx(0x8fcaa5))
                }
            }
        }
        .padding(16)
        .glassCard(cornerRadius: 22)
    }
}
