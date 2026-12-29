import SwiftUI
import UniformTypeIdentifiers

struct Backup: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}
struct SettingsPage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var out = false
    @State private var into = false
    @State private var wipe = false
    @State private var say = ""
    @State private var incoming: Data?
    var body: some View {
        let s = store.data.settings
        VStack(alignment: .leading, spacing: 0) {
            BackButton().padding(.leading, -12)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("设置").font(.hei(42)).padding(.top, 6).padding(.bottom, 14)
                    VStack(spacing: 0) {
                        StepRow(title: "杆多重（公斤）", value: Engine.num(s.bar), minus: { bar(-2.5) }, plus: { bar(2.5) })
                        Button { nav.path.append(.gyms) } label: { row("我这里有哪些器材", store.here.map { "现在按「\($0.name)」的来推荐重量" } ?? "填好杠铃片和哑铃，只推荐凑得出来的") }.door(.gyms, 18).buttonStyle(Press())
                    }.padding(.horizontal, 15).padding(.vertical, 4).raised(RoundedRectangle(cornerRadius: 22))
                    Sheaf(title: "练的时候") {
                        toggle("先热身", "上大重量以前，先排几组轻的", \.warm)
                        toggle("开始前倒数", "数 3、2、1 再开始计时", \.count)
                        toggle("练的时候动作会动", "关掉就停在一个姿势，省电", \.alive)
                        StepRow(title: "多久没动静就问", value: s.forget == 0 ? "不问" : "\(s.forget) 分", minus: { set { $0.forget = [0, 30, 45, 60, 90].last { $0 < s.forget } ?? 0 } }, plus: { set { $0.forget = [0, 30, 45, 60, 90].first { $0 > s.forget } ?? 90 } })
                    }
                    Sheaf(title: "提醒我") {
                        toggle("声音", "拍手、铁片、歇够了的提示", \.sound)
                        toggle("震动", "记一组、歇够了的时候", \.buzz)
                        toggle("说话提醒", "歇够了、有氧换段、每满一公里", \.voice)
                        Button { nav.path.append(.lock) } label: { row("锁屏倒计时的样子", "现在用「\(LockFace.names[min(max(s.lock, 0), 4)])」") }.door(.lock, 18).buttonStyle(Press())
                    }
                    Sheaf(title: "平时") {
                        Button { nav.path.append(.ai) } label: { row("AI 连接", "让 Claude 这类 AI 读记录、改模板") }.door(.ai, 18).buttonStyle(Press())
                        toggle("开场", "打开时先放一次拍镁粉", \.opening)
                        toggle("日历从周日开始", "关掉就从周一开始", \.sundayFirst)
                        VStack(alignment: .leading, spacing: 2) { Text("对 Siri 说").font(.system(size: 17)); Text("「上杠今天练什么」「上杠开始训练」「上杠记体重」").font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(1).minimumScaleFactor(0.7) }.frame(maxWidth: .infinity, alignment: .leading).frame(height: 66)
                    }
                    Sheaf(title: "记录和备份") {
                        Button { out = true } label: { row("备份", "把所有记录存成一个文件，照片不在里面") }.buttonStyle(Press())
                        Button { into = true } label: { row("从备份恢复", "会换掉现在的记录") }.buttonStyle(Press())
                        Button { wipe = true } label: { row("全部清空", "记录、训练、设置都没有了", red: true) }.buttonStyle(Press())
                    }
                    if !say.isEmpty { Text(say).font(.system(size: 16)).foregroundStyle(Color.tired).padding(.top, 10) }
                    Text("上杠 \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")。数据存在这台手机里。").font(.system(size: 14)).foregroundStyle(Color.mute).padding(.top, 26)
                    Text("肌肉人的模型改自 Ecorche（Charleeh）、Z-Anatomy 和 BodyParts3D（© The Database Center for Life Science），按 CC BY-SA 4.0 共享。").font(.system(size: 13)).foregroundStyle(Color.mute).lineSpacing(4).padding(.top, 22)
                    Text("会动的 3D 人改自 human-muscle-rig © 2026 Robin Neubauer，按 CC BY 4.0 使用（creativecommons.org/licenses/by/4.0）。原始数据 BodyParts3D © The Database Center for Life Science，按 CC BY 4.0 使用（dbarchive.biosciencedbc.jp/en/bodyparts3d）。改动：肌肉加大、头改小，动作和器械是上杠自己做的。").font(.system(size: 13)).foregroundStyle(Color.mute).lineSpacing(4).padding(.top, 10)
                }.padding(.bottom, 30).padding(.horizontal, 18)
            }.scrollIndicators(.hidden).padding(.horizontal, -18)
        }.padding(.horizontal, 18).foregroundStyle(Color.chalk).background(Floor())
            .fileExporter(isPresented: $out, document: Backup(data: store.export()), contentType: .json, defaultFilename: "上杠备份") { r in if case .failure = r { say = "没存成，再试一次" } else { say = "备份存好了" } }
            .fileImporter(isPresented: $into, allowedContentTypes: [.json]) { r in
                guard case .success(let u) = r else { return }
                let ok = u.startAccessingSecurityScopedResource(); defer { if ok { u.stopAccessingSecurityScopedResource() } }
                incoming = try? Data(contentsOf: u); if incoming == nil { say = "这个文件打不开" }
            }
            .confirmationDialog("用这个备份换掉现在所有的记录？", isPresented: Binding(get: { incoming != nil }, set: { if !$0 { incoming = nil } }), titleVisibility: .visible) {
                Button("换掉", role: .destructive) { let ok = store.restore(incoming ?? Data()); if ok { store.change { $0.shots.removeAll { !$0.file.hasPrefix("asset:") && !FileManager.default.fileExists(atPath: Shots.dir.appendingPathComponent($0.file).path) } } }; say = ok ? "恢复好了" : "这不是上杠的备份，什么都没改"; incoming = nil }
            }
            .confirmationDialog("全部清空？照片也会删掉，没有备份的话找不回来。", isPresented: $wipe, titleVisibility: .visible) { Button("清空", role: .destructive) { for x in store.data.shots { Shots.remove(x, store) }; AILink.shared.bye(store); store.wipe(); Notices.sync(store); say = "清空了" } }
    }
    private func set(_ f: (inout Settings) -> Void) { store.change { f(&$0.settings) } }
    private func bar(_ d: Double) { store.change { x in x.settings.bar = min(30, max(5, x.settings.bar + d)); if let k = x.gyms.firstIndex(where: { $0.id == x.gym }) { x.gyms[k].bar = x.settings.bar } } }
    private func toggle(_ t: String, _ d: String, _ k: WritableKeyPath<Settings, Bool>) -> some View {
        Toggle(isOn: Binding(get: { store.data.settings[keyPath: k] }, set: { v in set { $0[keyPath: k] = v } })) {
            VStack(alignment: .leading, spacing: 2) { Text(t).font(.system(size: 17)); Text(d).font(.system(size: 14)).foregroundStyle(Color.mute) }
        }.tint(Color.on).frame(height: 66)
    }
    private func row(_ t: String, _ d: String, red: Bool = false) -> some View {
        HStack { VStack(alignment: .leading, spacing: 2) { Text(t).font(.system(size: 17)).foregroundStyle(red ? Color(hex: 0xFF7A70) : Color.chalk); Text(d).font(.system(size: 14)).foregroundStyle(Color.mute).lineLimit(1) }; Spacer(); Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.mute) }.frame(height: 66).contentShape(Rectangle())
    }
}
