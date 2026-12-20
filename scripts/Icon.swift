import AppKit

@main struct Artwork {
  static func main() {
    func draw(_ side: Int, _ path: String) {
      let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0)!
      NSGraphicsContext.saveGraphicsState()
      NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
      let c = NSGraphicsContext.current!.cgContext
      c.scaleBy(x: CGFloat(side) / 1024, y: CGFloat(side) / 1024)
      let tile = NSBezierPath()
      tile.move(to: CGPoint(x: 512, y: 924))
      for i in 0..<4 {
        let turn = CGAffineTransform(translationX: 512, y: 512).rotated(
          by: -CGFloat(i) * .pi / 2
        ).translatedBy(x: -512, y: -512)
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y).applying(turn) }
        tile.line(to: p(603, 924))
        tile.curve(to: p(924, 603), controlPoint1: p(851, 924), controlPoint2: p(924, 851))
        tile.line(to: p(924, 512))
      }
      tile.close()
      NSColor.black.setFill()
      tile.fill()
      let w: CGFloat = side <= 32 ? 650 : 582
      let rect = CGRect(x: 512 - w / 2, y: 500 - w / 2, width: w, height: w)
      NSColor.white.setFill()
      Mark.path(in: rect).fill()
      NSGraphicsContext.restoreGraphicsState()
      try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
    }
    for n in [16, 32, 128, 256, 512] {
      draw(n, "build/Wipey.iconset/icon_\(n)x\(n).png")
      draw(n * 2, "build/Wipey.iconset/icon_\(n)x\(n)@2x.png")
    }
  }
}
