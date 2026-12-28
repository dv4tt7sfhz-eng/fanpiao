import Foundation
import Observation

// 点错了都能退回来：做之前记住原来的样子，几秒里能撤回。后来又改了别的，就不再给撤，免得把新的盖掉
@Observable final class Undo {
    static let shared = Undo()
    struct Item: Identifiable { var id = UUID(); var text: String; var ok: () -> Bool; var back: () -> Void }
    private(set) var now: Item?
    func put(_ text: String, ok: @escaping () -> Bool, back: @escaping () -> Void) { now = Item(text: text, ok: ok, back: back) }
    func clear(_ id: UUID? = nil) { if id == nil || now?.id == id { now = nil } }
    @discardableResult func undo() -> Bool { guard let x = now else { return false }; now = nil; guard x.ok() else { return false }; x.back(); return true }
}
extension Store {
    // 只动这次训练的（跳过热身、不歇了、换动作、删组……）
    func undoable(_ text: String, then: (() -> Void)? = nil, _ f: () -> Void) {
        let old = data.active; f(); let new = data.active
        guard old != new else { return }
        Undo.shared.put(text, ok: { [weak self] in self?.data.active == new }) { [weak self] in self?.change { $0.active = old }; then?() }
    }
    // 删记录、删训练这类：整份还原
    func undoableAll(_ text: String, then: (() -> Void)? = nil, _ f: () -> Void) {
        let old = data; f(); let r = rev
        Undo.shared.put(text, ok: { [weak self] in self?.rev == r }) { [weak self] in self?.change { $0 = old }; then?() }
    }
    // 取消第 i 组的勾：那组的数字留着，变成下一组要做的
    func untick(_ i: Int) {
        edit { a in
            guard a.session.items.indices.contains(a.index), a.session.items[a.index].done.indices.contains(i) else { return }
            var l = a.session.items[a.index]; let last = i == l.done.count - 1, r = l.done.remove(at: i)
            if l.kg != r.kg || l.doing != r.reps { l.later = (l.later ?? [:]).merging([l.done.count + 1: SetPlan(kg: l.kg, reps: l.doing)]) { x, _ in x } }
            l.kg = r.kg; l.doing = r.reps; l.sets = max(l.sets, l.done.count + 1); a.session.items[a.index] = l
            if let s = r.sides, s.count == 2 { l.doing = s[0]; a.session.items[a.index] = l; a.right = s[1] } else { a.right = nil }
            if last { a.restUntil = nil } else if a.restAfter > 1 { a.restAfter -= 1 }
        }
    }
    // 热身勾错了：退回一组热身
    func unwarm() { edit { a in var l = a.session.items[a.index]; guard l.done.isEmpty, var w = l.warmed, !w.isEmpty else { return }; w.removeLast(); l.warmed = w.isEmpty ? nil : w; a.session.items[a.index] = l; a.restUntil = nil } }
    // 收工点错了：回到收工以前。最后一组是刚勾上的，就把那个勾也拿掉
    func unfinish(_ old: AppData) {
        change { $0 = old }
        if let a = data.active, a.loose != true, a.session.items.allSatisfy(\.full) { undoSet() }
        let n = clock(); edit { $0.awake = n }
    }
}
