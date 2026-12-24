// 量一量：苹果识字用不同办法时占多少内存（共享屏幕的扩展大约只有 50MB）。用法：mem 办法名
import AppKit
import Foundation
import Vision
func foot() -> (Double, Double) {
  var i = task_vm_info_data_t(), n = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / 4)
  _ = withUnsafeMutablePointer(to: &i) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &n) } }
  return (Double(i.phys_footprint) / 1_048_576, Double(i.ledger_phys_footprint_peak) / 1_048_576)
}
func draw(_ W: Int, _ H: Int, _ l: [(String, CGFloat, CGFloat, CGFloat)]) -> CGImage {
  let c = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)!
  c.setFillColor(gray: 0.08, alpha: 1); c.fill(CGRect(x: 0, y: 0, width: W, height: H))
  NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: false)
  for (s, x, y, z) in l { (s as NSString).draw(at: NSPoint(x: x, y: CGFloat(H) - y), withAttributes: [.font: NSFont(name: "PingFang SC", size: z)!, .foregroundColor: NSColor.white]) }
  return c.makeImage()!
}
let way = CommandLine.arguments[1]
let top = draw(720, 96, [("团购", 150, 60, 30), ("关注", 290, 60, 30), ("推荐", 520, 60, 31)])
let bot = draw(720, 96, [("首页", 45, 60, 30), ("朋友", 190, 60, 30), ("消息", 490, 60, 30), ("我", 650, 60, 30)])
let cap = draw(720, 160, [("@小李爱拍照", 30, 60, 31), ("无人机航拍的三个运镜 新手必看", 30, 110, 28)])
let full = draw(720, 1565, [("团购", 150, 120, 30), ("关注", 290, 120, 30), ("推荐", 520, 120, 31), ("首页", 45, 1500, 30), ("朋友", 190, 1500, 30), ("消息", 490, 1500, 30), ("我", 650, 1500, 30), ("无人机航拍的三个运镜 新手必看", 30, 1320, 28)])
let base = foot().0
var said = [String]()
func see(_ g: CGImage, _ rev: Int, _ level: VNRequestTextRecognitionLevel = .accurate, cpu: Bool = false) {
  autoreleasepool {
    let r = VNRecognizeTextRequest()
    r.revision = rev; r.recognitionLevel = level; r.recognitionLanguages = level == .accurate ? ["zh-Hans"] : ["en-US"]; r.usesLanguageCorrection = false; r.minimumTextHeight = 0.011
    if cpu { r.usesCPUOnly = true }
    try? VNImageRequestHandler(cgImage: g, options: [:]).perform([r])
    said += (r.results ?? []).compactMap { $0.topCandidates(1).first?.string }
  }
}
for _ in 0..<3 {
  switch way {
  case "full3": see(full, 3)
  case "full2": see(full, 2)
  case "strip3": for g in [top, bot, cap] { see(g, 3) }
  case "strip2": for g in [top, bot, cap] { see(g, 2) }
  case "cpu3": see(full, 3, cpu: true)
  case "fast": see(full, 3, .fast)
  default: break
  }
}
let e = foot()
print("内存 \(way)：开始 \(Int(base))，之后 \(Int(e.0))，最高 \(Int(e.1)) MB；认出 \(Array(Set(said)).prefix(9).joined(separator: "|"))")
