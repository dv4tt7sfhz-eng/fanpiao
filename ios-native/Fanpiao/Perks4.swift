import SwiftUI
import UserNotifications

// MARK: - 6.3 每型专属功能 · 第四批（每型再加 1 个；都只在手机上算）
//
// ISTJ 常去窗口        ISFJ 照顾好自己      ESTJ 今日任务        ESFJ 室友生日
// ISTP 电锅计时        ISFP 滑卡选菜        ESTP 30 秒选饭       ESFP 奶茶日历
// INTJ 最优囤货        INFJ 一周一问        ENTJ 里程碑          ENFJ 感谢卡
// INTP 饮食小实验      INFP 心情颜色日历    ENTP 冷门高蛋白      ENFP 尝鲜记录

/// 一行一条的小本子（存在 UserDefaults 里，字段用 | 分开）
struct LineBook {
    let key: String
    var rows: [[String]] {
        (UserDefaults.standard.string(forKey: key) ?? "").split(separator: "\n").map { $0.split(separator: "|", omittingEmptySubsequences: false).map(String.init) }
    }
    func add(_ f: [String]) {
        let clean = f.map { $0.replacingOccurrences(of: "|", with: " ").replacingOccurrences(of: "\n", with: " ") }
        let old = UserDefaults.standard.string(forKey: key) ?? ""
        UserDefaults.standard.set((old.isEmpty ? "" : old + "\n") + clean.joined(separator: "|"), forKey: key)
    }
    func remove(_ i: Int) {
        var l = (UserDefaults.standard.string(forKey: key) ?? "").split(separator: "\n").map(String.init)
        guard l.indices.contains(i) else { return }
        l.remove(at: i)
        UserDefaults.standard.set(l.joined(separator: "\n"), forKey: key)
    }
}

/// 金色主按钮（第四批统一用）
struct GoldButton: View {
    let title: String
    let icon: String
    /// 6.9.2 还不能点的时候：钛与光里是一块淡玻璃 + 淡字（以前是半透明的灰底灰字，看起来像坏了）
    var disabled = false
    let tap: () -> Void
    var body: some View {
        Button(action: tap) {
            if disabled && Look.ti {
                Label(title, systemImage: icon).font(.system(size: 16, weight: .heavy)).foregroundStyle(Color.white.opacity(0.32))
                    .frame(maxWidth: .infinity).frame(height: 50)
                    .background(Color.white.opacity(0.08), in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
            } else {
                Label(title, systemImage: icon).font(.system(size: 16, weight: .heavy)).foregroundStyle(PS.onRed)
                    .frame(maxWidth: .infinity).frame(height: 50).background(PS.red, in: Capsule())
                    .opacity(disabled ? 0.5 : 1)
            }
        }
        .buttonStyle(.press(0.96))
        .disabled(disabled)
    }
}

/// 卡片一张张翻进来（第四批统一用）
struct FlipIn: ViewModifier {
    let i: Int
    let on: Bool
    func body(content: Content) -> some View {
        content
            .rotation3DEffect(.degrees(on ? 0 : -70), axis: (x: 1, y: 0, z: 0), anchor: .top, perspective: 0.5)
            .opacity(on ? 1 : 0)
            .animation(.spring(response: 0.55, dampingFraction: 0.78).delay(Double(i) * 0.05), value: on)
    }
}

// MARK: ISTJ 常去窗口

struct FavWindowsView: View {
    @AppStorage("fp.windows") private var raw = ""
    @State private var name = ""
    @State private var dish = ""
    @State private var shown = false
    var body: some View {
        let book = LineBook(key: "fp.windows")
        let rows = book.rows.filter { $0.count >= 2 }
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(rows.enumerated()), id: \.offset) { i, r in
                HStack(spacing: 12) {
                    Text("\(i + 1)").font(.system(size: 16, weight: .black, design: .rounded)).foregroundStyle(PS.onRed)
                        .frame(width: 34, height: 34).background(PS.red, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(r[0]).font(.system(size: 15, weight: .heavy)).foregroundStyle(.white)
                        Text(r[1]).font(.system(size: 13)).foregroundStyle(PS.ink2)
                    }
                    Spacer()
                    Button { withAnimation { book.remove(i); raw = UserDefaults.standard.string(forKey: "fp.windows") ?? "" } } label: {
                        Image(systemName: "xmark").font(.system(size: 12, weight: .bold)).foregroundStyle(PS.ink3).frame(width: 30, height: 30)
                    }
                }
                .padding(12).glassCard(cornerRadius: 18)
                .modifier(FlipIn(i: i, on: shown))
            }
            VStack(spacing: 8) {
                TextField("窗口，比如：一食堂二楼 麻辣烫", text: $name)
                TextField("常点什么，比如：鸡腿饭加蛋", text: $dish)
            }
            .font(.system(size: 15)).padding(12).glassCard(cornerRadius: 16)
            GoldButton(title: "记下这个窗口", icon: "plus") {
                guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                withAnimation(.spring(response: 0.45, dampingFraction: 0.78)) {
                    book.add([name, dish.isEmpty ? "还没写常点什么" : dish]); raw = UserDefaults.standard.string(forKey: "fp.windows") ?? ""
                }
                name = ""; dish = ""
            }
        }
        .onAppear { shown = true }
    }
}

// MARK: ISFJ 照顾好自己（每天一句）

struct SelfCareView: View {
    @AppStorage("fp.selfcare") private var raw = ""
    @State private var text = ""
    var body: some View {
        let book = LineBook(key: "fp.selfcare")
        let rows = Array(book.rows.filter { $0.count >= 2 }.suffix(7).reversed())
        let today = AppModel.today
        let done = rows.first?[0] == today
        VStack(alignment: .leading, spacing: 12) {
            if !done {
                VStack(alignment: .leading, spacing: 8) {
                    Text("今天我照顾好了自己：").font(.system(size: 15, weight: .heavy)).foregroundStyle(.white)
                    TextField("比如：中午没跟大家吃外卖，吃了自己想吃的", text: $text, axis: .vertical).lineLimit(2...4).font(.system(size: 15))
                }
                .padding(14).glassCard(cornerRadius: 18)
                GoldButton(title: "写好了", icon: "heart.fill") {
                    guard !text.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.75)) { book.add([today, text]); raw = UserDefaults.standard.string(forKey: "fp.selfcare") ?? "" }
                    text = ""
                    FXBus.shared.fireworks += 1
                }
            } else {
                Label("今天写过了，真好", systemImage: "checkmark.seal.fill").font(.system(size: 15, weight: .heavy)).foregroundStyle(PS.red)
            }
            ForEach(Array(rows.enumerated()), id: \.offset) { i, r in
                VStack(alignment: .leading, spacing: 4) {
                    Text(PF.date(r[0])).font(.system(size: 11.5, weight: .heavy)).foregroundStyle(PS.ink3)
                    Text(r[1]).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                }
                .padding(14).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 18)
                .depthTilt(4)
                .transition(.depthPop)
            }
        }
    }
}

// MARK: ESTJ 今日任务（按今天的数据自动打勾）

struct DailyTasksView: View {
    let h: HomeVM
    @AppStorage("fp.tasksExtra") private var extra = ""
    @AppStorage("fp.tasksDone") private var doneRaw = ""
    @State private var text = ""
    @State private var shown = false
    /// 按今天的数据自动判断的几件事
    private var auto: [(String, Bool)] {
        var a: [(String, Bool)] = []
        for m in h.meals where !m.items.isEmpty && !m.skip {
            a.append((m.name + "照计划吃", m.items.allSatisfy { $0.done }))
        }
        a.append(("蛋白吃够 " + Fmt.n(h.T.protein) + "g", h.eaten.p >= h.T.protein - 2))
        a.append(("今天的饭钱不超 ¥" + Fmt.n(h.budget), max(h.eaten.cost, h.planned.cost) <= h.budget + 0.01))
        return a
    }
    private var mine: [String] { extra.split(separator: "\n").map(String.init) }
    private var doneSet: Set<String> {
        let p = AppModel.today + "#"
        var s = Set<String>()
        for l in doneRaw.split(separator: "\n") where l.hasPrefix(p) { s.insert(String(l.dropFirst(p.count))) }
        return s
    }

    var body: some View {
        let auto = self.auto
        let mine = self.mine
        let doneSet = self.doneSet
        let total = auto.count + mine.count
        let got = auto.filter { $0.1 }.count + mine.filter { doneSet.contains($0) }.count
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("今天").font(.system(size: 15, weight: .heavy)).foregroundStyle(PS.ink2)
                Text("\(got)/\(total)").font(.system(size: 34, weight: .black, design: .rounded)).foregroundStyle(PS.red).contentTransition(.numericText())
                Spacer()
                Text("吃了、记了会自己打勾").font(.system(size: 12)).foregroundStyle(PS.ink3)
            }
            ForEach(Array(auto.enumerated()), id: \.offset) { i, t in row(t.0, t.1, auto: true).modifier(FlipIn(i: i, on: shown)) }
            ForEach(Array(mine.enumerated()), id: \.offset) { i, t in
                Button { toggle(t) } label: { row(t, doneSet.contains(t), auto: false) }.buttonStyle(.press(0.97))
                    .modifier(FlipIn(i: auto.count + i, on: shown))
            }
            HStack {
                TextField("加一件今天要做的，比如：去超市买鸡蛋", text: $text).font(.system(size: 15))
                Button {
                    let t = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "\n", with: " ")
                    guard !t.isEmpty else { return }
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.78)) { extra = (extra.isEmpty ? "" : extra + "\n") + t }
                    text = ""
                } label: { Image(systemName: "plus").font(.system(size: 15, weight: .black)).foregroundStyle(PS.onRed).frame(width: 36, height: 36).background(PS.red, in: Circle()) }
            }
            .padding(10).glassCard(cornerRadius: 16)
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.78), value: doneRaw)
        .onAppear { shown = true }
    }
    private func row(_ t: String, _ on: Bool, auto: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 22)).foregroundStyle(on ? PS.red : PS.ink3).symbolEffect(.bounce, value: on)
            Text(t).font(.system(size: 15, weight: .semibold)).foregroundStyle(on ? PS.ink2 : .white).strikethrough(on, color: PS.ink3)
            Spacer()
            if auto { Text("自动").font(.system(size: 10.5, weight: .heavy)).foregroundStyle(PS.ink3).padding(.horizontal, 7).frame(height: 20).background(.white.opacity(0.06), in: Capsule()) }
        }
        .padding(12).glassCard(cornerRadius: 16)
    }
    private func toggle(_ t: String) {
        let k = AppModel.today + "#" + t
        var l = doneRaw.split(separator: "\n").map(String.init).filter { $0.hasPrefix(AppModel.today + "#") }
        if let i = l.firstIndex(of: k) { l.remove(at: i) } else { l.append(k) }
        doneRaw = l.joined(separator: "\n")
    }
}

// MARK: ESFJ 室友生日

struct BirthdaysView: View {
    @AppStorage("fp.birthdays") private var raw = ""
    @State private var name = ""
    @State private var day = Date()
    var body: some View {
        let book = LineBook(key: "fp.birthdays")
        let rows = book.rows.enumerated().compactMap { i, r -> (Int, String, Int, Int)? in
            guard r.count >= 3, let m = Int(r[1]), let d = Int(r[2]) else { return nil }
            return (i, r[0], m, d)
        }.sorted { Self.daysLeft($0.2, $0.3) < Self.daysLeft($1.2, $1.3) }
        VStack(alignment: .leading, spacing: 10) {
            ForEach(rows, id: \.0) { r in
                let left = Self.daysLeft(r.2, r.3)
                HStack(spacing: 12) {
                    VStack(spacing: 0) {
                        Text("\(r.2)月").font(.system(size: 10.5, weight: .heavy)).foregroundStyle(PS.onRed.opacity(0.75))
                        Text("\(r.3)").font(.system(size: 19, weight: .black, design: .rounded)).foregroundStyle(PS.onRed)
                    }
                    .frame(width: 46, height: 46).background(PS.red, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .depthTilt(8)
                    Text(r.1).font(.system(size: 16, weight: .heavy)).foregroundStyle(.white)
                    Spacer()
                    Text(left == 0 ? "就是今天！" : "还有 \(left) 天").font(.system(size: 14, weight: .heavy, design: .rounded)).foregroundStyle(left <= 7 ? PS.red : PS.ink2)
                    Button { withAnimation { book.remove(r.0); raw = UserDefaults.standard.string(forKey: "fp.birthdays") ?? "" }; Self.schedule() } label: {
                        Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).foregroundStyle(PS.ink3).frame(width: 26, height: 26)
                    }
                }
                .padding(12).glassCard(cornerRadius: 18)
                .transition(.depthPop)
            }
            HStack {
                TextField("名字", text: $name).font(.system(size: 15))
                DatePicker("", selection: $day, displayedComponents: .date).labelsHidden()
            }
            .padding(10).glassCard(cornerRadius: 16)
            GoldButton(title: "记下生日", icon: "gift.fill") {
                guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                let c = Calendar.current.dateComponents([.month, .day], from: day)
                withAnimation(.spring(response: 0.45, dampingFraction: 0.78)) {
                    book.add([name, "\(c.month ?? 1)", "\(c.day ?? 1)"]); raw = UserDefaults.standard.string(forKey: "fp.birthdays") ?? ""
                }
                name = ""
                Self.schedule()
            }
        }
    }
    static func daysLeft(_ m: Int, _ d: Int) -> Int {
        let cal = Calendar.current
        let now = cal.startOfDay(for: Date())
        var c = cal.dateComponents([.year], from: now); c.month = m; c.day = d
        guard var next = cal.date(from: c) else { return 999 }
        if next < now { c.year = (c.year ?? 2026) + 1; next = cal.date(from: c) ?? next }
        return cal.dateComponents([.day], from: now, to: next).day ?? 999
    }
    /// 每个生日当天早上 9 点提醒（全部重排一遍）
    static func schedule() {
        let rows = LineBook(key: "fp.birthdays").rows
        let c = UNUserNotificationCenter.current()
        c.getPendingNotificationRequests { reqs in
            c.removePendingNotificationRequests(withIdentifiers: reqs.map(\.identifier).filter { $0.hasPrefix("fp.bday.") })
            c.requestAuthorization(options: [.alert, .sound]) { ok, _ in
                guard ok else { return }
                for (i, r) in rows.enumerated() where r.count >= 3 {
                    guard let m = Int(r[1]), let d = Int(r[2]) else { continue }
                    let x = UNMutableNotificationContent()
                    x.title = "今天是\(r[0])的生日"
                    x.body = "约一顿好吃的吧，饭票帮你把今天的量排好。"
                    var dc = DateComponents(); dc.month = m; dc.day = d; dc.hour = 9
                    c.add(UNNotificationRequest(identifier: "fp.bday.\(i)", content: x, trigger: UNCalendarNotificationTrigger(dateMatching: dc, repeats: true)))
                }
            }
        }
    }
}

// MARK: ISTP 电锅计时（宿舍电锅：按功率算几分钟，到点提醒）

struct CookerView: View {
    /// 3D 的锅：锅身 + 盖子，煮的时候盖子会轻轻跳、冒白气
    private func pot(left: Double?, t: Double, mins: Double) -> some View {
        let cooking: Bool = (left ?? 0) > 0
        let bob: CGFloat = cooking ? CGFloat(abs(sin(t * 6))) * 5 : 0
        var label = "\(Int(mins.rounded())) 分钟"
        if let l = left { label = l > 0 ? String(format: "%d:%02d", Int(l) / 60, Int(l) % 60) : "好了！" }
        _ = bob
        return VStack(spacing: 8) {
            // 6.3.4 真 3D 的电锅（以前是平面的圆角方块）
            CookPot3D(cooking: cooking).frame(height: 190)
            Text(label).font(.system(size: 34, weight: .black, design: .rounded)).foregroundStyle(cooking ? PS.red : .white).contentTransition(.numericText())
            Text(foods[food].2).font(.system(size: 13.5)).foregroundStyle(PS.ink2)
        }
        .frame(maxWidth: .infinity)
    }

    private let foods: [(String, Double, String)] = [("鸡胸肉 200 克", 14, "切成小块熟得快，筷子能扎穿就好"), ("鸡蛋 2 个", 9, "冷水下锅；喜欢溏心就 7 分钟"),
                                                     ("西兰花一把", 4, "水开再放，颜色翠绿就捞"), ("挂面一把", 5, "水开下面，中间加一次冷水"), ("速冻饺子 15 个", 8, "浮起来再煮 2 分钟")]
    @State private var food = 0
    @State private var watt = 1
    @State private var end: Date?
    var body: some View {
        let w = [300.0, 600.0, 800.0][watt]
        let mins = foods[food].1 * (600 / w)
        VStack(alignment: .leading, spacing: 14) {
            Picker("", selection: $watt) { Text("300 瓦").tag(0); Text("600 瓦").tag(1); Text("800 瓦").tag(2) }.pickerStyle(.segmented)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(foods.indices, id: \.self) { i in
                        Button { withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { food = i } } label: {
                            Text(foods[i].0).font(.system(size: 13.5, weight: .heavy)).foregroundStyle(food == i ? PS.onRed : .white)
                                .padding(.horizontal, 14).frame(height: 38)
                                .background(food == i ? PS.red : Color.white.opacity(0.08), in: Capsule())
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.horizontal, -16)
            TimelineView(.periodic(from: .now, by: 0.5)) { tl in
                pot(left: end.map { max(0, $0.timeIntervalSince(tl.date)) }, t: tl.date.timeIntervalSince1970, mins: mins)
            }
            GoldButton(title: end == nil ? "开始煮，到点提醒我" : "停下", icon: end == nil ? "timer" : "stop.fill") {
                if end == nil {
                    end = Date().addingTimeInterval(mins * 60)
                    let c = UNUserNotificationCenter.current()
                    c.requestAuthorization(options: [.alert, .sound]) { ok, _ in
                        guard ok else { return }
                        let x = UNMutableNotificationContent(); x.title = "电锅里的好了"; x.body = "\(foods[food].0) 煮好啦，小心烫。"; x.sound = .default
                        c.add(UNNotificationRequest(identifier: "fp.cooker", content: x, trigger: UNTimeIntervalNotificationTrigger(timeInterval: max(1, mins * 60), repeats: false)))
                    }
                } else {
                    end = nil
                    UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["fp.cooker"])
                }
            }
            Text("按 600 瓦的电锅算的时间，功率小就久一点。宿舍用电锅注意安全，别离开太久。").font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
    }
}

// MARK: ISFP 滑卡选菜（喜欢右滑，不想吃左滑）

struct SwipeDishView: View {
    @AppStorage("fp.likedDishes") private var liked = ""
    @State private var i = 0
    @State private var drag: CGSize = .zero
    var body: some View {
        let deck = Fun3.lots
        VStack(spacing: 14) {
            ZStack {
                ForEach((0..<3).reversed(), id: \.self) { k in
                    let idx = (i + k) % deck.count
                    card(deck[idx].0, deck[idx].1)
                        .scaleEffect(1 - CGFloat(k) * 0.05)
                        .offset(y: CGFloat(k) * 14)
                        .offset(k == 0 ? drag : .zero)
                        .rotation3DEffect(.degrees(k == 0 ? Double(drag.width / 14) : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
                        .rotationEffect(.degrees(k == 0 ? Double(drag.width / 22) : 0))
                        .overlay(alignment: .topLeading) {
                            if k == 0, drag.width > 30 { tag("想吃", PS.red).padding(18) }
                        }
                        .overlay(alignment: .topTrailing) {
                            if k == 0, drag.width < -30 { tag("先不", PS.ink2).padding(18) }
                        }
                        .zIndex(Double(3 - k))
                        .allowsHitTesting(k == 0)
                        .gesture(DragGesture().onChanged { if k == 0 { drag = $0.translation } }.onEnded { v in if k == 0 { end(v.translation.width) } })
                }
            }
            .frame(height: 300)
            HStack(spacing: 18) {
                round("xmark", PS.ink2) { end(-300) }
                round("heart.fill", PS.red) { end(300) }
            }
            .padding(.top, 14)
            if !liked.isEmpty {
                Text("想吃的：" + liked.split(separator: "\n").suffix(6).joined(separator: "、")).font(.system(size: 13)).foregroundStyle(PS.ink2)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: i)
    }
    private func end(_ w: CGFloat) {
        if abs(w) < 90 { withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { drag = .zero }; return }
        let deck = Fun3.lots
        withAnimation(.easeIn(duration: 0.25)) { drag = CGSize(width: w > 0 ? 500 : -500, height: 40) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            if w > 0 {
                var l = liked.split(separator: "\n").map(String.init)
                let n = deck[i % deck.count].0
                if !l.contains(n) { l.append(n) }
                liked = l.joined(separator: "\n")
            }
            drag = .zero
            withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { i += 1 }
        }
    }
    private func card(_ n: String, _ s: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Spacer()
                Image(systemName: "fork.knife.circle.fill").font(.system(size: 96, weight: .bold))
                    .foregroundStyle(LinearGradient(colors: [hx(0xffd34d), hx(0xfec500), hx(0xb98200)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .shadow(color: hx(0xfec500).opacity(0.35), radius: 16)
                Spacer()
            }
            .padding(.top, 18)
            Spacer()
            Text(n).font(.system(size: 30, weight: .black, design: .rounded)).foregroundStyle(.white)
            Text(s).font(.system(size: 15, weight: .semibold)).foregroundStyle(PS.ink2)
        }
        .padding(22).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(LinearGradient(colors: [hx(0x2c2c2e), hx(0x161618)], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(hx(0xfec500).opacity(0.3), lineWidth: 1))
        .shadow(color: .black.opacity(0.5), radius: 14, y: 8)
    }
    private func tag(_ t: String, _ c: Color) -> some View {
        Text(t).font(.system(size: 18, weight: .black)).foregroundStyle(c).padding(.horizontal, 12).frame(height: 36)
            .overlay(Capsule().strokeBorder(c, lineWidth: 2.5)).rotationEffect(.degrees(-10))
    }
    private func round(_ icon: String, _ c: Color, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Image(systemName: icon).font(.system(size: 22, weight: .black)).foregroundStyle(c).frame(width: 64, height: 64).glassIn(Circle(), interactive: true)
        }
        .buttonStyle(.press(0.9))
    }
}

// MARK: ESTP 30 秒选饭

struct Pick30View: View {
    @State private var start: Date?
    @State private var opts: [Int] = []
    @State private var picked: Int?
    var body: some View {
        TimelineView(.animation(paused: start == nil || picked != nil)) { tl in
            let left = start.map { max(0, 30 - tl.date.timeIntervalSince($0)) } ?? 30
            VStack(spacing: 14) {
                ZStack {
                    Circle().stroke(.white.opacity(0.08), lineWidth: 12)
                    Circle().trim(from: 0, to: left / 30).stroke(left < 8 ? PS.warn : PS.red, style: StrokeStyle(lineWidth: 12, lineCap: .round)).rotationEffect(.degrees(-90))
                    Text(picked != nil ? "选好了" : String(format: "%.0f", ceil(left))).font(.system(size: picked != nil ? 26 : 54, weight: .black, design: .rounded)).foregroundStyle(.white)
                        .contentTransition(.numericText())
                }
                .frame(width: 150, height: 150)
                .rotation3DEffect(.degrees(start == nil ? 0 : 14), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
                ForEach(Array(opts.enumerated()), id: \.offset) { k, o in
                    Button { withAnimation(.spring(response: 0.45, dampingFraction: 0.72)) { picked = o }; FXBus.shared.fireworks += 1 } label: {
                        HStack {
                            Text(Fun3.lots[o].0).font(.system(size: 17, weight: .heavy)).foregroundStyle(picked == o ? PS.onRed : .white)
                            Spacer()
                            Text(Fun3.lots[o].1).font(.system(size: 12)).foregroundStyle(picked == o ? PS.onRed.opacity(0.7) : PS.ink2).lineLimit(1)
                        }
                        .padding(16)
                        .background(picked == o ? AnyShapeStyle(PS.red) : AnyShapeStyle(hx(0x1c1c1e)), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .opacity(picked != nil && picked != o ? 0.35 : 1)
                    }
                    .buttonStyle(.press(0.96))
                    .disabled(picked != nil || left <= 0)
                    .transition(.asymmetric(insertion: .modifier(active: Tilt3D(x: -70, dy: 40, o: 0), identity: Tilt3D()), removal: .opacity))
                    .animation(.spring(response: 0.5, dampingFraction: 0.75).delay(Double(k) * 0.08), value: opts)
                }
                if left <= 0 && picked == nil { Text("时间到！那就第一个吧——想太久饭都凉了。").font(.system(size: 14, weight: .bold)).foregroundStyle(PS.red) }
                GoldButton(title: start == nil ? "开始 30 秒" : "再来一次", icon: "bolt.fill") {
                    var s = Set<Int>()
                    while s.count < 3 { s.insert(Int.random(in: 0..<Fun3.lots.count)) }
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.78)) { opts = Array(s); picked = nil; start = Date() }
                }
            }
        }
    }
}

// MARK: ESFP 奶茶日历

struct TeaCalendarView: View {
    @AppStorage("fp.teaDays") private var raw = ""
    var body: some View {
        let cal = Calendar.current
        let now = Date()
        let comps = cal.dateComponents([.year, .month], from: now)
        let first = cal.date(from: comps) ?? now
        let days = cal.range(of: .day, in: .month, for: now)?.count ?? 30
        let lead = (cal.component(.weekday, from: first) + 5) % 7      // 周一开头
        let ym = Self.ym(now)
        let set = Set(raw.split(separator: ",").map(String.init))
        let mine = set.filter { $0.hasPrefix(ym) }.count
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("这个月喝了").font(.system(size: 14, weight: .bold)).foregroundStyle(PS.ink2)
                Text("\(mine)").font(.system(size: 38, weight: .black, design: .rounded)).foregroundStyle(PS.red).contentTransition(.numericText())
                Text("杯 · 约 ¥\(mine * 15)").font(.system(size: 14, weight: .bold)).foregroundStyle(PS.ink2)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                ForEach(["一", "二", "三", "四", "五", "六", "日"], id: \.self) { Text($0).font(.system(size: 11, weight: .heavy)).foregroundStyle(PS.ink3) }
                ForEach(0..<(lead + days), id: \.self) { k in
                    if k < lead { Color.clear.frame(height: 40) } else {
                        let d = k - lead + 1
                        let key = String(format: "%@-%02d", ym, d)
                        let on = set.contains(key)
                        Button { toggle(key) } label: {
                            VStack(spacing: 1) {
                                Text("\(d)").font(.system(size: 12, weight: .heavy, design: .rounded)).foregroundStyle(on ? PS.onRed : PS.ink2)
                                if on { Image(systemName: "cup.and.saucer.fill").font(.system(size: 10, weight: .bold)).foregroundStyle(PS.onRed) }
                            }
                            .frame(maxWidth: .infinity).frame(height: 40)
                            .background(on ? AnyShapeStyle(PS.red) : AnyShapeStyle(Color.white.opacity(0.05)), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .rotation3DEffect(.degrees(on ? 360 : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
                        }
                        .buttonStyle(.press(0.9))
                        .animation(.spring(response: 0.5, dampingFraction: 0.7), value: on)
                    }
                }
            }
            .padding(12).glassCard(cornerRadius: 20)
            Text(mine >= 8 ? "这个月有点多啦，下一杯试试三分糖或无糖豆浆。" : "点一下哪天喝了。少糖的不算罪过，开心最重要。").font(.system(size: 13)).foregroundStyle(PS.ink2)
        }
    }
    static func ym(_ d: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM"
        return f.string(from: d)
    }
    private func toggle(_ k: String) {
        var s = Set(raw.split(separator: ",").map(String.init))
        if s.contains(k) { s.remove(k) } else { s.insert(k) }
        raw = s.sorted().joined(separator: ",")
    }
}

// MARK: INTJ 最优囤货（预算内蛋白最多的买法）

struct StockOptView: View {
    private let items: [(String, Double, Double)] = [("鸡蛋 30 个", 24, 195), ("即食鸡胸 10 包", 40, 230), ("纯牛奶 24 盒", 60, 192),
                                                      ("乳清蛋白粉 2 磅", 150, 690), ("北豆腐 6 盒", 18, 144), ("无糖豆浆粉 1 袋", 25, 160)]
    @State private var budget = 120.0
    var body: some View {
        let best = solve(budget)
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("这次囤货预算").foregroundStyle(PS.ink2)
                Text("¥\(Int(budget))").font(.system(size: 32, weight: .black, design: .rounded)).foregroundStyle(PS.red).contentTransition(.numericText())
            }
            Slider(value: $budget, in: 30...300, step: 10).tint(PS.red)
            HStack(spacing: 10) {
                stat("\(Int(best.p))g", "蛋白")
                stat("¥\(Int(best.cost))", "花掉")
                stat(best.cost > 0 ? String(format: "%.1fg", best.p / best.cost) : "-", "每元蛋白")
            }
            ForEach(items.indices.filter { best.q[$0] > 0 }, id: \.self) { i in
                HStack {
                    Text(items[i].0).font(.system(size: 15, weight: .heavy)).foregroundStyle(.white)
                    Spacer()
                    Text("× \(best.q[i])").font(.system(size: 16, weight: .black, design: .rounded)).foregroundStyle(PS.red)
                }
                .padding(14).glassCard(cornerRadius: 16)
                .transition(.depthPop)
            }
            Text("每样最多买 3 份；价格是学校附近大概的价，到时候以店里为准。").font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.8), value: budget)
    }
    private func stat(_ v: String, _ n: String) -> some View {
        VStack(spacing: 4) {
            Text(v).font(.system(size: 20, weight: .black, design: .rounded)).foregroundStyle(.white).contentTransition(.numericText())
            Text(n).font(.system(size: 11.5, weight: .bold)).foregroundStyle(PS.ink2)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 12).glassCard(cornerRadius: 16).depthTilt(5)
    }
    /// 每样 0–3 份全试一遍（4^6 = 4096 种），挑预算内蛋白最多的
    private func solve(_ b: Double) -> (q: [Int], p: Double, cost: Double) {
        var best: ([Int], Double, Double) = (Array(repeating: 0, count: items.count), 0, 0)
        let n = items.count
        var q = Array(repeating: 0, count: n)
        for code in 0..<Int(pow(4.0, Double(n))) {
            var c = code, cost = 0.0, p = 0.0
            for k in 0..<n { q[k] = c % 4; c /= 4; cost += Double(q[k]) * items[k].1; p += Double(q[k]) * items[k].2 }
            if cost <= b && (p > best.1 || (p == best.1 && cost < best.2)) { best = (q, p, cost) }
        }
        return best
    }
}

// MARK: INFJ 一周一问

struct WeekQuestionView: View {
    @AppStorage("fp.weekQ") private var raw = ""
    @State private var text = ""
    private let qs = ["这周哪一顿饭，让你觉得被好好照顾了？", "这周有没有哪次，你为了别人放弃了自己想吃的？", "如果下周只改一个吃饭的习惯，你想改哪个？",
                      "这周吃饭时，你最放松的是哪一刻？", "最近有什么让你没胃口的事吗？", "这周你对自己最满意的一件小事是？", "下周想和谁一起吃一顿饭？"]
    var body: some View {
        let wk = Calendar(identifier: .iso8601).component(.weekOfYear, from: Date())
        let q = qs[wk % qs.count]
        let key = "W\(wk)"
        let book = LineBook(key: "fp.weekQ")
        let rows = book.rows.filter { $0.count >= 3 }
        let answered = rows.contains { $0[0] == key }
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text("这周的问题").font(.system(size: 12, weight: .heavy)).foregroundStyle(.black.opacity(0.6))
                Text(q).font(.system(size: 21, weight: .heavy, design: .rounded)).foregroundStyle(.black).fixedSize(horizontal: false, vertical: true)
            }
            .padding(20).frame(maxWidth: .infinity, alignment: .leading)
            .background(LinearGradient(colors: [hx(0xffd34d), hx(0xfec500)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .depthTilt(8, shine: true, radius: 24)
            if !answered {
                TextField("慢慢想，写几句就好", text: $text, axis: .vertical).lineLimit(3...6).font(.system(size: 15)).padding(14).glassCard(cornerRadius: 18)
                GoldButton(title: "存下这周的回答", icon: "square.and.arrow.down") {
                    guard !text.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.78)) { book.add([key, q, text]); raw = UserDefaults.standard.string(forKey: "fp.weekQ") ?? "" }
                    text = ""
                }
            }
            ForEach(Array(rows.reversed().prefix(6).enumerated()), id: \.offset) { _, r in
                VStack(alignment: .leading, spacing: 5) {
                    Text(r[1]).font(.system(size: 12.5, weight: .heavy)).foregroundStyle(PS.ink3)
                    Text(r[2]).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                }
                .padding(14).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 18)
                .transition(.depthPop)
            }
        }
    }
}

// MARK: ENTJ 里程碑（3D 金牌，会转）

struct MilestonesView: View {
    let h: HomeVM
    @Environment(AppModel.self) private var model
    @State private var spin = false
    var body: some View {
        let streak = Int(h.streak)
        let days = Int(model.stats?.days ?? 0)
        let ms: [(String, String, Bool)] = [("3", "连着记 3 天", streak >= 3), ("7", "连着记 7 天", streak >= 7), ("14", "连着记 14 天", streak >= 14),
                                            ("30", "一共记了 30 天", days >= 30), ("100", "一共记了 100 天", days >= 100), ("1", "第一次吃够蛋白", (h.week ?? 0) >= 1)]
        VStack(alignment: .leading, spacing: 12) {
            Text("现在：连着记 \(streak) 天 · 一共记了 \(days) 天").font(.system(size: 14, weight: .bold)).foregroundStyle(PS.ink2)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 14) {
                ForEach(Array(ms.enumerated()), id: \.offset) { i, m in
                    VStack(spacing: 8) {
                        // 6.3.4 立体金币：转起来看得到厚度
                        Coin3D(angle: spin && m.2 ? 360 : 0, size: 84, thickness: 11, lit: m.2) {
                            ZStack {
                                Circle().fill(m.2 ? AnyShapeStyle(LinearGradient(colors: [hx(0xffd34d), hx(0xfec500), hx(0xb98200)], startPoint: .topLeading, endPoint: .bottomTrailing))
                                                  : AnyShapeStyle(hx(0x2c2c2e)))
                                Circle().strokeBorder(m.2 ? hx(0xfff1b0) : .white.opacity(0.08), lineWidth: 3).padding(5)
                                Text(m.0).font(.system(size: m.0.count > 2 ? 22 : 28, weight: .black, design: .rounded)).foregroundStyle(m.2 ? .black : PS.ink3)
                            }
                        }
                        .shadow(color: m.2 ? hx(0xfec500).opacity(0.45) : .clear, radius: 12)
                        .animation(.spring(response: 1.4, dampingFraction: 0.75).delay(Double(i) * 0.1), value: spin)
                        Text(m.1).font(.system(size: 11.5, weight: .bold)).foregroundStyle(m.2 ? .white : PS.ink3).multilineTextAlignment(.center)
                    }
                }
            }
            .padding(.vertical, 6)
            Text("灰色的还没拿到。点一下金牌，它们会转一圈。").font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
        .contentShape(Rectangle())
        .onTapGesture { spin.toggle() }
        .onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { spin = true } }
    }
}

// MARK: ENFJ 感谢卡

struct ThanksCardView: View {
    @State private var who = ""
    @State private var why = "谢谢你今天帮我带饭"
    @State private var image: Image?
    private let presets = ["谢谢你今天帮我带饭", "谢谢你请我吃饭", "谢谢你陪我去食堂", "谢谢你分我零食"]
    var body: some View {
        VStack(spacing: 12) {
            card.depthTilt(9, shine: true, radius: 26)
            PerkChips(items: presets) { why = $0 }
            TextField("写给谁", text: $who).font(.system(size: 15, weight: .semibold)).padding(12).glassCard(cornerRadius: 16)
            if let image {
                ShareLink(item: image, preview: SharePreview("谢谢你", image: image)) {
                    Label("发给 TA", systemImage: "paperplane.fill").font(.system(size: 16, weight: .heavy)).foregroundStyle(PS.onRed)
                        .frame(maxWidth: .infinity).frame(height: 50).background(PS.red, in: Capsule())
                }
            }
        }
        .task(id: who + "|" + why) {
            let r = ImageRenderer(content: card.frame(width: 340))
            r.scale = 3
            if let ui = r.uiImage { image = Image(uiImage: ui) }
        }
    }
    private var card: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(who.isEmpty ? "给你" : "给 \(who)").font(.system(size: 14, weight: .heavy)).foregroundStyle(.black.opacity(0.6))
            Text(why).font(.system(size: 26, weight: .black, design: .rounded)).foregroundStyle(.black).fixedSize(horizontal: false, vertical: true)
            HStack {
                Text("下次我请你 ♡").font(.system(size: 13, weight: .heavy)).foregroundStyle(.black.opacity(0.6))
                Spacer()
                OrbView(size: 42).frame(width: 60)
            }
        }
        .padding(20)
        .background(LinearGradient(colors: [hx(0xffd34d), hx(0xfec500), hx(0xe0a800)], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
}

// MARK: INTP 饮食小实验

struct ExperimentView: View {
    @AppStorage("fp.expName") private var name = ""
    @AppStorage("fp.expStart") private var start = ""
    @AppStorage("fp.expDays") private var days = 7
    @AppStorage("fp.expDone") private var doneRaw = ""
    @AppStorage("fp.expNote") private var note = ""
    @State private var draft = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if name.isEmpty {
                Text("比如：早餐加两个蛋，看下午还饿不饿。").font(.system(size: 13)).foregroundStyle(PS.ink3)
                TextField("实验做什么", text: $draft).font(.system(size: 15)).padding(12).glassCard(cornerRadius: 16)
                Picker("", selection: $days) { Text("7 天").tag(7); Text("14 天").tag(14) }.pickerStyle(.segmented)
                GoldButton(title: "从今天开始", icon: "flask.fill") {
                    guard !draft.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.78)) { name = draft; start = AppModel.today; doneRaw = ""; note = "" }
                }
            } else {
                let done = Set(doneRaw.split(separator: ",").compactMap { Int($0) })
                let today = dayIndex()
                Text("实验：\(name)").font(.system(size: 18, weight: .heavy)).foregroundStyle(.white)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 7), spacing: 8) {
                    ForEach(0..<days, id: \.self) { d in
                        let on = done.contains(d)
                        Button { if d <= today { toggle(d) } } label: {
                            Text("\(d + 1)").font(.system(size: 14, weight: .black, design: .rounded))
                                .foregroundStyle(on ? PS.onRed : (d == today ? .white : PS.ink3))
                                .frame(maxWidth: .infinity).frame(height: 40)
                                .background(on ? AnyShapeStyle(PS.red) : AnyShapeStyle(Color.white.opacity(d <= today ? 0.08 : 0.03)), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(d == today ? PS.red : .clear, lineWidth: 1.5))
                                .rotation3DEffect(.degrees(on ? 0 : 0.001), axis: (x: 1, y: 0, z: 0))
                        }
                        .buttonStyle(.press(0.9))
                    }
                }
                .padding(12).glassCard(cornerRadius: 18)
                TextField("观察记录：有没有变化？", text: $note, axis: .vertical).lineLimit(2...5).font(.system(size: 15)).padding(12).glassCard(cornerRadius: 16)
                Button("结束这个实验") { withAnimation { name = ""; draft = "" } }.font(.system(size: 13, weight: .bold)).foregroundStyle(PS.ink2)
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.75), value: doneRaw)
    }
    private func dayIndex() -> Int {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
        guard let s = f.date(from: start), let t = f.date(from: AppModel.today) else { return 0 }
        return max(0, Calendar.current.dateComponents([.day], from: s, to: t).day ?? 0)
    }
    private func toggle(_ d: Int) {
        var s = Set(doneRaw.split(separator: ",").compactMap { Int($0) })
        if s.contains(d) { s.remove(d) } else { s.insert(d) }
        doneRaw = s.sorted().map(String.init).joined(separator: ",")
        if s.count == days { FXBus.shared.fireworks += 1 }
    }
}

// MARK: INFP 心情颜色日历（最近一个月每天的心情）

struct MoodCalendarView: View {
    @Environment(AppModel.self) private var model
    @State private var days: [DayRecord] = []
    @State private var lead = 0
    @State private var shown = false
    /// 6.3.4 只用灰到金：越开心越金（以前用了紫和青，黑金里很跳；「不错」和「很好」也分不清）
    private let colors: [UInt32] = [0x2c2c2e, 0x48484a, 0x6e6e73, 0xa1a1a6, 0xb98200, 0xfec500]
    private let names = ["没记", "很差", "不太好", "一般", "不错", "很好"]
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("颜色来自每天在「这周」里点的心情。").font(.system(size: 13)).foregroundStyle(PS.ink3)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                // 6.3.4 上面一排星期，第一天对齐到它是星期几，最后一格是今天（白框）
                ForEach(["一", "二", "三", "四", "五", "六", "日"], id: \.self) { Text($0).font(.system(size: 11, weight: .heavy)).foregroundStyle(PS.ink3) }
                ForEach(0..<lead, id: \.self) { _ in Color.clear.frame(height: 38) }
                ForEach(Array(days.enumerated()), id: \.element.id) { i, d in
                    let m = max(0, min(5, d.x?.m ?? 0))
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(hx(colors[m]).opacity(m == 0 ? 0.35 : 1))
                        .frame(height: 38)
                        .overlay(Text(String(d.d.suffix(2))).font(.system(size: 10.5, weight: .heavy, design: .rounded)).foregroundStyle(m >= 4 ? .black.opacity(0.65) : .white.opacity(0.75)))
                        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(d.d == AppModel.today ? .white.opacity(0.9) : .clear, lineWidth: 1.5))
                        .rotation3DEffect(.degrees(shown ? 0 : 90), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
                        .animation(.spring(response: 0.5, dampingFraction: 0.75).delay(Double(i) * 0.015), value: shown)
                }
            }
            .padding(12).glassCard(cornerRadius: 20)
            HStack(spacing: 10) {
                ForEach(1..<6, id: \.self) { k in
                    HStack(spacing: 4) {
                        Circle().fill(hx(colors[k])).frame(width: 10, height: 10)
                        Text(names[k]).font(.system(size: 11, weight: .semibold)).foregroundStyle(PS.ink2)
                    }
                }
            }
            Text("心情不好的日子，也是认真过了的一天。").font(.system(size: 12.5)).foregroundStyle(PS.ink3)
        }
        .task {
            let all = (await model.records(40))?.days.sorted { $0.d < $1.d } ?? []
            days = Array(all.filter { $0.d <= AppModel.today }.suffix(35))
            let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
            if let first = days.first.flatMap({ f.date(from: $0.d) }) { lead = (Calendar.current.component(.weekday, from: first) + 5) % 7 }
            try? await Task.sleep(for: .milliseconds(60))
            shown = true
        }
    }
}

// MARK: ENTP 冷门高蛋白（翻卡片）

struct RareProteinView: View {
    private let items: [(String, String, String)] = [("毛豆", "每 100 克约 13 克蛋白", "超市冷冻柜就有，煮 5 分钟撒点盐"), ("鹰嘴豆", "每 100 克约 19 克（干）", "罐头的直接拌沙拉"),
                                                     ("虾皮", "每 100 克约 30 克", "很咸，煮汤放一小撮就够"), ("希腊酸奶", "每 100 克约 10 克", "比普通酸奶蛋白多一倍"),
                                                     ("腐竹", "每 100 克约 44 克（干）", "泡软凉拌或煮火锅"), ("鸭胸肉", "每 100 克约 19 克", "比鸡胸香，去皮更瘦"),
                                                     ("鱿鱼", "每 100 克约 17 克", "食堂铁板鱿鱼就是"), ("黑豆", "每 100 克约 36 克（干）", "打豆浆时放一把")]
    @State private var open: Set<Int> = []
    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            ForEach(items.indices, id: \.self) { i in
                let on = open.contains(i)
                ZStack {
                    // 6.3.4 正面就写每 100 克多少蛋白（以前只有名字和「点开看看」，七成是空的），背面写怎么吃
                    face(items[i].0, items[i].1, false).modifier(FlipFace(back: false))
                    face("怎么吃", items[i].2, true).rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0)).modifier(FlipFace(back: true))
                }
                .frame(height: 130)
                .modifier(FlipRotate(angle: on ? 180 : 0))
                .onTapGesture { withAnimation(.spring(response: 0.6, dampingFraction: 0.75)) { if on { open.remove(i) } else { open.insert(i) } } }
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: open)
    }
    private func face(_ a: String, _ b: String, _ back: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(a).font(.system(size: back ? 14 : 22, weight: .black, design: .rounded)).foregroundStyle(back ? .black : .white)
            Text(b).font(.system(size: 12, weight: .semibold)).foregroundStyle(back ? .black.opacity(0.65) : PS.ink3)
            Spacer(minLength: 0)
        }
        .padding(14).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(back ? AnyShapeStyle(LinearGradient(colors: [hx(0xffe680), hx(0xfec500)], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(hx(0x1c1c1e)),
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.white.opacity(0.08), lineWidth: 0.5))
    }
}

// MARK: ENFP 尝鲜记录

struct TriedLogView: View {
    @AppStorage("fp.tried") private var raw = ""
    @State private var name = ""
    @State private var face = 0
    private let faces = ["😋", "🙂", "😐", "😖"]
    var body: some View {
        let book = LineBook(key: "fp.tried")
        let rows = Array(book.rows.filter { $0.count >= 3 }.reversed())
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("已经尝过").font(.system(size: 14, weight: .bold)).foregroundStyle(PS.ink2)
                Text("\(rows.count)").font(.system(size: 34, weight: .black, design: .rounded)).foregroundStyle(PS.red).contentTransition(.numericText())
                Text("样新东西").font(.system(size: 14, weight: .bold)).foregroundStyle(PS.ink2)
            }
            HStack(spacing: 8) {
                TextField("刚尝了什么？", text: $name).font(.system(size: 15))
                ForEach(faces.indices, id: \.self) { k in
                    Button { face = k } label: {
                        Text(faces[k]).font(.system(size: 20)).frame(width: 36, height: 36)
                            .background(face == k ? PS.red.opacity(0.35) : .clear, in: Circle())
                            .scaleEffect(face == k ? 1.15 : 1)
                    }
                }
            }
            .padding(10).glassCard(cornerRadius: 16)
            GoldButton(title: "记下来", icon: "sparkles") {
                guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) { book.add([AppModel.today, name, faces[face]]); raw = UserDefaults.standard.string(forKey: "fp.tried") ?? "" }
                name = ""
                FXBus.shared.fireworks += 1
            }
            ForEach(Array(rows.prefix(12).enumerated()), id: \.offset) { _, r in
                HStack(spacing: 12) {
                    Text(r[2]).font(.system(size: 26))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(r[1]).font(.system(size: 15, weight: .heavy)).foregroundStyle(.white)
                        Text(PF.date(r[0])).font(.system(size: 11.5)).foregroundStyle(PS.ink3)
                    }
                    Spacer()
                }
                .padding(12).glassCard(cornerRadius: 16)
                .transition(.depthPop)
            }
        }
    }
}
