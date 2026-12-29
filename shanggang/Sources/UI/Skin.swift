import SwiftUI

// 1.5 的样子：黑白、真照片、真贴图。不画上了色的图案
// 页面顶上那面有光的水泥墙
struct Wall: View {
    var body: some View {
        GeometryReader { g in
            Pic("wall").frame(width: g.size.width, height: g.size.width * 4 / 3).opacity(0.62)
                .overlay(LinearGradient(stops: [stop(0.1, 0), stop(0.3, 0.4), stop(1, 0.98)], startPoint: .top, endPoint: .bottom))
        }.accessibilityHidden(true).allowsHitTesting(false)
    }
}
// 磨砂玻璃：浮在照片上面的按钮、底栏
extension View {
    func glass<S: InsettableShape>(_ s: S) -> some View {
        background(Color.two(0xFFFFFF, 0x3A3C42, 0.5, 0.42), in: s).background(.ultraThinMaterial, in: s)
            .overlay { s.strokeBorder(LinearGradient(colors: [.two(0, 0xFFFFFF, 0.10, 0.28), .two(0, 0xFFFFFF, 0.05, 0.08)], startPoint: .top, endPoint: .bottom), lineWidth: 0.8).allowsHitTesting(false) }
    }
}
struct GlassIcon: View {
    var icon: String
    var size: CGFloat = 44
    var body: some View { Image(systemName: icon).font(.system(size: size * 0.42, weight: .semibold)).foregroundStyle(Color.chalk).frame(width: size, height: size).glass(Circle()).contentShape(Circle()) }
}
struct GlassButton: View {
    var icon: String, label: String
    var size: CGFloat = 44
    var action: () -> Void
    var body: some View { Button(action: action) { GlassIcon(icon: icon, size: size) }.buttonStyle(Press()).accessibilityLabel(label) }
}
// 每个动作一张真人照片；自己加的动作没有，用器材的照片
func exPhoto(_ e: Exercise) -> String { Catalog.map[e.id] == nil ? "gear-" + e.photo : "x-" + e.id }
struct Fig: View {                      // 列表里的小图：动作库里那个 3D 人，四边化进背景
    var e: Exercise
    var h: CGFloat = 78
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        if scheme == .light {      // 白天：浅底的小图；自己加的动作还是照片，切成圆角
            if Catalog.map[e.id] == nil { Pic(exPhoto(e)).scaledToFill().frame(width: h * 1.1, height: h * 0.86).clipShape(RoundedRectangle(cornerRadius: 12)).frame(width: h * 1.22, height: h).accessibilityHidden(true) }
            else { Image("l-" + e.id).resizable().scaledToFill().frame(width: h * 1.22, height: h).clipped().accessibilityHidden(true) }
        } else { dark }
    }
    private var dark: some View {
        Pic(Catalog.map[e.id] == nil ? exPhoto(e) : "f-" + e.id).scaledToFill().frame(width: h * 1.22, height: h).clipped()
            .mask { LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.16), .init(color: .black, location: 0.84), .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing)
                .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.12), .init(color: .black, location: 0.9), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom)) }
            .accessibilityHidden(true)
    }
}
// 小身体图：正面、背面，练到的肉变红，练得越多越深。图是我们自己的 3D 人画出来的
struct BodyMap: View {
    var hits: [Flesh: Double]
    var h: CGFloat = 72
    var body: some View {
        let marks = Flesh.allCases.filter { hits[$0] != nil }.map { ("bm-\($0.key)", hits[$0] ?? 0) }
        ZStack {
            if SolidStore.url("bm-f") != nil, SolidGPU.shared != nil { HStack(spacing: 0) { SolidBody(name: "bm-f", paint: SolidPaint(base: "bm-base", half: 0, marks: marks)); SolidBody(name: "bm-b", paint: SolidPaint(base: "bm-base", half: 1, marks: marks)) }.opacity(0.88) }
            else { Image("bm-base").resizable().opacity(0.8); ForEach(marks, id: \.0) { Image($0.0).resizable().opacity($0.1) } }
        }.aspectRatio(318.0 / 300, contentMode: .fit).frame(height: h)
            .accessibilityElement(children: .ignore).accessibilityLabel(hits.isEmpty ? "" : "练到" + hits.sorted { $0.value > $1.value }.prefix(3).map(\.key.name).joined(separator: "、"))
    }
}
struct Hair: View { var body: some View { Rectangle().fill(Color.two(0, 0xFFFFFF, 0.16, 0.09)).frame(height: 0.7) } }

// 大照片卡片：字压在左下角
struct PhotoCard<T: View>: View {
    var title: String
    var sub: String
    var h: CGFloat
    var fs: CGFloat
    var fig: String?                   // 动作照片：人放在右边
    var cover: String?                 // 整张照片
    var who: String?                   // 要飞的话，叫什么
    @ViewBuilder var trail: T
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Color(hex: 0x0B0D10)
            if let fig {
                GeometryReader { g in
                    let hh = g.size.height * 1.26
                    Pic(fig).frame(width: hh * 1.5, height: hh)
                        .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.2)], startPoint: .leading, endPoint: .trailing))
                        .offset(x: g.size.width - hh * 1.5 + hh * 0.2, y: -hh * 0.09)
                }
            } else if let cover { Cover(name: cover) }
            LinearGradient(stops: [stop(0, 0.3), stop(0.88, 1)], startPoint: .top, endPoint: .bottom)
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(title).font(.hei(fs)).kerning(-fs / 32).lineLimit(1).minimumScaleFactor(0.55).glide(who, .title, title)
                    Text(sub).font(.system(size: 14)).foregroundStyle(Color.soft).lineLimit(2).lineSpacing(3).minimumScaleFactor(0.8).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 6); trail
            }.padding(.horizontal, 17).padding(.bottom, 15).shadow(color: .black.opacity(0.5), radius: 8)
        }.frame(height: h).clipShape(RoundedRectangle(cornerRadius: 22)).overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(LinearGradient(stops: [.init(color: .white.opacity(0.3), location: 0), .init(color: .white.opacity(0.07), location: 0.4), .init(color: .white.opacity(0.07), location: 1)], startPoint: .top, endPoint: .bottom), lineWidth: 0.8) }.background(RoundedRectangle(cornerRadius: 22).fill(.black).shadow(color: .black.opacity(0.7), radius: 14, y: 10)).contentShape(RoundedRectangle(cornerRadius: 22)).foregroundStyle(Color.chalk)
    }
}
struct WhitePill: View {
    var t: String
    var body: some View { Text(t).font(.system(size: 17, weight: .bold)).foregroundStyle(Color.ink).padding(.horizontal, 23).frame(height: 48).background(Color.key, in: Capsule()).shadow(color: .black.opacity(0.5), radius: 8, y: 5) }
}
// 累的程度：几格就是几级
struct EffortBars: View {
    var level: Int
    var color = Color.chalk
    var body: some View { HStack(spacing: 2.5) { ForEach(1...4, id: \.self) { i in Capsule().fill(color.opacity(i <= level ? 1 : 0.24)).frame(width: 3.5, height: 11) } }.accessibilityHidden(true) }
}

// 往右滑，开始练
struct SlideStart: View {
    var who: String?
    var go: () -> Void
    @Environment(Store.self) private var store
    @State private var x: CGFloat = 0
    @State private var hint = false
    var body: some View {
        GeometryReader { g in
            let far = max(1, g.size.width - 74), p = Double(min(1, x / far))
            ZStack(alignment: .leading) {
                Text("往右滑，开始练").font(.system(size: 18, weight: .bold)).frame(maxWidth: .infinity).padding(.leading, 54).opacity(1 - p * 1.6)
                HStack(spacing: -7) { Spacer(); ForEach(0..<2, id: \.self) { i in Image(systemName: "chevron.right").font(.system(size: 17, weight: .bold)).opacity(hint ? (i == 0 ? 0.35 : 1) : (i == 0 ? 1 : 0.35)) } }.foregroundStyle(Color.soft).padding(.trailing, 22).opacity(1 - p * 2)
                Image(systemName: "play.fill").font(.system(size: 23, weight: .bold)).foregroundStyle(Color.ink).frame(width: 62, height: 62).background(Color.key, in: Circle()).shadow(color: .black.opacity(0.5), radius: 6, y: 3).glide(who, .button, "", icon: "play.fill", page: true).offset(x: 6 + x)
            }.frame(height: 74).glass(Capsule()).contentShape(Capsule())
                .gesture(DragGesture(minimumDistance: 2).onChanged { v in x = min(far, max(0, v.translation.width)) }
                    .onEnded { v in
                        if x > far * 0.62 { Feel.tap(store.data.settings); withAnimation(.easeOut(duration: 0.16)) { x = far }; go(); Task { try? await Task.sleep(for: .seconds(0.7)); x = 0 } }
                        else { withAnimation(.spring(duration: 0.35, bounce: 0.3)) { x = 0 } }
                    })
        }.frame(height: 74).foregroundStyle(Color.chalk)
            .onAppear { withAnimation(.easeInOut(duration: 0.8).repeatForever()) { hint = true } }
            .onTapGesture { withAnimation(.spring(duration: 0.3, bounce: 0.3)) { x = 34 }; Task { try? await Task.sleep(for: .seconds(0.2)); withAnimation(.spring(duration: 0.45, bounce: 0.5)) { x = 0 } } }
            .accessibilityElement(children: .ignore).accessibilityLabel("开始训练").accessibilityHint("往右滑").accessibilityAddTraits(.isButton).accessibilityAction { go() }
    }
}

// 底栏：悬浮的一条
struct TabBar: View {
    @Environment(Nav.self) private var nav
    @Environment(Store.self) private var store
    @Namespace private var pill
    @State private var edge = true     // 手机底下有没有那条横线
    var body: some View {
        HStack(spacing: 0) {
            ForEach(Tab.allCases, id: \.self) { t in
                let on = nav.tab == t
                Button { if !on { Feel.tick(store.data.settings) }; nav.tab = t } label: {
                    VStack(spacing: 3) {
                        if t == .me { Pic("ava").frame(width: 25, height: 25).clipShape(Circle()).overlay { Circle().strokeBorder(Color.chalk, lineWidth: 1.4) } }
                        else { Image(systemName: icon(t, on)).font(.system(size: 20, weight: .medium)).frame(height: 25) }
                        Text(t.rawValue).font(.system(size: 11, weight: on ? .bold : .medium))
                    }.foregroundStyle(on ? Color.white : Color.soft).frame(maxWidth: .infinity).frame(height: 54).background { if on { Capsule().fill(Color.black.opacity(0.42)).matchedGeometryEffect(id: "on", in: pill) } }.contentShape(Rectangle())
                }.buttonStyle(Press()).accessibilityLabel(t.rawValue).accessibilityAddTraits(on ? .isSelected : [])
            }
        }.animation(.spring(duration: 0.4, bounce: 0.16), value: nav.tab).padding(4).glass(Capsule()).shadow(color: .black.opacity(0.6), radius: 16, y: 10).padding(.horizontal, 26).padding(.top, 10).padding(.bottom, edge ? -12 : 8).onAppear { edge = ((UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.keyWindow?.safeAreaInsets.bottom) ?? 34) > 0 }
            .background { LinearGradient(stops: [stop(0, 0), stop(0.88, 0.42), stop(1, 0.72)], startPoint: .top, endPoint: .bottom).ignoresSafeArea().contentShape(Rectangle()).onTapGesture {} }
    }
    private func icon(_ t: Tab, _ on: Bool) -> String { switch t { case .today: on ? "house.fill" : "house"; case .plan: on ? "list.clipboard.fill" : "list.clipboard"; case .records: on ? "chart.bar.fill" : "chart.bar"; case .me: "person" } }
}
