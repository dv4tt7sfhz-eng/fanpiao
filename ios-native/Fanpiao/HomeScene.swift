import SwiftUI

// MARK: - 5.7 场景回到新首页
//
// 用户：「你把软件之前那个场景化理念搞哪里去了」→ 选了「三个都要」：
// 1. 四种首页最上面一张场景卡，按「此刻」换（晚上排明天、发生活费、饭局、深夜、赶早八、不在学校、这周很忙、不舒服）；
//    早上选档、饭点吃这个、过了饭点吃了吗，本来就在主卡片上，不重复。
// 2. 首页「今天不一样」：赶早八 / 饭局 / 不舒服 / 这周很忙 / 不在学校，选了今天的饭马上重排。
// 3. 同一个场景，按饭票人格换说法：语气（数据 / 温暖 / 热情 / 带劲 / 俏皮）、J 型先给安排、F 型先说做得好的、管饭猫安静的只说一行。
// 点场景卡打开的是原来「此刻」的那一页（和第 5 种首页同一套），做完自动关。

struct SceneCardSpec {
    let key: String
    let icon: String
    let kicker: String
    let title: String
    let sub: String
    let cta: String
    var tint: Color
    /// 不开场景页、直接做的（不在学校 → 回学校了）
    var direct: (() async -> Void)? = nil
}

@MainActor
enum SceneTalk {
    static func spec(_ n: NowVM, _ h: HomeVM, model: AppModel) -> SceneCardSpec? {
        let tone = Persona.tone
        let t = Persona.type
        let j = t?.code.hasSuffix("J") ?? true
        let done = h.meals.filter { $0.items.contains(where: \.done) }.count
        let left = max(0, h.T.protein - h.eaten.p)
        let pct = Int(min(1, h.eaten.p / max(1, h.T.protein)) * 100)
        switch n.key {
        case "wrap":
            let title: String
            if Persona.goodFirst && done > 0 { title = "今天好好吃了 \(done) 顿" }
            else {
                switch tone {
                case .data: title = h.nonum ? "今天的计划完成了大半" : "今天完成 \(pct)%"
                case .punchy: title = "今天收工！"
                case .hot: title = "今天辛苦啦！"
                case .playful: title = "今天的饭局散场了"
                case .warm: title = "今天辛苦啦"
                }
            }
            let tail = left > 8 && !h.nonum ? "蛋白还差 \(Fmt.n(left))g，睡前补一点；" : ""
            let sub = j ? "\(tail)先把明天排好，明早不用想。" : "\(tail)明天吃什么已经排了一份，想改再点。"
            return SceneCardSpec(key: "wrap", icon: "moon.haze.fill", kicker: "此刻 · 晚上收尾", title: title, sub: sub,
                                 cta: j ? "排明天" : "看看", tint: hx(0x7a5cff))
        case "payday":
            let m = n.money
            let title = tone == .data ? "本月 ¥\(Fmt.n(m.month)) 到账" : tone == .playful ? "钱包回血了" : "发生活费啦"
            let sub = j ? "先定这个月：先囤什么、每天大概能花多少。" : "看一眼这个月先囤什么就好，剩下的饭票帮你排。"
            return SceneCardSpec(key: "payday", icon: "yensign.circle.fill", kicker: "此刻 · 发生活费", title: title, sub: sub,
                                 cta: "看这个月", tint: hx(0xffb83c))
        case "feast":
            let s = n.slot == "l" ? "中午" : "今晚"
            let title = tone == .playful ? "\(s)有饭局，放开吃" : "\(s)有饭局"
            let sub = Persona.gentle ? "那一顿先不排，开心吃；回来大概说一下吃了多少就好。" : "那一顿先不排、量先留出来；吃完记一下大概吃了多少。"
            return SceneCardSpec(key: "feast:\(n.slot)", icon: "wineglass.fill", kicker: "此刻 · 今天不一样", title: title, sub: sub,
                                 cta: "记饭局", tint: hx(0xff6a8a))
        case "night":
            let title = tone == .data ? "23 点后：只加低热量的" : tone == .playful ? "深夜的胃在敲门" : "深夜饿了？"
            let sub = Persona.gentle ? "饿了就吃点，挑几样不撑的，好好睡觉。" : "挑几样不撑胃的，别影响睡觉。"
            return SceneCardSpec(key: "night", icon: "moon.stars.fill", kicker: "此刻 · 深夜", title: title, sub: sub,
                                 cta: "看看吃什么", tint: hx(0x5a6cff))
        case "early":
            return SceneCardSpec(key: "early", icon: "figure.run", kicker: "此刻 · 赶早八", title: tone == .punchy ? "赶早八，冲！" : "今天赶早八",
                                 sub: "早饭换成拿了就走的，路上也能吃。", cta: "看早饭", tint: hx(0xff9a3c))
        case "away":
            return SceneCardSpec(key: "away", icon: "house.fill", kicker: "此刻 · 不在学校", title: "在家 / 在外面",
                                 sub: "这几天不排食堂，回学校了点一下就恢复。", cta: "回学校了", tint: hx(0x58d68d),
                                 direct: { await model.setLife(["away": false]) })
        case "busy":
            return SceneCardSpec(key: "busy", icon: "bolt.fill", kicker: "此刻 · 这周很忙", title: tone == .warm ? "这周辛苦了" : "这周很忙模式",
                                 sub: "只排最省事的，少提醒；忙完点一下。", cta: "不忙了", tint: hx(0xffd27a),
                                 direct: { await model.setLife(["busyTo": ""]) })
        default:
            return nil
        }
    }
}

/// 四种首页最上面的场景卡（加上「不舒服」的小条）
struct HSSceneCard: View {
    @Environment(AppModel.self) private var model
    @State private var open: String?

    var body: some View {
        VStack(spacing: 10) {
            if let n = model.now, n.sick {
                HStack(spacing: 8) {
                    Image(systemName: "thermometer.medium").foregroundStyle(hx(0xff8a90))
                    Text("今天不舒服：多吃热的、好消化的，今天不提超标").font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                    Spacer(minLength: 0)
                    Button("好了") { Task { await model.setFlag("sick", .bool(false)) } }
                        .font(.system(size: 12.5, weight: .heavy)).foregroundStyle(.white)
                        .padding(.horizontal, 10).frame(height: 28).glassCapsule()
                }
                .padding(.horizontal, 14).padding(.vertical, 10)
                .glassCard(cornerRadius: 18, tint: hx(0xff8a90).opacity(0.12))
                .transition(.depthDrop)
            }
            if let n = model.now, let h = model.home, let s = SceneTalk.spec(n, h, model: model) {
                card(s)
                    .id(s.key)
                    .transition(.depthDrop)
            }
        }
        .animation(.spring(response: 0.5, dampingFraction: 0.86), value: model.now?.key)
        .animation(.spring(response: 0.5, dampingFraction: 0.86), value: model.now?.sick)
        .sheet(item: Binding(get: { open.map(SceneOpen.init) }, set: { open = $0?.key })) { o in
            SceneSheet(key: o.key).environment(model)
        }
        .task {
            // 截图用：-fpFlag feast:d / sick / early / busy / away 先把「今天不一样」打开
            if let f = LaunchArgs.value("-fpFlag") {
                try? await Task.sleep(for: .milliseconds(1500))
                let p = f.split(separator: ":").map(String.init)
                switch p[0] {
                case "feast": await model.setFlag("feast", .str(p.count > 1 ? p[1] : "d"))
                case "busy": await model.setLife(["busyTo": AppModel.date(offset: 6)])
                case "away": await model.setLife(["away": true])
                default: await model.setFlag(p[0], .bool(true))
                }
            }
            if let s = LaunchArgs.value("-fpSceneOpen") { try? await Task.sleep(for: .milliseconds(2500)); open = s }
            // 过了一个场景的钟点（比如 20 点进入晚上收尾）就换卡片
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(120))
                await model.loadNow()
            }
        }
    }

    @Environment(\.warmUI) private var warm
    @Environment(\.warmTier) private var tier
    private var isPhoto: Bool { if case .photo = tier { return true } else { return false } }
    private func card(_ s0: SceneCardSpec) -> some View {
        // 6.28 暖色首页：场景卡不用冷银，图标和小字是琥珀，按钮是暖白底深字
        var s = s0
        if warm { s.tint = Warm.amber }
        let quiet = Persona.cat == .quiet
        return Button {
            if let d = s.direct { Task { await d() } } else { open = s.key }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: s.icon)
                    .font(.system(size: quiet ? 16 : 20, weight: .bold)).foregroundStyle(s.tint)
                    .frame(width: quiet ? 34 : 44, height: quiet ? 34 : 44)
                    .background(s.tint.opacity(warm ? 0.12 : 0.16), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    if !quiet { Text(s.kicker).font(.system(size: 11.5, weight: .heavy)).foregroundStyle(s.tint) }
                    Text(s.title).font(.system(size: quiet ? 15 : 18, weight: .heavy)).foregroundStyle(warm ? Warm.ink : .white).lineLimit(1).minimumScaleFactor(0.8)
                    if !quiet { Text(s.sub).font(.system(size: 12.5)).foregroundStyle(warm ? Warm.ink2 : PS.ink2).lineLimit(2).fixedSize(horizontal: false, vertical: true) }
                }
                Spacer(minLength: 4)
                Text(s.cta).font(.system(size: 13, weight: .heavy)).foregroundStyle(warm ? Warm.onAmber : .white)
                    .padding(.horizontal, 12).frame(height: 32)
                    .background(warm ? Warm.ink : s.tint.opacity(0.85), in: Capsule())
            }
            .padding(14)
            // 6.29 第 2 版（此刻最重）：卡片做高，铺一整张 16:9 照片，字压在下面暗的地方
            .frame(maxWidth: .infinity, minHeight: isPhoto ? 196 : nil, alignment: .bottom)
            .glassCard(cornerRadius: 22, tint: warm ? nil : s.tint.opacity(0.12), interactive: true)
            .shimmer()
            .depthTilt(5, shine: true, radius: 22)
        }
        .buttonStyle(.press(0.97))
    }
}

private struct SceneOpen: Identifiable { let key: String; var id: String { key } }

/// 点场景卡打开的「此刻」页（和第 5 种首页是同一套场景页）。场景做完了（自动判断换成别的）就自己关
struct SceneSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let key: String
    @State private var start: String?

    var body: some View {
        NowPage()
            .overlay(alignment: .bottom) {
                Button { dismiss() } label: {
                    Label("回首页", systemImage: "chevron.down").font(.system(size: 15, weight: .heavy)).foregroundStyle(.white)
                        .padding(.horizontal, 20).frame(height: 46).glassCapsule()
                }
                .buttonStyle(.press(0.95))
                .padding(.bottom, 24)
            }
            .onAppear {
                start = model.now?.key
                model.pickScene(key)
            }
            .onDisappear { model.clearOverride() }
            // 场景里做完：页面会把 override 清掉；这时关掉回首页
            .onChange(of: model.sceneOverride) { _, v in if v == nil { dismiss() } }
            .presentationDragIndicator(.visible)
    }
}

// MARK: - 今天不一样

/// 6.2 「今天不一样」：没选的时候是顶上那一排里的一个小按钮（不再单独占一整行）；选了以后才变成一整条，写着今天哪里不一样。
/// 弹页挂在「今天」页最外层（PerkBus.diff），按钮出现、消失不会把打开着的页关掉。
struct HSDiffButton: View {
    @Environment(AppModel.self) private var model
    @Environment(\.warmUI) private var warm
    @Environment(\.warmTopV) private var topV
    var compact = false
    /// 6.29 第 4 版：放进合成的大卡里时上面画一道细线
    var divider = false
    var body: some View {
        let n = model.now
        let on0: [String?] = [n?.flags.early == true ? "赶早八" : nil, n?.feast.map { $0.slot == "l" ? "午饭饭局" : "晚饭饭局" },
                  n?.sick == true ? "不舒服" : nil, n?.busy == true ? "很忙" : nil, n?.away == true ? "不在学校" : nil]
        let on = (on0 + [model.home?.brunch == true ? "早午饭合一顿" : nil]).compactMap { $0 }
        if compact {
            if on.isEmpty {
                Button { PerkBus.shared.diff = true } label: {
                    Label("今天不一样", systemImage: warm ? "calendar.badge.clock" : "wand.and.stars").font(.system(size: 13, weight: .heavy)).foregroundStyle(warm ? Warm.ink : .white)
                        .padding(.horizontal, 14).frame(height: 44).glassCard(cornerRadius: 22, interactive: true)
                }
                .buttonStyle(.press(0.95))
            } else if warm && topV == 0 {
                // 6.28 暖色首页：选了的时候也只是这一排里的一个小胶囊（不再单独占一整行把下一顿挤下去）
                Button { PerkBus.shared.diff = true } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "calendar.badge.clock").font(.system(size: 13, weight: .bold)).foregroundStyle(Warm.amber)
                        Text(on.joined(separator: " · ")).font(.system(size: 13, weight: .heavy)).foregroundStyle(Warm.ink).lineLimit(1)
                    }
                    .padding(.horizontal, 14).frame(height: 44).glassCard(cornerRadius: 22, interactive: true)
                }
                .buttonStyle(.press(0.95))
            }
        } else if !on.isEmpty {
            if divider {
                VStack(spacing: 0) {
                    Rectangle().fill(Warm.line).frame(height: 1).padding(.horizontal, 14)
                    bar(on)
                }
            } else {
                bar(on)
            }
        }
    }

    private func bar(_ on: [String]) -> some View {
        Button { PerkBus.shared.diff = true } label: {
            HStack(spacing: 8) {
                Image(systemName: warm ? "calendar.badge.clock" : "wand.and.stars").font(.system(size: 13, weight: .bold)).foregroundStyle(warm ? Warm.amber : PS.red)
                Text("今天不一样").font(.system(size: 14, weight: .heavy)).foregroundStyle(warm ? Warm.ink : .white)
                Text(on.isEmpty ? "赶早八、饭局、不舒服…选了马上重排" : on.joined(separator: " · "))
                    .font(.system(size: 12)).foregroundStyle(warm ? Warm.ink2 : (on.isEmpty ? PS.ink3 : (Look.ti ? PS.ink2 : hx(0xffb0a8)))).lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(warm ? Warm.ink3 : PS.ink3)
            }
            .padding(.horizontal, 14).frame(height: 44)
            .glassCard(cornerRadius: 22, interactive: true)
        }
        .buttonStyle(.press(0.97))
    }
}

struct DiffSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var busy = ""

    private struct Opt { let id: String; let icon: String; let name: String; let sub: String; let tint: Color }
    private let opts: [Opt] = [
        Opt(id: "brunch", icon: "sun.haze.fill", name: "早午饭合一顿", sub: "睡个懒觉：早饭不排，午饭多一点", tint: hx(0xe8e8ed)),
        Opt(id: "early", icon: "figure.run", name: "赶早八", sub: "早饭换成拿了就走的", tint: hx(0xff9a3c)),
        Opt(id: "feastL", icon: "fork.knife", name: "中午有饭局", sub: "午饭先不排，量留出来", tint: hx(0xff6a8a)),
        Opt(id: "feastD", icon: "wineglass.fill", name: "晚上有饭局", sub: "晚饭先不排，量留出来", tint: hx(0xff6a8a)),
        Opt(id: "sick", icon: "thermometer.medium", name: "不舒服", sub: "热的、好消化的，不提超标", tint: hx(0xff8a90)),
        Opt(id: "busy", icon: "bolt.fill", name: "这周很忙", sub: "7 天只排最省事的，少提醒", tint: hx(0xffd27a)),
        Opt(id: "away", icon: "house.fill", name: "不在学校", sub: "回家 / 出去玩，不排食堂", tint: hx(0x58d68d)),
    ]

    var body: some View {
        SheetFrame(title: "今天不一样") {
            EmblemHeader(kind: .diff, height: 170)
            Text(intro).font(.system(size: 14)).foregroundStyle(PS.ink2)
            ForEach(opts, id: \.id) { o in
                let on = isOn(o.id)
                Button { Task { busy = o.id; await toggle(o.id, on); busy = "" } } label: {
                    HStack(spacing: 12) {
                        Image(systemName: o.icon).font(.system(size: 18, weight: .bold)).foregroundStyle((Look.gold ? PS.red : o.tint))
                            .frame(width: 42, height: 42).background((Look.gold ? PS.red : o.tint).opacity(0.15), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(o.name).font(.system(size: 16, weight: .heavy)).foregroundStyle(.white)
                            Text(on ? "已打开 · 点一下取消" : o.sub).font(.system(size: 12.5)).foregroundStyle(on ? (Look.gold ? PS.red : o.tint) : PS.ink2)
                        }
                        Spacer(minLength: 0)
                        if busy == o.id { ProgressView().tint(.white) }
                        else { Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 22)).foregroundStyle(on ? (Look.gold ? PS.red : o.tint) : PS.ink3) }
                    }
                    .padding(12)
                    .glassCard(cornerRadius: 20, tint: on ? (Look.gold ? PS.red : o.tint).opacity(0.14) : nil, interactive: true)
                }
                .buttonStyle(.press(0.97))
                .disabled(!busy.isEmpty)
            }
        }
    }

    /// 按饭票人格换开头那句话
    private var intro: String {
        switch Persona.tone {
        case .data: return "选了以后今天剩下的几顿立刻重排，蛋白目标不变。"
        case .punchy: return "选一个，马上重排。"
        case .playful: return "计划赶不上变化？告诉饭票，它来改。"
        case .hot: return "没关系，计划跟着你走！选一个，马上帮你重排～"
        case .warm: return "今天不一样也没关系，选一个，饭票帮你重新排好。"
        }
    }

    private func isOn(_ id: String) -> Bool {
        let n = model.now
        switch id {
        case "brunch": return model.home?.brunch == true
        case "early": return n?.flags.early == true
        case "feastL": return n?.feast?.slot == "l" && n?.feast?.done == false
        case "feastD": return n?.feast?.slot == "d" && n?.feast?.done == false
        case "sick": return n?.sick == true
        case "busy": return n?.busy == true
        default: return n?.away == true
        }
    }

    private func toggle(_ id: String, _ on: Bool) async {
        switch id {
        case "brunch": await model.setFlag("brunch", .bool(!on))
        case "early": await model.setFlag("early", .bool(!on))
        case "feastL": await model.setFlag("feast", on ? .bool(false) : .str("l"))
        case "feastD": await model.setFlag("feast", on ? .bool(false) : .str("d"))
        case "sick":
            await model.setFlag("sick", .bool(!on))
            if !on { model.say(Persona.gentle ? "照顾好自己，今天不提超标" : "今天多吃热的、好消化的") }
        case "busy": await model.setLife(["busyTo": on ? "" : AppModel.date(offset: 6)])
        default: await model.setLife(["away": !on])
        }
        if !on { model.say("今天剩下的已经重新排好了") }
    }
}
