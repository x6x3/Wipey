import AppKit

extension App {
  @discardableResult func item(
    _ menu: NSMenu, _ title: String, _ act: Selector, _ key: String = "",
    _ mods: NSEvent.ModifierFlags = [.command], sys: Bool = false
  ) -> NSMenuItem {
    let it = menu.addItem(withTitle: title, action: act, keyEquivalent: key)
    it.keyEquivalentModifierMask = mods
    if !sys { it.target = self }
    return it
  }
  func items(_ menu: NSMenu) {
    item(menu, "Show in Finder", #selector(show), "r")
    item(menu, "Copy Path", #selector(paths), "c", [.command, .option])
    menu.addItem(.separator())
    item(menu, "Move to Trash…", #selector(trash), "\u{8}")
  }
  func menus() {
    let main = NSMenu()
    func make(_ name: String) -> NSMenu {
      let menu = NSMenu(title: name)
      let it = main.addItem(withTitle: name, action: nil, keyEquivalent: "")
      it.submenu = menu
      return menu
    }
    let app = make("Wipey")
    item(
      app, "About Wipey", #selector(NSApplication.orderFrontStandardAboutPanel(_:)), sys: true)
    item(app, "Disk Access…", #selector(info), ",")
    app.addItem(.separator())
    item(app, "Hide Wipey", #selector(NSApplication.hide(_:)), "h", sys: true)
    item(
      app, "Hide Others", #selector(NSApplication.hideOtherApplications(_:)), "h",
      [.command, .option], sys: true)
    item(app, "Show All", #selector(NSApplication.unhideAllApplications(_:)), sys: true)
    app.addItem(.separator())
    item(app, "Quit Wipey", #selector(NSApplication.terminate(_:)), "q", sys: true)
    let file = make("File")
    item(file, "New Scan", #selector(home), "n")
    item(file, "Deep Scan", #selector(deep), "d", [.command, .shift])
    item(file, "Scan as Administrator…", #selector(root))
    item(file, "Choose Folder…", #selector(pick), "o")
    item(file, "Rescan", #selector(again), "r", [.command, .shift])
    item(file, "Stop Scan", #selector(stop), ".")
    file.addItem(.separator())
    items(file)
    file.addItem(.separator())
    item(file, "Close", #selector(NSWindow.performClose(_:)), "w", sys: true)
    let edit = make("Edit")
    item(edit, "Undo Move to Trash", #selector(back), "z")
    edit.addItem(.separator())
    for (title, key, act) in [
      ("Cut", "x", "cut:"), ("Copy", "c", "copy:"), ("Paste", "v", "paste:"),
      ("Select All", "a", "selectAll:"),
    ] {
      item(edit, title, NSSelectorFromString(act), key, sys: true)
    }
    item(edit, "Find", #selector(find), "f")
    let view = make("View")
    item(view, "All Files", #selector(all), "0")
    for (k, t) in types.enumerated() {
      item(view, t, #selector(byTag(_:)), String(k + 1)).tag = k
    }
    view.addItem(.separator())
    item(view, "Scan Details", #selector(facts), "i")
    let w = make("Window")
    item(w, "Minimize", #selector(NSWindow.performMiniaturize(_:)), "m", sys: true)
    item(w, "Zoom", #selector(NSWindow.performZoom(_:)), sys: true)
    NSApp.windowsMenu = w
    NSApp.mainMenu = main
  }
  @objc func byTag(_ it: NSMenuItem) { group(it.tag) }
  func validateMenuItem(_ item: NSMenuItem) -> Bool {
    switch item.action {
    case #selector(show), #selector(paths), #selector(trash): return ready
    case #selector(back): return !waits && !moves.isEmpty
    case #selector(stop): return busy && !waits
    case #selector(byTag(_:)):
      item.state = kind == item.tag ? .on : .off
      return rows != nil && !busy
    case #selector(find), #selector(all), #selector(facts), #selector(again):
      return rows != nil && !busy
    default: return !busy
    }
  }
  func sync() {
    for key in ["Reveal", "Trash"] {
      tools[key]?.isEnabled = ready
    }
    for key in ["Home", "Refresh"] { tools[key]?.isEnabled = !busy }
  }
}
