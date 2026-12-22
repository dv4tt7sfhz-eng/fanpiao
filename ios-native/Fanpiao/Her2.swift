import SwiftUI

// MARK: - 6.10 女生专项（只在女生模式里）
//
// 文档「女大学生专项」：周期功能只做三件事——经前多给一点热量、不让水肿吓到她、不让食物背经前爆痘的锅。
// 这一版：首页一条「这几天」；体重和上个周期同一天比；经前替代零食；补钙、补铁；1/3 份（长按一样东西）；
// 该看医生的提醒；嘴馋暂停；6 个 30 秒的小科普；月度回顾卡。
// 钛与光：周期用白色的光表示（不用粉色、紫色），数据才用颜色；不出现红色警告和「超标」。

private let silver = Color(hex: 0xe8e8ed)
private let warm = Color(hex: 0xff9f0a)

enum HerWords {
    static let phase: [String: String] = ["period": "月经期", "follicular": "卵泡期", "ovulation": "排卵期", "luteal": "黄体期", "pre": "经前一周"]
    static func line(_ p: String) -> String {
        switch p {
        case "period": return "多吃点热的、含铁的，不舒服就把运动换成散步"
        case "follicular": return "精力和心情通常最好，适合试点新的"
        case "ovulation": return "这几天一般吃得最少，照常吃就好"
        case "luteal": return "代谢快了一点，多消耗的饭票已经加进今天了"
        case "pre": return "容易饿、想吃甜的咸的，是激素在起作用，不是你自制力差"
        default: return ""
        }
    }
}

// MARK: 首页一条「这几天」

/// 6.33.2 暖色首页：「这几天」收成那一排里的一颗小按钮
struct HSHerPill: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        if let her = model.home?.her, her.on, her.logged, her.day > 0 {
            Button { model.route = .herDays } label: {
                HStack(spacing: 7) {
                    CycleDial(day: her.day, len: her.len, pLen: her.pLen, size: 24)
                    Text("第 \(Fmt.n(her.day)) 天").font(.system(size: 13, weight: .heavy)).foregroundStyle(Warm.ink).monospacedDigit()
                    if let p = HerWords.phase[her.phase] { Text(p).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Warm.ink2) }
                }
                .padding(.leading, 10).padding(.trailing, 14).frame(height: 44)
                .glassCard(cornerRadius: 22, interactive: true)
            }
            .buttonStyle(.press(0.95))
            .zoomSource(.herDays)
        }
    }
}

struct HSHerStrip: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let h = model.home, let her = h.her, her.on, her.logged, her.day > 0 {
            Button { model.route = .herDays } label: {
                HStack(spacing: 13) {
                    CycleDial(day: her.day, len: her.len, pLen: her.pLen, size: 40)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text("第 \(Fmt.n(her.day)) 天").font(.system(size: 17, weight: .light, design: .rounded)).foregroundStyle(.white)
                            Text(HerWords.phase[her.phase] ?? "").font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
                        }
                        Text(sub(her)).font(.system(size: 12)).foregroundStyle(PS.ink2).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(PS.ink3)
                }
                .padding(.horizontal, 14).padding(.vertical, 11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassCard(cornerRadius: 22, interactive: true)
            }
            .buttonStyle(.press(0.97))
            .zoomSource(.herDays)
        }
    }
    private func sub(_ her: HerVM) -> String {
        if let w = her.wcmp, her.phase == "pre" || her.phase == "period", w.diff > 0.1 { return "体重比上个周期同一天 +\(Fmt.one(w.diff))kg，多半是水" }
        if her.phase == "pre" { return "想吃甜的？点开有替代零食和嘴馋暂停" }
        return HerWords.line(her.phase)
    }
}

/// 一圈周期：一天一个小点，来月经的几天亮一点，今天是一颗会呼吸的白光
struct CycleDial: View {
    let day: Double
    let len: Double
    let pLen: Double
    var size: CGFloat = 40
    @State private var breathe = false
    var body: some View {
        let n = max(21, min(40, Int(len)))
        ZStack {
            ForEach(0..<n, id: \.self) { i in
                let a = Double(i) / Double(n) * 2 * .pi - .pi / 2
                let r = size / 2 - size * 0.08
                let isP = Double(i) < pLen
                let today = i == (Int(day) - 1) % n
                Circle().fill(today ? Color.white : Color.white.opacity(isP ? 0.45 : 0.16))
                    .frame(width: today ? size * 0.16 : size * 0.06, height: today ? size * 0.16 : size * 0.06)
                    .shadow(color: today ? .white.opacity(breathe ? 0.9 : 0.4) : .clear, radius: today ? (breathe ? 6 : 3) : 0)
                    .offset(x: CGFloat(cos(a)) * r, y: CGFloat(sin(a)) * r)
            }
        }
        .frame(width: size, height: size)
        .onAppear { withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) { breathe = true } }
    }
}

// MARK: 「这几天」那一页

struct HerDaysSheet: View {
    @Environment(AppModel.self) private var model
    @State private var crave = false
    @State private var explain: Int?
    @State private var review = false

    var body: some View {
        SheetFrame(title: "这几天") {
            if let h = model.home, let her = h.her, her.on {
                if LaunchArgs.value("-fpHerPart") == "2" { EmptyView() } else if her.logged && her.day > 0 { hero(her) } else {
                    Text("来月经那天，在「我的 → 周期记录」点一下，饭票就能按周期帮你调。").font(.system(size: 14)).foregroundStyle(PS.ink2)
                        .padding(16).glassCard(cornerRadius: 20)
                }
                if let w = her.wcmp, LaunchArgs.value("-fpHerPart") != "2" { weightCard(w, her).appear(1) }
                if her.phase == "pre" { snacks.appear(2) }
                craveCard(her).appear(3)
                nutrients(h, her).appear(4)
                explainers.appear(5)
                Button { review = true } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "rectangle.stack").font(.system(size: 18, weight: .light)).foregroundStyle(silver)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("这个月的回顾卡").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                            Text("只写好好吃饭的天数，不写体重，可以分享").font(.system(size: 12)).foregroundStyle(PS.ink3)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(PS.ink3)
                    }
                    .padding(16).glassCard(cornerRadius: 20, interactive: true)
                }
                .buttonStyle(.press(0.97)).appear(6)
                if !her.doctor.isEmpty, let note = L.herDoctor[her.doctor] {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Circle().fill(warm).frame(width: 6, height: 6).shadow(color: warm, radius: 3)
                            Text("可以找医生看看").font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                        }
                        Text(note).font(.system(size: 13)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
                        Text(L.herNotDoctor).font(.system(size: 11.5)).foregroundStyle(PS.ink3)
                    }
                    .padding(16).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 20)
                }
                Text(L.herPrivacy).font(.system(size: 11.5)).foregroundStyle(PS.ink3).frame(maxWidth: .infinity)
            }
        }
        .fullScreenCover(isPresented: $crave) { CravePause() }
        .fullScreenCover(item: Binding(get: { explain.map { ExplainPick(i: $0) } }, set: { explain = $0?.i })) { p in ExplainPlayer(topic: Explainers.all[p.i]) }
        .sheet(isPresented: $review) { MonthReviewSheet() }
        .task {
            if LaunchArgs.has("-fpCrave") { try? await Task.sleep(for: .milliseconds(1500)); crave = true }
            if let i = Int(LaunchArgs.value("-fpExplain") ?? "") { try? await Task.sleep(for: .milliseconds(1500)); explain = i }
            if LaunchArgs.has("-fpReview") { try? await Task.sleep(for: .milliseconds(1500)); review = true }
        }
    }

    private func hero(_ her: HerVM) -> some View {
        VStack(spacing: 10) {
            ZStack {
                CycleDial(day: her.day, len: her.len, pLen: her.pLen, size: 190)
                VStack(spacing: 2) {
                    Text("第").font(.system(size: 13)).foregroundStyle(PS.ink3)
                    Text(Fmt.n(her.day)).font(.system(size: 58, weight: .thin, design: .rounded)).foregroundStyle(.white)
                        .shadow(color: .white.opacity(0.35), radius: 14)
                    Text("天").font(.system(size: 13)).foregroundStyle(PS.ink3)
                }
            }
            .padding(.top, 8)
            Text(HerWords.phase[her.phase] ?? "").font(.system(size: 20, weight: .light)).foregroundStyle(.white)
            Text(HerWords.line(her.phase)).font(.system(size: 14)).foregroundStyle(PS.ink2).multilineTextAlignment(.center)
            Text(L.herNext(her.until, her.late) + (her.irregular ? " · 预测仅供参考" : "")).font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 6)
    }

    // 体重：只和上个周期的同一天比
    private func weightCard(_ w: HerVM.WCmp, _ her: HerVM) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("体重 · 和上个周期同一天比").font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(w.diff > 0 ? "+" + Fmt.one(w.diff) : w.diff < 0 ? "−" + Fmt.one(-w.diff) : "0").font(.system(size: 46, weight: .thin, design: .rounded)).foregroundStyle(.white)
                Text("kg").font(.system(size: 15, weight: .light)).foregroundStyle(PS.ink3)
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("今天 \(Fmt.one(w.now))").font(.system(size: 13, design: .rounded)).foregroundStyle(PS.ink2)
                    Text("上个周期第 \(Fmt.n(w.day)) 天 \(Fmt.one(w.then))").font(.system(size: 12, design: .rounded)).foregroundStyle(PS.ink3)
                }
                .monospacedDigit()
            }
            Text(abs(w.diff) < 0.3 ? "和上个周期的同一天差不多，说明一直很稳。" : w.diff > 0 && (her.phase == "pre" || her.phase == "period") ? "经前和经期身体会多存一点水，月经结束几天后就会回去。看同一天比，比看昨天准。" : "比较的是周期里同一天的体重，水的影响被抵掉了，这个数更能说明问题。")
                .font(.system(size: 13)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .padding(16).glassCard(cornerRadius: 22)
    }

    private var snacks: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("想吃甜的、咸的？换一个更抗饿的").font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
            let items: [(String, String, () async -> Void)] = [
                ("无糖酸奶 + 水果", "甜", { await model.addFood("s", id: "yogurt", qty: 1, done: false); await model.addFood("s", id: "apple", qty: 1, done: false) }),
                ("一小块黑巧克力", "甜", { await model.addQuickQuiet("s", name: "黑巧克力（10g）", k: 60, p: 0.8, f: 4.3, cb: 4.6, cost: 1.5) }),
                ("卤蛋", "咸", { await model.addFood("s", id: "tea_egg", qty: 1, done: false) }),
                ("海苔", "咸", { await model.addQuickQuiet("s", name: "海苔（小包）", k: 15, p: 2, f: 0.2, cb: 2, cost: 1.5) }),
            ]
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(items.indices, id: \.self) { i in
                    Button { Task { await items[i].2(); model.say("放进加餐了") } } label: {
                        HStack {
                            Text(items[i].0).font(.system(size: 14, weight: .medium)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.8)
                            Spacer(minLength: 2)
                            Text(items[i].1).font(.system(size: 11)).foregroundStyle(PS.ink3)
                        }
                        .padding(.horizontal, 12).frame(height: 44)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.06)))
                    }
                    .buttonStyle(.press(0.96))
                }
            }
            Text("不是不让吃，是给升糖慢一点、更抗饿的选择。经前一周再多 100 千卡也不算超。").font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
        .padding(16).glassCard(cornerRadius: 22)
    }

    private func craveCard(_ her: HerVM) -> some View {
        Button { crave = true } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle().fill(RadialGradient(colors: [.white.opacity(0.85), .white.opacity(0.1)], center: .center, startRadius: 0, endRadius: 22))
                        .frame(width: 44, height: 44).blur(radius: 1)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("嘴馋暂停").font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
                    Text("跟着光呼吸 3 分钟，再决定吃不吃").font(.system(size: 12.5)).foregroundStyle(PS.ink3)
                }
                Spacer()
                if (her.craveAll ?? 0) > 0 { Text("用过 \(Int(her.craveAll ?? 0)) 次").font(.system(size: 11.5)).foregroundStyle(PS.ink3) }
            }
            .padding(16).glassCard(cornerRadius: 22, interactive: true)
        }
        .buttonStyle(.press(0.97))
    }

    // 钙、铁：两圈光
    private func nutrients(_ h: HomeVM, _ her: HerVM) -> some View {
        let ca = her.ca ?? 0, caT = her.caT ?? 800, fe = h.eaten.fe ?? 0
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                nut("钙", ca, caT, "mg")
                nut("铁", fe, her.ironT, "mg")
            }
            Text(ca < caT * 0.6 ? "为了控痘少喝奶的话，钙最容易不够：北豆腐、豆腐干、绿叶菜、无糖酸奶都能补。" : "钙差不多够了。补铁记得配个橙子或猕猴桃，帮助吸收。")
                .font(.system(size: 12.5)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                ForEach([("北豆腐", "tofu", "d"), ("豆腐干", "dried_tofu", "s"), ("绿叶菜", "greens", "d"), ("橙子", "orange", "s")], id: \.1) { x in
                    Button { Task { await model.addFood(x.2, id: x.1, qty: 1, done: false); model.say("加进\(slotName(x.2))了") } } label: {
                        Text("+ " + x.0).font(.system(size: 12.5, weight: .medium)).foregroundStyle(.white)
                            .padding(.horizontal, 10).frame(height: 32).background(Capsule().fill(Color.white.opacity(0.07)))
                    }
                    .buttonStyle(.press(0.94))
                }
            }
            Text("包装吃不完？在一顿里长按那一样，能记「只吃了 1/3 份」「半份」。").font(.system(size: 11.5)).foregroundStyle(PS.ink3)
        }
        .padding(16).glassCard(cornerRadius: 22)
    }
    private func nut(_ n: String, _ v: Double, _ t: Double, _ u: String) -> some View {
        HStack(spacing: 10) {
            ZStack {
                Circle().stroke(Color.white.opacity(0.08), lineWidth: 3)
                Circle().trim(from: 0, to: min(1, v / max(1, t))).stroke(silver, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90)).shadow(color: .white.opacity(0.7), radius: 4)
                Text(n).font(.system(size: 12, weight: .medium)).foregroundStyle(.white)
            }
            .frame(width: 42, height: 42)
            VStack(alignment: .leading, spacing: 1) {
                Text(Fmt.n(v)).font(.system(size: 22, weight: .light, design: .rounded)).foregroundStyle(.white).monospacedDigit()
                Text("/ \(Fmt.n(t)) \(u)").font(.system(size: 11)).foregroundStyle(PS.ink3)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var explainers: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("30 秒小科普").font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink2)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(Explainers.all.indices, id: \.self) { i in
                        let t = Explainers.all[i]
                        Button { explain = i } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                Image(systemName: t.icon).font(.system(size: 22, weight: .light)).foregroundStyle(.white)
                                    .shadow(color: .white.opacity(0.6), radius: 8)
                                Spacer(minLength: 0)
                                Text(t.title).font(.system(size: 14, weight: .semibold)).foregroundStyle(.white).multilineTextAlignment(.leading).lineLimit(3)
                                    .shadow(color: .black.opacity(0.7), radius: 6)
                                Text("30 秒").font(.system(size: 11)).foregroundStyle(.white.opacity(0.6))
                            }
                            .padding(14).frame(width: 150, height: 150, alignment: .leading)
                            // 6.21 每张卡垫一张封面照片（上面压暗放字）
                            .background {
                                ZStack {
                                    PhotoFill(name: ["cover_water", "cover_pms_hunger", "cover_pms_acne", "cover_iron", "cover_calcium", "cover_night"][min(i, 5)], alignment: .center)
                                    LinearGradient(stops: [.init(color: .black.opacity(0.35), location: 0), .init(color: .black.opacity(0.1), location: 0.35), .init(color: .black.opacity(0.8), location: 1)],
                                                   startPoint: .top, endPoint: .bottom)
                                }
                                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                            }
                            .glassCard(cornerRadius: 20, interactive: true)
                        }
                        .buttonStyle(.press(0.96))
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.horizontal, -16)
        }
    }
}

private struct ExplainPick: Identifiable { let i: Int; var id: Int { i } }

// MARK: 嘴馋暂停：跟着一颗光呼吸 3 分钟

struct CravePause: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var start = Date()
    @State private var endAt: Date?
    @State private var chose = false
    private var total: Double { LaunchArgs.has("-fpCrave") ? 24 : 180 }
    private let lines = ["想吃是正常的，不用怪自己", "先喝几口水", "光变大时吸气，变小时呼气", "饿和馋不一样：饿了什么都想吃，馋只想吃那一样", "3 分钟后，再决定吃不吃"]

    var body: some View {
        TimelineView(.animation) { tl in
            let t = tl.date.timeIntervalSince(start)
            let done = t >= total
            // 吸气 4 秒、呼气 6 秒
            let ph = t.truncatingRemainder(dividingBy: 10)
            let s = ph < 4 ? 0.55 + 0.45 * sin(ph / 4 * .pi / 2) : 1 - 0.45 * sin((ph - 4) / 6 * .pi / 2)
            ZStack {
                // 光放在 overlay 里：520 宽的光不能把整页撑宽（以前长的那句话两头露在屏幕外，换句时两边能看到半截字）
                Color.black.ignoresSafeArea()
                    .overlay {
                        ZStack {
                            Circle().fill(RadialGradient(colors: [.white.opacity(0.22), .clear], center: .center, startRadius: 0, endRadius: 260))
                                .frame(width: 520, height: 520).scaleEffect(0.6 + 0.4 * s)
                            Circle().fill(RadialGradient(colors: [.white, Color(hex: 0xdfe8ff).opacity(0.6), .clear], center: .center, startRadius: 0, endRadius: 90))
                                .frame(width: 180, height: 180).scaleEffect(s).blur(radius: 2)
                            Circle().trim(from: 0, to: min(1, t / total)).stroke(Color.white.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                                .rotationEffect(.degrees(-90)).frame(width: 300, height: 300)
                        }
                        .allowsHitTesting(false)
                    }
                    .clipped()
                VStack {
                    Spacer()
                    if !done {
                        Text(ph < 4 ? "吸气" : "呼气").font(.system(size: 15, weight: .light)).foregroundStyle(PS.ink2).padding(.bottom, 6)
                        Text(lines[min(lines.count - 1, Int(t / (total / Double(lines.count))))])
                            .font(.system(size: 19, weight: .light)).foregroundStyle(.white).multilineTextAlignment(.center).padding(.horizontal, 30)
                            .id(Int(t / (total / Double(lines.count))))
                            .transition(.opacity)
                        Text("\(Int(max(0, total - t)) / 60):" + String(format: "%02d", Int(max(0, total - t)) % 60))
                            .font(.system(size: 14, weight: .light, design: .rounded)).foregroundStyle(PS.ink3).monospacedDigit().padding(.top, 10)
                        Button("先不等了") { finish(nil) }.font(.system(size: 14)).foregroundStyle(PS.ink3).padding(.top, 22)
                    } else {
                        Text("现在还想吃吗？").font(.system(size: 22, weight: .light)).foregroundStyle(.white)
                        Text("想吃就吃一小份，吃得开心比忍着重要").font(.system(size: 14)).foregroundStyle(PS.ink2).padding(.top, 4)
                        HStack(spacing: 10) {
                            pill("不想了") { finish(false) }
                            pill("还是想吃") { finish(true) }
                        }
                        .padding(.top, 20)
                    }
                    Spacer().frame(height: 60)
                }
                .frame(maxWidth: .infinity)
                .animation(.easeInOut(duration: 0.8), value: Int(t / (total / Double(lines.count))))
            }
        }
        .sensoryFeedback(.success, trigger: chose)
    }

    private func pill(_ t: String, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            Text(t).font(.system(size: 16, weight: .semibold)).foregroundStyle(t == "不想了" ? .black : .white)
                .frame(width: 140, height: 48)
                .background(Capsule().fill(t == "不想了" ? AnyShapeStyle(silver) : AnyShapeStyle(.ultraThinMaterial)))
                // 次按钮是玻璃：一圈细亮线，不再是一块看不见的黑
                .overlay(Capsule().strokeBorder(LinearGradient(colors: [.white.opacity(t == "不想了" ? 0 : 0.45), .white.opacity(t == "不想了" ? 0 : 0.08)], startPoint: .top, endPoint: .bottom), lineWidth: 1))
                .environment(\.colorScheme, .dark)
        }
        .buttonStyle(.press(0.96))
    }

    private func finish(_ ate: Bool?) {
        chose = true
        if let ate {
            Task { await model.craveLog(ate) }
            model.say(ate ? "那就吃一小份，记一笔就好" : "好厉害，这次你自己决定了")
        }
        dismiss()
    }
}

// MARK: 6 个 30 秒的小科普（每个 5 幕，每幕 6 秒，点一下跳下一幕）

struct Explainer {
    struct Beat { let big: String; let unit: String; let icon: String; let text: String; var tone: Color = .white }
    let title: String
    let icon: String
    let beats: [Beat]
}

enum Explainers {
    static let all: [Explainer] = [
        Explainer(title: "体重涨的半斤，多半是水", icon: "drop", beats: [
            .init(big: "+0.5", unit: "kg", icon: "scalemass", text: "早上一称，又重了半斤。先别慌。"),
            .init(big: "1", unit: "g 糖原", icon: "drop", text: "身体每存 1 克糖原，就会带上 3 克左右的水。"),
            .init(big: "+0.45", unit: "kg", icon: "calendar", text: "研究里，经期体重比周期第一周平均重约 0.45 公斤，主要是体液。"),
            .init(big: "7700", unit: "千卡", icon: "flame", text: "长 1 公斤脂肪，大约要多吃 7700 千卡。一顿饭做不到。", tone: Color(hex: 0x30d158)),
            .init(big: "看趋势", unit: "", icon: "chart.line.flattrend.xyaxis", text: "所以饭票只拿你和上个周期的同一天比。"),
        ]),
        Explainer(title: "经前更容易饿，不是你的错", icon: "moon.stars", beats: [
            .init(big: "第 22 天", unit: "", icon: "moon", text: "经前一周，雌激素和孕激素一起往下掉。"),
            .init(big: "+168", unit: "千卡", icon: "fork.knife", text: "一项荟萃分析发现：黄体期平均每天比卵泡期多吃约 168 千卡。", tone: Color(hex: 0x30d158)),
            .init(big: "+30~120", unit: "千卡", icon: "bolt", text: "代谢也快了一点。多吃的那部分，本来就会被多消耗掉。", tone: Color(hex: 0x30d158)),
            .init(big: "+100", unit: "千卡", icon: "plus.circle", text: "所以饭票在这几天自动给你多加 100 千卡。"),
            .init(big: "正常", unit: "", icon: "heart", text: "想吃，是激素在起作用，不是自制力差。"),
        ]),
        Explainer(title: "经前爆痘，别怪那顿饭", icon: "sparkles", beats: [
            .init(big: "44%", unit: "", icon: "person.3", text: "400 名女性里，有 44% 经前会爆痘。"),
            .init(big: "激素", unit: "", icon: "waveform.path.ecg", text: "经前激素变化让皮脂变多，这和你吃了什么关系不大。"),
            .init(big: "同一天", unit: "", icon: "calendar.badge.clock", text: "饭票分析痘痘时，只拿周期里同一阶段比较。"),
            .init(big: "控痘", unit: "模式", icon: "drop.triangle", text: "经前一周可以打开少长痘模式：少排升糖快的主食、牛奶、油炸的。"),
            .init(big: "放过自己", unit: "", icon: "heart", text: "冒痘不是你的失败。过几天会好的。"),
        ]),
        Explainer(title: "补铁，记得配个橙子", icon: "leaf", beats: [
            .init(big: "1.6", unit: "倍", icon: "person.2", text: "20–54 岁女性膳食性缺铁的人数，约是同龄男性的 1.6 倍。"),
            .init(big: "18", unit: "mg", icon: "target", text: "女生每天大约需要 18 毫克铁，月经期会丢一些。"),
            .init(big: "植物铁", unit: "", icon: "leaf", text: "谷物、蔬菜里的铁不好吸收；瘦肉、鸡蛋里的好吸收一些。"),
            .init(big: "+ 维C", unit: "", icon: "circle.hexagongrid", text: "一起吃个橙子、猕猴桃，铁吸收得更好。"),
            .init(big: "宿舍版", unit: "", icon: "takeoutbag.and.cup.and.straw", text: "即食卤牛肉、鸡蛋、北豆腐 + 一个橙子，就够了。"),
        ]),
        Explainer(title: "不喝奶，钙从哪来", icon: "circle.grid.cross", beats: [
            .init(big: "800", unit: "mg", icon: "target", text: "成年人每天推荐 800 毫克钙。"),
            .init(big: "260", unit: "mg", icon: "cup.and.saucer", text: "一盒牛奶大约 260 毫克。为了控痘少喝奶，就最容易缺。"),
            .init(big: "276", unit: "mg", icon: "square.grid.2x2", text: "一块北豆腐（200 克）大约 276 毫克，比一盒奶还多。"),
            .init(big: "180", unit: "mg", icon: "leaf", text: "一份深绿色蔬菜也有 180 毫克左右。"),
            .init(big: "凑一凑", unit: "", icon: "checkmark.circle", text: "豆腐 + 绿叶菜 + 一杯无糖酸奶，一天就够了。"),
        ]),
        Explainer(title: "饿着肚子，晚上更容易暴食", icon: "moon.zzz", beats: [
            .init(big: "白天", unit: "少吃", icon: "sun.max", text: "白天吃很少，想着「今天少吃点」。"),
            .init(big: "21:00", unit: "", icon: "moon", text: "晚上饿到不行，一包薯片就下去了。"),
            .init(big: "蛋白质", unit: "", icon: "bolt.heart", text: "每顿吃够蛋白，下午和晚上都更抗饿。", tone: Color(hex: 0xff375f)),
            .init(big: "下限", unit: "锁住", icon: "lock", text: "饭票的热量有下限，不会让你吃得太少。"),
            .init(big: "吃饱", unit: "优先", icon: "heart", text: "先吃饱，再谈吃好。"),
        ]),
    ]
}

struct ExplainPlayer: View {
    let topic: Explainer
    @Environment(\.dismiss) private var dismiss
    @State private var start = Date()
    @State private var skip = 0.0
    private let per = 6.0

    var body: some View {
        TimelineView(.animation) { tl in
            let t = tl.date.timeIntervalSince(start) + skip
            let i = min(topic.beats.count - 1, Int(t / per))
            let local = t - Double(i) * per
            let b = topic.beats[i]
            ZStack {
                // 背景一团光，跟着每一幕慢慢挪（放在 overlay 里：480 宽的圆不能把整页撑宽，不然字会被切掉左边）
                Color.black.ignoresSafeArea()
                    .overlay {
                        Circle().fill(RadialGradient(colors: [b.tone.opacity(0.18), .clear], center: .center, startRadius: 0, endRadius: 240))
                            .frame(width: 480, height: 480).offset(x: CGFloat(sin(t * 0.3)) * 40, y: -120 + CGFloat(cos(t * 0.25)) * 30)
                            .allowsHitTesting(false)
                    }
                    .clipped()
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 4) {
                        ForEach(topic.beats.indices, id: \.self) { k in
                            GeometryReader { g in
                                Capsule().fill(Color.white.opacity(0.18))
                                    .overlay(alignment: .leading) {
                                        Capsule().fill(Color.white).frame(width: g.size.width * CGFloat(k < i ? 1 : k > i ? 0 : min(1, local / per)))
                                    }
                            }
                            .frame(height: 2.5)
                        }
                    }
                    .padding(.top, 14)
                    HStack {
                        Text(topic.title).font(.system(size: 14, weight: .semibold)).foregroundStyle(PS.ink2)
                        Spacer()
                        Button { dismiss() } label: { Image(systemName: "xmark").font(.system(size: 14, weight: .semibold)).foregroundStyle(.white).frame(width: 36, height: 36).glassCard(cornerRadius: 18) }
                    }
                    .padding(.top, 12)
                    Spacer()
                    Image(systemName: b.icon).font(.system(size: 34, weight: .ultraLight)).foregroundStyle(.white)
                        .shadow(color: b.tone.opacity(0.8), radius: 12)
                        .opacity(min(1, local / 0.6))
                        .offset(y: CGFloat(max(0, 0.6 - local)) * 20)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(b.big).font(.system(size: 72, weight: .thin, design: .rounded)).foregroundStyle(.white).minimumScaleFactor(0.5).lineLimit(1)
                            .shadow(color: b.tone.opacity(0.55), radius: 18)
                        if !b.unit.isEmpty { Text(b.unit).font(.system(size: 18, weight: .light)).foregroundStyle(PS.ink2) }
                    }
                    .padding(.top, 14)
                    .opacity(min(1, max(0, (local - 0.25) / 0.6)))
                    .blur(radius: CGFloat(max(0, 0.85 - local)) * 8)
                    Text(b.text).font(.system(size: 20, weight: .light)).foregroundStyle(.white.opacity(0.92)).fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 14)
                        .opacity(min(1, max(0, (local - 0.7) / 0.8)))
                    Spacer()
                    Text(i == topic.beats.count - 1 && local > per - 0.5 ? "" : "点屏幕跳到下一幕").font(.system(size: 12)).foregroundStyle(PS.ink3)
                        .frame(maxWidth: .infinity).padding(.bottom, 20)
                }
                .padding(.horizontal, 26)
                .frame(maxWidth: .infinity, alignment: .leading)
                .id(i)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                let next = Double(i + 1) * per
                if i + 1 >= topic.beats.count { dismiss() } else { skip += next - t }
            }
            .onChange(of: t >= Double(topic.beats.count) * per) { _, end in if end { dismiss() } }
        }
    }
}

// MARK: 月度回顾卡

struct MonthReviewSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var days: [DayRecord] = []
    @State private var image: Image?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    card.padding(.top, 10)
                    if let image {
                        ShareLink(item: image, preview: SharePreview("这个月的回顾", image: image)) {
                            Text("分享这张卡").font(.system(size: 16, weight: .semibold)).foregroundStyle(.black)
                                .frame(maxWidth: .infinity).frame(height: 50).background(Capsule().fill(silver))
                        }
                    }
                    Text("只写好好吃饭的天数，不写体重、不比较。").font(.system(size: 12)).foregroundStyle(PS.ink3)
                }
                .padding(20)
            }
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("这个月").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("完成") { dismiss() } } }
        }
        .tint(PS.red)
        .task {
            let month = String(AppModel.today.prefix(7))
            days = await Days5.load(model, 31).filter { $0.d.hasPrefix(month) }
            let r = ImageRenderer(content: card.frame(width: 360).padding(20).background(Color.black))
            r.scale = 3
            if let ui = r.uiImage { image = Image(uiImage: ui) }
        }
    }

    private var card: some View {
        let logged = days.filter(Days5.logged).count
        let ok = days.filter(Days5.ok).count
        let cost = days.filter(Days5.logged).map(\.e.cost)
        let avg = cost.isEmpty ? 0 : cost.reduce(0, +) / Double(cost.count)
        let m = Int(AppModel.today.dropFirst(5).prefix(2)) ?? 1
        return VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("\(m) 月").font(.system(size: 15, weight: .light)).foregroundStyle(PS.ink2)
                Spacer()
                Circle().fill(RadialGradient(colors: [.white, .white.opacity(0.1)], center: .center, startRadius: 0, endRadius: 10)).frame(width: 16, height: 16)
            }
            Text("这个月\n好好吃饭了 \(logged) 天").font(.system(size: 32, weight: .thin)).foregroundStyle(.white).lineSpacing(4)
            // 一天一颗光点：记了的亮，蛋白吃够的更亮
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                ForEach(1...31, id: \.self) { i in
                    let d = String(AppModel.today.prefix(7)) + String(format: "-%02d", i)
                    let r = days.first { $0.d == d }
                    Circle().fill(r.map { Days5.ok($0) } == true ? Color.white : r.map(Days5.logged) == true ? Color.white.opacity(0.4) : Color.white.opacity(0.07))
                        .frame(height: 16)
                        .shadow(color: r.map { Days5.ok($0) } == true ? .white.opacity(0.6) : .clear, radius: 4)
                }
            }
            HStack(spacing: 0) {
                stat("\(ok)", "天蛋白吃够", Color(hex: 0xff375f))
                stat("¥\(Fmt.n(avg))", "平均每天", Color(hex: 0x0a84ff))
            }
            Text("这个月也有好好照顾自己。").font(.system(size: 14, weight: .light)).foregroundStyle(PS.ink2)
            Text("饭票").font(.system(size: 11, weight: .medium)).foregroundStyle(PS.ink3)
        }
        .padding(24)
        .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(LinearGradient(colors: [Color(hex: 0x1c1c1e), Color(hex: 0x0b0b0c)], startPoint: .top, endPoint: .bottom)))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(LinearGradient(colors: [.white.opacity(0.35), .white.opacity(0.05)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 0.75))
    }
    private func stat(_ v: String, _ l: String, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(v).font(.system(size: 28, weight: .thin, design: .rounded)).foregroundStyle(.white).shadow(color: c.opacity(0.6), radius: 10)
            Capsule().fill(c).frame(width: 18, height: 2.5).shadow(color: c, radius: 3)
            Text(l).font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
