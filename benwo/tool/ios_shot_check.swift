// 截图自查：把模拟器拍的每一屏认一遍字，写出每行字在哪、有没有贴边或叠在一起。结果打在日志里。
import AppKit
import Foundation
import Vision
let dir = URL(fileURLWithPath: CommandLine.arguments[1])
for u in try! FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil).filter({ $0.pathExtension == "png" }).sorted(by: { $0.path < $1.path }) {
  guard let g = NSImage(contentsOf: u)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { continue }
  let r = VNRecognizeTextRequest()
  r.recognitionLevel = .accurate; r.recognitionLanguages = ["zh-Hans", "en-US"]; r.usesLanguageCorrection = false
  try? VNImageRequestHandler(cgImage: g, options: [:]).perform([r])
  let l = (r.results ?? []).compactMap { o in o.topCandidates(1).first.map { (s: $0.string, b: CGRect(x: o.boundingBox.minX, y: 1 - o.boundingBox.maxY, width: o.boundingBox.width, height: o.boundingBox.height)) } }.sorted { ($0.b.minY, $0.b.minX) < ($1.b.minY, $1.b.minX) }
  // 平均亮度：全黑、全白说明没画出来
  let c = CGContext(data: nil, width: 6, height: 12, bitsPerComponent: 8, bytesPerRow: 6, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)!
  c.interpolationQuality = .medium
  c.draw(g, in: CGRect(x: 0, y: 0, width: 6, height: 12))
  let p = UnsafeBufferPointer(start: c.data!.assumingMemoryBound(to: UInt8.self), count: 72)
  print("▌\(u.lastPathComponent) \(g.width)x\(g.height) 每行亮度 \((0..<12).map { r in (0..<6).reduce(0) { $0 + Int(p[r * 6 + $1]) } / 6 })")
  for (i, a) in l.enumerated() {
    var w = ""
    if a.b.minX < 0.015 || a.b.maxX > 0.985 { w += " ⚠️贴边" }
    if a.s.hasSuffix("…") || a.s.hasSuffix("...") { w += " ⚠️截断" }
    for b in l[(i + 1)...] { let k = a.b.intersection(b.b); if !k.isNull, k.width * k.height > 0.35 * min(a.b.width * a.b.height, b.b.width * b.b.height) { w += " ⚠️叠着「\(b.s)」" } }
    print(String(format: "  %.2f,%.3f 宽%.2f 高%.3f ", a.b.minX, a.b.minY, a.b.width, a.b.height) + a.s + w)
  }
}
