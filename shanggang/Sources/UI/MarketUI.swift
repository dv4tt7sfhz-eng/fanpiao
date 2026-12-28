import SwiftUI

// 裁好的封面
struct Cover: View {
    var name: String
    var y: CGFloat = 0.2           // 横着裁的时候，从上面多少的地方开始露
    var body: some View {
        let tall = ["legs", "push", "pull", "rest", "between", "done", "record", "opening", "barbell", "gym"].contains(name)
        Color.slate.overlay(alignment: tall ? .top : .center) {
            GeometryReader { g in
                let w = max(g.size.width, g.size.height * (tall ? 9.0 / 16 : 0.75)), h = w * (tall ? 16.0 / 9 : 4.0 / 3)
                Pic(name).frame(width: w, height: h).offset(x: (g.size.width - w) / 2, y: tall ? -min(h - g.size.height, w * 0.1) : -(h - g.size.height) * y)
            }
        }.clipped().accessibilityHidden(true)
    }
}
// 市场里每一样的详细页：大照片、收藏、分享
struct DetailShell<C: View, B: View>: View {
    var photoName: String
    var id: String
    var share: String
    @ViewBuilder var content: C
    @ViewBuilder var bottom: B
    @Environment(Store.self) private var store
    var body: some View {
        ZStack(alignment: .top) {
            Backdrop(name: photo(photoName), stops: [stop(0.35, 0), stop(0, 0.14), stop(0.15, 0.28), stop(0.95, 0.48), stop(1, 0.56)])
            ScrollView { VStack(alignment: .leading, spacing: 0) { Color.clear.frame(height: 292); content }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 24).padding(.bottom, 30) }.scrollIndicators(.hidden)
            HStack(spacing: 0) {
                BackButton(); Spacer()
                ShareLink(item: share) { Image(systemName: "square.and.arrow.up").font(.system(size: 19, weight: .medium)).frame(width: 44, height: 44) }.accessibilityLabel("分享")
                Button { Feel.tick(store.data.settings); store.like(id) } label: { Image(systemName: store.liked(id) ? "heart.fill" : "heart").font(.system(size: 20, weight: .medium)).foregroundStyle(Color.chalk).frame(width: 44, height: 44) }.accessibilityLabel(store.liked(id) ? "取消收藏" : "收藏")
            }.padding(.horizontal, 12)
        }
        .safeAreaInset(edge: .bottom) { bottom.padding(.horizontal, 24).padding(.top, 10).padding(.bottom, 12).background(Color.ink.ignoresSafeArea()) }
        .foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea()).turns(420)
    }
}

struct MarketView: View {
    enum Cat: String, CaseIterable { case all = "全部", liked = "收藏", single = "单次训练", cardio = "有氧课", program = "多周计划", article = "教程", event = "活动" }
    struct Card: Identifiable { var id: String, name: String, sub: String, photo: String, dot: Int?, route: Route }
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var cat = Cat.all
    @State private var q = ""
    private func cards(_ c: Cat) -> [Card] {
        switch c {
        case .single: Market.singles.map { s in Card(id: s.id, name: s.name, sub: "\(s.items.count) 个动作，\(Engine.minutes(s.items, store.ex)) 分钟，\(s.level)", photo: s.photo, dot: nil, route: .single(s.id)) }
        case .cardio: Cardio.all.map { Card(id: $0.id, name: $0.name, sub: "\($0.minutes) 分钟，\(effortNames[$0.effort - 1])", photo: $0.photo, dot: $0.effort, route: .course($0.id)) }
        case .program: Market.programs.map { Card(id: $0.id, name: $0.name, sub: "\($0.weeks.count) 周，每周 \($0.perWeek) 次，\($0.level)", photo: $0.photo, dot: nil, route: .program($0.id)) }
        case .article: Market.articles.map { Card(id: $0.id, name: $0.title, sub: "一分钟看完", photo: $0.photo, dot: nil, route: .article($0.id)) }
        case .liked: store.data.liked.compactMap { id in [Cat.single, .cardio, .program, .article].lazy.flatMap { self.cards($0) }.first { $0.id == id } }
        case .all, .event: []
        }
    }
    var body: some View {
        let k = q.trimmingCharacters(in: .whitespacesAndNewlines)
        ScrollView {
          ZStack(alignment: .top) {
            Wall().padding(.top, -70)
            VStack(alignment: .leading, spacing: 0) {
                Text("市场").font(.hei(46)).kerning(-1).padding(.top, 64)
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Color.mute)
                    TextField("搜训练、跑步课、教程", text: $q).font(.system(size: 17)).autocorrectionDisabled()
                    if !q.isEmpty { Button { q = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Color.mute).frame(width: 30, height: 44) }.accessibilityLabel("清空") }
                }.padding(.horizontal, 16).frame(height: 50).glass(Capsule()).padding(.top, 10)
                if k.isEmpty {
                    ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(Cat.allCases, id: \.self) { c in Chip(title: c.rawValue, on: cat == c) { withAnimation(.snappy) { cat = c } } } }.padding(.horizontal, 18) }.scrollIndicators(.hidden).padding(.horizontal, -18).padding(.top, 14)
                    if cat == .all { ForEach([Cat.cardio, .program, .single, .event, .article], id: \.self) { shelf($0) } }
                    else if cat == .event { events.padding(.top, 20) }
                    else {
                        let cs = cards(cat)
                        if cs.isEmpty { Text("还没有收藏。点开一个训练，按右上角的心。").font(.system(size: 17)).foregroundStyle(Color.soft).lineSpacing(6).padding(.top, 26) }
                        grid(cs)
                    }
                } else {
                    let hit = [Cat.single, .cardio, .program, .article].flatMap { cards($0) }.filter { ($0.name + $0.sub).localizedCaseInsensitiveContains(k) || (Market.map[$0.id]?.part.contains(k) ?? false) }
                    if hit.isEmpty { Text("没有找到。换个词试试，比如「肩」「跑步」「宿舍」。").font(.system(size: 17)).foregroundStyle(Color.soft).lineSpacing(6).padding(.top, 26) }
                    grid(hit)
                }
            }.padding(.horizontal, 18).padding(.bottom, 24)
          }.contentShape(Rectangle()).turns()
        }.scrollIndicators(.hidden).scrollDismissesKeyboard(.immediately).background(Color.ink.ignoresSafeArea())
    }
    private func grid(_ cs: [Card]) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], alignment: .leading, spacing: 20) { ForEach(cs) { card($0) } }.padding(.top, 20)
    }
    private func card(_ c: Card) -> some View {
        Button { nav.path.append(c.route) } label: {
            VStack(alignment: .leading, spacing: 0) {
                Cover(name: c.photo).brightness(0.05).aspectRatio(1, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 14))
                Text(c.name).font(.system(size: 17, weight: .bold)).lineLimit(1).minimumScaleFactor(0.75).padding(.top, 9)
                HStack(spacing: 5) { if let d = c.dot { EffortBars(level: d) }; Text(c.sub).font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.75) }.padding(.top, 2)
            }.contentShape(Rectangle())
        }.door(c.route, 18).buttonStyle(Press()).turns()
    }
    @ViewBuilder private func shelf(_ c: Cat) -> some View {
        HStack { Text(c.rawValue).font(.system(size: 20, weight: .bold)); Spacer(); Button("全部") { withAnimation(.snappy) { cat = c } }.font(.system(size: 15)).foregroundStyle(Color.mute).frame(height: 44) }.padding(.top, 14)
        if c == .event { events } else {
            ScrollView(.horizontal) { LazyHStack(alignment: .top, spacing: 12) { ForEach(cards(c)) { card($0).frame(width: 152) } }.padding(.horizontal, 18) }.scrollIndicators(.hidden).padding(.horizontal, -18).frame(height: 206)
        }
    }
    private var events: some View {
        VStack(spacing: 12) {
            ForEach(Market.challenges) { c in
                let p = store.progress(c)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 14) {
                        Cover(name: c.photo).frame(width: 60, height: 60).clipShape(RoundedRectangle(cornerRadius: 12))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(c.name).font(.system(size: 18, weight: .bold))
                            Text(p.map { $0.now >= c.goal ? "做到了" : $0.left == 0 ? "时间到了，做到 \(Engine.num($0.now))" : "\(Engine.num($0.now)) / \(Engine.num(c.goal))，还有 \($0.left) 天" } ?? c.about).font(.system(size: 15)).foregroundStyle(Color.mute).lineLimit(2).minimumScaleFactor(0.85)
                        }
                        Spacer(minLength: 0)
                        Button { Feel.tick(store.data.settings); if let p, p.left > 0, p.now < c.goal { store.undoableAll("退出活动了") { store.leave(c) } } else { store.join(c) } } label: {
                            Text(p == nil ? "参加" : p!.now >= c.goal || p!.left == 0 ? "再来" : "退出").font(.system(size: 15, weight: .bold)).foregroundStyle(p == nil ? Color.ink : Color.chalk).padding(.horizontal, 14).frame(height: 36).background(p == nil ? Color.chalk : Color.slate, in: Capsule())
                        }.buttonStyle(Press())
                    }
                    if let p { GeometryReader { g in Capsule().fill(Color.slate).overlay(alignment: .leading) { Capsule().fill(Color.chalk).frame(width: g.size.width * min(1, p.now / c.goal)) } }.frame(height: 6).padding(.top, 10) }
                }
            }
        }
    }
}
struct SinglePage: View {
    var id: String
    @State private var want: Template?
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    var body: some View {
        let s = Market.map[id] ?? Market.singles[0], has = store.template(s.id) != nil
        DetailShell(photoName: s.photo, id: s.id, share: ShareCode.make(store.mine(s), store.ex)) {
            Text(s.name).font(.hei(s.name.count > 6 ? 36 : 48)).kerning(-1).lineLimit(1).minimumScaleFactor(0.6)
            Text("练\(s.part)，\(s.items.count) 个动作，大约 \(Engine.minutes(s.items, store.ex)) 分钟，\(s.level)").font(.system(size: 16)).foregroundStyle(Color.soft).padding(.top, 2)
            Text(s.about).font(.system(size: 17)).foregroundStyle(Color.soft).lineSpacing(6).padding(.top, 12).padding(.bottom, 10)
            ForEach(s.items) { i in if let e = store.ex(i.ex) { Button { nav.path.append(.exercise(e.id)) } label: { ItemRow(e: e, i: i, kg: store.kg(e.id)) }.door(.exercise(e.id), 18).buttonStyle(Press()) } }
        } bottom: {
            HStack(spacing: 12) {
                BigButton(title: has ? "已经加了" : "加入我的训练", main: false) { if !has { Feel.tap(store.data.settings); store.add(store.mine(s)) } }.frame(maxWidth: 170)
                BigButton(title: store.active == nil ? "直接开始" : "先接着练") { Feel.tap(store.data.settings); if store.active == nil { want = store.mine(s) } else { nav.training = true } }.starter($want)
            }
        }
    }
}
struct ProgramPage: View {
    var id: String
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var ask = false
    var body: some View {
        let g = Market.programs.first { $0.id == id } ?? Market.programs[0], on = store.data.program?.id == g.id
        let same = Set(g.weeks).count == 1
        DetailShell(photoName: g.photo, id: g.id, share: "\(g.name)：\(g.weeks.count) 周，每周 \(g.perWeek) 次。\(g.about)") {
            Text(g.name).font(.hei(g.name.count > 7 ? 34 : 46)).kerning(-1).lineLimit(1).minimumScaleFactor(0.6)
            Text("\(g.weeks.count) 周，每周 \(g.perWeek) 次，\(g.level)").font(.system(size: 16)).foregroundStyle(Color.soft).padding(.top, 2)
            Text(g.about).font(.system(size: 17)).foregroundStyle(Color.soft).lineSpacing(6).padding(.top, 12)
            ForEach(Array((same ? Array(g.weeks.prefix(1)) : g.weeks).enumerated()), id: \.offset) { w, days in
                Text(same ? "每一周都这样" : "第\(Engine.cn(w + 1).replacingOccurrences(of: "两", with: "二"))周").font(.system(size: 18, weight: .bold)).padding(.top, 24).padding(.bottom, 4)
                ForEach(0..<7, id: \.self) { d in
                    if let p = store.planned(days[d]) {
                        Button { nav.path.append(open(p)) } label: { HStack { Text(Engine.dayNames[d]).frame(width: 62, alignment: .leading).foregroundStyle(Color.mute); Text(p.name).fontWeight(.medium).lineLimit(1); Spacer(); Text(mins(p)).font(.system(size: 15)).foregroundStyle(Color.mute) }.font(.system(size: 17)).frame(height: 44).contentShape(Rectangle()) }.door(open(p), 18).buttonStyle(Press())
                    }
                }
            }
        } bottom: {
            BigButton(title: on ? "正在跟这个，不跟了" : "跟着练", main: !on) { if on { store.unfollow() } else { ask = true } }
        }
        .confirmationDialog("从哪天开始？以后几周的安排会换成这个计划，每周的安排不动。", isPresented: $ask, titleVisibility: .visible) {
            Button("下周一开始") { begin(g, store.nextMonday) }
            Button("从今天开始") { begin(g, store.clock()) }
        }
    }
    private func open(_ p: Planned) -> Route { switch p { case .c(let c): .course(c.id); case .t(let t): Market.map[t.id] != nil && store.template(t.id) == nil ? .single(t.id) : .template(t.id) } }
    private func mins(_ p: Planned) -> String { switch p { case .c(let c): "\(c.minutes) 分钟"; case .t(let t): "\(Engine.minutes(t.items, store.ex)) 分钟" } }
    private func begin(_ g: Program, _ d: Date) { Feel.tap(store.data.settings); store.follow(g, from: d); nav.tab = .plan; nav.planTab = .week; nav.path = [] }
}
struct ArticlePage: View {
    var id: String
    @Environment(Nav.self) private var nav
    var body: some View {
        let k = Market.articles.firstIndex { $0.id == id } ?? 0, a = Market.articles[k], n = Market.articles[(k + 1) % Market.articles.count]
        DetailShell(photoName: a.photo, id: a.id, share: a.title + "\n" + a.body.joined(separator: "\n")) {
            Text(a.title).font(.hei(40)).kerning(-0.5).fixedSize(horizontal: false, vertical: true)
            ForEach(Array(a.body.enumerated()), id: \.offset) { _, p in Text(p).font(.system(size: 18)).foregroundStyle(Color.soft).lineSpacing(8).padding(.top, 18) }
        } bottom: { BigButton(title: "下一篇：\(n.title)", main: false, height: 54) { nav.path.removeLast(); nav.path.append(.article(n.id)) } }
    }
}
