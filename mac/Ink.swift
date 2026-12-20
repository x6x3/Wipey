import AppKit

func gray(_ v: CGFloat) -> NSColor { NSColor(srgbRed: v, green: v, blue: v, alpha: 1) }
func tone(_ dark: CGFloat, _ light: CGFloat) -> NSColor {
  NSColor(name: nil) { a in
    a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? gray(dark) : gray(light)
  }
}
let paper = NSColor(name: nil) { a in
  a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    ? gray(0.06) : NSColor(srgbRed: 0.982, green: 0.982, blue: 0.973, alpha: 1)
}
let wash = tone(0.071, 0.957)
let ink = tone(0.958, 0.065)
let muted = tone(0.69, 0.38)
let rule = tone(0.165, 0.866)
let hover = tone(0.12, 0.928)
let shade = tone(0.155, 0.905)
let icons = ["film", "archivebox", "photo", "waveform", "doc.text", "square.stack"]
let cuts: [UInt64] = [0, 10_000_000, 100_000_000, 1_000_000_000, 10_000_000_000]
let steps = [
  "Any size", "10 MB or larger", "100 MB or larger", "1 GB or larger", "10 GB or larger",
]
var flows: Bool {
  #if QA
    if ProcessInfo.processInfo.environment["WIPEY_REDUCE_MOTION"] == "1" { return false }
  #endif
  return !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
}
func mono(_ n: CGFloat) -> NSFont { .monospacedSystemFont(ofSize: n, weight: .regular) }
func glyph(_ name: String, _ size: CGFloat) -> NSImage? {
  let n = NSImage(systemSymbolName: name, accessibilityDescription: nil)
  return n?.withSymbolConfiguration(.init(pointSize: size, weight: .regular))
}
func stamp(_ name: String, _ p: CGPoint, _ size: CGFloat, _ color: NSColor) {
  guard let img = glyph(name, size)?.withSymbolConfiguration(.init(paletteColors: [color])) else {
    return
  }
  img.draw(
    in: NSRect(
      x: p.x - img.size.width / 2, y: p.y - img.size.height / 2, width: img.size.width,
      height: img.size.height), from: .zero, operation: .sourceOver, fraction: 1,
    respectFlipped: true, hints: nil)
}
func write(_ s: String, _ rect: NSRect, _ font: NSFont, _ color: NSColor, _ right: Bool = false) {
  let p = NSMutableParagraphStyle()
  p.lineBreakMode = .byTruncatingMiddle
  p.alignment = right ? .right : .left
  let a = NSAttributedString(
    string: s, attributes: [.font: font, .foregroundColor: color, .paragraphStyle: p])
  let h = ceil(a.size().height)
  a.draw(in: NSRect(x: rect.minX, y: round(rect.midY - h / 2), width: rect.width, height: h))
}
extension NSView {
  func rise(_ secs: Double, dy: CGFloat) {
    guard flows else { return }
    fade(secs)
    let move = CABasicAnimation(keyPath: "transform.translation.y")
    move.fromValue = isFlipped ? dy : -dy
    move.toValue = 0
    move.duration = secs
    move.timingFunction = CAMediaTimingFunction(controlPoints: 0.16, 0.84, 0.26, 1)
    layer?.add(move, forKey: "arrive")
  }
  func fade(_ secs: Double = 0.22) {
    guard flows else { return }
    wantsLayer = true
    let a = CABasicAnimation(keyPath: "opacity")
    a.fromValue = 0.42
    a.toValue = 1
    a.duration = secs
    a.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 0.78, 0.28, 1)
    layer?.add(a, forKey: "enter")
  }
}
class Surface: NSView {
  var fill: NSColor = paper
  override func draw(_ rect: NSRect) {
    fill.setFill()
    bounds.fill()
  }
}
class InkButton: NSButton {
  enum Kind { case primary, line, plain, nav }
  var mode: Kind = .plain
  var sym = "" { didSet { needsDisplay = true } }
  var sub = "" { didSet { needsDisplay = true } }
  var on = false {
    didSet {
      needsDisplay = true
      if flows, oldValue != on, window != nil {
        wantsLayer = true
        let swap = CATransition()
        swap.type = .fade
        swap.duration = 0.15
        layer?.add(swap, forKey: "filter")
      }
    }
  }
  var over = false {
    didSet {
      needsDisplay = true
      if flows && isEnabled && oldValue != over {
        wantsLayer = true
        let fade = CATransition()
        fade.duration = over ? 0.105 : 0.15
        fade.type = .fade
        layer?.add(fade, forKey: "hover")
      }
    }
  }
  private var area: NSTrackingArea?
  init(
    _ name: String, _ icon: String, _ act: Selector, _ owner: AnyObject, _ kind: Kind = .plain
  ) {
    super.init(frame: .zero)
    title = name
    sym = icon
    self.target = owner
    self.action = act
    mode = kind
    isBordered = false
    setButtonType(.momentaryChange)
    focusRingType = .exterior
    setAccessibilityLabel(name)
  }
  convenience init() { self.init("", "", NSSelectorFromString("noop:"), NSApp) }
  required init?(coder: NSCoder) { return nil }
  override var intrinsicContentSize: NSSize { NSSize(width: NSView.noIntrinsicMetric, height: 34) }
  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    if let area { removeTrackingArea(area) }
    let a = NSTrackingArea(
      rect: .zero, options: [.activeInKeyWindow, .inVisibleRect, .mouseEnteredAndExited],
      owner: self, userInfo: nil)
    addTrackingArea(a)
    area = a
  }
  override func mouseEntered(with event: NSEvent) { over = true }
  override func mouseExited(with event: NSEvent) { over = false }
  override func highlight(_ flag: Bool) {
    super.highlight(flag)
    guard flows else { return }
    wantsLayer = true
    let press = CABasicAnimation(keyPath: "transform.scale")
    press.fromValue = flag ? 1 : 0.979
    press.toValue = flag ? 0.979 : 1
    press.duration = flag ? 0.075 : 0.14
    press.timingFunction = CAMediaTimingFunction(name: .easeOut)
    press.fillMode = .forwards
    press.isRemovedOnCompletion = !flag
    layer?.add(press, forKey: "press")
  }
  override func resetCursorRects() { if isEnabled { addCursorRect(bounds, cursor: .pointingHand) } }
  override func draw(_ rect: NSRect) {
    let main = mode == .primary
    let tab = mode == .nav && on
    let hot = over && isEnabled
    let face =
      main
      ? (isHighlighted ? tone(0.72, 0.28) : hot ? tone(0.86, 0.18) : ink)
      : tab ? ink : isHighlighted ? shade : hot ? hover : .clear
    let text =
      (!isEnabled
        ? muted.withAlphaComponent(0.48)
        : main || tab ? paper : mode == .plain && !hot ? muted : ink)
    let curve: CGFloat = bounds.height >= 40 && mode != .nav ? bounds.height / 2 : 8
    let box = NSBezierPath(
      roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: curve, yRadius: curve)
    face.setFill()
    box.fill()
    if mode == .line {
      (hot ? muted : tone(0.25, 0.82)).setStroke()
      box.stroke()
    }
    if mode == .nav {
      let pad: CGFloat = bounds.width < 110 ? 9 : 13
      let w = bounds.width - pad - 3
      write(
        title, NSRect(x: pad, y: 5, width: w, height: 20),
        .systemFont(ofSize: 13, weight: on ? .semibold : .medium), text)
      write(
        sub, NSRect(x: pad, y: 25, width: w, height: 19),
        .monospacedDigitSystemFont(ofSize: 12, weight: .regular),
        tab ? paper.withAlphaComponent(0.78) : isEnabled ? muted : text)
      return
    }
    let font = NSFont.systemFont(ofSize: bounds.height >= 40 ? 14 : 13, weight: .medium)
    let w = ceil((title as NSString).size(withAttributes: [.font: font]).width)
    let lead = sym.isEmpty || title.isEmpty ? 0.0 : 24.0
    let x = round((bounds.width - w - lead) / 2)
    if main {
      write(title, NSRect(x: x, y: 0, width: w + 2, height: bounds.height), font, text)
      stamp(sym, CGPoint(x: x + w + 16, y: bounds.midY), 12, text.withAlphaComponent(0.78))
      return
    }
    if !sym.isEmpty {
      stamp(sym, CGPoint(x: title.isEmpty ? bounds.midX : x + 8, y: bounds.midY), 14, text)
    }
    if !title.isEmpty {
      write(title, NSRect(x: x + lead, y: 0, width: w + 3, height: bounds.height), font, text)
    }
  }
}
func btn(
  _ name: String, _ icon: String, _ sel: Selector, _ owner: AnyObject, _ width: CGFloat,
  _ ht: CGFloat = 34, _ style: InkButton.Kind = .plain
) -> InkButton {
  let b = InkButton(name, icon, sel, owner, style)
  return b.fixed(width, ht)
}
func icon(_ hint: String, _ icon: String, _ sel: Selector, _ owner: AnyObject)
  -> InkButton
{
  let b = btn("", icon, sel, owner, 32, 32)
  b.setAccessibilityLabel(hint)
  b.toolTip = hint
  return b
}
final class Brand: NSView {
  override func draw(_ rect: NSRect) {
    ink.setFill()
    Mark.path(
      in: CGRect(
        x: 0, y: (bounds.height - bounds.width) / 2, width: bounds.width, height: bounds.width)
    ).fill()
  }
}
final class Rule: NSView {
  override func draw(_ rect: NSRect) {
    rule.setFill()
    bounds.fill()
  }
}
final class BrowserRow: NSTableRowView {
  override var interiorBackgroundStyle: NSView.BackgroundStyle { .normal }
  override func drawSelection(in rect: NSRect) {
    shade.setFill()
    NSBezierPath(roundedRect: bounds.insetBy(dx: 3, dy: 1), xRadius: 6, yRadius: 6).fill()
  }
  override func drawSeparator(in rect: NSRect) {
    rule.withAlphaComponent(0.6).setFill()
    NSRect(x: 16, y: bounds.height - 0.5, width: bounds.width - 32, height: 0.5).fill()
  }
}
final class ColumnHead: NSTableHeaderCell {
  override func draw(withFrame frame: NSRect, in view: NSView) {
    wash.setFill()
    frame.fill()
    rule.setFill()
    NSRect(x: frame.minX, y: frame.maxY - 1, width: frame.width, height: 1).fill()
    let size = stringValue == "Size"
    var r = frame.insetBy(dx: 10, dy: 0)
    if size { r.size.width -= 19 }
    if let head = view as? NSTableHeaderView, let table = head.tableView,
      let sort = table.sortDescriptors.first, let key = sort.key, let i = Int(key),
      table.tableColumns[i].title == stringValue
    {
      drawSortIndicator(withFrame: frame, in: view, ascending: sort.ascending, priority: 0)
    }
    write(stringValue, r, .systemFont(ofSize: 12, weight: .medium), muted, size)
  }
  override func drawSortIndicator(
    withFrame frame: NSRect, in view: NSView, ascending asc: Bool, priority rank: Int
  ) {
    stamp(
      asc ? "arrow.up" : "arrow.down", CGPoint(x: frame.maxX - 16, y: frame.midY), 11, ink)
  }
}

final class FindBox: NSView {
  private let input: NSSearchField
  init(_ field: NSSearchField) {
    input = field
    super.init(frame: .zero)
    field.isBordered = false
    field.isBezeled = false
    field.drawsBackground = false
    field.focusRingType = .none
    field.textColor = ink
    field.placeholderAttributedString = NSAttributedString(
      string: "Search files and folders",
      attributes: [.foregroundColor: muted, .font: NSFont.systemFont(ofSize: 13, weight: .medium)])
    addSubview(field)
    field.translatesAutoresizingMaskIntoConstraints = false
    NSLayoutConstraint.activate([
      widthAnchor.constraint(equalToConstant: 224),
      heightAnchor.constraint(equalToConstant: 32),
      field.centerYAnchor.constraint(equalTo: centerYAnchor),
      field.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
      field.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
    ])
    for name in [
      NSControl.textDidBeginEditingNotification, NSControl.textDidEndEditingNotification,
    ] {
      NotificationCenter.default.addObserver(
        self, selector: #selector(mark), name: name, object: field)
    }
  }
  required init?(coder: NSCoder) { return nil }
  @objc private func mark() { needsDisplay = true }
  override func mouseDown(with event: NSEvent) { window?.makeFirstResponder(input) }
  override func draw(_ rect: NSRect) {
    let on = input.currentEditor() != nil
    let pad = on ? 1.0 : 0.5
    let path = NSBezierPath(roundedRect: bounds.insetBy(dx: pad, dy: pad), xRadius: 8, yRadius: 8)
    (on ? ink : tone(0.25, 0.82)).setStroke()
    path.lineWidth = on ? 1.5 : 1
    path.stroke()
  }
}
