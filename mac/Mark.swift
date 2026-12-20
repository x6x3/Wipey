import AppKit

enum Mark {
  static func path(in box: CGRect) -> NSBezierPath {
    let line = NSBezierPath()
    func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
      CGPoint(x: box.minX + x * box.width / 256, y: box.maxY - y * box.height / 256)
    }
    line.move(to: at(0, 46))
    for (x, y) in [(54, 46), (81, 147), (108, 46), (160, 46), (112, 210), (48, 210)] {
      line.line(to: at(CGFloat(x), CGFloat(y)))
    }
    line.close()
    line.move(to: at(134, 169))
    for (x, y) in [(161, 78), (180, 148), (207, 46), (256, 46), (208, 210), (146, 210)] {
      line.line(to: at(CGFloat(x), CGFloat(y)))
    }
    line.close()
    return line
  }
}
