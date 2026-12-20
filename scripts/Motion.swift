import AppKit

@main struct Reel {
  static func main() throws {
    _ = NSApplication.shared
    let box = CGRect(x: 0, y: 0, width: 1422, height: 900)
    let board = Board(frame: CGRect(x: 0, y: 0, width: 760, height: 206))
    let names = ["launch", "dusk", "scan0", "scan", "scan2"]
    let data = try names.map {
      try String(contentsOfFile: "build/" + $0 + ".dat", encoding: .utf8).split(separator: " ")
    }
    let imgs = (names.map { $0 + "-ui" } + ["files"]).map {
      NSImage(contentsOfFile: "build/" + $0 + ".png")!.cgImage(
        forProposedRect: nil, context: nil, hints: nil)!
    }
    let w = Int(box.width)
    let h = Int(box.height)
    let dial = Dial(frame: CGRect(x: 0, y: 0, width: 440, height: 68))
    let y = Double(try String(contentsOfFile: "build/dial.dat", encoding: .utf8))!
    var m = Meter()
    var n = Meter()
    for frame in 0..<480 {
      autoreleasepool {
        let t = Double(frame) / 60
        let i = t < 1.6 ? 0 : t < 3 ? 1 : t < 6 ? Int(t) - 1 : 5
        let pic = imgs[i]
        var bytes = Data(count: w * h * 4)
        bytes.withUnsafeMutableBytes { raw in
          let ctx = CGContext(
            data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
          ctx.interpolationQuality = .high
          ctx.setFillColor(red: 0.982, green: 0.982, blue: 0.973, alpha: 1)
          ctx.fill(box)
          let ht = box.width * CGFloat(pic.height) / CGFloat(pic.width)
          ctx.draw(pic, in: CGRect(x: 0, y: (box.height - ht) / 2, width: box.width, height: ht))
          if i == 5 { return }
          let row = data[i]
          board.live(i >= 2)
          let bins = row.dropFirst(2).map { UInt64($0)! }
          let total = bins.reduce(0, plus)
          let p = max(0, min(1, (t - 3) / 2.45))
          let sum = m.step(UInt64(Double(total) * p), 1 / 60, t > 5.85)
          let num = n.step(UInt64(14 * p), 1 / 60, t > 5.85)
          if i < 2 {
            board.load(bins[0], UInt64(row[1])!)
          } else {
            board.read(bins.map { UInt64(Double($0) * Double(sum) / Double(max(1, total))) })
            dial.show(sum, t, false)
          }
          board.seek(i >= 2 ? t - 3 : t)
          ctx.scaleBy(x: 1.5, y: 1.5)
          ctx.translateBy(x: 94, y: Double(row[0])!)
          NSGraphicsContext.saveGraphicsState()
          NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
          NSAppearance(named: i == 1 ? .darkAqua : .aqua)!.performAsCurrentDrawingAppearance {
            board.draw(board.bounds)
            if i >= 2 {
              ctx.translateBy(x: 160, y: y - Double(row[0])!)
              dial.draw(dial.bounds)
              paper.setFill()
              CGRect(x: 0, y: -32, width: 440, height: 30).fill()
              let txt = (tally(Int(num)) + " scanned") as NSString
              let attr: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 15, weight: .regular),
                .foregroundColor: muted,
              ]
              let w = txt.size(withAttributes: attr).width
              txt.draw(at: CGPoint(x: 220 - w / 2, y: -23), withAttributes: attr)
            }
          }
          NSGraphicsContext.restoreGraphicsState()
        }
        FileHandle.standardOutput.write(bytes)
      }
    }
  }
}
