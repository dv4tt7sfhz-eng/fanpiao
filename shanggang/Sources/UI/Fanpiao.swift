import SwiftUI

// 和饭票互通。两个 App 用同一个证书签、证书带 App Groups：放在共用文件夹里，自己就通了。
// 没有这个权限：点一下，数据放在链接里跳到饭票，饭票收下再跳回来。
@MainActor enum Bridge {
    static var here: Bool { UIApplication.shared.canOpenURL(URL(string: "fanpiao://today")!) }
    static var auto: Bool { Link.dir != nil }
    static func push(_ s: Store) { Link.write(s.linkOut, "link-shanggang.json") }
    static func pull(_ s: Store) { if let x = Link.read(FromFanpiao.self, "link-fanpiao.json") { s.linkIn(x) } }
    static func open() { UIApplication.shared.open(URL(string: "fanpiao://today")!) }
    private static func send(_ s: Store, back: Bool) { if let u = URL(string: "fanpiao://sync?d=\(Link.pack(s.linkOut))" + (back ? "&back=1" : "")) { UIApplication.shared.open(u) } }
    static func sync(_ s: Store) { push(s); pull(s); send(s, back: true) }
    // 饭票跳过来的：shanggang://sync?d=…
    static func take(_ u: URL, _ s: Store) -> Bool {
        guard u.host() == "sync", let q = URLComponents(url: u, resolvingAgainstBaseURL: false)?.queryItems else { return false }
        if let d = q.first(where: { $0.name == "d" })?.value, let x = Link.unpack(FromFanpiao.self, d) { s.linkIn(x) }
        if q.contains(where: { $0.name == "back" }) { send(s, back: false) }
        return true
    }
}
struct FanpiaoPage: View {
    @Environment(Store.self) private var store
    @State private var here = true
    var body: some View {
        let l = store.data.link, e = store.eaten, o = store.linkOut, d = o.kcal - o.usual
        PhotoPage(name: "food", head: 300) {
            Text("吃的交给\n饭票").font(.hei(42)).kerning(-0.5).lineSpacing(2)
            Text(!here ? "这台手机上没找到饭票。装上饭票 6.37 以上，再回来看。" : Bridge.auto && l != nil ? "连着，打开哪个都会自己更新。" : l != nil ? "上次同步：\(when(l!.at))。这次安装的签名不带共用文件夹，要点一下才更新。" : "还没同步过。点下面，会跳到饭票，再自己跳回来。").font(.system(size: 17)).foregroundStyle(here ? Color.soft : Color.tired).lineSpacing(6).padding(.top, 10)
            BigButton(title: l == nil ? "同步" : "再同步一次", main: l == nil, height: 56) { Bridge.sync(store) }.disabled(!here).opacity(here ? 1 : 0.4).padding(.top, 20)
            title("饭票告诉上杠")
            if let e {
                if e.nonum { line("今天吃的", "饭票里开了「不看数字」") } else { line("今天吃了", "\(whole(e.kcal)) / \(whole(e.kcalGoal)) 千卡"); line("蛋白", "\(whole(e.p)) / \(whole(e.pGoal)) 克"); line("喝水", "\(whole(e.ml)) / \(whole(e.mlGoal)) 毫升") }
                if let n = e.next { line("下一顿", n) }
            } else { Text(l == nil ? "同步以后，这里会有今天吃了多少、蛋白够不够。" : "今天的还没过来。打开一次饭票就有了。").font(.system(size: 16)).foregroundStyle(Color.mute).lineSpacing(5) }
            title("上杠告诉饭票")
            line("今天练什么", o.name.map { $0 + (o.done ? "，练完了" : "") } ?? "休息")
            line("大约用掉", o.kcal > 0 ? "\(whole(o.kcal)) 千卡" : "不练")
            Text(abs(d) < 30 ? "和平时差不多，饭票不改今天吃多少。" : d > 0 ? "比平时一天多 \(whole(d)) 千卡，饭票会让你今天多吃一点。" : "比平时一天少 \(whole(-d)) 千卡，饭票会让你今天少吃一点。").font(.system(size: 15)).foregroundStyle(Color.mute).lineSpacing(5).padding(.top, 2)
            title("两边一样的")
            line("体重", store.data.weighs.last.map { "\(Engine.num($0.kg)) 公斤" + ($0.from == nil ? "" : "，饭票记的") } ?? "还没记"); line("今天的心情", store.todayLog.mood.map { Vital.moods[$0 - 1] } ?? "还没选")
            Text("在哪边记都行，后记的算数。用掉多少是按时间和体重估的，每个人差不少。").font(.system(size: 15)).foregroundStyle(Color.mute).lineSpacing(5).padding(.top, 6)
        }.onAppear { here = Bridge.here || arg("fanpiao") || arg("nolink"); if !arg("fanpiao"), !arg("nolink") { Bridge.pull(store) } }
    }
    private func title(_ t: String) -> some View { Text(t).font(.system(size: 20, weight: .bold)).padding(.top, 28).padding(.bottom, 6) }
    private func line(_ a: String, _ b: String) -> some View { HStack(alignment: .firstTextBaseline) { Text(a).font(.system(size: 17)); Spacer(minLength: 12); Text(b).font(.system(size: 17, weight: .medium)).foregroundStyle(Color.soft).multilineTextAlignment(.trailing) }.padding(.vertical, 9).accessibilityElement(children: .combine) }
    private func when(_ t: Double) -> String { let d = Date(timeIntervalSince1970: t), c = Engine.cal.dateComponents([.hour, .minute], from: d); return dayText(d, now: store.clock()) + String(format: " %d:%02d", c.hour ?? 0, c.minute ?? 0) }
}
// 身高、体重、年龄：算心率区间、估用掉多少热量要用
struct BodySheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var b = BodyInfo()
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("身高、体重、年龄").font(.hei(30)).padding(.bottom, 8)
            HStack(spacing: 8) { Chip(title: "男", on: b.male) { b.male = true }; Chip(title: "女", on: !b.male) { b.male = false } }.padding(.bottom, 4)
            StepRow(title: "身高（厘米）", value: Engine.num(b.cm), minus: { b.cm = max(120, b.cm - 1) }, plus: { b.cm = min(220, b.cm + 1) })
            StepRow(title: "体重（公斤）", value: Engine.num(b.kg), minus: { b.kg = max(30, b.kg - 0.5) }, plus: { b.kg = min(200, b.kg + 0.5) })
            StepRow(title: "几岁", value: "\(b.age)", minus: { b.age = max(12, b.age - 1) }, plus: { b.age = min(90, b.age + 1) })
            Spacer(minLength: 8)
            BigButton(title: "好了", height: 56) { let old = store.data.body?.kg; store.change { $0.body = b }; if old != b.kg { store.weigh(b.kg) }; dismiss() }
        }.padding(24).foregroundStyle(Color.chalk).presentationDetents([.height(430)]).presentationBackground(Color(hex: 0x0E1113)).presentationDragIndicator(.visible)
        .onAppear { b = store.data.body ?? BodyInfo(); if let k = store.data.weighs.last?.kg { b.kg = k } }
    }
}
