import SwiftUI

// 拿去问别的 AI：复制一段话 → 打开它 → 把回答粘贴回来
struct OutsideSteps: View {
    var prompt: String
    var got: (String) -> Void
    @State private var copied = false
    @State private var say = ""
    @Environment(\.openURL) private var open
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            step(1, "复制这段话") { BigButton(title: copied ? "复制好了" : "复制", main: !copied, height: 52) { UIPasteboard.general.string = prompt; withAnimation(.snappy) { copied = true } } }
            step(2, "打开一个 AI，粘贴，发送") {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) { ForEach(AIBriefPage.sites, id: \.0) { n, u in
                    Button { if let l = URL(string: u) { open(l) } } label: { Text(n).font(.system(size: 15, weight: .medium)).lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity).frame(height: 50).background(Color.slate, in: RoundedRectangle(cornerRadius: 14)) }.buttonStyle(Press())
                } }
            }
            step(3, "把它的回答整段复制，回到这里") { BigButton(title: "粘贴回答", main: copied, height: 52) { let t = UIPasteboard.general.string ?? ""; if t.isEmpty { say = "剪贴板是空的，先去复制它的回答" } else if t == prompt { say = "这还是刚才那段话，先去复制它的回答" } else { say = ""; got(t) } } }
            if !say.isEmpty { Text(say).font(.system(size: 16)).foregroundStyle(Color.tired).lineSpacing(4).padding(.top, 10) }
        }
    }
    private func step<V: View>(_ n: Int, _ t: String, @ViewBuilder _ c: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 10) { HStack(alignment: .firstTextBaseline, spacing: 12) { Text("\(n)").font(.num(28)); Text(t).font(.system(size: 18, weight: .bold)) }; c() }.padding(.bottom, 24)
    }
}

struct AIPlanPage: View {
    var outside = false
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @Environment(\.dismiss) private var dismiss
    @State private var days = 4
    @State private var goal = Engine.Goal.leg
    @State private var avoid: Joint?
    @State private var words = ""
    @State private var draft: WeekDraft?
    @State private var trouble = ""
    @State private var steps = false
    var body: some View {
        ZStack(alignment: .top) {
            Backdrop(name: "ai", lift: 14, ratio: 4 / 3, stops: [stop(0.15, 0), stop(0, 0.14), stop(1, 0.41)])
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Color.clear.frame(height: 178)
                    if let d = draft { result(d) } else if steps { outsideSteps } else { ask }
                }.padding(.horizontal, 24).padding(.bottom, 100)
            }.scrollIndicators(.hidden).scrollDismissesKeyboard(.immediately)
            HStack { BackButton(); Spacer() }.padding(.horizontal, 12)
        }
        .safeAreaInset(edge: .bottom) {
            Group {
                if let d = draft {
                    HStack(spacing: 12) {
                        BigButton(title: "再改改", main: false) { withAnimation(.snappy) { draft = nil } }.frame(maxWidth: 140)
                        BigButton(title: "就用这个") { store.apply(d, avoid: avoid); nav.tab = .plan; dismiss() }
                    }
                } else if steps { BigButton(title: "回去改选项", main: false) { withAnimation(.snappy) { steps = false; trouble = "" } }
                } else { BigButton(title: outside ? "做成一段话" : "排好给我看", action: make) }
            }.padding(.horizontal, 24).padding(.top, 10).padding(.bottom, 12).background(Color.ink.ignoresSafeArea())
        }
        .foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea()).turns(330)
        .onAppear { if avoid == nil { avoid = store.data.avoid }; if ProcessInfo.processInfo.arguments.contains("aidone") { avoid = .knee; draft = rules() } }
    }
    private var prompt: String { AIPlan.prompt(days: days, goal: goal, avoid: avoid, words: String(words.prefix(200)), sessions: store.data.sessions, all: store.exercises.filter { !$0.custom }, now: store.clock()) }
    private var outsideSteps: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("拿去问一下").font(.hei(42)).kerning(-0.5).padding(.bottom, 24)
            OutsideSteps(prompt: prompt) { t in
                do { let d = try AIPlan.read(t, days: days, avoid: avoid, all: store.exercises); trouble = ""; withAnimation(.snappy) { draft = d } }
                catch { trouble = ((error as? AIPlan.Bad)?.why ?? "看不懂它的回答") + "。让它按要求重新回一次，再粘贴。" }
            }
            if !trouble.isEmpty { Text(trouble).font(.system(size: 16)).foregroundStyle(Color.tired).lineSpacing(4) }
        }
    }
    private var ask: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(outside ? "用豆包或 ChatGPT 排" : "帮你排一周").font(.hei(42)).kerning(-0.5).lineLimit(1).minimumScaleFactor(0.7).padding(.bottom, 26)
            group("一周能练几天") { ForEach(3..<7, id: \.self) { n in box("\(n) 天", days == n) { days = n } } }
            group("最想练哪里") { ForEach(Engine.Goal.allCases, id: \.self) { g in box(g.rawValue, goal == g) { goal = g } } }
            group("哪里不舒服，要避开") { box("没有", avoid == nil) { avoid = nil }; ForEach(Joint.allCases, id: \.self) { j in box(j.rawValue, avoid == j) { avoid = j } } }
            if outside {
                TextField("还有什么想说的（可以不写）", text: $words, axis: .vertical).font(.system(size: 17)).lineLimit(1...3).padding(16).background(Color.slate, in: RoundedRectangle(cornerRadius: 14))
            } else {
                Text("这里按固定的规则来排。").font(.system(size: 15)).foregroundStyle(Color.mute)
            }
        }
    }
    private func group<V: View>(_ t: String, @ViewBuilder _ c: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 10) { Text(t).font(.system(size: 18, weight: .bold)); HStack(spacing: 8, content: c) }.padding(.bottom, 26)
    }
    private func box(_ t: String, _ on: Bool, _ f: @escaping () -> Void) -> some View {
        Button { Feel.tick(store.data.settings); f() } label: { Text(t).font(.system(size: 16, weight: .medium)).foregroundStyle(on ? Color.ink : Color.chalk).frame(maxWidth: .infinity).frame(height: 50).background(on ? Color.chalk : Color.slate, in: RoundedRectangle(cornerRadius: 14)) }.buttonStyle(Press()).accessibilityAddTraits(on ? .isSelected : [])
    }
    private func result(_ d: WeekDraft) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("排好了，练 \(d.week.compactMap { $0 }.count) 天").font(.hei(42)).kerning(-0.5).lineLimit(1).minimumScaleFactor(0.7)
            Text(d.why).font(.system(size: 16)).foregroundStyle(Color.soft).lineSpacing(5).padding(.top, 8)
            if !trouble.isEmpty { Text(trouble).font(.system(size: 15)).foregroundStyle(Color.tired).lineSpacing(4).padding(.top, 8) }
            VStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { i in
                    let t = d.week[i].flatMap { id in d.made.first { $0.id == id } ?? store.template(id) ?? Catalog.templates.first { $0.id == id } }
                    HStack(alignment: .firstTextBaseline, spacing: 0) {
                        Text(Engine.dayNames[i]).frame(width: 62, alignment: .leading)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(t?.name ?? "休息").fontWeight(.bold)
                            if let t { Text(names(t)).font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(2) }
                        }
                        Spacer(minLength: 0)
                    }.font(.system(size: 17)).foregroundStyle(t == nil ? Color(hex: 0x9AA3AB) : Color.chalk).padding(.vertical, 11)
                }
            }.padding(.top, 14)
        }
    }
    private func names(_ t: Template) -> String { Engine.avoid(t.items, avoid, all: store.exercises).compactMap { store.ex($0.ex)?.name }.joined(separator: "、") }
    private func rules() -> WeekDraft {
        let a = goal == .all ? "三个部位轮着练" : "\(goal.rawValue)排在最前面，趁最有劲的时候练"
        let b = avoid.map { "。避开了会压到\($0.rawValue)的动作，疼得厉害就先别练，去看医生。" } ?? "。同一个部位不会连着两天练。"
        return WeekDraft(why: a + b, week: Engine.schedule(days: days, goal: goal), made: [], byAI: false)
    }
    private func make() {
        trouble = ""
        if outside { withAnimation(.snappy) { steps = true }; return }
        withAnimation(.snappy) { draft = rules() }
    }
}

// 复制一段话去问：训练记录整理好
struct AIBriefPage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @Environment(\.openURL) private var open
    @State private var ask = ""
    @State private var copied = false
    static let sites: [(String, String)] = [("豆包", "https://www.doubao.com/chat/"), ("DeepSeek", "https://chat.deepseek.com/"), ("Kimi", "https://www.kimi.com/"), ("千问", "https://www.qianwen.com/"), ("元宝", "https://yuanbao.tencent.com/"), ("ChatGPT", "https://chatgpt.com/"), ("Claude", "https://claude.ai/"), ("Gemini", "https://gemini.google.com/")]
    var body: some View {
        let t = AITalk.brief(store.data, all: Dictionary(store.exercises.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a }), ask: ask, now: store.clock())
        VStack(alignment: .leading, spacing: 0) {
            BackButton().padding(.leading, -12)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("拿去别的 AI 问").font(.hei(38)).padding(.top, 6)
                    Text("最近四周练了什么，整理成一段话。复制过去就能问，不花钱。").font(.system(size: 16)).foregroundStyle(Color.soft).lineSpacing(5).padding(.top, 8).padding(.bottom, 20)
                    TextField("想问什么？比如：我卧推为什么一直不涨", text: $ask, axis: .vertical).font(.system(size: 17)).lineLimit(2...4).padding(16).background(Color.slate, in: RoundedRectangle(cornerRadius: 14)).onChange(of: ask) { _, _ in copied = false }
                    Text(t).font(.system(size: 14)).foregroundStyle(Color.mute).lineSpacing(4).lineLimit(9).padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 14)).padding(.top, 12)
                    HStack(spacing: 10) {
                        BigButton(title: copied ? "复制好了" : "复制这段话", main: !copied, height: 54) { UIPasteboard.general.string = t; withAnimation(.snappy) { copied = true } }
                        ShareLink(item: t) { Image(systemName: "square.and.arrow.up").font(.system(size: 20, weight: .semibold)).frame(width: 60, height: 54).background(Color.slate, in: Capsule()) }.accessibilityLabel("发到别的 App")
                    }.padding(.top, 14)
                    Text("然后打开一个，粘贴，发送").font(.system(size: 18, weight: .bold)).padding(.top, 28).padding(.bottom, 12)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) { ForEach(Self.sites, id: \.0) { n, u in
                        Button { if let l = URL(string: u) { open(l) } } label: { Text(n).font(.system(size: 15, weight: .medium)).lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity).frame(height: 50).background(Color.slate, in: RoundedRectangle(cornerRadius: 14)) }.buttonStyle(Press())
                    } }
                    Hair().padding(.top, 28)
                    Button { nav.path.append(.askWeek) } label: { HStack { VStack(alignment: .leading, spacing: 2) { Text("让它帮你排一周").font(.system(size: 17, weight: .bold)); Text("把它的回答粘贴回来，直接变成课表").font(.system(size: 14)).foregroundStyle(Color.mute) }; Spacer(); Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.mute) }.frame(height: 70).contentShape(Rectangle()) }.buttonStyle(Press())
                }.padding(.bottom, 40)
            }.scrollIndicators(.hidden).scrollDismissesKeyboard(.interactively)
        }.padding(.horizontal, 24).foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
    }
}

// 让 AI 做一套训练
struct AIOnePage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var words = ""
    @State private var steps = false
    @State private var say = ""
    @State private var got: Template?
    private var prompt: String { AIPlan.onePrompt(String(words.prefix(200)), avoid: store.data.avoid, all: store.exercises) }
    var body: some View {
        ZStack(alignment: .top) {
            Backdrop(name: "arm", stops: [stop(0.3, 0), stop(0, 0.14), stop(1, 0.44)])
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Color.clear.frame(height: 210)
                    if let t = got {
                        Text(t.name).font(.hei(48)).lineLimit(1).minimumScaleFactor(0.6)
                        Text("\(t.items.count) 个动作，大约 \(Engine.minutes(t.items, store.ex)) 分钟").font(.system(size: 16)).foregroundStyle(Color.soft).padding(.bottom, 10)
                        ForEach(t.items) { i in if let e = store.ex(i.ex) { ItemRow(e: e, i: i, kg: store.kg(e.id)) } }
                    } else {
                        Text(steps ? "拿去问一下" : "让 AI 做一套").font(.hei(42)).kerning(-0.5).padding(.bottom, 18)
                        if steps { OutsideSteps(prompt: prompt) { read($0) } } else {
                            Text("想练什么").font(.system(size: 18, weight: .bold)).padding(.bottom, 10)
                            TextField("比如：半小时，练肩，只有哑铃", text: $words, axis: .vertical).font(.system(size: 17)).lineLimit(2...4).padding(16).background(Color.slate, in: RoundedRectangle(cornerRadius: 14))
                            ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(["半小时", "只有哑铃", "不用器械", "练肩", "练背", "练臀", "今天很累，轻一点"], id: \.self) { w in Chip(title: w, on: words.contains(w)) { if words.contains(w) { words = words.replacingOccurrences(of: "，" + w, with: "").replacingOccurrences(of: w, with: "") } else { words += (words.isEmpty ? "" : "，") + w } } } }.padding(.horizontal, 24) }.scrollIndicators(.hidden).padding(.horizontal, -24).padding(.top, 12)
                        }
                    }
                    if !say.isEmpty { Text(say).font(.system(size: 16)).foregroundStyle(Color.tired).lineSpacing(4).padding(.top, 14) }
                }.padding(.horizontal, 24).padding(.bottom, 30)
            }.scrollIndicators(.hidden).scrollDismissesKeyboard(.immediately)
            HStack { BackButton(); Spacer() }.padding(.horizontal, 12)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                if let t = got { HStack(spacing: 12) { BigButton(title: "再来一个", main: false) { got = nil }.frame(maxWidth: 140); BigButton(title: "加进我的训练") { let id = store.add(t); nav.path.removeLast(); nav.path.append(.template(id)) } } }
                else if steps { BigButton(title: "回去改要求", main: false) { steps = false; say = "" } }
                else { BigButton(title: "用豆包或 ChatGPT 做") { say = ""; steps = true } }
            }.padding(.horizontal, 24).padding(.top, 10).padding(.bottom, 12).background(Color.ink.ignoresSafeArea())
        }.foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea()).turns(330)
    }
    private func read(_ t: String) {
        do { let x = try AIPlan.readOne(t, avoid: store.data.avoid, all: store.exercises); say = ""; withAnimation(.snappy) { got = x; steps = false } }
        catch { say = ((error as? AIPlan.Bad)?.why ?? "看不懂它的回答") + "，再试一次。" }
    }
}
