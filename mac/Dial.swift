import AppKit

struct Meter {
  private var value: UInt64 = 0
  mutating func step(_ goal: UInt64, _ dt: Double, _ done: Bool) -> UInt64 {
    if done || dt > 0.3 || goal <= value {
      value = goal
    } else if dt > 0 {
      let gap = goal - value
      let part = Double(gap) * (1 - exp(-dt / 0.072))
      value += min(gap, max(1, UInt64(part.rounded())))
    }
    return value
  }
}

final class Dial: NSView {
  private let font = NSFont.monospacedDigitSystemFont(ofSize: 52, weight: .medium)
  private let small = NSFont.systemFont(ofSize: 26, weight: .medium)
  private let names = ["B", "KB", "MB", "GB", "TB", "PB", "EB"]
  private var now = 0.0
  private var text = [String]()
  private var prev = [String]()
  private var stamp = [Double]()
  private var unit = ""
  private var roll = false

  func show(_ n: UInt64, _ time: Double, _ snap: Bool) {
    var k = 0
    var num = Double(n)
    while num >= 999.995 && k < names.count - 1 {
      k += 1
      num /= 1000
    }
    let next = (k == 0 ? String(n) : String(format: "%.2f", num)).map(String.init)
    now = time
    if snap || next.count != text.count || unit != names[k] {
      prev = next
      stamp = Array(repeating: time - 1, count: next.count)
    } else {
      for i in next.indices where next[i] != text[i] {
        prev[i] = time - stamp[i] >= 0.11 ? text[i] : next[i]
        stamp[i] = time
      }
    }
    if next != text || unit != names[k] || roll {
      text = next
      unit = names[k]
      needsDisplay = true
    }
  }

  override func draw(_ rect: NSRect) {
    guard let ctx = NSGraphicsContext.current?.cgContext else { return }
    let attr: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: ink]
    let sub: [NSAttributedString.Key: Any] = [.font: small, .foregroundColor: muted]
    let gap: CGFloat = 10
    let wide = ("0" as NSString).size(withAttributes: attr).width - 1
    let dot = ("." as NSString).size(withAttributes: attr).width
    let size = (unit as NSString).size(withAttributes: sub)
    let span = text.reduce(CGFloat(0)) { $0 + ($1 == "." ? dot : wide) }
    var x = round(bounds.midX - (span + gap + size.width) / 2)
    let y = round(bounds.midY - (font.ascender - font.descender) / 2)
    roll = false
    ctx.saveGState()
    ctx.clip(to: bounds.insetBy(dx: 0, dy: 6))
    for i in text.indices {
      let t = min(1, max(0, (now - stamp[i]) / 0.11))
      let dy = prev[i] == text[i] ? 0 : pow(1 - t, 3)
      if dy > 0 {
        roll = true
        ctx.setAlpha(dy)
        (prev[i] as NSString).draw(at: CGPoint(x: x, y: y + (1 - dy) * 26), withAttributes: attr)
        ctx.setAlpha(1 - dy)
      }
      (text[i] as NSString).draw(at: CGPoint(x: x, y: y - dy * 26), withAttributes: attr)
      ctx.setAlpha(1)
      x += text[i] == "." ? dot : wide
    }
    (unit as NSString).draw(
      at: CGPoint(x: x + gap, y: y + small.descender - font.descender), withAttributes: sub)
    ctx.restoreGState()
  }
}
