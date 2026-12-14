import SwiftUI
import UserNotifications

// MARK: - 6.2 每型专属功能 · 第三批（每型再加 1 个；都只在手机上算，不用服务器、不改引擎）
//
// ISTJ 备份提醒        ISFJ 心安清单        ESTJ 三项指标        ESFJ 室友口味备忘
// ISTP 补剂计算        ISFP 心情日签        ESTP 3 秒周报        ESFP 抽签吃什么
// INTJ 目标拆解树      INFJ 1 分钟正念吃饭  ENTJ 作战计划        ENFJ 约饭卡
// INTP 食物对比        INFP 梦想菜单        ENTP 猜价格          ENFP 小目标拆分

enum Fun3 {
    /// 心情日签：一天一句温柔的话
    static let signs = [
        "今天也不用完美，好好吃一顿就很好",
        "认真吃饭的人，运气不会太差",
        "慢一点也没关系，你一直在往前走",
        "今天的你，值得一顿热乎的饭",
        "累了就先吃饭，剩下的交给明天",
        "被好好照顾的胃，会让心也软一点",
        "今天的努力，明天的你会感谢",
        "饭要热着吃，话要好好说",
        "吃饱了，就有力气喜欢这个世界",
        "你不需要很厉害，按时吃饭就很棒了",
    ]
    /// 抽签吃什么：学校附近常见的
    static let lots: [(String, String)] = [
        ("黄焖鸡米饭", "鸡腿肉 + 米饭，蛋白够，汤别全拌"), ("牛肉面", "加一份牛肉，面少一点"),
        ("食堂两荤一素", "一荤选鸡或鱼，最稳的一顿"), ("麻辣香锅", "多点肉和豆制品，少点丸子"),
        ("沙县拌面 + 蒸饺", "便宜顶饱，加个卤蛋"), ("煎饼果子", "加蛋加里脊，配一盒牛奶"),
        ("盖浇饭", "选番茄鸡蛋或土豆牛肉"), ("轻食沙拉", "要加鸡胸，不然吃不饱"),
        ("馄饨 + 茶叶蛋", "暖胃，蛋白靠两个蛋"), ("石锅拌饭", "让老板多打一个蛋"),
    ]
    /// 猜价格（大学附近的常见价，仅供玩）
    static let prices: [(String, Double)] = [
        ("黄焖鸡米饭（中份）", 18), ("兰州牛肉面", 15), ("煎饼果子（加蛋）", 8), ("麻辣香锅（一人份）", 28),
        ("沙县拌面", 7), ("食堂两荤一素", 12), ("即食鸡胸一包", 6), ("全糖奶茶（大杯）", 16),
        ("一盒纯牛奶", 3), ("茶叶蛋一个", 1.5),
    ]
    /// 食物对比：每 100 克（常见值，仅供参考）
    struct Food: Hashable { let n: String; let p: Double; let k: Double; let yuan: Double }
    static let foods: [Food] = [
        Food(n: "鸡胸肉", p: 23, k: 118, yuan: 2.4), Food(n: "鸡蛋", p: 13, k: 144, yuan: 1.3),
        Food(n: "纯牛奶", p: 3.2, k: 65, yuan: 1.0), Food(n: "北豆腐", p: 12, k: 116, yuan: 0.8),
        Food(n: "牛肉", p: 20, k: 125, yuan: 6.0), Food(n: "米饭", p: 2.6, k: 116, yuan: 0.3),
        Food(n: "乳清蛋白粉", p: 78, k: 380, yuan: 12), Food(n: "花生", p: 25, k: 567, yuan: 2.0),
    ]
}

// MARK: ISTJ 备份提醒

struct BackupRemindView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @AppStorage("fp.backupRemind") private var on = false
    @AppStorage("fp.lastBackup") private var last = 0.0
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                Image(systemName: "externaldrive.fill.badge.checkmark").font(.system(size: 28, weight: .bold)).foregroundStyle(PS.red)
                    .frame(width: 58, height: 58).background(PS.red.opacity(0.14), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .depthTilt(10)
                VStack(alignment: .leading, spacing: 3) {
                    Text(last > 0 ? "上次备份：\(FutureLetterView.day(last))" : "还没备份过").font(.system(size: 17, weight: .heavy)).foregroundStyle(.white)
                    Text("换手机、重装前存一份，数据才不会丢").font(.system(size: 12.5)).foregroundStyle(PS.ink2)
                }
            }
            .padding(14).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 20)
            Toggle(isOn: Binding(get: { on }, set: { v in on = v; Self.schedule(v) })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("每月 1 号晚上 8 点提醒我").font(.system(size: 15, weight: .bold))
                    Text("只提醒，不会自己上传到哪里").font(.system(size: 12)).foregroundStyle(PS.ink2)
                }
            }
            .padding(14).glassCard(cornerRadius: 18).tint(PS.red)
            Button {
                last = Date().timeIntervalSince1970
                dismiss()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { model.route = .backup }
            } label: {
                Label("现在备份一份", systemImage: "square.and.arrow.down.fill").font(.system(size: 16, weight: .heavy)).foregroundStyle(PS.onRed)
                    .frame(maxWidth: .infinity).frame(height: 50).background(PS.red, in: Capsule())
            }
            .buttonStyle(.press(0.96))
        }
    }
    static func schedule(_ on: Bool) {
        let c = UNUserNotificationCenter.current()
        c.removePendingNotificationRequests(withIdentifiers: ["fp.backup"])
        guard on else { return }
        c.requestAuthorization(options: [.alert, .sound]) { ok, _ in
            guard ok else { return }
            let x = UNMutableNotificationContent()
            x.title = "该备份啦"
            x.body = "这个月的饭票数据存一份，换手机也不怕丢。"
            var d = DateComponents(); d.day = 1; d.hour = 20
            c.add(UNNotificationRequest(identifier: "fp.backup", content: x, trigger: UNCalendarNotificationTrigger(dateMatching: d, repeats: true)))
        }
    }
}

// MARK: ISFJ 心安清单：柜子里的东西还够吃几天

struct CalmListView: View {
    @Environment(AppModel.self) private var model
    @State private var s: StockVM?
    @State private var shown = false
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let s, !s.items.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("柜子里的蛋白够吃").font(.system(size: 14, weight: .bold)).foregroundStyle(PS.ink2)
                    Text("\(Fmt.n(s.proteinDays))").font(.system(size: 38, weight: .black, design: .rounded)).foregroundStyle(PS.red)
                    Text("天").font(.system(size: 14, weight: .bold)).foregroundStyle(PS.ink2)
                }
                ForEach(Array(s.items.prefix(8).enumerated()), id: \.element.id) { i, it in
                    let frac = min(1, it.days / 14)
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(it.n).font(.system(size: 15, weight: .heavy)).foregroundStyle(.white)
                            Spacer()
                            Text(it.days >= 99 ? "很多" : "还够 \(Fmt.n(it.days)) 天").font(.system(size: 13, weight: .heavy, design: .rounded))
                                .foregroundStyle(it.days <= 3 ? PS.warn : PS.ink2)
                        }
                        GeometryReader { g in
                            Capsule().fill(.white.opacity(0.07)).overlay(alignment: .leading) {
                                Capsule().fill(it.days <= 3 ? PS.warn : PS.red).frame(width: shown ? g.size.width * frac : 0)
                            }
                        }
                        .frame(height: 8)
                    }
                    .padding(14).glassCard(cornerRadius: 18)
                    .rotation3DEffect(.degrees(shown ? 0 : -70), axis: (x: 1, y: 0, z: 0), anchor: .top, perspective: 0.5)
                    .opacity(shown ? 1 : 0)
                    .animation(.spring(response: 0.55, dampingFraction: 0.78).delay(Double(i) * 0.05), value: shown)
                }
                Text("剩 3 天以内的标成橙色，记得下次补货。").font(.system(size: 12)).foregroundStyle(PS.ink3)
            } else if s != nil {
                Text("柜子是空的。去「我的 → 囤货柜」放进去，这里就能看到还够吃几天。").font(.system(size: 14)).foregroundStyle(PS.ink2)
                    .padding(14).glassCard(cornerRadius: 18)
            } else {
                ProgressView().tint(.white).frame(maxWidth: .infinity).padding(30)
            }
        }
        .task {
            s = await model.stock()
            try? await Task.sleep(for: .milliseconds(80))
            shown = true
        }
    }
}

// MARK: ESTJ 三项指标

struct ThreeGaugesView: View {
    let h: HomeVM
    @State private var shown = false
    var body: some View {
        let p = min(1, h.eaten.p / max(1, h.T.protein))
        let b = h.budget > 0 ? h.eaten.cost / h.budget : 0
        let w = (h.week ?? 0) / 7
        VStack(spacing: 14) {
            HStack(spacing: 10) {
                gauge("蛋白达标", p, "\(Int(p * 100))%", PS.red)
                gauge("预算用了", min(1, b), "\(Int(b * 100))%", b > 1 ? PS.warn : .white)
                gauge("本周吃够", w, "\(Fmt.n(h.week ?? 0))/7", PS.red)
            }
            Text(verdict(p: p, b: b, w: w)).font(.system(size: 14, weight: .bold)).foregroundStyle(PS.ink2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14).glassCard(cornerRadius: 18)
        }
        .onAppear { withAnimation(.spring(response: 0.9, dampingFraction: 0.8).delay(0.15)) { shown = true } }
    }
    private func gauge(_ n: String, _ v: Double, _ t: String, _ c: Color) -> some View {
        VStack(spacing: 8) {
            ZStack {
                Circle().stroke(.white.opacity(0.08), lineWidth: 10)
                Circle().trim(from: 0, to: shown ? max(0.001, v) : 0.001)
                    .stroke(c, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: c.opacity(0.4), radius: 6)
                Text(t).font(.system(size: 17, weight: .black, design: .rounded)).foregroundStyle(.white).minimumScaleFactor(0.6)
            }
            .frame(width: 86, height: 86)
            Text(n).font(.system(size: 12.5, weight: .bold)).foregroundStyle(PS.ink2)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 14)
        .glassCard(cornerRadius: 20)
        .depthTilt(7, shine: true, radius: 20)
    }
    private func verdict(p: Double, b: Double, w: Double) -> String {
        if p >= 0.98 && b <= 1 { return "今天三项都在线：蛋白够了，钱也没超。" }
        if b > 1 { return "钱超了一点：下一顿挑便宜的那档就能拉回来。" }
        if p < 0.5 { return "蛋白还差一半：下一顿加一个蛋或一盒奶。" }
        return "按计划走就行，下一顿吃完蛋白就差不多了。"
    }
}

// MARK: ESFJ 室友口味备忘

struct RoommateNotesView: View {
    @AppStorage("fp.roommates") private var raw = ""
    @State private var name = ""
    @State private var note = ""
    private var list: [(String, String)] {
        raw.split(separator: "\n").compactMap { l in
            let p = l.split(separator: "|", maxSplits: 1).map(String.init)
            return p.count == 2 ? (p[0], p[1]) : nil
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("一起点外卖、带饭时看一眼：谁不吃辣、谁不吃香菜。").font(.system(size: 13)).foregroundStyle(PS.ink2)
            ForEach(Array(list.enumerated()), id: \.offset) { i, r in
                HStack(spacing: 12) {
                    Text(String(r.0.prefix(1))).font(.system(size: 18, weight: .black, design: .rounded)).foregroundStyle(PS.onRed)
                        .frame(width: 40, height: 40).background(PS.red, in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text(r.0).font(.system(size: 15, weight: .heavy)).foregroundStyle(.white)
                        Text(r.1).font(.system(size: 13)).foregroundStyle(PS.ink2)
                    }
                    Spacer()
                    Button { remove(i) } label: { Image(systemName: "xmark").font(.system(size: 12, weight: .bold)).foregroundStyle(PS.ink3).frame(width: 30, height: 30) }
                }
                .padding(12).glassCard(cornerRadius: 18)
                .transition(.depthPop)
            }
            HStack(spacing: 8) {
                TextField("名字", text: $name).frame(width: 84)
                TextField("不吃什么，比如：不吃辣、不吃香菜", text: $note)
            }
            .font(.system(size: 15)).padding(12).glassCard(cornerRadius: 16)
            Button {
                let n = name.trimmingCharacters(in: .whitespaces), t = note.trimmingCharacters(in: .whitespaces)
                guard !n.isEmpty, !t.isEmpty else { return }
                withAnimation(.spring(response: 0.45, dampingFraction: 0.78)) {
                    raw = (raw.isEmpty ? "" : raw + "\n") + n.replacingOccurrences(of: "|", with: " ") + "|" + t.replacingOccurrences(of: "\n", with: " ")
                }
                name = ""; note = ""
            } label: {
                Label("记下来", systemImage: "plus").font(.system(size: 16, weight: .heavy)).foregroundStyle(PS.onRed)
                    .frame(maxWidth: .infinity).frame(height: 48).background(PS.red, in: Capsule())
            }
            .buttonStyle(.press(0.96))
        }
    }
    private func remove(_ i: Int) {
        var l = raw.split(separator: "\n").map(String.init)
        guard l.indices.contains(i) else { return }
        l.remove(at: i)
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { raw = l.joined(separator: "\n") }
    }
}

// MARK: ISTP 补剂计算

struct SuppCalcView: View {
    let h: HomeVM
    @State private var kg: Double
    init(h: HomeVM) { self.h = h; _kg = State(initialValue: h.profile?.weight ?? 65) }
    var body: some View {
        let gap = max(0, h.T.protein - h.eaten.p)
        let scoops = gap / 24
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("体重").foregroundStyle(PS.ink2)
                Text("\(Int(kg)) kg").font(.system(size: 30, weight: .black, design: .rounded)).foregroundStyle(PS.red).contentTransition(.numericText())
            }
            Slider(value: $kg, in: 40...120, step: 1).tint(PS.red)
            row("pills.fill", "肌酸", "每天 \(kg >= 80 ? 5 : 3)–5 克", "一平勺约 5 克，什么时候吃都行，重要的是天天吃")
            row("drop.fill", "蛋白粉", scoops < 0.25 ? "今天不用" : "今天还可以 \(String(format: "%.1f", min(scoops, 3))) 勺",
                "按今天还差 \(Fmt.n(gap))g 蛋白算，一勺约 24g；能吃饭补的先吃饭")
            row("drop.halffull", "喝水", "每天约 \(Int(kg * 30 / 100) * 100) 毫升", "体重 × 30 毫升，练了再多喝一杯")
            Text("这些是一般建议，不是医嘱；有肾脏问题或在吃药，先问医生。").font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: kg)
    }
    private func row(_ icon: String, _ n: String, _ v: String, _ s: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).font(.system(size: 18, weight: .bold)).foregroundStyle(PS.red)
                .frame(width: 40, height: 40).background(PS.red.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(n).font(.system(size: 15, weight: .heavy)).foregroundStyle(.white)
                    Spacer()
                    Text(v).font(.system(size: 14, weight: .heavy, design: .rounded)).foregroundStyle(PS.red).contentTransition(.numericText())
                }
                Text(s).font(.system(size: 12.5)).foregroundStyle(PS.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14).glassCard(cornerRadius: 18)
    }
}

// MARK: ISFP 心情日签（一张会翻过来的卡，可以存下来）

struct DailySignView: View {
    @State private var flipped = false
    @State private var image: Image?
    var body: some View {
        let s = Fun3.signs[Fun.dayIndex(Fun3.signs.count)]
        VStack(spacing: 14) {
            ZStack {
                back.opacity(flipped ? 0 : 1)
                front(s).opacity(flipped ? 1 : 0).rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
            }
            .frame(height: 300)
            .rotation3DEffect(.degrees(flipped ? 180 : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
            .depthTilt(6, shine: true, radius: 28)
            .onTapGesture { withAnimation(.spring(response: 0.7, dampingFraction: 0.75)) { flipped.toggle() } }
            if flipped, let image {
                ShareLink(item: image, preview: SharePreview("今天的日签", image: image)) {
                    Label("存下来 / 发出去", systemImage: "square.and.arrow.up").font(.system(size: 15, weight: .heavy)).foregroundStyle(PS.onRed)
                        .frame(maxWidth: .infinity).frame(height: 48).background(PS.red, in: Capsule())
                }
                .transition(.depthDrop)
            }
        }
        .task {
            let r = ImageRenderer(content: front(s).frame(width: 340, height: 300))
            r.scale = 3
            if let ui = r.uiImage { image = Image(uiImage: ui) }
            try? await Task.sleep(for: .milliseconds(500))
            withAnimation(.spring(response: 0.8, dampingFraction: 0.75)) { flipped = true }
        }
    }
    private var back: some View {
        RoundedRectangle(cornerRadius: 28, style: .continuous)
            .fill(LinearGradient(colors: [hx(0x2c2c2e), hx(0x111113)], startPoint: .top, endPoint: .bottom))
            .overlay(Image(systemName: "sparkles").font(.system(size: 54, weight: .bold)).foregroundStyle(PS.red))
            .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(hx(0xfec500).opacity(0.4), lineWidth: 1))
    }
    private func front(_ s: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(PF.date(AppModel.today)).font(.system(size: 13, weight: .heavy)).foregroundStyle(.black.opacity(0.55))
            Spacer()
            Text(s).font(.system(size: 26, weight: .heavy, design: .rounded)).foregroundStyle(.black).fixedSize(horizontal: false, vertical: true)
            Spacer()
            HStack {
                Text("饭票 · 今日一签").font(.system(size: 12, weight: .heavy)).foregroundStyle(.black.opacity(0.5))
                Spacer()
                Image("catS_wave").resizable().scaledToFit().frame(width: 58)
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(LinearGradient(colors: [hx(0xffe680), hx(0xfec500), hx(0xe0a800)], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}

// MARK: ESTP 3 秒周报

struct ThreeSecondWeekView: View {
    let h: HomeVM
    @State private var shown = false
    var body: some View {
        VStack(spacing: 10) {
            big("\(Fmt.n(h.week ?? 0))", "/7", "这周吃够蛋白的天数", 0)
            big("\(Fmt.n(h.streak))", "天", "连着记", 1)
            big("\(h.level.name)", "", "现在的等级", 2)
        }
        .onAppear { shown = true }
    }
    private func big(_ v: String, _ u: String, _ n: String, _ i: Int) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(v).font(.system(size: 64, weight: .black, design: .rounded)).foregroundStyle(i == 0 ? PS.red : .white).minimumScaleFactor(0.5).lineLimit(1)
            Text(u).font(.system(size: 22, weight: .heavy, design: .rounded)).foregroundStyle(PS.ink2)
            Spacer()
            Text(n).font(.system(size: 13, weight: .bold)).foregroundStyle(PS.ink2)
        }
        .padding(.horizontal, 18).padding(.vertical, 6)
        .glassCard(cornerRadius: 22)
        .rotation3DEffect(.degrees(shown ? 0 : 80), axis: (x: 1, y: 0, z: 0), anchor: .bottom, perspective: 0.5)
        .opacity(shown ? 1 : 0)
        .animation(.spring(response: 0.5, dampingFraction: 0.7).delay(Double(i) * 0.12), value: shown)
    }
}

// MARK: ESFP 抽签吃什么（摇一下，签从筒里跳出来）

struct LotView: View {
    @State private var pick: Int?
    @State private var shake = 0
    var body: some View {
        VStack(spacing: 16) {
            ZStack(alignment: .bottom) {
                // 签
                if let i = pick {
                    VStack(spacing: 6) {
                        Text(Fun3.lots[i].0).font(.system(size: 20, weight: .black, design: .rounded)).foregroundStyle(.black)
                        Text(Fun3.lots[i].1).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(.black.opacity(0.65)).multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, 16).padding(.vertical, 14)
                    .frame(width: 200)
                    .background(LinearGradient(colors: [hx(0xffe680), hx(0xfec500)], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .shadow(color: hx(0xfec500).opacity(0.35), radius: 14)
                    .offset(y: -196)
                    .id(i)
                    .transition(.asymmetric(insertion: .modifier(active: Tilt3D(x: 70, dy: 120, s: 0.6, o: 0), identity: Tilt3D()), removal: .opacity))
                }
                // 签筒
                ZStack {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(LinearGradient(colors: [hx(0x3a3a3c), hx(0x1c1c1e)], startPoint: .top, endPoint: .bottom))
                        .frame(width: 130, height: 170)
                        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(hx(0xfec500).opacity(0.5), lineWidth: 1.5))
                    Text("签").font(.system(size: 44, weight: .black)).foregroundStyle(PS.red)
                }
                .keyframeAnimator(initialValue: 0.0, trigger: shake) { v, a in
                    v.rotation3DEffect(.degrees(a), axis: (x: 0.2, y: 0, z: 1), perspective: 0.5)
                } keyframes: { _ in
                    KeyframeTrack {
                        SpringKeyframe(-14, duration: 0.1); SpringKeyframe(14, duration: 0.12); SpringKeyframe(-10, duration: 0.12)
                        SpringKeyframe(8, duration: 0.12); SpringKeyframe(0, duration: 0.2)
                    }
                }
            }
            .frame(height: 360, alignment: .bottom)
            Button {
                shake += 1
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
                    withAnimation(.spring(response: 0.55, dampingFraction: 0.7)) {
                        var n = Int.random(in: 0..<Fun3.lots.count)
                        if n == pick { n = (n + 1) % Fun3.lots.count }
                        pick = n
                    }
                }
            } label: {
                Label(pick == nil ? "摇一下" : "再摇一次", systemImage: "hand.wave.fill").font(.system(size: 16, weight: .heavy)).foregroundStyle(PS.onRed)
                    .frame(maxWidth: .infinity).frame(height: 50).background(PS.red, in: Capsule())
            }
            .buttonStyle(.press(0.96))
            .sensoryFeedback(.impact(weight: .medium), trigger: shake)
        }
        .task { if LaunchArgs.has("-fpPerk") { try? await Task.sleep(for: .milliseconds(900)); shake += 1; try? await Task.sleep(for: .milliseconds(550)); withAnimation(.spring(response: 0.55, dampingFraction: 0.7)) { pick = Fun.dayIndex(Fun3.lots.count) } } }
    }
}

// MARK: INTJ 目标拆解树

struct GoalTreeView: View {
    let h: HomeVM
    @State private var shown = false
    var body: some View {
        let meals = max(1, h.meals.filter { !$0.items.isEmpty && !$0.skip }.count)
        VStack(spacing: 0) {
            node("目标", h.goalName.isEmpty ? "增肌" : h.goalName, 0)
            link(1)
            node("每周", "蛋白 \(Fmt.n(h.T.protein * 7)) g · 热量 \(Fmt.k(h.T.kcal * 7))", 1)
            link(2)
            node("每天", "蛋白 \(Fmt.n(h.T.protein)) g · 饭钱 ¥\(Fmt.n(h.budget))", 2)
            link(3)
            HStack(spacing: 8) {
                ForEach(h.meals.filter { !$0.items.isEmpty && !$0.skip }) { m in
                    VStack(spacing: 4) {
                        Text(m.name).font(.system(size: 12, weight: .heavy)).foregroundStyle(PS.ink2)
                        Text("\(Fmt.n(m.sum.p))g").font(.system(size: 17, weight: .black, design: .rounded)).foregroundStyle(PS.red)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 12).glassCard(cornerRadius: 16)
                }
            }
            .opacity(shown ? 1 : 0).offset(y: shown ? 0 : 20)
            .rotation3DEffect(.degrees(shown ? 0 : -60), axis: (x: 1, y: 0, z: 0), anchor: .top, perspective: 0.5)
            .animation(.spring(response: 0.55, dampingFraction: 0.8).delay(0.45), value: shown)
            Text("一共 \(meals) 顿。每一顿吃到，就是在往最上面那个目标走。").font(.system(size: 12.5)).foregroundStyle(PS.ink3).padding(.top, 12)
        }
        .onAppear { shown = true }
    }
    private func node(_ k: String, _ v: String, _ i: Int) -> some View {
        HStack(spacing: 12) {
            Text(k).font(.system(size: 12, weight: .heavy)).foregroundStyle(PS.onRed).padding(.horizontal, 10).frame(height: 26).background(PS.red, in: Capsule())
            Text(v).font(.system(size: 15, weight: .heavy)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 0)
        }
        .padding(14).glassCard(cornerRadius: 18)
        .opacity(shown ? 1 : 0)
        .rotation3DEffect(.degrees(shown ? 0 : -60), axis: (x: 1, y: 0, z: 0), anchor: .top, perspective: 0.5)
        .animation(.spring(response: 0.55, dampingFraction: 0.8).delay(Double(i) * 0.12), value: shown)
    }
    private func link(_ i: Int) -> some View {
        Rectangle().fill(PS.red.opacity(0.6)).frame(width: 2, height: shown ? 18 : 0)
            .animation(.easeOut(duration: 0.25).delay(Double(i) * 0.12 - 0.05), value: shown)
    }
}

// MARK: INFJ 1 分钟正念吃饭（跟着金色的球呼吸）

struct MindfulMinuteView: View {
    @State private var running = false
    @State private var start = Date()
    var body: some View {
        VStack(spacing: 18) {
            TimelineView(.animation(paused: !running)) { tl in
                let t = running ? tl.date.timeIntervalSince(start) : 0
                let left = max(0, 60 - t)
                let phase = t.truncatingRemainder(dividingBy: 8)        // 4 秒吸、4 秒呼
                let breath = running ? (phase < 4 ? phase / 4 : 1 - (phase - 4) / 4) : 0.3
                let eased = 0.5 - 0.5 * cos(breath * .pi)
                VStack(spacing: 16) {
                    ZStack {
                        Circle().fill(RadialGradient(colors: [hx(0xffe680), hx(0xfec500), hx(0xb98200).opacity(0.0)], center: .center, startRadius: 4, endRadius: 120))
                            .frame(width: 240, height: 240)
                            .scaleEffect(0.55 + 0.45 * eased)
                            .blur(radius: 6)
                        Circle().strokeBorder(hx(0xfec500).opacity(0.5), lineWidth: 1.5).frame(width: 240, height: 240)
                            .scaleEffect(0.55 + 0.45 * eased)
                            .rotation3DEffect(.degrees(60 * eased), axis: (x: 1, y: 0.3, z: 0), perspective: 0.5)
                        Text(running ? (left <= 0 ? "好了" : (phase < 4 ? "吸气" : "呼气")) : "准备好了吗").font(.system(size: 20, weight: .heavy, design: .rounded)).foregroundStyle(.black.opacity(running ? 0.75 : 0.6))
                    }
                    .frame(height: 260)
                    Text(running ? (left <= 0 ? "现在慢慢吃第一口，尝尝它的味道" : String(format: "%d 秒", Int(ceil(left)))) : "看着金色的球，跟着它慢慢呼吸 1 分钟，再开始吃饭。")
                        .font(.system(size: 15, weight: .semibold)).foregroundStyle(PS.ink2).multilineTextAlignment(.center)
                        .contentTransition(.numericText())
                }
            }
            Button {
                start = Date()
                withAnimation(.easeInOut(duration: 0.4)) { running.toggle() }
            } label: {
                Label(running ? "停下" : "开始 1 分钟", systemImage: running ? "stop.fill" : "play.fill").font(.system(size: 16, weight: .heavy)).foregroundStyle(PS.onRed)
                    .frame(maxWidth: .infinity).frame(height: 50).background(PS.red, in: Capsule())
            }
            .buttonStyle(.press(0.96))
        }
        .task { if LaunchArgs.has("-fpPerk") { try? await Task.sleep(for: .milliseconds(800)); start = Date(); running = true } }
    }
}

// MARK: ENTJ 作战计划（按目标倒计时排 8 周）

struct BattlePlanView: View {
    @AppStorage("fp.goalText") private var goalText = ""
    @AppStorage("fp.goalDate") private var goalDate = 0.0
    @AppStorage("fp.planStart") private var planStart = 0.0
    @State private var shown = false
    private let focus = ["摸清自己：每天记，先看吃了多少", "蛋白吃够：每天蛋白达标", "稳住饭钱：不超预算", "早餐不落：一周 7 次早餐",
                         "加练也加吃：练的那天多一份蛋白", "减少外卖：外卖一周不超过 3 次", "冲刺：连续 7 天全达标", "复盘：看看 8 周变了什么"]
    var body: some View {
        let now = Date().timeIntervalSince1970
        let start = planStart > 0 ? planStart : (goalDate > 0 ? goalDate - 56 * 86400 : now)
        let week = min(7, max(0, Int((now - start) / (7 * 86400))))
        VStack(alignment: .leading, spacing: 8) {
            Text("目标：\(goalText.isEmpty ? "8 周增肌计划" : goalText)").font(.system(size: 17, weight: .heavy)).foregroundStyle(.white)
            ForEach(0..<8, id: \.self) { i in
                HStack(spacing: 12) {
                    Text("第\(i + 1)周").font(.system(size: 12, weight: .heavy)).foregroundStyle(i == week ? PS.onRed : (i < week ? PS.red : PS.ink2))
                        .frame(width: 52, height: 26).background(i == week ? PS.red : Color.white.opacity(0.06), in: Capsule())
                    Text(focus[i]).font(.system(size: 14, weight: i == week ? .heavy : .semibold)).foregroundStyle(i <= week ? .white : PS.ink2)
                    Spacer(minLength: 0)
                    if i < week { Image(systemName: "checkmark.circle.fill").foregroundStyle(PS.red) }
                }
                .padding(.horizontal, 12).padding(.vertical, 10)
                .glassCard(cornerRadius: 16)
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(i == week ? PS.red : .clear, lineWidth: 1.5))
                .rotation3DEffect(.degrees(shown ? 0 : 75), axis: (x: 1, y: 0, z: 0), anchor: .top, perspective: 0.5)
                .opacity(shown ? 1 : 0)
                .animation(.spring(response: 0.5, dampingFraction: 0.78).delay(Double(i) * 0.06), value: shown)
            }
            if planStart == 0 {
                Button("从今天开始算第 1 周") { withAnimation { planStart = now } }
                    .font(.system(size: 15, weight: .heavy)).foregroundStyle(.white).padding(.horizontal, 18).frame(height: 44).glassCapsule()
            }
        }
        .onAppear { shown = true }
    }
}

// MARK: ENFJ 约饭卡（发给朋友的邀请）

struct InviteCardView: View {
    @State private var what = "食堂二楼"
    @State private var when = Date().addingTimeInterval(3600 * 3)
    @State private var who = 4
    @State private var image: Image?
    var body: some View {
        VStack(spacing: 12) {
            card.depthTilt(9, shine: true, radius: 26)
            TextField("去哪儿吃", text: $what).font(.system(size: 15, weight: .semibold)).padding(12).glassCard(cornerRadius: 16)
            DatePicker("什么时候", selection: $when, displayedComponents: [.date, .hourAndMinute]).padding(12).glassCard(cornerRadius: 16)
            Stepper("几个人：\(who)", value: $who, in: 2...12).padding(12).glassCard(cornerRadius: 16)
            if let image {
                ShareLink(item: image, preview: SharePreview("约饭", image: image)) {
                    Label("发给大家", systemImage: "paperplane.fill").font(.system(size: 16, weight: .heavy)).foregroundStyle(PS.onRed)
                        .frame(maxWidth: .infinity).frame(height: 50).background(PS.red, in: Capsule())
                }
            }
        }
        .task(id: "\(what)|\(when.timeIntervalSince1970)|\(who)") {
            let r = ImageRenderer(content: card.frame(width: 340))
            r.scale = 3
            if let ui = r.uiImage { image = Image(uiImage: ui) }
        }
    }
    private var card: some View {
        let f = DateFormatter(); f.dateFormat = "M 月 d 日 HH:mm"
        return VStack(alignment: .leading, spacing: 10) {
            Text("约饭").font(.system(size: 13, weight: .heavy)).foregroundStyle(.black.opacity(0.6))
            Text(what.isEmpty ? "一起吃饭吧" : what).font(.system(size: 28, weight: .black, design: .rounded)).foregroundStyle(.black)
            HStack(spacing: 18) {
                Label(f.string(from: when), systemImage: "clock.fill")
                Label("\(who) 人", systemImage: "person.2.fill")
            }
            .font(.system(size: 14, weight: .heavy)).foregroundStyle(.black.opacity(0.75))
            Text("吃饱了才有力气一起努力。来不来？").font(.system(size: 13, weight: .semibold)).foregroundStyle(.black.opacity(0.6))
            HStack { Spacer(); Text("饭票 · fanpiao").font(.system(size: 11, weight: .heavy)).foregroundStyle(.black.opacity(0.45)) }
        }
        .padding(20)
        .background(LinearGradient(colors: [hx(0xffe680), hx(0xfec500), hx(0xe0a800)], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
}

// MARK: INTP 食物对比（每 100 克，3D 柱子）

struct FoodCompareView: View {
    @State private var a = 0
    @State private var b = 1
    var body: some View {
        let A = Fun3.foods[a], B = Fun3.foods[b]
        VStack(spacing: 14) {
            HStack(spacing: 10) {
                picker($a); Text("vs").font(.system(size: 14, weight: .black)).foregroundStyle(PS.ink3); picker($b)
            }
            bars("蛋白（克）", A.p, B.p, 80, PS.red)
            bars("热量（千卡）", A.k, B.k, 600, .white)
            bars("每元蛋白（克）", A.p / max(0.1, A.yuan), B.p / max(0.1, B.yuan), 40, PS.red)
            Text("每 100 克的常见值，价格按学校附近大概的价，仅供参考。").font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
        .animation(.spring(response: 0.5, dampingFraction: 0.78), value: a)
        .animation(.spring(response: 0.5, dampingFraction: 0.78), value: b)
    }
    private func picker(_ v: Binding<Int>) -> some View {
        Menu {
            ForEach(Fun3.foods.indices, id: \.self) { i in Button(Fun3.foods[i].n) { v.wrappedValue = i } }
        } label: {
            HStack { Text(Fun3.foods[v.wrappedValue].n).font(.system(size: 15, weight: .heavy)); Image(systemName: "chevron.down").font(.system(size: 11, weight: .bold)) }
                .foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 44).glassCapsule()
        }
    }
    private func bars(_ n: String, _ x: Double, _ y: Double, _ top: Double, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(n).font(.system(size: 13, weight: .bold)).foregroundStyle(PS.ink2)
            HStack(alignment: .bottom, spacing: 14) {
                bar(x, top, c, x >= y)
                bar(y, top, c, y > x)
            }
            .frame(height: 110)
        }
        .padding(14).glassCard(cornerRadius: 18)
    }
    private func bar(_ v: Double, _ top: Double, _ c: Color, _ win: Bool) -> some View {
        VStack(spacing: 6) {
            Text(v >= 10 ? Fmt.n(v) : String(format: "%.1f", v)).font(.system(size: 15, weight: .black, design: .rounded)).foregroundStyle(win ? c : PS.ink2)
                .contentTransition(.numericText())
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(LinearGradient(colors: [win ? c : Color.white.opacity(0.35), (win ? c : Color.white.opacity(0.35)).opacity(0.5)], startPoint: .top, endPoint: .bottom))
                .frame(height: max(6, 70 * min(1, v / top)))
                .overlay(alignment: .top) { RoundedRectangle(cornerRadius: 8).fill(.white.opacity(0.35)).frame(height: 4).padding(.horizontal, 6).padding(.top, 2) }
                .rotation3DEffect(.degrees(-12), axis: (x: 1, y: 0, z: 0), anchor: .bottom, perspective: 0.6)
                .shadow(color: (win ? c : .clear).opacity(0.4), radius: 8, y: 4)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: INFP 梦想菜单（想吃的存起来，像一张张卡片）

struct DreamMenuView: View {
    @AppStorage("fp.dreams") private var raw = ""
    @State private var text = ""
    private var list: [String] { raw.split(separator: "\n").map(String.init) }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("想吃又还没吃到的，先存在这里。哪天想奖励自己，就来挑一个。").font(.system(size: 13)).foregroundStyle(PS.ink2)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(Array(list.enumerated()), id: \.offset) { i, d in
                    VStack(alignment: .leading, spacing: 8) {
                        Image(systemName: ["star.fill", "heart.fill", "moon.stars.fill", "sparkles"][i % 4]).foregroundStyle(PS.red)
                        Text(d).font(.system(size: 15, weight: .heavy)).foregroundStyle(.white).lineLimit(3)
                        Spacer(minLength: 0)
                        Button("吃到了") { done(i) }.font(.system(size: 12, weight: .heavy)).foregroundStyle(PS.red)
                    }
                    .padding(14).frame(height: 132, alignment: .topLeading).frame(maxWidth: .infinity, alignment: .leading)
                    .glassCard(cornerRadius: 20)
                    .depthTilt(6)
                    .transition(.depthPop)
                }
            }
            HStack {
                TextField("比如：学校后街那家芝士排骨", text: $text).font(.system(size: 15))
                Button { add() } label: { Image(systemName: "plus").font(.system(size: 15, weight: .black)).foregroundStyle(PS.onRed).frame(width: 36, height: 36).background(PS.red, in: Circle()) }
            }
            .padding(10).glassCard(cornerRadius: 16)
        }
    }
    private func add() {
        let t = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "\n", with: " ")
        guard !t.isEmpty else { return }
        withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) { raw = (raw.isEmpty ? "" : raw + "\n") + t }
        text = ""
    }
    private func done(_ i: Int) {
        var l = list
        guard l.indices.contains(i) else { return }
        l.remove(at: i)
        withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { raw = l.joined(separator: "\n") }
        FXBus.shared.fireworks += 1
    }
}

// MARK: ENTP 猜价格（拖到你觉得的价，翻过来看答案）

struct GuessPriceView: View {
    @State private var i = Fun.dayIndex(Fun3.prices.count)
    @State private var guess = 10.0
    @State private var shown = false
    var body: some View {
        let item = Fun3.prices[i % Fun3.prices.count]
        let diff = abs(guess - item.1)
        VStack(spacing: 14) {
            ZStack {
                face(item.0, "你觉得多少钱？", false).opacity(shown ? 0 : 1)
                face("¥\(item.1 == item.1.rounded() ? Fmt.n(item.1) : String(format: "%.1f", item.1))",
                     diff <= max(1, item.1 * 0.1) ? "猜得真准！" : guess > item.1 ? "猜贵了 ¥\(String(format: "%.1f", diff))" : "猜便宜了 ¥\(String(format: "%.1f", diff))", true)
                    .opacity(shown ? 1 : 0).rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
            }
            .frame(height: 200)
            .rotation3DEffect(.degrees(shown ? 180 : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
            HStack {
                Text("我猜").foregroundStyle(PS.ink2)
                Text("¥\(Int(guess))").font(.system(size: 30, weight: .black, design: .rounded)).foregroundStyle(PS.red).contentTransition(.numericText())
            }
            Slider(value: $guess, in: 1...40, step: 1).tint(PS.red).disabled(shown)
            Button {
                if shown {
                    withAnimation(.spring(response: 0.55, dampingFraction: 0.8)) { shown = false }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { i += 1; guess = 10 }
                } else {
                    withAnimation(.spring(response: 0.6, dampingFraction: 0.75)) { shown = true }
                    if diff <= max(1, item.1 * 0.1) { FXBus.shared.fireworks += 1 }
                }
            } label: {
                Label(shown ? "下一题" : "翻开看答案", systemImage: shown ? "arrow.right" : "eye.fill").font(.system(size: 16, weight: .heavy)).foregroundStyle(PS.onRed)
                    .frame(maxWidth: .infinity).frame(height: 50).background(PS.red, in: Capsule())
            }
            .buttonStyle(.press(0.96))
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: guess)
    }
    private func face(_ big: String, _ small: String, _ back: Bool) -> some View {
        VStack(spacing: 10) {
            Text(big).font(.system(size: back ? 48 : 24, weight: .black, design: .rounded)).foregroundStyle(back ? .black : .white).multilineTextAlignment(.center)
            Text(small).font(.system(size: 14, weight: .bold)).foregroundStyle(back ? .black.opacity(0.65) : PS.ink2)
        }
        .padding(20).frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(back ? AnyShapeStyle(LinearGradient(colors: [hx(0xffe680), hx(0xfec500)], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(hx(0x1c1c1e)),
                    in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(.white.opacity(0.12), lineWidth: 1))
    }
}

// MARK: ENFP 小目标拆分（大目标拆成每天能做到的小步）

struct TinyStepsView: View {
    @AppStorage("fp.tinyGoal") private var goal = ""
    @AppStorage("fp.tinyDone") private var doneRaw = ""
    @State private var draft = ""
    private let steps = ["早上喝一杯水", "早餐加一个蛋", "午饭先吃菜和肉", "下午来一盒牛奶", "晚饭不喝含糖饮料", "睡前不吃夜宵", "记下今天吃了什么"]
    private var done: Set<Int> { Set(doneRaw.split(separator: ",").compactMap { Int($0) }) }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if goal.isEmpty {
                Text("大目标是什么？饭票帮你拆成每天都做得到的小步。").font(.system(size: 13)).foregroundStyle(PS.ink2)
                HStack {
                    TextField("比如：一个月瘦 2 斤", text: $draft).font(.system(size: 15))
                    Button("拆") { withAnimation(.spring(response: 0.5, dampingFraction: 0.78)) { goal = draft.isEmpty ? "吃得更健康" : draft } }
                        .font(.system(size: 15, weight: .heavy)).foregroundStyle(PS.onRed).frame(width: 52, height: 36).background(PS.red, in: Capsule())
                }
                .padding(10).glassCard(cornerRadius: 16)
            } else {
                HStack {
                    Text("「\(goal)」").font(.system(size: 18, weight: .heavy)).foregroundStyle(.white)
                    Spacer()
                    Text("\(done.count)/\(steps.count)").font(.system(size: 16, weight: .black, design: .rounded)).foregroundStyle(PS.red).contentTransition(.numericText())
                }
                ForEach(steps.indices, id: \.self) { i in
                    let on = done.contains(i)
                    Button { toggle(i) } label: {
                        HStack(spacing: 12) {
                            Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 22)).foregroundStyle(on ? PS.red : PS.ink3)
                                .symbolEffect(.bounce, value: on)
                            Text(steps[i]).font(.system(size: 15, weight: .semibold)).foregroundStyle(on ? PS.ink2 : .white).strikethrough(on, color: PS.ink3)
                            Spacer()
                        }
                        .padding(12).glassCard(cornerRadius: 16)
                        .rotation3DEffect(.degrees(on ? 6 : 0), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
                    }
                    .buttonStyle(.press(0.97))
                }
                Button("换一个大目标") { withAnimation { goal = ""; doneRaw = "" } }.font(.system(size: 13, weight: .bold)).foregroundStyle(PS.ink2)
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.75), value: doneRaw)
    }
    private func toggle(_ i: Int) {
        var d = done
        if d.contains(i) { d.remove(i) } else { d.insert(i) }
        doneRaw = d.sorted().map(String.init).joined(separator: ",")
        if d.count == steps.count { FXBus.shared.fireworks += 1 }
    }
}
