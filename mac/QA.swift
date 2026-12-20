#if QA
  import AppKit
  private var stage = 0
  func fail(_ text: String, _ line: UInt = #line) -> Never {
    FileHandle.standardError.write(Data("QA failed at line \(line) — \(text)\n".utf8))
    try? FileManager.default.removeItem(at: temp)
    exit(1)
  }
  func must(_ ok: Bool, _ msg: String = "unexpected result", _ line: UInt = #line) {
    if !ok { fail(msg, line) }
  }
  private func need<T>(_ v: T?, _ line: UInt = #line) -> T {
    guard let v else { fail("Missing test object", line) }
    return v
  }
  private func tests() throws {
    var v = Meter()
    var last: UInt64 = 0
    for i in 1...240 {
      let goal = UInt64(i * 10000)
      let n = v.step(goal, 1.0 / 60, false)
      must(n > last && n <= goal)
      last = n
    }
    must(v.step(.max, 0.2, true) == .max)
    must(plus(.max, 1) == .max)
    let fm = FileManager.default
    let real = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try fm.createDirectory(at: real, withIntermediateDirectories: false)
    defer { try? fm.removeItem(at: real) }
    let link = temp.appendingPathComponent("Alias")
    try fm.createSymbolicLink(at: link, withDestinationURL: real)
    for i in 0..<14 {
      try Data([0]).write(to: real.appendingPathComponent("Sample-\(i)"))
    }
    for path in [real, link, canon(real)] {
      let s = Scan(path, deep: false)
      let rc = try s.run()
      must(rc == 0 && s.count == 14 && s.skip == 0, "Temporary folder alias")
    }
    try fm.setAttributes([.posixPermissions: 0], ofItemAtPath: real.path)
    defer { try? fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: real.path) }
    let s = Scan(real, deep: false)
    let rc = try s.run()
    must(rc == 0 && s.count == 0 && s.deny == 1 && !s.text(0, 4).isEmpty)
    print("Temporary path, alias, denied folder and counter checks OK")
  }
  private let out = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    .appendingPathComponent("build")
  private let temp = out.appendingPathComponent("Fixture-" + UUID().uuidString)
  private let demo = temp.appendingPathComponent("Projects")
  extension App {
    func snap(_ name: String) {
      let intro = name != "files" && name != "dark"
      let v = need(intro ? win.contentView?.superview : win.contentView)
      v.layoutSubtreeIfNeeded()
      let r = v.bounds
      let rep = need(v.bitmapImageRepForCachingDisplay(in: r))
      v.displayIfNeeded()
      if intro { v.cacheDisplay(in: r, to: rep) }
      let shot = need(
        NSBitmapImageRep(
          bitmapDataPlanes: nil, pixelsWide: rep.pixelsWide, pixelsHigh: rep.pixelsHigh,
          bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
          colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
      shot.size = r.size
      NSGraphicsContext.saveGraphicsState()
      NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: shot)
      win.effectiveAppearance.performAsCurrentDrawingAppearance {
        paper.setFill()
        r.fill()
        if !intro, let layer = v.layer {
          let ctx = need(NSGraphicsContext.current).cgContext
          layer.render(in: ctx)

          let rect = v.convert(pane.bounds, from: pane)
          let h = table.headerView?.bounds.height ?? 0
          let view = need(table.headerView)
          let head = v.convert(view.bounds, from: view)
          if table.numberOfRows > 0 {
            let first = v.convert(table.rect(ofRow: 0), from: table)
            must(first.maxY <= head.minY, "First row is behind the header")
          }
          let port = CGRect(
            x: rect.minX, y: rect.minY, width: rect.width, height: rect.height - h)
          if shot.colorAt(
            x: Int(port.midX * CGFloat(rep.pixelsWide) / r.width),
            y: Int((r.height - port.midY) * CGFloat(rep.pixelsHigh) / r.height))?.alphaComponent
            == 0
          {
            let rows = table.visibleRect
            let cells = need(table.bitmapImageRepForCachingDisplay(in: rows))
            table.cacheDisplay(in: rows, to: cells)
            ctx.saveGState()
            ctx.clip(to: port)
            paper.setFill()
            port.fill()
            let dest = v.convert(rows, from: table)
            need(NSImage(data: need(cells.representation(using: .png, properties: [:])))).draw(
              in: dest, from: .zero, operation: .sourceOver, fraction: 1)
            ctx.restoreGState()
          }
        } else {
          need(NSImage(data: need(rep.representation(using: .png, properties: [:])))).draw(
            in: r, from: .zero, operation: .sourceOver, fraction: 1)
        }
      }
      NSGraphicsContext.restoreGraphicsState()
      let bytes = need(shot.representation(using: .png, properties: [:]))
      if !intro { must(bytes.count > 80_000, "Empty capture") }
      do { try bytes.write(to: out.appendingPathComponent(name + ".png")) } catch {
        fail(error.localizedDescription)
      }
    }
    private func plate(_ name: String) {
      board.save(out.appendingPathComponent(name + ".dat"))
      if let dial, let root = win.contentView?.superview {
        let y = dial.convert(dial.bounds, to: root).minY
        do {
          try String(Double(y)).write(
            to: out.appendingPathComponent("dial.dat"), atomically: true, encoding: .utf8)
        } catch { fail(error.localizedDescription) }
        dial.alphaValue = 0
      }
      board.alphaValue = 0
      snap(name + "-ui")
      board.alphaValue = 1
      dial?.alphaValue = 1
    }
    private func panel() {
      guard let panel = pop.contentViewController?.view, pop.isShown else {
        fail("Missing permissions panel")
      }
      panel.layoutSubtreeIfNeeded()
      let rep = need(panel.bitmapImageRepForCachingDisplay(in: panel.bounds))
      panel.cacheDisplay(in: panel.bounds, to: rep)
      do {
        try need(rep.representation(using: .png, properties: [:])).write(
          to: out.appendingPathComponent("access.png"))
      } catch { fail(error.localizedDescription) }
      print("Access panel", panel.bounds)
      must(panel.bounds.width >= 330 && panel.bounds.height >= 240)
      pop.performClose(nil)
    }
    func test() {
      audio.check()
      let fm = FileManager.default
      do {
        try fm.createDirectory(at: temp, withIntermediateDirectories: false)
        try tests()
      } catch { fail(error.localizedDescription) }
      DispatchQueue.main.asyncAfter(deadline: .now() + 40) { fail("Test timeout") }
      do {
        try fm.createDirectory(at: demo, withIntermediateDirectories: false)
        for (k, name) in [
          "Cinema/Coastline.mov", "Downloads/Studio Library.zip", "Design/Editorial.psd",
          "Video/Week 14.mp4", "Downloads/Field recordings.wav", "Photos/DSC_4728.tiff",
          "Archives/Workspace.tar", "Projects/Mountain guide.pdf", "Video/Interview.mov",
          "Documents/Issue 07.pages", "Mixes/Concert.aiff", ".cache/Sample.bundle/Preview.bin",
          "Music/Sketch.m4a",
          "Misc/Log",
        ].enumerated() {
          let url = demo.appendingPathComponent(name)
          try fm.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
          try Data().write(to: url)
          let h = try FileHandle(forWritingTo: url)
          try h.truncate(atOffset: UInt64(7_235_423_023 / ((k + 1) * (k + 1) / 2 + 1)))
          try h.close()
        }
      } catch { fail(error.localizedDescription) }
      if demo.path.hasPrefix("/Users/") {
        let alt = URL(fileURLWithPath: "/System/Volumes/Data" + demo.path)
        let scan = Scan(alt, deep: false)
        do {
          let rc = try scan.run()
          must(rc == 0 && scan.count == 14)
          let view = Results(scan, "", -1, 3, true)
          let id = view.id(0)
          let src = URL(fileURLWithPath: scan.text(id))
          let dst = try Self.test(scan, id, src)
          must(dst.path == demo.appendingPathComponent("Misc/Log").path)
          print("Data volume path resolved to user file")
        } catch { fail(error.localizedDescription) }
      }
      theme(true)
      let until = CACurrentMediaTime() + 6
      func rest() {
        if !self.board.idle && CACurrentMediaTime() < until {
          DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { rest() }
          return
        }
        print(self.board.stats)
        if self.win.occlusionState.contains(.visible) {
          must(self.board.idle, self.board.stats)
        }
        self.snap("launch")
        self.plate("launch")
        self.key?.performClick(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.38) {
          self.panel()
          self.theme(false)
          DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { probe() }
        }
      }
      func probe() {
        self.snap("dusk")
        self.plate("dusk")
        self.theme(true)
        let boot = ProcessInfo.processInfo.environment["WIPEY_STARTUP_TEST"] == "1"
        let probe = Scan(boot ? self.disk : demo, deep: boot)
        must(!probe.admin)
        DispatchQueue.global().async {
          let until = ProcessInfo.processInfo.systemUptime + 10
          if boot {
            DispatchQueue.global().async {
              while probe.count < 1000 && ProcessInfo.processInfo.systemUptime < until {
                Thread.sleep(forTimeInterval: 0.01)
              }
              probe.stop()
            }
          }
          let pipe: Int32
          do { pipe = try probe.run() } catch { fail(error.localizedDescription) }
          must((boot ? pipe == 1 : pipe == 0) && probe.count > 0)
          print(
            "Read metadata for", probe.count, "files without elevation")
          DispatchQueue.main.async {
            self.job = probe
            self.busy = true
            let bench = flows && !boot
            let mark = CACurrentMediaTime()
            if bench {
              probe.ramp = { t in min(1, max(0, (t - mark) / 3.5)) }
            }
            self.intro(probe)
            func shots() {
              probe.ramp = nil
              if bench { self.intro(probe) }
              self.board.tick?(CACurrentMediaTime(), true)
              self.audio.begin()
              DispatchQueue.main.asyncAfter(deadline: .now() + 0.38) { self.plate("scan0") }
              DispatchQueue.main.asyncAfter(deadline: .now() + 1.34) {
                self.snap("scan")
                self.plate("scan")
                if !flows {
                  must(self.board.idle, "Reduce Motion must stop the sweep")
                }
              }
              DispatchQueue.main.asyncAfter(deadline: .now() + 2.30) {
                self.plate("scan2")
                self.audio.end(true)
                self.busy = false
                self.start(demo)
              }
            }
            if bench {
              DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) {
                let times = self.board.times
                if let a = times.first, let b = times.last, b > a {
                  let rate = Double(times.count - 1) / (b - a)
                  let gaps = zip(times, times.dropFirst()).map { ($1 - $0) * 1000 }.sorted()
                  print(
                    String(
                      format: "Scan display link %.1f FPS, p95 %.1f ms over %d frames", rate,
                      gaps[gaps.count * 95 / 100], times.count))
                } else {
                  print("No visible animation frames")
                }
                shots()
              }
            } else {
              shots()
            }
          }
        }
      }
      rest()
    }
    func check(_ view: Results) {
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) { [self] in
        guard let r = rows, r === view, !waits else { return }
        must(r.scan.root == canon(demo), "Unexpected test scope")
        stage += 1
        switch stage {
        case 1:
          must(
            r.count == 14 && r.scan.text(r.id(0), 0) == "Coastline.mov",
            "Expected 14 sorted files, got \(r.count)")
          must(Results(r.scan, "", -1, 3, false, 1_000_000_000).count == 3)

          table.selectRowIndexes(IndexSet(integer: 1), byExtendingSelection: false)
          trail.stringValue = "Projects/Downloads/Studio Library.zip"
          must(tools["Reveal"]?.isEnabled == true && tools["Trash"]?.isEnabled == true)

          snap("files")
          theme(false)
          win.setContentSize(NSSize(width: 912, height: 570))
          group(0)
        case 2:
          must(r.count == 3)

          trail.stringValue = "Projects"
          snap("dark")
          all()
        case 3:
          table.sortDescriptors = [NSSortDescriptor(key: "3", ascending: true)]
        case 4:
          must(r.count == 14 && r.scan.text(r.id(0), 0) == "Log")
          let id = r.id(0)
          let url = demo.appendingPathComponent("Misc/Log")
          let safe = r.scan.root.path.hasPrefix("/private/")
          let file = Results(r.scan, "Preview.bin", -1, 3, false)
          must(file.count == 1)
          let keep = file.id(0)
          let src = URL(fileURLWithPath: r.scan.text(keep))
          queue.async {
            Self.move(r.scan, [(id, url), (keep, src)]) { ok, bad in
              must(
                wsame(r.scan.ref, keep)
                  && bad.contains { $0.0 == src && $0.1 == TrashError.pack.localizedDescription })
              if safe {
                must(ok.isEmpty && bad.count == 2 && wsame(r.scan.ref, id))
                print("Protected temporary file stayed in place")
              } else {
                must(bad.count == 1 && ok.count == 1 && !wsame(r.scan.ref, id))
                must(Results(r.scan, "", -1, 3, false).count == 13)
                do { try Self.undo(r.scan, need(ok.first)) } catch {
                  fail(error.localizedDescription)
                }
                must(wsame(r.scan.ref, id) && Results(r.scan, "", -1, 3, false).count == 14)
                print("Mixed Trash and restore OK")
              }
              DispatchQueue.main.async {
                self.field.stringValue = "zzz"
                self.query()
              }
            }
          }
        case 5:
          must(r.count == 0 && !empty.isHidden && !ready)
          home()
          start(demo)
        default:
          must(r.count == 14)
          do { try FileManager.default.removeItem(at: temp) } catch {
            fail(error.localizedDescription)
          }
          print("App smoke tests OK")
          NSApp.terminate(nil)
        }
      }
    }
  }
#endif
