import SwiftUI

// MARK: - 6.19 专属功能页学 Norg 的计划库
// 16 种饭票人格按 4 组横着滑的大图卡（GPT 画的科幻人格图 + 超大的字），自己的类型在最上面一张宽卡；
// 点进去是整页大图开头（像 Norg 的计划详情），下面是这一型的专属功能。

struct PTypeRoute: Hashable, Identifiable {
    let code: String
    var id: String { code }
}

enum PTypeArt {
    static func image(_ code: String) -> UIImage? { UIImage(named: "pt_\(code)") }

    /// 卡片上的大字分两行（手排：中文自动换行会把一个词拆到两行）
    static let lines: [String: String] = [
        "ISTJ": "准点\n干饭人", "ISFJ": "默默照顾人\n的饭友", "ESTJ": "干饭\n总指挥", "ESFJ": "饭局\n组织者",
        "ISTP": "极简\n干饭人", "ISFP": "好看\n就吃派", "ESTP": "说吃\n就吃派", "ESFP": "快乐\n干饭人",
        "INTJ": "最优解\n干饭人", "INFJ": "有意义\n地吃", "ENTJ": "目标\n干饭人", "ENFJ": "带大家\n一起吃",
        "INTP": "忘了吃饭\n的思考者", "INFP": "看心情吃饭\n的诗人", "ENTP": "天天\n尝新派", "ENFP": "热情\n饭搭子",
    ]
    static func title(_ t: PType) -> String { lines[t.code] ?? t.name }

    /// 分组的顺序（和 PType.group 的写法一样）
    static let groups = ["守护者 SJ", "体验派 SP", "远见派 NJ", "灵感派 NP"]
    /// 「守护者 SJ」→「守护者」
    static func groupName(_ t: PType) -> String { t.group.components(separatedBy: " ").first ?? t.group }

    static func perks(_ t: PType) -> [Perk] { Perk.allCases.filter { $0.owner == t.code } }
}

/// 人格图：铺满、贴底（图里的东西都在下半张，上半张是黑的，正好放字）
struct PTypeImage: View {
    let code: String
    var body: some View {
        if let ui = PTypeArt.image(code) {
            GeometryReader { g in
                Image(uiImage: ui).resizable().scaledToFill()
                    .frame(width: g.size.width, height: g.size.height, alignment: .bottom)
                    .clipped()
            }
            .accessibilityHidden(true)
        } else {
            Color.black
        }
    }
}

/// 照片上的小标签（Norg 的「周期」）
struct PhotoPill: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(.black.opacity(0.45), in: Capsule())
            .overlay(Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 0.5))
    }
}

/// 短横线 + 一行小字（Norg 卡片底下那条）
struct PhotoDashLine: View {
    let text: String
    var body: some View {
        HStack(spacing: 8) {
            Capsule().fill(.white.opacity(0.85)).frame(width: 16, height: 3)
            Text(text).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(.white.opacity(0.8)).lineLimit(1)
        }
    }
}

/// 一张竖版大图卡：图 + 标签 + 两行大字 + 短横线；卡片下面两行说明
struct PTypeCard: View {
    let t: PType
    var mine = false
    var w: CGFloat = 172

    var body: some View {
        let h = w * 1.25
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        VStack(alignment: .leading, spacing: 10) {
            ZStack(alignment: .topLeading) {
                PTypeImage(code: t.code)
                LinearGradient(stops: [.init(color: .black.opacity(0.5), location: 0), .init(color: .clear, location: 0.5),
                                       .init(color: .clear, location: 0.72), .init(color: .black.opacity(0.7), location: 1)],
                               startPoint: .top, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 10) {
                    PhotoPill(text: mine ? "\(t.code) · 你" : t.code)
                    Text(PTypeArt.title(t))
                        .font(.system(size: 27, weight: .black))
                        .foregroundStyle(.white)
                        .lineSpacing(-1)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                        .shadow(color: .black.opacity(0.5), radius: 8)
                    Spacer(minLength: 0)
                    PhotoDashLine(text: t.one)
                }
                .padding(14)
            }
            .frame(width: w, height: h)
            .clipShape(shape)
            .overlay(shape.strokeBorder(.white.opacity(0.08), lineWidth: 1))
            VStack(alignment: .leading, spacing: 2) {
                Text("\(PTypeArt.perks(t).count) 个专属功能")
                    .font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
                Text("推荐首页：\(t.style.name)")
                    .font(.system(size: 12.5)).foregroundStyle(PS.ink2)
            }
            .padding(.leading, 2)
        }
        .frame(width: w, alignment: .leading)
        .contentShape(Rectangle())
    }
}

/// 自己的类型：最上面一张宽卡，图从右边进来、往左慢慢变黑（像 Norg 的「记一餐」卡）
struct PTypeWideCard: View {
    let t: PType
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
        ZStack(alignment: .leading) {
            Color.black
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                PTypeImage(code: t.code)
                    .frame(width: 200)
                    .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.45)],
                                         startPoint: .leading, endPoint: .trailing))
            }
            VStack(alignment: .leading, spacing: 8) {
                PhotoPill(text: "你的类型 · \(t.code)")
                Text(t.name)
                    .font(.system(size: 30, weight: .black)).foregroundStyle(.white)
                    .lineLimit(2).minimumScaleFactor(0.7)
                    .shadow(color: .black.opacity(0.6), radius: 10)
                Text(t.one).font(.system(size: 13, weight: .medium)).foregroundStyle(.white.opacity(0.72)).lineLimit(2)
                Spacer(minLength: 0)
                PhotoDashLine(text: "\(PTypeArt.perks(t).count) 个专属功能 · 点开看")
            }
            .padding(18)
            .frame(maxWidth: 230, alignment: .leading)
        }
        .frame(height: 214)
        .clipShape(shape)
        .overlay(shape.strokeBorder(.white.opacity(0.1), lineWidth: 1))
        .contentShape(Rectangle())
    }
}

/// 专属功能页的内容：放进 SheetFrame 里
struct PerksGallery: View {
    let h: HomeVM
    let d: DayPlan
    @Environment(AppModel.self) private var model
    @State private var pushed: PTypeRoute?

    var body: some View {
        ScrollViewReader { proxy in
            VStack(alignment: .leading, spacing: 14) {
                Text("每种饭票人格都有自己的专属功能。别的类型的也能点进去用。")
                    .font(.system(size: 14)).foregroundStyle(PS.ink2)
                if let me = Persona.type {
                    Button { pushed = PTypeRoute(code: me.code) } label: { PTypeWideCard(t: me) }
                        .buttonStyle(.press(0.98))
                }
                ForEach(PTypeArt.groups, id: \.self) { g in
                    Text(g)
                        .font(.system(size: 24, weight: .black)).foregroundStyle(.white)
                        .padding(.top, 10)
                        .id(g)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 14) {
                            ForEach(Persona.types.filter { $0.group == g }) { t in
                                Button { pushed = PTypeRoute(code: t.code) } label: {
                                    PTypeCard(t: t, mine: t.code == Persona.code)
                                }
                                .buttonStyle(.press(0.97))
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                    .scrollClipDisabled()
                    .padding(.horizontal, -16)
                }
            }
            .task {
                // 截图用：-fpPType 代码 直接点进那一型；-fpPerksScroll 滑到最下面一组
                if let c = LaunchArgs.value("-fpPType"), Persona.byCode[c] != nil {
                    try? await Task.sleep(for: .milliseconds(1400))
                    pushed = PTypeRoute(code: c)
                } else if LaunchArgs.has("-fpPerksScroll") {
                    try? await Task.sleep(for: .milliseconds(1400))
                    withAnimation { proxy.scrollTo(PTypeArt.groups[2], anchor: .top) }
                }
            }
        }
        .navigationDestination(item: $pushed) { r in
            PersonaPerksPage(code: r.code, h: h, d: d).environment(model)
        }
    }
}

/// 点进一种人格：整页大图开头 + 这一型的专属功能
struct PersonaPerksPage: View {
    let code: String
    let h: HomeVM
    let d: DayPlan
    @Environment(AppModel.self) private var model
    @State private var open: Perk?
    @State private var bump = 0

    var body: some View {
        if let t = Persona.byCode[code] {
            let ps = PTypeArt.perks(t)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    hero(t)
                    VStack(alignment: .leading, spacing: 20) {
                        HStack(alignment: .top, spacing: 0) {
                            stat("\(ps.count) 个", "专属功能")
                            stat(t.style.name, "推荐首页")
                        }
                        Text("\(t.one)。这一型的专属功能都在下面，点开就能用；有开关的直接在这里打开。")
                            .font(.system(size: 16)).foregroundStyle(.white.opacity(0.82))
                            .lineSpacing(4)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(alignment: .firstTextBaseline) {
                            Text("专属功能").font(.system(size: 24, weight: .black)).foregroundStyle(.white)
                            Spacer()
                            Text("\(ps.count) 个").font(.system(size: 14)).foregroundStyle(PS.ink3)
                        }
                        .padding(.top, 6)
                        VStack(spacing: 12) {
                            ForEach(ps) { p in row(p) }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 40)
                }
            }
            .ignoresSafeArea(edges: .top)
            .background(Color.black.ignoresSafeArea())
            .toolbarBackground(.hidden, for: .navigationBar)
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $open) { p in
                PerkSheet(perk: p, h: h, d: d).environment(model)
                    .presentationDetents([.medium, .large])
                    .zoomFrom("ptrow-\(p.rawValue)")
            }
        }
    }

    private func hero(_ t: PType) -> some View {
        ZStack(alignment: .bottomLeading) {
            PTypeImage(code: t.code)
            LinearGradient(stops: [.init(color: .black.opacity(0.35), location: 0), .init(color: .clear, location: 0.22),
                                   .init(color: .clear, location: 0.5), .init(color: .black, location: 1)],
                           startPoint: .top, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 12) {
                PhotoPill(text: "\(PTypeArt.groupName(t)) · \(t.code)")
                Text(t.name)
                    .font(.system(size: 42, weight: .black)).foregroundStyle(.white)
                    .lineLimit(2).minimumScaleFactor(0.6)
                    .shadow(color: .black.opacity(0.6), radius: 12)
                if t.code == Persona.code {
                    Label("这是你的类型", systemImage: "checkmark.seal.fill")
                        .font(.system(size: 14, weight: .bold)).foregroundStyle(.black)
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .background(.white, in: Capsule())
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 6)
        }
        .frame(height: 480)
    }

    private func stat(_ v: String, _ k: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(v).font(.system(size: 20, weight: .bold)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
            Text(k).font(.system(size: 13)).foregroundStyle(PS.ink3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func row(_ p: Perk) -> some View {
        if p.isToggle {
            rowBody(p)
        } else {
            Button { open = p } label: { rowBody(p) }
                .buttonStyle(.press(0.97))
                .zoomSource(id: "ptrow-\(p.rawValue)", radius: 24)
        }
    }

    private func rowBody(_ p: Perk) -> some View {
        HStack(spacing: 14) {
            Image(systemName: p.icon).font(.system(size: 20, weight: .bold)).foregroundStyle(hx(p.color))
                .frame(width: 54, height: 54)
                .background(hx(p.color).opacity(0.14), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .symbolEffect(.bounce, value: bump)
            VStack(alignment: .leading, spacing: 3) {
                Text(p.name).font(.system(size: 17, weight: .heavy)).foregroundStyle(.white)
                Text(p.sub).font(.system(size: 13)).foregroundStyle(PS.ink2).lineLimit(2)
            }
            Spacer(minLength: 0)
            if p.isToggle {
                Toggle("", isOn: Binding(get: { p.on }, set: { UserDefaults.standard.set($0, forKey: p.key); bump += 1 })).labelsHidden()
            } else {
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 14, weight: .bold)).foregroundStyle(.white.opacity(0.85))
                    .frame(width: 38, height: 38)
                    .background(.white.opacity(0.08), in: Circle())
            }
        }
        .padding(14)
        .glassCard(cornerRadius: 24, interactive: !p.isToggle)
        .contentShape(Rectangle())
    }
}
