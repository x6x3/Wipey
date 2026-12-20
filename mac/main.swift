import AppKit

final class App: NSObject, NSApplicationDelegate, NSWindowDelegate,
  NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate, NSMenuItemValidation
{
  let win = NSWindow(
    contentRect: NSRect(x: 0, y: 0, width: 948, height: 568),
    styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
  let disk = URL(fileURLWithPath: "/", isDirectory: true)
  lazy var drive =
    (try? disk.resourceValues(forKeys: [.volumeNameKey]))?.volumeName ?? "Startup disk"
  let field = NSSearchField(frame: NSRect(x: 0, y: 0, width: 212, height: 28))
  lazy var box = FindBox(field)
  let table = FilesTable()
  let pane = NSScrollView()
  let bar = DiskBar().fixed(0, 7)
  #if QA
    weak var dial: Dial?
  #endif
  let board = Board().fixed(760, 206)
  let title = label("", 19, .medium, ink)
  let numL = label("", 13, .regular, muted)
  let trail = label("", 12, .regular, muted)
  let state = label("", 12, .regular, muted)
  let empty = label("", 15, .medium, .secondaryLabelColor)
  let spin = NSProgressIndicator()
  let warn = NSButton()
  var allB = InkButton()
  var sizeB = InkButton()
  var modeB: InkButton?
  let audio = Audio()
  var key: InkButton?
  let pop = NSPopover()
  var limit = 0

  var tabs = [InkButton]()
  var tools = [String: InkButton]()
  var job: Scan?
  var rows: Results?
  var busy = false
  var waits = false
  var part = false
  var epoch = 0
  var kind = -1
  var delay: DispatchWorkItem?
  var timer: Timer?
  var moves = [Move]()
  let queue = DispatchQueue(label: "local.wipey.query", qos: .userInitiated)
  var fault: String?
  var wide = false
  var ready: Bool { rows != nil && !waits && table.numberOfSelectedRows > 0 }
  var scope: String { job?.deep == true ? drive : job?.root.lastPathComponent ?? "" }
  let date: DateFormatter = {
    let d = DateFormatter()
    d.dateStyle = .medium
    d.timeStyle = .none
    d.doesRelativeDateFormatting = true
    return d
  }()

  func applicationDidFinishLaunching(_ note: Notification) {
    #if QA
      guard ProcessInfo.processInfo.environment["WIPEY_QA"] == "1",
        Bundle.main.bundleIdentifier == "local.wipey.qa"
      else { exit(64) }
      NSApp.setActivationPolicy(.accessory)
    #else
      NSApp.setActivationPolicy(.regular)
    #endif
    win.delegate = self
    win.isReleasedWhenClosed = false
    win.title = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Wipey"
    UserDefaults.standard.register(defaults: ["LightMode": true])
    theme(UserDefaults.standard.bool(forKey: "LightMode"))
    win.titleVisibility = .hidden
    win.titlebarAppearsTransparent = true
    mount()
    menus()
    grid()
    home()
    win.center()
    win.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
    #if QA
      test()
    #endif
  }
  func applicationShouldTerminateAfterLastWindowClosed(_ src: NSApplication) -> Bool { true }
  func applicationWillTerminate(_ note: Notification) { job?.stop() }
  func base() -> DropSurface {
    let v = DropSurface(frame: .zero)
    if !busy {
      v.drop = { [weak self] url in if self?.busy == false { self?.start(url) } }
    }
    win.contentView = v
    return v
  }
  func grow(_ yes: Bool) {
    if wide == yes || win.styleMask.contains(.fullScreen) { return }
    wide = yes
    let size = yes ? NSSize(width: 1104, height: 682) : NSSize(width: 948, height: 568)
    var frame = win.frameRect(forContentRect: NSRect(origin: .zero, size: size))
    frame.origin = NSPoint(
      x: win.frame.midX - frame.width / 2, y: win.frame.midY - frame.height / 2)
    if let disp = win.screen {
      let r = disp.visibleFrame.insetBy(dx: 12, dy: 12)
      frame.size.width = min(frame.width, r.width)
      frame.size.height = min(frame.height, r.height)
      frame.origin.x = min(max(frame.minX, r.minX), r.maxX - frame.width)
      frame.origin.y = min(max(frame.minY, r.minY), r.maxY - frame.height)
    }
    win.setFrame(frame, display: true, animate: flows && win.isVisible)
  }
  @objc func home() {
    guard !busy else { return }
    reset()
    win.contentMinSize = NSSize(width: 900, height: 528)
    grow(false)
    intro()
  }
  @objc func deep() { start(disk, deep: true) }
  @objc func root() { start(disk, deep: true, admin: true) }
  @objc func pick() {
    guard !busy else { return }
    let panel = NSOpenPanel()
    panel.canChooseDirectories = true
    panel.canChooseFiles = false
    panel.allowsMultipleSelection = false
    panel.prompt = "Scan"
    panel.beginSheetModal(for: win) { [weak self] ans in
      if ans == .OK, let url = panel.url { self?.start(url) }
    }
  }
  @objc func again() {
    if let job { start(job.root, deep: job.deep, admin: job.admin) }
  }
  @objc func stop() { job?.stop() }
  func reset() {
    epoch += 1
    delay?.cancel()
    delay = nil
    timer?.invalidate()
    timer = nil
    board.tick = nil
    spin.stopAnimation(nil)
    fault = nil
    rows = nil
    job = nil
    waits = false
    part = false
    table.deselectAll(nil)
    table.reloadData()
    moves = []
    field.stringValue = ""
    kind = -1
    limit = 0
    table.sortDescriptors = [NSSortDescriptor(key: "3", ascending: false)]
    table.scroll(.zero)
    tools.removeAll()
  }
  func start(_ url: URL, deep: Bool = false, admin: Bool = false) {
    guard !busy else { return }
    pop.performClose(nil)
    reset()
    let scan = Scan(url, deep: deep, admin: admin)
    job = scan
    busy = true
    win.contentMinSize = NSSize(width: 900, height: 528)
    intro(scan)
    audio.begin()
    DispatchQueue.global(qos: .userInitiated).async {
      let rc: Int32
      let issue: String?
      do {
        rc = try scan.run()
        issue = nil
      } catch {
        rc = 2
        issue = error.localizedDescription
      }
      DispatchQueue.main.async {
        guard self.job === scan else { return }
        self.timer?.invalidate()
        self.timer = nil
        self.board.tick?(CACurrentMediaTime(), true)
        self.board.tick = nil
        self.busy = false
        self.fault = issue
        self.audio.end(rc == 0 && (scan.count > 0 || scan.deny == 0))
        if rc != 0 && scan.count == 0 {
          self.home()
          if rc == 2 {
            if scan.admin {
              let sheet = NSAlert()
              sheet.messageText = "Administrator scan couldn’t start"
              sheet.informativeText =
                (issue ?? "The scanner stopped.")
                + " You can still scan the startup disk using Wipey’s own access."
              sheet.addButton(withTitle: "Deep Scan")
              sheet.addButton(withTitle: "Cancel")
              sheet.beginSheetModal(for: self.win) { ans in
                if ans == .alertFirstButtonReturn { self.deep() }
              }
            } else {
              self.alert(
                "Scan didn’t start",
                issue ?? "Check that the location is still available and try again.")
            }
          }
          return
        }
        if scan.count == 0 && scan.deny > 0 {
          self.home()
          self.block(scan)
          return
        }
        self.part = rc != 0
        self.list()
        self.query()
      }
    }
  }
  @objc func all() {
    guard !busy else { return }
    if kind != -1 { audio.pick() }
    kind = -1
    limit = 0
    sizeB.title = steps[0]
    sizeB.setAccessibilityLabel(sizeB.title)
    field.stringValue = ""
    query()
  }
  @objc func byBtn(_ b: NSButton) { group(b.tag) }
  func group(_ k: Int) {
    guard !busy, types.indices.contains(k) else { return }
    audio.pick()
    kind = kind == k ? -1 : k
    query()
  }
  func query(_ wait: Bool = false) {
    guard let job, !busy else { return }
    epoch += 1
    let rev = epoch
    let term = field.stringValue
    let cat = kind
    let floor = cuts[limit]
    let sort = table.sortDescriptors.first
    let key = Int(sort?.key ?? "3") ?? 3
    let asc = sort?.ascending ?? false
    delay?.cancel()
    waits = true
    spin.startAnimation(nil)
    sync()
    let task = DispatchWorkItem { [weak self] in
      let view = Results(job, term, cat, key, asc, floor)
      DispatchQueue.main.async {
        guard let self, self.epoch == rev else { return }
        self.paint(view)
      }
    }
    delay = task
    queue.asyncAfter(deadline: .now() + (wait ? 0.16 : 0), execute: task)
  }
  func paint(_ view: Results) {
    let first = rows == nil
    table.deselectAll(nil)
    rows = view
    delay = nil
    waits = false
    spin.stopAnimation(nil)
    table.reloadData()
    if view.count > 0 {
      table.scrollRowToVisible(0)
      win.contentView?.layoutSubtreeIfNeeded()
      let clip = pane.contentView
      clip.scroll(to: CGPoint(x: clip.bounds.origin.x, y: -clip.contentInsets.top))
      pane.reflectScrolledClipView(clip)
    }
    let sizes = types.indices.map { view.size($0) }
    let nums = types.indices.map { Int(view.files($0)) }
    let total = sizes.reduce(0, plus)
    title.stringValue = units(view.size())
    numL.stringValue = tally(view.count)
    title.toolTip = units(view.size()) + " of " + units(total) + " scanned"
    numL.toolTip = title.toolTip
    bar.sizes = sizes
    bar.group = kind
    let cut = kind != -1 || !field.stringValue.isEmpty || limit != 0
    allB.on = kind == -1
    allB.sub = units(total)
    allB.toolTip = "Clear filters and search (⌘0)"
    allB.setAccessibilityLabel("All files, " + allB.sub)
    for (k, b) in tabs.enumerated() {
      b.on = kind == k
      b.sub = units(sizes[k])
      b.setAccessibilityLabel(
        types[k] + ", " + tally(nums[k]) + ", " + units(sizes[k])
          + (b.on ? ", selected" : ""))
      b.toolTip = tally(nums[k])
      b.isEnabled = nums[k] > 0 || b.on
    }
    if field.currentEditor() == nil {
      title.fade(0.16)
      numL.fade(0.16)
    }
    let skip = view.scan.skip
    warn.isHidden = skip == 0 && !part
    warn.title =
      (part ? "Partial scan  " : "") + (skip > 0 ? skip.formatted() + " skipped" : "") + " ⓘ"
    empty.stringValue =
      cut
      ? "No matching files" : (skip > 0 ? "No readable files" : "No files found")
    empty.isHidden = view.count > 0
    if first { pane.rise(0.22, dy: 5) }
    focus()
    #if QA
      check(view)
    #endif
  }
  func controlTextDidChange(_ obj: Notification) { query(true) }
  @objc func facts() {
    guard let job else { return }
    let sheet = NSAlert()
    sheet.messageText = part ? "Partial scan" : "Scan details"
    var lines = [
      job.admin ? "Administrator scan" : "Wipey access", job.root.path,
      tally(Int(job.count)) + " scanned",
    ]
    if let fault { lines.append(fault) }
    if job.skip > 0 {
      lines.append(
        job.skip.formatted() + " entries skipped, including " + job.deny.formatted()
          + " access denials. A skipped folder may contain more files.")
      lines.append("One skipped location\n" + job.text(0, 3))
    }
    if job.deny > 0 {
      let path = job.text(0, 4)
      if path != job.text(0, 3) { lines.append("Access denied\n" + path) }
      lines.append(
        "Full Disk Access and file permissions are separate. Some locations can stay restricted. For protected folders, check Wipey in Full Disk Access and reopen it after changes."
      )
    }
    lines.append(
      "Sizes count each file path. Shared and sparse files may use less space. Links and other volumes are excluded."
    )
    sheet.informativeText = lines.joined(separator: "\n\n")
    sheet.addButton(withTitle: "Done")
    if job.deny > 0 { sheet.addButton(withTitle: "Open Settings") }
    sheet.beginSheetModal(for: win) { [weak self] pick in
      if pick == .alertSecondButtonReturn { self?.grant() }
    }
  }
}
let app = NSApplication.shared
let ctrl = App()
app.delegate = ctrl
app.run()
