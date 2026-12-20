import AppKit
import UniformTypeIdentifiers

let types = ["Video", "Archives", "Images", "Audio", "Documents", "Other"]
let grays: [NSColor] = [
  ink, tone(0.76, 0.25), tone(0.60, 0.4), tone(0.50, 0.5), tone(0.39, 0.63), tone(0.28, 0.73),
]
let fmt: ByteCountFormatter = {
  let f = ByteCountFormatter()
  f.countStyle = .decimal
  f.zeroPadsFractionDigits = false
  f.allowsNonnumericFormatting = false
  return f
}()
func plus(_ x: UInt64, _ y: UInt64) -> UInt64 {
  let (sum, over) = x.addingReportingOverflow(y)
  return over ? .max : sum
}
func units(_ n: UInt64) -> String { fmt.string(fromByteCount: Int64(clamping: n)) }
func tally(_ n: Int) -> String { n.formatted() + (n == 1 ? " file" : " files") }
func label(
  _ text: String = "", _ size: CGFloat = 13, _ bold: NSFont.Weight = .regular,
  _ color: NSColor = .labelColor
) -> NSTextField {
  let v = NSTextField(labelWithString: text)
  v.font = .systemFont(ofSize: size, weight: bold)
  v.textColor = color
  v.lineBreakMode = .byTruncatingMiddle
  v.maximumNumberOfLines = 1
  v.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
  return v
}
func stack(_ views: [NSView], _ gap: CGFloat = 8, _ vert: Bool = false) -> NSStackView {
  let s = NSStackView(views: views)
  s.orientation = vert ? .vertical : .horizontal
  s.alignment = vert ? .centerX : .centerY
  s.spacing = gap
  s.detachesHiddenViews = true
  return s
}
extension NSView {
  func fixed(_ w: CGFloat = 0, _ h: CGFloat = 0) -> Self {
    if w > 0 { widthAnchor.constraint(equalToConstant: w).isActive = true }
    if h > 0 { heightAnchor.constraint(equalToConstant: h).isActive = true }
    return self
  }
  func place(_ child: NSView, inset: CGFloat = 0, mid: Bool = false) {
    addSubview(child)
    child.translatesAutoresizingMaskIntoConstraints = false
    if mid {
      NSLayoutConstraint.activate([
        child.centerXAnchor.constraint(equalTo: centerXAnchor),
        child.centerYAnchor.constraint(equalTo: centerYAnchor),
      ])
    } else {
      NSLayoutConstraint.activate([
        child.leadingAnchor.constraint(equalTo: leadingAnchor, constant: inset),
        child.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -inset),
        child.topAnchor.constraint(equalTo: topAnchor, constant: inset),
        child.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -inset),
      ])
    }
  }
}
final class DiskBar: NSView {
  var sizes = [UInt64]() {
    didSet {
      needsDisplay = true
      guard oldValue.isEmpty, !sizes.isEmpty, flows else { return }
      wantsLayer = true
      let a = CABasicAnimation(keyPath: "transform")
      a.fromValue = NSValue(
        caTransform3D: CATransform3DScale(
          CATransform3DMakeTranslation(-bounds.width * 0.5, 0, 0), 0.001, 1, 1))
      a.toValue = NSValue(caTransform3D: CATransform3DIdentity)
      a.duration = 0.3
      a.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.8, 0.2, 1)
      layer?.add(a, forKey: "fill")
    }
  }
  var tones = grays
  var group = -1 { didSet { needsDisplay = true } }
  var pick: ((Int) -> Void)?
  private var spans: [CGRect] {
    let total = sizes.reduce(0.0) { $0 + Double($1) }
    var start = 0.0
    return sizes.map { n in
      let x = start
      start += total > 0 ? bounds.width * Double(n) / total : 0
      return CGRect(x: x, y: 0, width: max(0, start - x), height: bounds.height)
    }
  }
  override func draw(_ rect: NSRect) {
    let shape = NSBezierPath(roundedRect: bounds, xRadius: 2, yRadius: 2)
    NSColor.quaternaryLabelColor.setFill()
    shape.fill()
    shape.addClip()
    for (k, r) in spans.enumerated() where r.width > 0 {
      let c = tones[k]
      (group < 0 || group == k ? c : c.withAlphaComponent(0.28)).setFill()
      NSRect(
        x: r.minX, y: 0, width: max(0, r.width - (r.maxX < bounds.width - 0.1 ? 1 : 0)),
        height: r.height
      ).fill()
    }
  }
  override func mouseDown(with event: NSEvent) {
    let p = convert(event.locationInWindow, from: nil)
    if let k = spans.firstIndex(where: { $0.contains(p) }) { pick?(k) }
  }
  override func resetCursorRects() {
    if pick != nil { addCursorRect(bounds, cursor: .pointingHand) }
  }
}
final class DropSurface: Surface {
  var drop: ((URL) -> Void)?
  private var edge: CAShapeLayer?
  private func hint(_ shown: Bool) {
    edge?.removeFromSuperlayer()
    edge = nil
    guard shown else { return }
    wantsLayer = true
    let line = CAShapeLayer()
    line.path = CGPath(
      roundedRect: bounds.insetBy(dx: 10, dy: 10), cornerWidth: 14, cornerHeight: 14, transform: nil
    )
    line.fillColor = ink.withAlphaComponent(0.04).cgColor
    line.strokeColor = ink.withAlphaComponent(0.72).cgColor
    line.lineWidth = 1.5
    line.zPosition = 20
    if flows {
      let fade = CABasicAnimation(keyPath: "opacity")
      fade.fromValue = 0
      fade.toValue = 1
      fade.duration = 0.12
      line.add(fade, forKey: "show")
    }
    layer?.addSublayer(line)
    edge = line
  }
  override func draggingExited(_ src: NSDraggingInfo?) { hint(false) }
  override func draggingEnded(_ src: NSDraggingInfo) { hint(false) }
  override init(frame: NSRect) {
    super.init(frame: frame)
    registerForDraggedTypes([.fileURL])
  }
  required init?(coder: NSCoder) { return nil }
  private func dir(_ src: NSDraggingInfo) -> URL? {
    guard
      let url = src.draggingPasteboard.readObjects(
        forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true])?.first as? URL,
      url.hasDirectoryPath
    else { return nil }
    return url
  }
  override func draggingEntered(_ src: NSDraggingInfo) -> NSDragOperation {
    guard drop != nil, dir(src) != nil else { return [] }
    hint(true)
    return .copy
  }
  override func performDragOperation(_ src: NSDraggingInfo) -> Bool {
    hint(false)
    guard let url = dir(src) else { return false }
    drop?(url)
    return true
  }
}
final class FileCell: NSTableCellView {
  let value = label()
  var ratio: CGFloat? { didSet { needsDisplay = true } }
  override func draw(_ rect: NSRect) {
    super.draw(rect)
    guard let ratio else { return }
    let width = bounds.width - 102
    guard width >= 38 else { return }
    let track = CGRect(x: 4, y: floor(bounds.midY - 2), width: width, height: 4)
    rule.setFill()
    NSBezierPath(roundedRect: track, xRadius: 2, yRadius: 2).fill()
    guard ratio > 0 else { return }
    let band = CGRect(
      x: track.minX, y: track.minY, width: max(1, round(width * ratio)), height: track.height)
    ink.withAlphaComponent(0.82).setFill()
    NSBezierPath(roundedRect: band, xRadius: 2, yRadius: 2).fill()
  }
  init(name: Bool) {
    super.init(frame: .zero)
    let icon = NSImageView().fixed(20, 20)
    let s = stack(name ? [icon, value] : [value], 8)
    value.setContentHuggingPriority(.defaultLow, for: .horizontal)
    s.distribution = .fill
    if !name { value.widthAnchor.constraint(equalTo: s.widthAnchor).isActive = true }
    place(s, inset: 2)
    textField = value
    if name { imageView = icon }
  }
  required init?(coder: NSCoder) { return nil }
}
final class FilesTable: NSTableView {
  var show: (() -> Void)?
  override func menu(for event: NSEvent) -> NSMenu? {
    let r = row(at: convert(event.locationInWindow, from: nil))
    guard r >= 0 else { return nil }
    if !selectedRowIndexes.contains(r) {
      selectRowIndexes(IndexSet(integer: r), byExtendingSelection: false)
    }
    return menu
  }
  override func keyDown(with event: NSEvent) {
    if event.keyCode == 36 { show?() } else { super.keyDown(with: event) }
  }
}
