import AppKit

extension App {
  func theme(_ light: Bool) {
    NSApp.appearance = NSAppearance(named: light ? .aqua : .darkAqua)
    win.backgroundColor = paper
    modeB?.sym = light ? "moon" : "sun.max"
    win.contentView?.needsDisplay = true
  }
  @objc func flip() {
    let light = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    UserDefaults.standard.set(light, forKey: "LightMode")
    theme(light)
    win.contentView?.fade()
  }
  @objc func grant() {
    pop.performClose(nil)
    let app = Bundle.main.bundleURL
    NSWorkspace.shared.activateFileViewerSelecting([app])
    guard
      let page = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles"),
      NSWorkspace.shared.open(page)
    else {
      alert(
        "Full Disk Access",
        "Open System Settings → Privacy & Security → Full Disk Access. Add Wipey using the + button and reopen it."
      )
      return
    }
  }
  func block(_ scan: Scan) {
    let sheet = NSAlert()
    sheet.messageText = "No readable files"
    let path = scan.text(0, 4)
    sheet.informativeText =
      "macOS denied access to " + path
      + ". Check Wipey in Privacy & Security, then reopen the app. Folder ownership can also limit access."
    sheet.addButton(withTitle: "Open Settings")
    sheet.addButton(withTitle: scan.admin ? "Deep Scan" : "Choose Folder…")
    sheet.addButton(withTitle: "Cancel")
    sheet.beginSheetModal(for: win) { [weak self] pick in
      if pick == .alertFirstButtonReturn { self?.grant() }
      if pick == .alertSecondButtonReturn {
        if scan.admin { self?.deep() } else { self?.pick() }
      }
    }
  }
  func mount() {
    let light = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .aqua
    let theme = icon(
      "Switch appearance", light ? "moon" : "sun.max", #selector(flip), self)
    modeB = theme
    let lock = btn("Disk access", "lock", #selector(info), self, 112, 28)
    key = lock
    lock.toolTip = "Full Disk Access and administrator scans"
    let bar = NSTitlebarAccessoryViewController()
    bar.layoutAttribute = .right
    let host = NSView(frame: CGRect(x: 0, y: 0, width: 168, height: 34))
    let pair = stack([lock, theme], 4)
    host.place(pair, mid: true)
    bar.view = host
    win.addTitlebarAccessoryViewController(bar)
  }
  @objc func info() {
    guard let src = key, src.window != nil else { return }
    if pop.isShown {
      pop.performClose(nil)
      return
    }
    func blurb(_ text: String) -> NSTextField {
      let t = NSTextField(wrappingLabelWithString: text)
      t.font = .systemFont(ofSize: 13)
      t.textColor = muted
      t.preferredMaxLayoutWidth = 298
      return t.fixed(298)
    }
    let full = label("Full Disk Access", 16, .semibold, ink)
    let info = blurb(
      "Enable Wipey in System Settings, then quit and reopen it. Deep Scan uses this access directly. Leave Terminal and osascript unchanged."
    )
    let prefs = btn(
      "Open Settings", "arrow.up.right", #selector(grant), self, 142, 32, .line)
    let line = Rule().fixed(298, 1)
    let admin = label("Administrator scan", 16, .semibold, ink)
    let note = blurb(
      "macOS can ask for approval to read files owned by other users. This applies to one scan. Moving files to Trash still uses your account."
    )
    let run = btn(
      "Scan as administrator…", "person.badge.key", #selector(root), self, 212, 32,
      .line)
    run.isEnabled = !busy
    let panel = stack([full, info, prefs, line, admin, note, run], 8, true)
    panel.alignment = .leading
    for item in [prefs, line] { panel.setCustomSpacing(18, after: item) }
    let host = NSView()
    host.place(panel, inset: 22)
    let ctrl = NSViewController()
    ctrl.view = host
    pop.behavior = .transient
    pop.animates = flows
    pop.contentViewController = ctrl
    pop.contentSize = NSSize(width: 342, height: panel.fittingSize.height + 44)
    pop.show(relativeTo: src.bounds, of: src, preferredEdge: .minY)
  }
  func strip(_ views: [NSView], ht: CGFloat = 48, inset: CGFloat = 24) -> NSStackView {
    let s = stack(views, 8)
    s.edgeInsets = NSEdgeInsets(top: 0, left: inset, bottom: 0, right: inset)
    return s.fixed(0, ht)
  }
  func col(_ views: [NSView]) -> NSStackView {
    let c = stack(views, 0, true)
    c.alignment = .leading
    for v in views { v.widthAnchor.constraint(equalTo: c.widthAnchor).isActive = true }
    return c
  }
  func head() -> NSView {
    let new = btn("New scan", "arrow.left", #selector(home), self, 106, 32)
    let again = icon("Rescan", "arrow.clockwise", #selector(again), self)
    let more = icon("Scan details", "info.circle", #selector(facts), self)
    let show = btn("Show in Finder", "folder", #selector(show), self, 140, 32, .line)
    let trash = icon("Move to Trash", "trash", #selector(self.trash), self)
    tools = ["Home": new, "Refresh": again, "Reveal": show, "Trash": trash]
    let line = Rule().fixed(1, 18)
    return strip(
      [
        Brand().fixed(28, 30), new, line, again, more, NSView(), box, show, trash,
      ], ht: 50, inset: 22)
  }

  func intro(_ scan: Scan? = nil) {
    let v = base()
    board.removeFromSuperview()
    board.live(scan != nil)
    let name = label("", 48, .medium, ink)
    name.alignment = .center
    name.widthAnchor.constraint(lessThanOrEqualToConstant: 688).isActive = true
    let sub = label("", 15, .regular, muted)
    let body = stack([board, name, sub], 8, true)
    body.setCustomSpacing(24, after: board)
    body.setCustomSpacing(30, after: sub)
    if let scan {
      let dial = Dial().fixed(440, 68)
      #if QA
        self.dial = dial
      #endif
      dial.setAccessibilityElement(true)
      dial.setAccessibilityRole(.staticText)
      dial.setAccessibilityLabel("Data scanned")
      dial.show(0, 0, true)
      body.removeArrangedSubview(name)
      name.removeFromSuperview()
      body.insertArrangedSubview(dial, at: 1)
      body.setCustomSpacing(4, after: dial)
      sub.font = .monospacedDigitSystemFont(ofSize: 15, weight: .regular)
      sub.alignment = .center
      sub.widthAnchor.constraint(equalToConstant: 680).isActive = true
      sub.stringValue =
        scan.admin ? "Waiting for administrator approval" : "Reading file sizes…"
      let clock = label("00:00", 12, .regular, muted)
      clock.font = mono(12)
      let place = label("Scanning " + scope, 14, .medium, ink)
      place.widthAnchor.constraint(lessThanOrEqualToConstant: 370).isActive = true
      place.toolTip = scan.root.path
      let pair = stack([place, clock], 14)
      body.insertArrangedSubview(pair, at: 1)
      body.setCustomSpacing(4, after: pair)
      let stop = btn("Stop scan", "stop.fill", #selector(stop), self, 136, 42, .line)
      stop.keyEquivalent = "\u{1b}"
      stop.toolTip = "Stop and review the files found so far (Esc)"
      body.addArrangedSubview(stop)
      let began = CACurrentMediaTime()
      var last = began
      var stamp = began - 1
      var bytes = Meter()
      var files = Meter()
      var slots = Array(repeating: Meter(), count: types.count)
      var prev = -1
      board.tick = { [weak board] time, done in
        guard let board else { return }
        let dt = max(0, time - last)
        last = time
        let secs = Int(max(0, time - began))
        if secs != prev {
          clock.stringValue = String(format: "%02d:%02d", secs / 60, secs % 60)
          prev = secs
        }
        #if QA
          let part = scan.ramp?(time) ?? 1
          let bins = scan.bins.map { UInt64(Double($0) * part) }
          let n = scan.ramp == nil ? scan.count : UInt64(part * 475_000)
        #else
          let bins = scan.bins
          let n = scan.count
        #endif
        let sum = bins.reduce(0, plus)
        let skip = scan.skip
        let show = done || time - stamp >= 0.25
        let snap = done || board.idle
        let total = bytes.step(sum, dt, snap)
        let count = files.step(n, dt, snap)
        dial.show(total, time, snap)
        if show {
          stamp = time
          dial.setAccessibilityValue(units(sum))
        }
        board.read(bins.indices.map { slots[$0].step(bins[$0], dt, snap) }, show)
        if n > 0 || skip > 0 {
          let text =
            tally(Int(clamping: count)) + " scanned"
            + (skip > 0 ? "   ·   " + skip.formatted() + " skipped" : "")
          if sub.stringValue != text { sub.stringValue = text }
        } else if scan.admin && wlive(scan.ref, 11) == 1 {
          sub.stringValue = "Reading file sizes…"
        }
      }
      let timer = Timer(timeInterval: 0.12, repeats: true) { [weak board] _ in
        guard let board, board.idle else { return }
        board.tick?(CACurrentMediaTime(), false)
      }
      self.timer?.invalidate()
      self.timer = timer
      RunLoop.main.add(timer, forMode: .common)
    } else {
      name.attributedStringValue = NSAttributedString(
        string: drive,
        attributes: [
          .font: NSFont.systemFont(ofSize: 48, weight: .regular),
          .kern: -1.05, .foregroundColor: ink,
        ])
      name.toolTip = drive
      if let stats = try? disk.resourceValues(forKeys: [
        .volumeTotalCapacityKey, .volumeAvailableCapacityKey,
      ]), let cap = stats.volumeTotalCapacity, let avail = stats.volumeAvailableCapacity,
        cap > 0
      {
        let total = UInt64(cap)
        let free = min(total, UInt64(clamping: avail))
        board.load(total - free, total)
        sub.stringValue = units(total - free) + " used   ·   " + units(free) + " free"
        sub.toolTip = units(total) + " total capacity"
      } else {
        board.load(0, 0)
        sub.stringValue = "Capacity unavailable"
      }
      let deep = btn("Deep scan", "return", #selector(deep), self, 142, 44, .primary)
      deep.keyEquivalent = "\r"
      deep.toolTip = "Scan the startup disk, including hidden files (⇧⌘D)"
      let pick = btn(
        "Choose folder", "folder", #selector(pick), self, 157, 44, .line)
      pick.toolTip = "Choose a folder or drop one anywhere in the window (⌘O)"
      let pair = stack([deep, pick], 10)
      body.addArrangedSubview(pair)
      body.setCustomSpacing(15, after: pair)
      body.addArrangedSubview(label("or drop a folder here", 13, .regular, muted))
    }
    let dy = NSLayoutGuide()
    v.addLayoutGuide(dy)
    v.addSubview(body)
    body.translatesAutoresizingMaskIntoConstraints = false
    NSLayoutConstraint.activate([
      body.centerXAnchor.constraint(equalTo: v.centerXAnchor),
      dy.topAnchor.constraint(equalTo: v.topAnchor),
      dy.heightAnchor.constraint(equalTo: v.heightAnchor, multiplier: 0.48),
      dy.leadingAnchor.constraint(equalTo: v.leadingAnchor),
      dy.trailingAnchor.constraint(equalTo: v.trailingAnchor),
      body.centerYAnchor.constraint(equalTo: dy.bottomAnchor),
    ])
    if scan == nil {
      name.rise(0.42, dy: 9)
      sub.rise(0.45, dy: 10)
      for view in body.arrangedSubviews.dropFirst(3) { view.rise(0.48, dy: 12) }
    } else {
      body.fade(0.18)
    }
  }
  func list() {
    win.contentMinSize = NSSize(width: 912, height: 568)
    grow(true)
    let v = base()
    let top = head()
    title.stringValue = "Sorting…"
    numL.stringValue = ""
    trail.stringValue = ""
    state.stringValue = ""
    warn.isHidden = true
    bar.sizes = []
    title.font = .monospacedDigitSystemFont(ofSize: 18, weight: .medium)
    spin.style = .spinning
    spin.controlSize = .small
    spin.isDisplayedWhenStopped = false
    let loc = label(scope, 27, .medium, ink)
    loc.toolTip = job?.root.path
    let pair = stack([numL, title], 14)
    let sum = strip([loc, spin, NSView(), pair], ht: 57, inset: 26)
    for field in [title, numL] {
      field.setContentCompressionResistancePriority(.required, for: .horizontal)
    }
    bar.pick = { [weak self] k in self?.group(k) }
    bar.toolTip = "Filter by file type"
    let meter = strip([bar], ht: 14, inset: 26)
    allB = InkButton("All files", "square.grid.2x2", #selector(all), self, .nav)
    tabs = types.enumerated().map { k, name in
      let b = InkButton(name, icons[k], #selector(byBtn(_:)), self, .nav)
      b.tag = k
      return b
    }
    let kinds = stack([allB] + tabs, 2).fixed(0, 52)
    kinds.distribution = .fillEqually
    for b in [allB] + tabs { b.heightAnchor.constraint(equalToConstant: 50).isActive = true }
    sizeB = btn(
      "Any size", "slider.horizontal.3", #selector(sizes(_:)), self, 154, 32, .line)
    let rail = strip([kinds, sizeB], ht: 78, inset: 18)
    warn.target = self
    warn.action = #selector(facts)
    warn.isBordered = false
    warn.contentTintColor = ink
    warn.font = .systemFont(ofSize: 12, weight: .medium)
    let foot = strip([trail, NSView(), warn, state], ht: 40, inset: 24)
    let list = NSView()
    list.place(pane)
    v.place(
      col([
        top, sum, meter, rail, Rule().fixed(0, 1), list, Rule().fixed(0, 1), foot,
      ]))
    empty.isHidden = true
    list.place(empty, mid: true)
    state.setContentCompressionResistancePriority(.required, for: .horizontal)
    warn.setContentCompressionResistancePriority(.required, for: .horizontal)
    win.makeFirstResponder(table)
    sum.rise(0.25, dy: 4)
    rail.rise(0.28, dy: 5)
  }
  @objc func sizes(_ src: NSButton) {
    let menu = NSMenu()
    for (k, n) in steps.enumerated() {
      let m = item(menu, n, #selector(floor(_:)))
      m.tag = k
      m.state = k == limit ? .on : .off
    }
    menu.popUp(positioning: nil, at: NSPoint(x: 0, y: src.bounds.height + 4), in: src)
  }
  @objc func floor(_ item: NSMenuItem) {
    limit = item.tag
    sizeB.title = steps[limit]
    sizeB.setAccessibilityLabel(sizeB.title)
    query()
  }
}
