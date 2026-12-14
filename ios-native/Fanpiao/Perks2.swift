import SwiftUI
import AVFoundation

// MARK: - 6.1 每型专属功能 · 第二批（每型再加 1 个，都不用改引擎、不用服务器）
//
// ISTJ 固定档位       ISFJ 报平安卡          ESTJ 大字看板        ESFJ 一键分享菜单
// ISTP 工具箱页       ISFP 夜晚暖光          ESTP 能量条 + 记录音效 ESFP 每日惊喜一句话
// INTJ 假如模拟       INFJ 写给一个月后的自己 ENTJ 目标倒计时      ENFJ 带一句话的分享卡
// INTP 冷笑话管饭猫   INFP 管饭猫抱抱        ENTP 饭桌话题卡      ENFP 今日灵感
// 都放进 Perk（Perks.swift）里：自己类型的出现在首页那一排，「专属功能」里 16 型都能用。

enum Fun {
    /// 每日惊喜一句话（ESFP）：按日期挑，一天一句不重复
    static let surprises = [
        "今天的你，比昨天多吃了一口好好吃饭的决心",
        "据说按时吃饭的人，连自拍都更好看",
        "饭票今天也在偷偷给你的蛋白加油",
        "今天适合：吃一顿让自己开心的饭",
        "冷知识：鸡蛋是宿舍里性价比最高的快乐",
        "今天的饭票运势：大吉，宜加蛋",
        "你认真吃饭的样子，饭票都看见了",
        "今天也是被米饭爱着的一天",
        "奶茶说它想你了，三分糖就好",
        "今日份可爱已送达，请按时吃饭签收",
        "吃饱了才有力气可爱",
        "今天的目标：快乐 + 蛋白，两样都要",
    ]
    /// 冷笑话（INTP）
    static let jokes = [
        "蛋白不会自己走进你的肌肉，但它会在牛奶里等你",
        "鸡胸肉的人生信条：我很柴，但我很有用",
        "为什么鸡蛋不说谎？因为它们会被拆穿",
        "米饭说：别光顾着思考，碳水也是燃料",
        "你在写的 bug 可以等，饭不行",
        "热量守恒定律：没吃的饭不会消失，只会变成晚上的饿",
        "饭票的算法很简单：if 饿 { 吃 }",
    ]
    /// 今日灵感（ENFP）
    static let ideas = [
        ("彩虹碗", "今天挑 3 种颜色的菜放一盘：绿的青菜、橙的胡萝卜、白的豆腐"),
        ("早餐升级", "早餐多加一个水煮蛋，就是今天最简单的进步"),
        ("饭搭子日", "约一个朋友去吃没去过的窗口，评一评谁的更好吃"),
        ("宿舍小厨", "电煮锅煮两个蛋 + 一把青菜 + 一包即食鸡胸，10 分钟搞定"),
        ("奶茶交换", "今天的奶茶换成无糖豆浆，省下的钱存进梦想清单"),
        ("慢慢吃挑战", "开「慢慢吃」15 分钟，试试吃完是不是更饱"),
        ("新窗口探险", "去食堂一个从来没去过的窗口，点一个看起来最香的"),
    ]
    /// 饭桌话题卡（ENTP）：正面是问题，翻过来是答案
    static let talks: [(String, String)] = [
        ("一个鸡蛋大约多少蛋白？", "6–7 克。两个蛋差不多是一盒牛奶加半盒。"),
        ("为什么吃太快容易吃多？", "饱的信号从胃到大脑要 15–20 分钟，吃太快信号还没到就吃多了。"),
        ("全糖奶茶和三分糖差多少？", "一大杯差 150–250 千卡，差不多是一碗米饭。"),
        ("豆腐算不算优质蛋白？", "算。大豆蛋白的必需氨基酸比较全，便宜又好买。"),
        ("咖啡因多久才代谢一半？", "大约 5 小时。下午 4 点的咖啡，晚上 9 点还剩一半。"),
        ("运动后多久吃饭比较好？", "1–2 小时内吃一顿有蛋白、有主食的饭就行，不用卡分钟。"),
        ("米饭和面条哪个更顶饱？", "差不多。真正顶饱的是一起吃的蛋白和蔬菜。"),
        ("喝水能减肥吗？", "不能直接减，但口渴常被当成饿，先喝杯水能少吃点零食。"),
    ]
    static func dayIndex(_ n: Int) -> Int {
        let d = Int(Date().timeIntervalSince1970 / 86400 + 8.0 / 24)
        return ((d % n) + n) % n
    }
}

/// 「叮」一声（ESTP 记录音效）：代码合成的短音，跟别的声音混着放
enum Ding {
    private static var player: AVAudioPlayer?
    static func play() {
        guard let url = Bundle.main.url(forResource: "fp_ding", withExtension: "m4a") else { return }
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        player = try? AVAudioPlayer(contentsOf: url)
        player?.volume = 0.7
        player?.play()
    }
}

// MARK: 首页上的几条（按开关 / 类型出现）

struct HSPerks2: View {
    @Environment(AppModel.self) private var model
    let h: HomeVM
    @Binding var open: Perk?
    @AppStorage("fp.goalText") private var goalText = ""
    @AppStorage("fp.goalDate") private var goalDate = 0.0
    @AppStorage("fp.letterDate") private var letterDate = 0.0

    var body: some View {
        VStack(spacing: 10) {
            if Perk.hpBar.on { HPBar(h: h).transition(.depthDrop) }
            if Perk.surprise.on {
                PerkLine(icon: "sparkles", color: hx(0xff8a90), title: Fun.surprises[Fun.dayIndex(Fun.surprises.count)], sub: nil)
                    .transition(.depthDrop)
            }
            if Perk.countdown.on || (Persona.code == "ENTJ" && LaunchArgs.has("-fpMBTI")) {
                let days = goalDate > 0 ? max(0, Int(ceil((goalDate - Date().timeIntervalSince1970) / 86400))) : 56
                PerkLine(icon: "flag.checkered", color: hx(0x9a8cff),
                         title: "离「\(goalText.isEmpty ? "8 周增肌计划" : goalText)」还有 \(days) 天",
                         sub: goalDate > 0 ? "每天吃够蛋白，就是在往前走" : "点这里设你自己的目标和日期",
                         action: ("设", { open = .countdown }))
            }
            if letterDate > 0, Date().timeIntervalSince1970 - letterDate > 30 * 86400 || LaunchArgs.has("-fpLetterBack") {
                PerkLine(icon: "envelope.badge.fill", color: hx(0x9a8cff), title: "一个月前的你给你写了一封信", sub: "现在可以拆开看了",
                         action: ("拆开", { open = .futureLetter }))
                    .shimmer()
            }
            if Perk.idea.on {
                let i = Fun.ideas[Fun.dayIndex(Fun.ideas.count)]
                PerkLine(icon: "lightbulb.fill", color: hx(0x7fd6c2), title: "今日灵感：\(i.0)", sub: i.1, action: ("看", { open = .idea }))
            }
        }
    }
}

/// 首页上的一条（和 Perks 里的样子一样）
struct PerkLine: View {
    let icon: String
    let color: Color
    let title: String
    let sub: String?
    var action: (String, () -> Void)? = nil
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 15, weight: .bold)).foregroundStyle(color)
                .frame(width: 32, height: 32).background(color.opacity(0.15), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 14, weight: .heavy)).foregroundStyle(.white).lineLimit(2)
                if let sub { Text(sub).font(.system(size: 11.5)).foregroundStyle(PS.ink2).lineLimit(2) }
            }
            Spacer(minLength: 0)
            if let a = action {
                Button(a.0, action: a.1).font(.system(size: 12.5, weight: .heavy)).foregroundStyle(.white)
                    .padding(.horizontal, 11).frame(height: 28).glassCapsule()
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .glassCard(cornerRadius: 18, tint: color.opacity(0.08))
        .depthTilt(3)
    }
}

/// ESTP 能量条：蛋白像游戏血条一样，一格一格填满
struct HPBar: View {
    let h: HomeVM
    @State private var shown = false
    var body: some View {
        let frac = min(1, h.eaten.p / max(1, h.T.protein))
        let cells = 20
        let lit = Int((frac * Double(cells)).rounded(.down))
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("蛋白 HP").font(.system(size: 13, weight: .black, design: .rounded)).foregroundStyle(Look.ti ? PS.pro : PS.red)
                Spacer()
                Text("\(Fmt.n(h.eaten.p)) / \(Fmt.n(h.T.protein))").font(.system(size: 13, weight: .heavy, design: .monospaced)).foregroundStyle(.white)
                    .contentTransition(.numericText())
            }
            HStack(spacing: 3) {
                ForEach(0..<cells, id: \.self) { i in
                    let on = i < lit && shown
                    RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                        .fill(on ? (Look.ti ? PS.pro : (frac >= 1 ? PS.pro : PS.red)) : Color.white.opacity(0.08))
                        .frame(height: 14)
                        .rotation3DEffect(.degrees(on ? 0 : 70), axis: (1, 0, 0), perspective: 0.5)
                        .shadow(color: on ? (Look.ti ? PS.pro : PS.red).opacity(0.5) : .clear, radius: 4)
                        .animation(.spring(response: 0.4, dampingFraction: 0.6).delay(Double(i) * 0.03), value: on)
                }
            }
            Text(frac >= 1 ? "满血！今天的蛋白拿下了" : "还差 \(Fmt.n(max(0, h.T.protein - h.eaten.p)))g，下一顿回血")
                .font(.system(size: 11.5, weight: .bold)).foregroundStyle(PS.ink2)
        }
        .padding(12)
        .glassCard(cornerRadius: 18)
        .depthTilt(4, shine: true, radius: 18)
        .onAppear { shown = true }
    }
}

// MARK: 各功能的页

struct FixedTierView: View {
    @Environment(AppModel.self) private var model
    @AppStorage("fp.fixedTier") private var fixed = ""
    @State private var t: TiersVM?
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("选一档以后，每天早上不用再选，直接按这一档排。想换随时回来改。").font(.system(size: 13)).foregroundStyle(PS.ink2)
            ForEach(t?.tiers ?? []) { x in
                row(x.key, x.n, "约 ¥\(Fmt.n(x.cash)) · 蛋白 \(Fmt.n(x.p))g")
            }
            if t == nil { row("save", "省钱版", ""); row("even", "刚好", ""); row("treat", "吃好点", "") }
            if let s = t?.same { row(s.key, s.n, "约 ¥\(Fmt.n(s.cash)) · 蛋白 \(Fmt.n(s.p))g") } else if t == nil { row("same", "和昨天一样", "") }
            row("", "不固定（每天早上自己选）", "")
        }
        .task { t = await model.tiers() }
    }
    private func row(_ k: String, _ n: String, _ s: String) -> some View {
        Button { withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { fixed = k } } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(n).font(.system(size: 16, weight: .heavy)).foregroundStyle(.white)
                    if !s.isEmpty { Text(s).font(.system(size: 12)).foregroundStyle(PS.ink2) }
                }
                Spacer()
                Image(systemName: fixed == k ? "checkmark.circle.fill" : "circle").font(.system(size: 22)).foregroundStyle(fixed == k ? PS.red : PS.ink3)
                    .symbolEffect(.bounce, value: fixed == k)
            }
            .padding(14).glassCard(cornerRadius: 18, interactive: true)
        }
        .buttonStyle(.press(0.97))
    }
}

/// ISFJ 报平安卡 / ENFJ 带一句话的分享卡：同一张卡，开头那句话不一样
struct MessageCardView: View {
    @Environment(AppModel.self) private var model
    let presets: [String]
    let title: String
    @State private var msg: String
    @State private var image: Image?

    init(presets: [String], title: String) {
        self.presets = presets
        self.title = title
        _msg = State(initialValue: presets.first ?? "")
    }

    var body: some View {
        VStack(spacing: 14) {
            card.depthTilt(10, shine: true, radius: 26)
            PerkChips(items: presets) { msg = $0 }
            TextField("自己写一句", text: $msg, axis: .vertical).font(.system(size: 15)).padding(12).glassCard(cornerRadius: 16)
            if let image {
                ShareLink(item: image, preview: SharePreview(title, image: image)) {
                    Label("发出去", systemImage: "paperplane.fill").font(.system(size: 16, weight: .heavy)).foregroundStyle(PS.onRed)
                        .frame(maxWidth: .infinity).frame(height: 50).background(PS.red, in: Capsule())
                }
            }
        }
        .task(id: msg) {
            let r = ImageRenderer(content: card.frame(width: 340))
            r.scale = 3
            if let ui = r.uiImage { image = Image(uiImage: ui) }
        }
    }

    private var card: some View {
        let h = model.home
        let done = h?.meals.filter { m in !m.items.isEmpty && m.items.allSatisfy(\.done) }.count ?? 0
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title).font(.system(size: 13, weight: .heavy)).foregroundStyle(hx(0xfec500))
                Spacer()
                Text(PF.date(h?.date ?? AppModel.today)).font(.system(size: 12, weight: .bold)).foregroundStyle(.white.opacity(0.5))
            }
            Text(msg).font(.system(size: 22, weight: .heavy, design: .rounded)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 18) {
                stat("\(done)", "顿好好吃了")
                stat("\(Fmt.n(h?.eaten.p ?? 0))g", "蛋白")
                stat("\(Int(h?.streak ?? 0))", "天连着记")
            }
            HStack {
                Text("饭票 · fanpiao").font(.system(size: 11, weight: .heavy)).foregroundStyle(.white.opacity(0.4))
                Spacer()
                OrbView(size: 44).frame(width: 64)
            }
        }
        .padding(20)
        .background(LinearGradient(colors: [hx(0x2c2c2e), hx(0x111113)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(hx(0xfec500).opacity(0.5), lineWidth: 1.2))
    }

    private func stat(_ v: String, _ n: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(v).font(.system(size: 22, weight: .black, design: .rounded)).foregroundStyle(hx(0xfec500))
            Text(n).font(.system(size: 11, weight: .bold)).foregroundStyle(.white.opacity(0.6))
        }
    }
}

/// ESTJ 大字看板：四个数字放到最大
struct BoardView: View {
    let h: HomeVM
    var body: some View {
        let done = h.meals.filter { m in !m.items.isEmpty && m.items.allSatisfy(\.done) }.count
        let all = h.meals.filter { !$0.items.isEmpty && !$0.skip }.count
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            big("蛋白", "\(Fmt.n(h.eaten.p))", "/ \(Fmt.n(h.T.protein)) g", h.eaten.p >= h.T.protein - 2 ? PS.pro : PS.red)
            big("热量", "\(Fmt.n(h.eaten.kcal))", "/ \(Fmt.n(h.T.kcal)) 千卡", .white)
            big("饭钱", "¥\(Fmt.n(h.eaten.cost))", "/ ¥\(Fmt.n(h.budget))", h.eaten.cost > h.budget + 0.01 ? PS.warn : .white)
            big("已吃", "\(done)", "/ \(all) 顿", PS.red)
        }
    }
    private func big(_ n: String, _ v: String, _ s: String, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(n).font(.system(size: 14, weight: .bold)).foregroundStyle(PS.ink2)
            Text(v).font(.system(size: 52, weight: .black, design: .rounded)).foregroundStyle(c).minimumScaleFactor(0.5).lineLimit(1)
            Text(s).font(.system(size: 13, weight: .semibold)).foregroundStyle(PS.ink3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .glassCard(cornerRadius: 22)
        .depthTilt(6, shine: true, radius: 22)
    }
}

/// ESFJ 一键分享菜单：室友问「吃啥」时直接发过去
struct ShareMenuView: View {
    let h: HomeVM
    var body: some View {
        let lines = h.meals.filter { !$0.items.isEmpty && !$0.skip }.map { m in
            "\(m.name)：\(m.items.prefix(4).map { "\($0.n) \($0.qtyText)" }.joined(separator: "、"))\(m.items.allSatisfy(\.done) ? "（吃过了）" : "")"
        }
        let text = "今天吃什么？饭票帮我排的：\n" + lines.joined(separator: "\n") + "\n一起去吗～"
        VStack(alignment: .leading, spacing: 12) {
            Text(text).font(.system(size: 15)).foregroundStyle(.white).padding(14).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 18)
            ShareLink(item: text) {
                Label("发给室友", systemImage: "bubble.left.and.bubble.right.fill").font(.system(size: 16, weight: .heavy)).foregroundStyle(PS.onRed)
                    .frame(maxWidth: .infinity).frame(height: 50).background(PS.red, in: Capsule())
            }
        }
    }
}

/// ISTP 工具箱页：所有计算器放一页
struct ToolboxView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            tool("chart.bar.xaxis", "每元蛋白", .value)
            tool("cup.and.saucer.fill", "奶茶计算", .tea)
            tool("archivebox.fill", "囤货柜", .stock)
            tool("magnifyingglass", "食物库", .foods)
            tool("drop.fill", "喝水和补剂", .drinks(0))
            tool("book.fill", "饭票学堂", .school)
        }
    }
    private func tool(_ icon: String, _ n: String, _ r: Route) -> some View {
        Button {
            dismiss()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { model.route = r }
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: icon).font(.system(size: 22, weight: .bold)).foregroundStyle(PS.red)
                Text(n).font(.system(size: 15, weight: .heavy)).foregroundStyle(.white)
            }
            .frame(maxWidth: .infinity, alignment: .leading).frame(height: 96)
            .padding(.horizontal, 14)
            .glassCard(cornerRadius: 20, interactive: true)
            .depthTilt(5)
        }
        .buttonStyle(.press(0.95))
    }
}

/// INTJ 假如模拟：每天多花几块钱，能多吃多少蛋白
struct WhatIfView: View {
    @State private var yuan = 5.0
    var body: some View {
        // 宿舍能买到的每块钱蛋白：鸡蛋约 8g/元、即食鸡胸约 5.8、牛奶约 3.2
        let opts: [(String, Double)] = [("全买鸡蛋", 8.1), ("全买即食鸡胸", 5.8), ("全买牛奶", 3.2)]
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("每天多花").foregroundStyle(PS.ink2)
                Text("¥\(Int(yuan))").font(.system(size: 34, weight: .black, design: .rounded)).foregroundStyle(PS.red).contentTransition(.numericText())
            }
            Slider(value: $yuan, in: 1...20, step: 1).tint(PS.red)
            ForEach(opts, id: \.0) { o in
                let g = yuan * o.1
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(o.0).font(.system(size: 15, weight: .heavy)).foregroundStyle(.white)
                        Spacer()
                        Text("+\(Int(g))g / 天 · +\(Int(g * 7))g / 周").font(.system(size: 13, weight: .heavy, design: .rounded)).foregroundStyle(PS.pro)
                            .contentTransition(.numericText())
                    }
                    GeometryReader { geo in
                        Capsule().fill(.white.opacity(0.07)).overlay(alignment: .leading) {
                            Capsule().fill(PS.pro).frame(width: geo.size.width * min(1, g / 162))
                        }
                    }
                    .frame(height: 8)
                }
                .padding(14).glassCard(cornerRadius: 18)
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: yuan)
            Text("按宿舍常见的价格估算：鸡蛋 ¥0.8 一个约 6.5g，即食鸡胸 ¥4 一包约 23g，牛奶 ¥2.5 一盒约 8g。").font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
    }
}

/// INFJ 写给一个月后的自己
struct FutureLetterView: View {
    @AppStorage("fp.letterText") private var text = ""
    @AppStorage("fp.letterDate") private var date = 0.0
    @State private var draft = ""
    var body: some View {
        let ready = date > 0 && (Date().timeIntervalSince1970 - date > 30 * 86400 || LaunchArgs.has("-fpLetterBack"))
        VStack(alignment: .leading, spacing: 12) {
            if ready {
                Text("一个月前（\(Self.day(date))）的你写道：").font(.system(size: 14, weight: .bold)).foregroundStyle(PS.ink2)
                Text(text).font(.system(size: 18, weight: .semibold)).foregroundStyle(hx(0x3a2a20))
                    .padding(18).frame(maxWidth: .infinity, alignment: .leading)
                    .background(hx(0xf3e3c3), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .depthTilt(8, shine: true, radius: 18)
                Button("再写一封") { date = 0; text = ""; draft = "" }
                    .font(.system(size: 15, weight: .heavy)).foregroundStyle(.white).padding(.horizontal, 18).frame(height: 44).glassCapsule()
            } else if date > 0 {
                let left = max(1, 30 - Int((Date().timeIntervalSince1970 - date) / 86400))
                Text("信已经封好了，\(left) 天后饭票会拿给你看。").font(.system(size: 16, weight: .heavy)).foregroundStyle(.white)
                Image(systemName: "envelope.fill").font(.system(size: 64)).foregroundStyle(PS.red).frame(maxWidth: .infinity).padding(.vertical, 20)
                    .symbolEffect(.pulse)
            } else {
                Text("想对一个月后的自己说什么？比如这个月想怎么照顾自己、现在的心情。").font(.system(size: 13)).foregroundStyle(PS.ink2)
                TextField("亲爱的一个月后的我：", text: $draft, axis: .vertical).lineLimit(5...10)
                    .font(.system(size: 16)).padding(14).glassCard(cornerRadius: 18)
                Button {
                    guard !draft.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.75)) { text = draft; date = Date().timeIntervalSince1970 }
                } label: {
                    Label("封好，一个月后再看", systemImage: "envelope.fill").font(.system(size: 16, weight: .heavy)).foregroundStyle(PS.onRed)
                        .frame(maxWidth: .infinity).frame(height: 50).background(PS.red, in: Capsule())
                }
                .buttonStyle(.press(0.96))
            }
        }
    }
    static func day(_ t: Double) -> String {
        let f = DateFormatter(); f.dateFormat = "M 月 d 日"
        return f.string(from: Date(timeIntervalSince1970: t))
    }
}

/// ENTJ 目标倒计时
struct CountdownView: View {
    @AppStorage("fp.goalText") private var goalText = ""
    @AppStorage("fp.goalDate") private var goalDate = 0.0
    @State private var d = Date().addingTimeInterval(56 * 86400)
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("目标，比如：8 周增肌 2 公斤", text: $goalText).font(.system(size: 16, weight: .semibold)).padding(14).glassCard(cornerRadius: 16)
            DatePicker("哪天达到", selection: $d, in: Date()..., displayedComponents: .date)
            Button {
                withAnimation { goalDate = d.timeIntervalSince1970 }
            } label: {
                Label("开始倒计时", systemImage: "flag.checkered").font(.system(size: 16, weight: .heavy)).foregroundStyle(PS.onRed)
                    .frame(maxWidth: .infinity).frame(height: 50).background(PS.red, in: Capsule())
            }
            .buttonStyle(.press(0.96))
            if goalDate > 0 {
                Button("取消倒计时") { goalDate = 0 }.font(.system(size: 14, weight: .bold)).foregroundStyle(PS.ink2)
            }
        }
        .onAppear { if goalDate > 0 { d = Date(timeIntervalSince1970: goalDate) } }
    }
}

/// ENTP 饭桌话题卡：点一下翻过来（3D）看答案，左右换一张
struct TalkCardsView: View {
    @State private var i = Fun.dayIndex(Fun.talks.count)
    @State private var flipped = false
    var body: some View {
        let t = Fun.talks[i % Fun.talks.count]
        VStack(spacing: 16) {
            ZStack {
                face(t.0, "点一下看答案", front: true).modifier(FlipFace(back: false))
                face(t.1, "饭桌冷知识", front: false).rotation3DEffect(.degrees(180), axis: (0, 1, 0)).modifier(FlipFace(back: true))
            }
            .frame(height: 230)
            .modifier(FlipRotate(angle: flipped ? 180 : 0))
            .onTapGesture { withAnimation(.spring(response: 0.6, dampingFraction: 0.75)) { flipped.toggle() } }
            .id(i)
            .transition(.asymmetric(insertion: .modifier(active: Tilt3D(y: -80, s: 0.8, o: 0), identity: Tilt3D()),
                                    removal: .modifier(active: Tilt3D(y: 80, s: 0.8, o: 0), identity: Tilt3D())))
            HStack {
                Button { next(-1) } label: { Image(systemName: "chevron.left").frame(width: 50, height: 44).glassCapsule() }
                Spacer()
                Text("\(i % Fun.talks.count + 1) / \(Fun.talks.count)").font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(PS.ink2)
                Spacer()
                Button { next(1) } label: { Image(systemName: "chevron.right").frame(width: 50, height: 44).glassCapsule() }
            }
            .foregroundStyle(.white)
        }
        .sensoryFeedback(.impact(weight: .light), trigger: flipped)
    }
    private func next(_ d: Int) {
        withAnimation(.spring(response: 0.55, dampingFraction: 0.8)) {
            flipped = false
            i = (i + d + Fun.talks.count) % Fun.talks.count
        }
    }
    private func face(_ s: String, _ k: String, front: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(k).font(.system(size: 12, weight: .heavy)).foregroundStyle(front ? hx(0xfec500) : .black.opacity(0.6))
            Text(s).font(.system(size: 22, weight: .heavy, design: .rounded)).foregroundStyle(front ? .white : .black)
            Spacer()
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(front ? AnyShapeStyle(LinearGradient(colors: [hx(0x2c2c2e), hx(0x111113)], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(hx(0xfec500)),
                    in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(.white.opacity(0.15), lineWidth: 1))
    }
}

/// ENFP 今日灵感：一张会翻开的卡
struct IdeaView: View {
    @State private var open = false
    var body: some View {
        let i = Fun.ideas[Fun.dayIndex(Fun.ideas.count)]
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 12) {
                Text("今日灵感").font(.system(size: 12, weight: .heavy)).foregroundStyle(hx(0x7fd6c2))
                Text(i.0).font(.system(size: 30, weight: .black, design: .rounded)).foregroundStyle(.white)
                Text(i.1).font(.system(size: 16, weight: .semibold)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
            }
            .padding(22).frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(cornerRadius: 26, tint: hx(0x7fd6c2).opacity(0.12))
            .rotation3DEffect(.degrees(open ? 0 : -90), axis: (1, 0, 0), anchor: .top, perspective: 0.5)
            .opacity(open ? 1 : 0)
            Text("每天一个，明天换新的").font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
        .onAppear { withAnimation(.spring(response: 0.7, dampingFraction: 0.7).delay(0.2)) { open = true } }
    }
}

/// 开关类的说明（打开 / 关上就好）
struct PerkToggleView: View {
    let perk: Perk
    @State private var on: Bool
    init(perk: Perk) { self.perk = perk; _on = State(initialValue: perk.on) }
    var body: some View {
        Toggle(isOn: Binding(get: { on }, set: { on = $0; UserDefaults.standard.set($0, forKey: perk.key) })) {
            Text(on ? "已打开" : "打开").font(.system(size: 16, weight: .heavy))
        }
        .padding(14).glassCard(cornerRadius: 18)
        .tint(PS.red)
    }
}
