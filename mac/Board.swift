import AppKit

final class Board: NSView {
  var tick: ((Double, Bool) -> Void)?
  var idle: Bool { link == nil }
  private var tags = Array(repeating: "", count: 6)
  private var busy = false
  private var began = 0.0
  private var link: CADisplayLink?
  private var data = [UInt64](repeating: 0, count: 6)
  private var scale: UInt64 = 0
  private var age: Double = 0
  private var focus: Int?
  private var area: NSTrackingArea?
  private var pulse = 0.0
  private var dots = [Int: (Int, NSBezierPath, NSBezierPath)]()
  private let wire = tone(0.28, 0.77)
  private let light = tone(0.51, 0.52)
  private let dark = tone(0.92, 0.12)
  private let dim = tone(0.22, 0.851)
  private let lead = tone(0.29, 0.76)
  #if PREVIEW
    func seek(_ time: Double) { age = time }
  #endif
  #if QA
    func save(_ file: URL) {
      guard let root = window?.contentView?.superview else { return }
      let box = convert(bounds, to: root)
      let line = [String(Double(box.minY)), String(scale)] + data.map { String($0) }
      do {
        try line.joined(separator: " ").write(to: file, atomically: true, encoding: .utf8)
      } catch { fail(error.localizedDescription) }
    }

    var shots = 0
    var times = [Double]()
    var stats: String { "Board frames \(shots), idle \(idle)" }
  #endif

  func live(_ on: Bool) {
    busy = on
    focus = nil
    pulse = 0
    scale = 0
    data = Array(repeating: 0, count: 6)
    tags = Array(repeating: units(0), count: 6)
    setAccessibilityValue(nil)
    #if QA
      times.removeAll()
    #endif
    began = CACurrentMediaTime()
    age = flows ? 0 : 2
    setAccessibilityElement(true)
    setAccessibilityRole(.image)
    setAccessibilityLabel(on ? "File sizes by type" : "Disk capacity")
    toolTip = on ? "Each group shows bytes relative to the largest category." : nil
    needsDisplay = true
    play()
  }
  func read(_ bins: [UInt64], _ show: Bool = true) {
    guard bins.count == data.count else { return }
    if show {
      setAccessibilityValue(
        zip(types, bins).map { $0.0 + " " + units($0.1) }.joined(separator: ", "))
    }
    guard bins != data else { return }
    for i in bins.indices where bins[i] != data[i] { tags[i] = units(bins[i]) }
    data = bins
    scale = bins.max() ?? 0
    needsDisplay = true
  }
  func load(_ used: UInt64, _ total: UInt64) {
    scale = total
    data = Array(repeating: used, count: 6)
    let info =
      total > 0 ? units(used) + " of " + units(total) + " used" : "Disk capacity unavailable"
    setAccessibilityValue(info)
    toolTip = info
    needsDisplay = true
  }
  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    halt()
    NSWorkspace.shared.notificationCenter.removeObserver(self)
    if window != nil {
      NSWorkspace.shared.notificationCenter.addObserver(
        self, selector: #selector(play),
        name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
      play()
    }
  }
  private func halt() {
    link?.invalidate()
    link = nil
  }
  @objc private func play() {
    guard window != nil else { return }
    if !flows {
      halt()
      age = 2
      pulse = 0
      needsDisplay = true
      return
    }
    guard link == nil else { return }
    let tick = displayLink(target: self, selector: #selector(step(_:)))
    tick.preferredFrameRateRange = CAFrameRateRange(
      minimum: 60, maximum: 60, preferred: 60)
    link = tick
    tick.add(to: .main, forMode: .common)
  }
  @objc private func step(_ tick: CADisplayLink) {
    guard window?.occlusionState.contains(.visible) == true else { return }
    age = max(0, tick.targetTimestamp - began)
    self.tick?(tick.targetTimestamp, false)
    if !busy && age > 1.1 && age - pulse > 0.95 { halt() }
    needsDisplay = true
    #if QA
      shots += 1
      if busy { times.append(CACurrentMediaTime()) }
    #endif
  }
  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    if let area { removeTrackingArea(area) }
    let item = NSTrackingArea(
      rect: .zero,
      options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
      owner: self, userInfo: nil)
    area = item
    addTrackingArea(item)
  }
  override func mouseExited(with event: NSEvent) {
    focus = nil
    needsDisplay = true
  }
  override func mouseMoved(with event: NSEvent) {
    let p = convert(event.locationInWindow, from: nil)
    let dx = p.x - bounds.midX
    let dy = p.y - bounds.midY
    let row = Int((-dy / 68).rounded())
    let next =
      abs(dx) > 186 && abs(dx) < 366 && abs(dy + CGFloat(row) * 68) < 26 && abs(row) <= 1
      ? row + 1 + (dx > 0 ? 3 : 0) : nil
    if focus != next {
      focus = next
      if next != nil && flows {
        pulse = CACurrentMediaTime() - began
        play()
      }
      needsDisplay = true
    }
  }
  override func draw(_ rect: NSRect) {
    guard let ctx = NSGraphicsContext.current?.cgContext else { return }
    ctx.saveGState()
    ctx.translateBy(x: bounds.midX, y: bounds.midY)
    for i in 0..<6 { bank(i) }
    chip()
    ctx.restoreGState()
  }

  private func chip() {
    let box = CGRect(x: -48, y: -48, width: 96, height: 96)
    ink.setFill()
    NSBezierPath(roundedRect: box, xRadius: 14, yRadius: 14).fill()
    paper.setFill()
    Mark.path(in: CGRect(x: -31, y: -32, width: 62, height: 62)).fill()
    rule.setStroke()
    NSBezierPath(roundedRect: box.insetBy(dx: -5, dy: -5), xRadius: 18, yRadius: 18).stroke()
    for sign: CGFloat in [-1, 1] {
      for j in -4...4 {
        let x = CGFloat(j * 7)
        let y = sign * CGFloat(j % 2 == 0 ? 67 : 62)
        pin(CGPoint(x: x, y: sign * 53), CGPoint(x: x, y: y))
      }
    }
  }
  private func pin(_ a: CGPoint, _ b: CGPoint) {
    let c = lead
    c.setStroke()
    NSBezierPath.strokeLine(from: a, to: b)
    c.setFill()
    NSBezierPath(ovalIn: CGRect(x: b.x - 1.7, y: b.y - 1.7, width: 3.4, height: 3.4)).fill()
  }
  private func bank(_ i: Int) {
    let dir: CGFloat = i < 3 ? -1 : 1
    let row = CGFloat(1 - i % 3)
    let y = row * 68
    let hot = focus == i
    let now = busy ? age + Double(i) * 0.32 : hot ? age - pulse : age
    let t = flows ? (busy ? now.truncatingRemainder(dividingBy: 2.1) : now) : 2
    guard let ctx = NSGraphicsContext.current?.cgContext else { return }
    ctx.saveGState()
    ctx.scaleBy(x: dir, y: 1)
    for j in -2...2 {
      let from = row * 25 + CGFloat(j) * 5
      let to = y + CGFloat(j) * 7
      let bend = 94 - row * CGFloat(j) * 4 - abs(row) * 3
      let end = bend + abs(to - from)
      let path = NSBezierPath()
      path.move(to: CGPoint(x: 53, y: from))
      path.line(to: CGPoint(x: bend, y: from))
      path.line(to: CGPoint(x: end, y: to))
      path.line(to: CGPoint(x: 190, y: to))
      path.lineJoinStyle = .round
      path.lineWidth = 1
      (hot ? muted : wire).setStroke()
      path.stroke()
      if t < 0.83 {
        ctx.saveGState()
        let x = (busy ? 206.0 - 204 * t : 30 + 204 * t) + CGFloat(j) * 3
        ctx.clip(to: CGRect(x: x, y: -110, width: 24, height: 220))
        ink.setStroke()
        path.lineWidth = 1.6
        path.stroke()
        ctx.restoreGState()
      }
    }
    let pct = scale > 0 ? CGFloat(data[i]) / CGFloat(scale) : 0
    let lit = Int((pct * 120).rounded())
    let body = hot ? ink : dark
    let bar = busy ? 24.0 - t * 35.0 : (t - 0.29) * 44
    if age < 0.9 || dots[i]?.0 != lit {
      let fill = NSBezierPath()
      let hole = NSBezierPath()
      for col in 0..<24 {
        for r in 0..<5 {
          let bit = col * 5 + r
          let pos = CGRect(
            x: 194 + CGFloat(col * 7), y: y + CGFloat(2 - r) * 7 - 2.5, width: 5, height: 5)
          let at = 0.18 + Double(col) * 0.024 + Double((bit * 17 + i * 7) % 13) * 0.012
          let on = bit < lit && age >= at
          (on ? fill : hole).appendRoundedRect(pos, xRadius: 1, yRadius: 1)
        }
      }
      dots[i] = (age < 0.9 ? -1 : lit, fill, hole)
    }
    dim.setFill()
    dots[i]?.2.fill()
    body.setFill()
    dots[i]?.1.fill()
    if t < 0.94 {
      light.setFill()
      for col in 0..<24 {
        let a = max(0, 1 - abs(Double(col) - bar) / 2.8)
        if a <= 0 { continue }
        ctx.setAlpha(a)
        for r in -2...2 {
          let box = CGRect(
            x: 194 + CGFloat(col * 7), y: y + CGFloat(r * 7) - 2.5, width: 5, height: 5)
          NSBezierPath(roundedRect: box, xRadius: 1, yRadius: 1).fill()
        }
      }
    }
    ctx.restoreGState()
    if busy {
      let x: CGFloat = dir < 0 ? -360 : 194
      let span = CGRect(x: x, y: y + 21, width: 166, height: 17)
      write(types[i], span, .systemFont(ofSize: 11, weight: .medium), ink)
      write(
        tags[i], span, .monospacedDigitSystemFont(ofSize: 11, weight: .regular), muted, true)
    }
    if (hot || busy && t < 0.78) && flows {
      ctx.saveGState()
      ctx.setAlpha(hot ? 1 : max(0, min(1, min(t, 0.78 - t) * 10)))
      let n = data[i]
      let raw = UInt32(truncatingIfNeeded: n)
      let bits = min(8, Int(t * 18))
      let mask = UInt32.max >> (bits * 4)
      let roll = UInt32(truncatingIfNeeded: Int(t * 24) + i) &* 2_654_435_761
      let code = String(format: "0x%08X", raw ^ (roll & mask))
      let x: CGFloat = dir < 0 ? -173 : 96
      let box = CGRect(x: x, y: y - 8, width: 77, height: 16)
      paper.setFill()
      box.fill()
      write(code, box.insetBy(dx: 5, dy: 0), mono(10), ink)
      ctx.restoreGState()
    }
  }
}
