import SwiftUI

// MARK: - 6.37 和「上杠」互通
//
// 上杠告诉饭票：今天练什么、大约用掉多少千卡、体重、心情。练得比平时多的那天多排一点吃的，休息那天少一点。
// 饭票告诉上杠：今天吃了多少、蛋白够不够、喝了多少水、下一顿吃什么、体重、心情。
// 两个 App 用同一个证书签、证书带 App Groups：放在共用文件夹里，打开哪个都会自己更新。
// 不带的话：点「同步」，数据放在链接里跳到上杠，上杠收下再跳回来。

extension AppModel {
    static var linkAdjust: Bool { UserDefaults.standard.object(forKey: "fp.link.adjust") as? Bool ?? true }

    private struct LinkMaps: Decodable, Sendable { var kg: [String: LinkValue]; var mood: [String: LinkValue] }

    /// 给上杠的一份
    func linkOut(_ h: HomeVM) -> FromFanpiao {
        var o = FromFanpiao()
        o.at = Date().timeIntervalSince1970; o.day = h.date
        o.kcal = h.eaten.kcal.rounded(); o.kcalGoal = h.T.kcal.rounded(); o.p = h.eaten.p.rounded(); o.pGoal = h.T.protein.rounded()
        o.ml = h.x?.water.ml ?? 0; o.mlGoal = h.x?.water.goal ?? 0; o.nonum = h.nonum
        let s = widgetSnap(h)
        if !s.slot.isEmpty { o.next = s.name + (s.items.isEmpty ? "" : "：" + s.items.prefix(3).joined(separator: "、")); if s.cost > 0 { o.nextYuan = s.cost.rounded() } }
        if let m = try? engine.callSync("linkOut", [.raw(state), .str(h.date)], as: LinkMaps.self) { o.kg = m.kg; o.mood = m.mood }
        return o
    }
    func linkPush() {
        guard let h = home, h.date == Self.today, !LaunchArgs.has("-fpDemo") else { return }
        let o = linkOut(h)
        Self.io.async { GymLink.write(o, "link-fanpiao.json") }
    }
    /// 打开、回到前台时：看上杠有没有新的
    func linkPull() async {
        guard hasProfile, !LaunchArgs.has("-fpDemo"), let x = GymLink.read(FromShanggang.self, "link-shanggang.json") else { return }
        await linkTake(x)
    }
    /// 收上杠的一份
    func linkTake(_ x: FromShanggang) async {
        guard hasProfile, let d = try? JSONEncoder().encode(x), let s = String(data: d, encoding: .utf8) else { return }
        UserDefaults.standard.set(x.at, forKey: "fp.link.at")
        let old = home?.x?.act.delta ?? 0
        await homeCall("linkIn", [.raw(state), .str(Self.today), .raw(s), .bool(Self.linkAdjust)])
        stats = try? engine.callSync("stats", [.raw(state)], as: StatsVM.self)
        guard let a = home?.x?.act, a.kcal == nil, let n = a.delta, n != old else { return }
        if n > 0, let t = a.train, !t.n.isEmpty { say("今天练\(t.n)，目标多加了 \(Fmt.n(n)) 千卡") }
    }
    /// 没有共用文件夹：带着数据跳到上杠
    func linkSend(back: Bool) {
        guard let h = home, let u = URL(string: "shanggang://sync?d=\(GymLink.pack(linkOut(h)))" + (back ? "&back=1" : "")) else { return }
        UIApplication.shared.open(u)
    }
    var gymHere: Bool { UIApplication.shared.canOpenURL(URL(string: "shanggang://today")!) }
}

struct GymLinkSheet: View {
    @Environment(AppModel.self) private var model
    @AppStorage("fp.link.adjust") private var adjust = true
    @AppStorage("fp.link.at") private var at = 0.0
    private var demo: Bool { LaunchArgs.has("-fpLinkDemo") }

    var body: some View {
        let here = demo || model.gymHere, a = model.home?.x?.act
        SheetFrame(title: "上杠") {
            EmblemHeader(kind: .perks, glyph: "杠", height: 150)
            Text("上杠是你的健身 App。练的在上杠记，吃的在饭票记，两边互相知道。")
                .font(.footnote).foregroundStyle(Palette.ink2).fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 8) {
                Text("今天").font(.caption).foregroundStyle(Palette.ink2)
                if let t = a?.train {
                    Text(t.n.isEmpty ? "今天休息" : t.done ? "\(t.n)，练完了" : "今天练\(t.n)").font(.title3.weight(.bold))
                    if t.kcal > 0 { Text("\(Fmt.n(t.min)) 分钟，大约用掉 \(Fmt.n(t.kcal)) 千卡").font(.subheadline).foregroundStyle(Palette.ink2) }
                    Text(effect(a)).font(.subheadline).foregroundStyle(Palette.ink2).fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(here ? "上杠今天的还没过来" : "这台手机上没找到上杠").font(.title3.weight(.bold))
                    Text(here ? "打开一次上杠，或者点下面的同步。" : "装上杠 1.4 以上，再回来看。").font(.subheadline).foregroundStyle(Palette.ink2)
                }
            }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading).glassCard(cornerRadius: 22)
            Toggle(isOn: Binding(get: { adjust }, set: { v in
                adjust = v
                // 马上按新的算一遍
                if let x = GymLink.read(FromShanggang.self, "link-shanggang.json") ?? last { Task { await model.linkTake(x) } }
            })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("按上杠的训练调每天吃多少")
                    Text("练得多多吃一点，休息少吃一点，一周加起来差不多").font(.caption).foregroundStyle(Palette.ink2)
                }
            }
            .padding(16).glassCard(cornerRadius: 22)
            Button { model.linkSend(back: true) } label: {
                Text("和上杠同步").font(.headline).frame(maxWidth: .infinity).frame(height: 50)
            }
            .buttonStyle(.plain).foregroundStyle(.white).glassCard(cornerRadius: 25, tint: hx(0xf2a93b).opacity(0.45), interactive: true)
            .disabled(!here).opacity(here ? 1 : 0.45)
            Text(GymLink.dir != nil ? "两边会自动更新，不用每次点。" : "这次安装的签名不带共用文件夹，要点一下「同步」才更新：会跳到上杠，再自己跳回来。")
                .font(.caption).foregroundStyle(Palette.ink3).fixedSize(horizontal: false, vertical: true)
            Text("体重和心情两边都能记，后记的算数。用掉多少是按时间和体重估的，每个人差不少。接了 Apple 健康、读得到手表的活动千卡时，用手表的数，不重复加。")
                .font(.caption).foregroundStyle(Palette.ink3).fixedSize(horizontal: false, vertical: true)
        }
        .task {
            guard demo else { return }
            while !(UIState.current?.ready ?? true) { try? await Task.sleep(for: .milliseconds(100)) }
            var x = FromShanggang(); x.at = Date().timeIntervalSince1970; x.day = AppModel.today; x.name = "臀腿"; x.minutes = 60; x.kcal = 290; x.usual = 170
            await model.linkTake(x)
        }
    }
    /// 上次收到的（没有共用文件夹时，用首页里存的那一份拼回来）
    private var last: FromShanggang? {
        guard let t = model.home?.x?.act.train else { return nil }
        var x = FromShanggang(); x.at = at; x.day = AppModel.today; x.name = t.n.isEmpty ? nil : t.n; x.done = t.done; x.minutes = t.min; x.kcal = t.kcal; x.usual = t.usual ?? 0
        return x
    }
    private func effect(_ a: ActVM?) -> String {
        guard let a, let t = model.home?.T.kcal else { return "" }
        if a.kcal != nil { return "今天的目标 \(Fmt.k(t)) 千卡，按手表的活动千卡算的。" }
        let d = a.delta ?? 0
        return d > 0 ? "比平时练得多，今天的目标加了 \(Fmt.n(d)) 千卡，一共 \(Fmt.k(t))。" : d < 0 ? "比平时练得少，今天的目标少了 \(Fmt.n(-d)) 千卡，一共 \(Fmt.k(t))。" : "和平时差不多，今天的目标不变，\(Fmt.k(t)) 千卡。"
    }
}
