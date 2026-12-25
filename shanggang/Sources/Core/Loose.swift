import Foundation

// 1.10 随便练：不按课表，做什么记什么。戴手表的话，手表自己认是什么动作
extension Store {
    var isLoose: Bool { data.active?.loose == true }
    func startLoose() {
        guard data.active == nil else { return }
        let now = clock(); change { $0.active = Active(session: Session(name: "随便练", look: "arm", start: now, end: now, items: []), loose: true) }
    }
    // 随便练的时候没有「做满」：做完一组，总是还有下一组
    func keepOpen() { edit { a in guard a.loose == true, a.session.items.indices.contains(a.index) else { return }; let n = a.session.items[a.index].done.count; a.session.items[a.index].sets = max(a.session.items[a.index].sets, n + 2) } }
    // 加一个动作，马上做它
    func addLoose(_ id: String) {
        guard let e = ex(id), let a = data.active else { return }
        if let i = a.session.items.lastIndex(where: { $0.ex == id }) { go(i); return }
        var l = fresh(id, sets: 1, reps: e.seconds ? 30 : (last(id)?.reps ?? 10), rest: 90); l.warm = nil
        edit { $0.session.items.append(l); $0.index = $0.session.items.count - 1; $0.restUntil = nil }
    }
    // 练了哪些地方，就叫什么
    func looseName(_ s: Session) -> (name: String, look: String) {
        var c: [Part: Int] = [:]; for l in s.items { if let p = ex(l.ex)?.part { c[p, default: 0] += l.done.count } }
        let top = c.sorted { ($0.value, $1.key.rawValue) > ($1.value, $0.key.rawValue) }.map(\.key)
        let look: [Part: String] = [.leg: "legs", .chest: "push", .back: "pull", .shoulder: "shoulder", .arm: "arm", .core: "pushup"]
        guard let a = top.first else { return ("随便练", "arm") }
        return (top.count >= 4 ? "全身" : top.prefix(2).map(\.rawValue).joined(separator: "和"), look[a] ?? "arm")
    }
    // 手表认错了：把刚记的那一组挪到别的动作上
    @discardableResult func moveSet(_ from: String, to: String) -> Bool {
        guard from != to, let a = data.active, let i = a.session.items.lastIndex(where: { $0.ex == from && !$0.done.isEmpty }), let e = ex(to) else { return false }
        var x = a.session.items[i].done.last!
        if !a.session.items.contains(where: { $0.ex == to }) {
            var l = fresh(to, sets: a.loose == true ? 1 : a.session.items[i].sets, reps: e.seconds ? 30 : 10, rest: a.session.items[i].rest); l.warm = nil
            edit { $0.session.items.insert(l, at: min(i + 1, $0.session.items.count)) }
        }
        edit { a in
            a.session.items[i].done.removeLast(); guard let j = a.session.items.lastIndex(where: { $0.ex == to }) else { return }
            x.kg = a.session.items[j].kg; a.session.items[j].done.append(x); if a.session.items[j].done.count > a.session.items[j].sets { a.session.items[j].sets = a.session.items[j].done.count }
            // 随便练：原来那个一组都没有了，就不留着
            if a.loose == true, a.session.items[i].done.isEmpty { a.session.items.remove(at: i); a.index = a.session.items.lastIndex { $0.ex == to } ?? 0 } else { a.index = j }
        }
        if isLoose { keepOpen() }
        return true
    }
    // 练完以后吃什么：饭票里排好的下一顿
    var meal: (text: String, yuan: Double?)? {
        guard let l = data.link, l.day == Self.key(clock()), let n = l.next, !n.isEmpty else { return nil }
        return (n, l.nextYuan)
    }
}

// 手表认得准吗
extension Counting {
    struct Know: Hashable { var ex: String, sets: Int, right: Int }
    static func knows(_ ss: [Session]) -> [Know] {
        let x = ss.flatMap { s in s.items.flatMap { l in l.done.compactMap { d in d.note?.saw.map { (l.ex, $0) } } } }
        return Dictionary(grouping: x, by: \.0).map { k, v in Know(ex: k, sets: v.count, right: v.filter { $0.1 == k }.count) }.sorted { ($0.sets, $1.ex) > ($1.sets, $0.ex) }
    }
}
