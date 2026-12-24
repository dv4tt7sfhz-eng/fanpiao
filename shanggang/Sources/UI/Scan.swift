import SwiftUI
import PhotosUI
import Vision
import UIKit

// 拍照或者手写的计划：在手机里认字，认出来的动作给你看一遍再加进去
struct Camera: UIViewControllerRepresentable {
    var done: (UIImage?) -> Void
    final class C: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        var done: (UIImage?) -> Void
        init(_ d: @escaping (UIImage?) -> Void) { done = d }
        func imagePickerController(_ p: UIImagePickerController, didFinishPickingMediaWithInfo i: [UIImagePickerController.InfoKey: Any]) { done(i[.originalImage] as? UIImage) }
        func imagePickerControllerDidCancel(_ p: UIImagePickerController) { done(nil) }
    }
    func makeCoordinator() -> C { C(done) }
    func makeUIViewController(context: Context) -> UIImagePickerController { let p = UIImagePickerController(); p.sourceType = .camera; p.delegate = context.coordinator; return p }
    func updateUIViewController(_ v: UIImagePickerController, context: Context) {}
}
extension UIImage {
    // 缩小并转正，发给 AI 或者认字都用它
    func small(_ side: CGFloat) -> UIImage {
        let k = min(1, side / max(size.width, size.height)), s = CGSize(width: size.width * k, height: size.height * k)
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        return UIGraphicsImageRenderer(size: s, format: f).image { _ in draw(in: CGRect(origin: .zero, size: s)) }
    }
}
enum Reader {
    static func text(_ im: UIImage) async -> String {
        guard let cg = im.small(2400).cgImage else { return "" }
        return await Task.detached(priority: .userInitiated) {
            let r = VNRecognizeTextRequest(); r.recognitionLevel = .accurate; r.recognitionLanguages = ["zh-Hans", "en-US"]; r.usesLanguageCorrection = true
            try? VNImageRequestHandler(cgImage: cg).perform([r])
            // 同一行的几块字拼在一起：表格里动作和组数常常分开
            var rows: [(y: CGFloat, h: CGFloat, parts: [(CGFloat, String)])] = []
            for o in (r.results ?? []).sorted(by: { $0.boundingBox.midY > $1.boundingBox.midY }) {
                guard let s = o.topCandidates(1).first?.string else { continue }
                let b = o.boundingBox
                if let k = rows.firstIndex(where: { abs($0.y - b.midY) < max($0.h, b.height) * 0.55 }) { rows[k].parts.append((b.minX, s)) } else { rows.append((b.midY, b.height, [(b.minX, s)])) }
            }
            return rows.map { $0.parts.sorted { $0.0 < $1.0 }.map(\.1).joined(separator: " ") }.joined(separator: "\n")
        }.value
    }
}
struct ScanPage: View {
    @Environment(Store.self) private var store
    @Environment(Nav.self) private var nav
    @State private var item: PhotosPickerItem?
    @State private var camera = false
    @State private var image: UIImage?
    @State private var busy = ""
    @State private var name = ""
    @State private var found: [FoundItem] = []
    @State private var left: [String] = []
    @State private var say = ""
    @State private var fix: String?
    @State private var typing = false
    @State private var typed = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BackButton().padding(.leading, -12)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text(found.isEmpty ? "把计划放进来" : "认出了 \(found.count) 个动作").font(.hei(40)).kerning(-0.5).lineLimit(1).minimumScaleFactor(0.6).padding(.top, 6)
                    if found.isEmpty, left.isEmpty {
                        Text("教练写的、本子上抄的、网上截图的都可以。一行一个动作，像「深蹲 4×8」这样最好认。").font(.system(size: 17)).foregroundStyle(Color.soft).lineSpacing(6).padding(.top, 8)
                    } else {
                        TextField("给它起个名字", text: $name).font(.system(size: 20, weight: .bold)).padding(.horizontal, 16).frame(height: 54).background(Color.slate, in: RoundedRectangle(cornerRadius: 14)).padding(.top, 14).padding(.bottom, 8)
                        ForEach(found) { f in if let e = store.ex(f.ex) { row(f, e) } }
                        if !left.isEmpty {
                            Text("这几行没认出是什么动作").font(.system(size: 17, weight: .bold)).padding(.top, 18).padding(.bottom, 4)
                            ForEach(left, id: \.self) { l in Button { fix = l } label: { HStack { Text(l).font(.system(size: 17)).lineLimit(1); Spacer(); Text("选一个").font(.system(size: 15)).foregroundStyle(Color.tired) }.frame(height: 48).contentShape(Rectangle()) }.buttonStyle(Press()) }
                        }
                    }
                    if let image { Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 220).clipShape(RoundedRectangle(cornerRadius: 14)).frame(maxWidth: .infinity).padding(.top, 18) }
                    if !busy.isEmpty { HStack(spacing: 10) { ProgressView(); Text(busy).font(.system(size: 16)) }.padding(.top, 18) }
                    if !say.isEmpty { Text(say).font(.system(size: 16)).foregroundStyle(Color.tired).lineSpacing(5).padding(.top, 16) }
                }.padding(.bottom, 30)
            }.scrollIndicators(.hidden).scrollDismissesKeyboard(.immediately)
            VStack(spacing: 10) {
                if !found.isEmpty { BigButton(title: "加进我的训练", action: save) }
                HStack(spacing: 10) {
                    if UIImagePickerController.isSourceTypeAvailable(.camera) { BigButton(title: "拍照", main: found.isEmpty, height: 54) { camera = true } }
                    PhotosPicker(selection: $item, matching: .images) { Text("选图片").font(.system(size: 19, weight: .bold)).foregroundStyle(Color.chalk).frame(maxWidth: .infinity).frame(height: 54).background(Color.slate, in: Capsule()) }
                    BigButton(title: "打字", main: false, height: 54) { typing = true }
                }
                if image != nil, AI.ready(store.data.settings, .look), busy.isEmpty { Button("认得不准，让 \(AI.name(store.data.settings, .look)) 看图") { askAI() }.font(.system(size: 16)).foregroundStyle(Color.mute).frame(height: 40) }
            }.padding(.bottom, 12)
        }
        .padding(.horizontal, 24).foregroundStyle(Color.chalk).background(Color.ink.ignoresSafeArea())
        .fullScreenCover(isPresented: $camera) { Camera { im in camera = false; if let im { read(im) } }.ignoresSafeArea() }
        .onChange(of: item) { _, i in guard let i else { return }; Task { if let d = try? await i.loadTransferable(type: Data.self), let im = UIImage(data: d) { read(im) } else { say = "这张图打不开" }; item = nil } }
        .sheet(isPresented: Binding(get: { fix != nil }, set: { if !$0 { fix = nil } })) {
            PickSheet(one: true, title: "它是哪个动作") { xs in
                guard let l = fix, let e = xs.first else { return }
                // 用原来那行里的组数次数
                let x = PlanText.parse(e.name + " " + l, store.exercises).found.first
                if !found.contains(where: { $0.ex == e.id }) { found.append(FoundItem(ex: e.id, sets: x?.sets ?? 3, reps: x?.reps ?? 10, kg: x?.kg)) }
                left.removeAll { $0 == l }
            }
        }
        .sheet(isPresented: $typing) {
            VStack(alignment: .leading, spacing: 14) {
                Text("打字或者粘贴").font(.hei(30))
                TextEditor(text: $typed).font(.system(size: 18)).scrollContentBackground(.hidden).padding(10).background(Color.slate, in: RoundedRectangle(cornerRadius: 14))
                Text("一行一个动作，比如：深蹲 4×8 60公斤").font(.system(size: 15)).foregroundStyle(Color.mute)
                BigButton(title: "认一下", height: 56) { typing = false; image = nil; take(typed) }
            }.padding(24).foregroundStyle(Color.chalk).presentationBackground(Color(hex: 0x0E1113)).presentationDragIndicator(.visible)
        }
        .onAppear { if ProcessInfo.processInfo.arguments.contains("scan"), ProcessInfo.processInfo.arguments.contains("-sgDemo") { take("练腿\n深蹲 4×8 60kg\n罗马尼亚硬拉 4×10\n臀推 3组12次\n龙门架后踢 3x15") } }
    }
    private func row(_ f: FoundItem, _ e: Exercise) -> some View {
        HStack(spacing: 14) {
            Fig(e: e, h: 66)
            VStack(alignment: .leading, spacing: 2) { Text(e.name).font(.system(size: 18, weight: .bold)); Text(dose(f.sets, f.reps, e) + (f.kg.map { "，\(Engine.num($0)) 公斤" } ?? "")).font(.system(size: 15)).foregroundStyle(Color.mute) }
            Spacer()
            Button { withAnimation(.snappy) { found.removeAll { $0.id == f.id } } } label: { Image(systemName: "xmark").font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.mute).frame(width: 44, height: 44) }.accessibilityLabel("去掉\(e.name)")
        }.frame(height: 70)
    }
    private func read(_ im: UIImage) {
        image = im.small(1600); busy = "正在认字"; say = ""
        Task { let t = await Reader.text(im); busy = ""; take(t) }
    }
    private func take(_ t: String) {
        let r = PlanText.parse(t, store.exercises)
        found = r.found; left = r.left
        if name.isEmpty { name = t.components(separatedBy: "\n").first { l in PlanText.find(l, store.exercises) == nil && l.count <= 8 && l.count >= 2 && !l.contains(where: \.isNumber) } ?? "我的计划" }
        say = r.found.isEmpty && r.left.isEmpty ? "没有认出动作。拍清楚一点，或者点「打字」自己写。" : ""
    }
    private func save() {
        let its = PlanText.items(found, store.exercises), map = Dictionary(store.exercises.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let id = store.add(Template(id: "", name: String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(10)).isEmpty ? "我的计划" : String(name.prefix(10)), look: AIPlan.look(its, map), items: its))
        for f in found { if let k = f.kg { store.setKg(f.ex, k) } }
        nav.path.removeLast(); nav.path.append(.template(id))
    }
    private func askAI() {
        guard let j = image?.jpegData(compressionQuality: 0.7) else { return }
        busy = "\(AI.name(store.data.settings, .look)) 正在看图"; say = ""
        let s = store.data.settings
        Task { @MainActor in
            do { take(try await AI.look(s, "这是一张健身计划的照片。把里面的动作抄出来，一行一个，格式：动作名 组数x次数 重量公斤。没写的就不写。只回这些行，不要别的字。", jpeg: j)) } catch { say = error.localizedDescription }
            busy = ""
        }
    }
}
