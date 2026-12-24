import CoreGraphics
import CoreText
import Foundation

/// 省内存的认法：不用苹果的识字，只看屏幕最底下那一排固定的字（首页、朋友、消息、我……）。
/// 做法：把那一排切成一个个词，和手机现场画出来的同样的字比像不像。只要几百 KB 内存，
/// 所以识字吃不下内存的手机上，也能认出是哪个 App。
final class TabReader {
  private struct Mark { let s: String; let n: Int; let px: [Float] }
  private static let hgt = 20
  private var marks: [Mark] = []

  /// 只挑中文底栏里会出现的词
  static let words: [String] = {
    var o = [String]()
    for a in Catalog.apps { for w in a.bottom where !o.contains(w) && w.unicodeScalars.allSatisfy({ $0.value >= 0x4E00 }) { o.append(w) } }
    return o
  }()

  init(words: [String] = TabReader.words) {
    for w in words {
      for weight in ["PingFangSC-Medium", "PingFangSC-Regular"] {
        guard let (p, pw, ph) = Self.draw(w, weight) else { continue }
        marks.append(Mark(s: w, n: w.count, px: Self.fit(p, pw, 0, 0, pw, ph, w.count)))
      }
    }
  }

  /// 画一个词，切掉四周空白
  private static func draw(_ s: String, _ font: String) -> ([Float], Int, Int)? {
    let W = 44 * s.count + 30, H = 70
    guard let c = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
    let a = [kCTFontAttributeName: CTFontCreateWithName(font as CFString, 40, nil), kCTForegroundColorAttributeName: CGColor(gray: 1, alpha: 1)] as [CFString: Any]
    guard let l = CFAttributedStringCreate(nil, s as CFString, a as CFDictionary) else { return nil }
    c.textPosition = CGPoint(x: 12, y: 20)
    CTLineDraw(CTLineCreateWithAttributedString(l), c)
    let d = c.data!.assumingMemoryBound(to: UInt8.self)
    var x0 = W, x1 = -1, y0 = H, y1 = -1
    for y in 0..<H { for x in 0..<W where d[y * W + x] > 90 { x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y) } }
    guard x1 > x0, y1 > y0 else { return nil }
    let w = x1 - x0 + 1, h = y1 - y0 + 1
    var o = [Float](repeating: 0, count: w * h)
    for y in 0..<h { for x in 0..<w { o[y * w + x] = Float(d[(y + y0) * W + x + x0]) } }
    return (o, w, h)
  }

  /// 缩到「高 20、每个字宽 20」，减去平均、除以长度，方便直接比
  private static func fit(_ p: [Float], _ stride: Int, _ x: Int, _ y: Int, _ w: Int, _ h: Int, _ n: Int) -> [Float] {
    let H = hgt, W = hgt * n
    var o = [Float](repeating: 0, count: W * H)
    for j in 0..<H {
      let fy = (Float(j) + 0.5) * Float(h) / Float(H) - 0.5, y0 = max(0, min(h - 1, Int(fy.rounded(.down)))), y1 = min(h - 1, y0 + 1), ty = max(0, fy - Float(y0))
      for i in 0..<W {
        let fx = (Float(i) + 0.5) * Float(w) / Float(W) - 0.5, x0 = max(0, min(w - 1, Int(fx.rounded(.down)))), x1 = min(w - 1, x0 + 1), tx = max(0, fx - Float(x0))
        func v(_ a: Int, _ b: Int) -> Float { p[(y + b) * stride + x + a] }
        o[j * W + i] = (v(x0, y0) * (1 - tx) + v(x1, y0) * tx) * (1 - ty) + (v(x0, y1) * (1 - tx) + v(x1, y1) * tx) * ty
      }
    }
    // 稍微糊一点，差一两个点也算像
    var b = o
    for j in 1..<(H - 1) { for i in 1..<(W - 1) {
      var s: Float = 0
      for q in -1...1 { for r in -1...1 { s += o[(j + q) * W + i + r] } }
      b[j * W + i] = s / 9
    } }
    let m = b.reduce(0, +) / Float(b.count)
    var e: Float = 0
    for i in b.indices { b[i] -= m; e += b[i] * b[i] }
    let k = e > 0 ? 1 / e.squareRoot() : 0
    for i in b.indices { b[i] *= k }
    return b
  }

  /// px：屏幕最下面一条（宽 w、高 h 的灰度）。top：这一条在整屏里从哪儿开始（0 到 1）。返回认出来的词
  func read(_ px: [UInt8], _ w: Int, _ h: Int, top: Double) -> [TextLine] {
    guard px.count >= w * h, w > 100, h > 20 else { return [] }
    // 底色：最常见的那个灰度
    var hist = [Int](repeating: 0, count: 32)
    for v in px { hist[Int(v) >> 3] += 1 }
    let bg = Float((hist.indices.max { hist[$0] < hist[$1] } ?? 0) * 8 + 4)
    var f = [Float](repeating: 0, count: w * h)
    for i in 0..<(w * h) { f[i] = abs(Float(px[i]) - bg) }
    let on: Float = 42
    // 横着找：哪几行有字
    var rows = [Int](repeating: 0, count: h)
    for y in 0..<h { var n = 0; for x in 0..<w where f[y * w + x] > on { n += 1 }; rows[y] = n }
    var bands = [(Int, Int)](), y = 0
    while y < h {
      if rows[y] < 3 { y += 1; continue }
      var e = y
      while e < h && (rows[e] >= 3 || (e + 1 < h && rows[e + 1] >= 3)) { e += 1 }
      if e - y >= 11 && e - y <= 40 { bands.append((y, e)) }
      y = e + 1
    }
    var best = [TextLine](), score: Float = 0
    for (a, b) in bands {
      var got = [TextLine](), sum: Float = 0
      let gap = max(5, Int(Double(b - a) * 0.55))
      var x = 0
      while x < w {
        func ink(_ x: Int) -> Bool { for q in a..<b where f[q * w + x] > on { return true }; return false }
        if !ink(x) { x += 1; continue }
        var e = x, last = x
        while e < w && e - last <= gap { if ink(e) { last = e }; e += 1 }
        if let (s, v, r) = word(f, w, x, last + 1, a, b) {
          got.append(TextLine(s: s, x: Double(x) / Double(w), y: top + Double(r) / Double(h) * (1 - top), w: Double(last - x) / Double(w), h: Double(b - a) / Double(h) * (1 - top)))
          sum += v
        }
        x = e
      }
      if sum > score { score = sum; best = got }
    }
    return best
  }

  private func word(_ f: [Float], _ w: Int, _ x0: Int, _ x1: Int, _ a: Int, _ b: Int) -> (String, Float, Int)? {
    // 这个词自己的上下边
    var y0 = b, y1 = a - 1
    for y in a..<b { for x in x0..<x1 where f[y * w + x] > 42 { y0 = min(y0, y); y1 = max(y1, y); break } }
    let bw = x1 - x0, bh = y1 - y0 + 1
    guard bh >= 10, bw >= 9 else { return nil }
    let n = max(1, Int((Double(bw) / Double(bh) / 1.02).rounded()))
    guard n <= 5 else { return nil }
    let g = Self.fit(f, w, x0, y0, bw, bh, n)
    var s = "", v: Float = 0
    for m in marks where m.n == n {
      var d: Float = 0
      for i in g.indices { d += g[i] * m.px[i] }
      if d > v { v = d; s = m.s }
    }
    return v > 0.74 ? (s, v, y0) : nil
  }
}
