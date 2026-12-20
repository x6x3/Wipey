import AppKit
import UniformTypeIdentifiers

extension App {
  func grid() {
    table.style = .inset
    pane.automaticallyAdjustsContentInsets = false
    pane.contentInsets = NSEdgeInsets()
    pane.clipsToBounds = true
    pane.contentView.clipsToBounds = true
    table.clipsToBounds = true
    table.headerView?.clipsToBounds = true
    table.backgroundColor = paper
    pane.backgroundColor = paper
    field.font = .systemFont(ofSize: 13, weight: .medium)
    table.usesAlternatingRowBackgroundColors = false
    table.rowHeight = 42
    table.intercellSpacing = NSSize(width: 20, height: 0)
    table.allowsMultipleSelection = true
    table.allowsColumnReordering = false
    table.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
    table.setAccessibilityLabel("Files")
    for (i, name) in ["Name", "Folder", "Modified", "Size"].enumerated() {
      let col = NSTableColumn(identifier: .init(String(i)))
      col.headerCell = ColumnHead(textCell: name)
      col.title = name
      col.minWidth = [150, 110, 96, 100][i]
      col.width = [254, 214, 116, 194][i]
      col.resizingMask = i < 2 ? [.autoresizingMask, .userResizingMask] : [.userResizingMask]
      col.sortDescriptorPrototype = NSSortDescriptor(key: String(i), ascending: i < 2)
      if i == 3 { col.headerCell.alignment = .right }
      table.addTableColumn(col)
    }
    table.target = self
    table.doubleAction = #selector(show)
    table.show = { [weak self] in self?.show() }
    table.delegate = self
    table.dataSource = self
    let menu = NSMenu()
    items(menu)
    table.menu = menu
    pane.documentView = table
    pane.hasVerticalScroller = true
    pane.hasHorizontalScroller = true
    pane.autohidesScrollers = true
    field.delegate = self
    field.placeholderString = "Search files and folders"
    field.setAccessibilityLabel("Search files and folders")
  }
  func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
    BrowserRow()
  }
  func numberOfRows(in tableView: NSTableView) -> Int { rows?.count ?? 0 }
  func tableView(
    _ tableView: NSTableView, sortDescriptorsDidChange old: [NSSortDescriptor]
  ) {
    if rows != nil { query() }
  }
  func tableView(_ tableView: NSTableView, viewFor col: NSTableColumn?, row: Int) -> NSView? {
    guard let col, let view = rows, row >= 0, row < view.count else { return nil }
    let key = col.identifier
    let cell =
      (tableView.makeView(withIdentifier: key, owner: self) as? FileCell)
      ?? FileCell(name: key.rawValue == "0")
    cell.identifier = key
    let id = view.id(row)
    let scan = view.scan
    let value = cell.value
    let info = winfo(scan.ref, id)
    switch key.rawValue {
    case "0":
      let name = scan.text(id, 0)
      value.stringValue = name
      let ext = (name as NSString).pathExtension.lowercased()
      let type = UTType(filenameExtension: ext) ?? .data
      let icon =
        type.conforms(to: .movie)
        ? "film"
        : type.conforms(to: .archive)
          ? "archivebox"
          : type.conforms(to: .image)
            ? "photo"
            : type.conforms(to: .audio)
              ? "waveform"
              : type.conforms(to: .text) || type.conforms(to: .pdf) ? "doc.text" : "doc"
      cell.imageView?.image = glyph(icon, 14)
      cell.imageView?.contentTintColor = muted
      cell.toolTip = scan.text(id)
      cell.setAccessibilityLabel(name)
    case "1":
      let path = scan.text(id, 1)
      let root = scan.root.path
      if path == root {
        value.stringValue = scope
      } else if !scan.deep && path.hasPrefix(root + "/") {
        value.stringValue = String(path.dropFirst(root.count + 1))
      } else {
        value.stringValue = (path as NSString).abbreviatingWithTildeInPath
      }
      value.textColor = muted
      cell.toolTip = path
    case "2":
      let d = Date(timeIntervalSince1970: TimeInterval(info.time))
      value.stringValue = date.string(from: d)
      value.textColor = muted
      cell.toolTip = d.formatted()
    default:
      let peak = wmax(view.view)
      cell.ratio = peak > 0 ? CGFloat(info.size) / CGFloat(peak) : nil
      value.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
      value.alignment = .right
      value.stringValue = units(info.size)
      cell.toolTip =
        info.size.formatted() + " bytes. The bar compares this file with the largest match."
    }
    return cell
  }
  func tableViewSelectionDidChange(_ note: Notification) { focus() }
  func focus() {
    sync()
    guard let view = rows else { return }
    let sel = table.selectedRowIndexes.intersection(IndexSet(integersIn: 0..<view.count))
    if sel.count == 1, let row = sel.first, row < view.count {
      let id = view.id(row)
      trail.stringValue = view.scan.text(id)
      state.stringValue = winfo(view.scan.ref, id).size.formatted() + " bytes"
    } else if sel.count > 1 {
      trail.stringValue = sel.count.formatted() + " selected"
      state.stringValue = units(
        sel.reduce(UInt64(0)) { plus($0, winfo(view.scan.ref, view.id($1)).size) })
    } else {
      trail.stringValue =
        view.scan.deep
        ? (view.scan.admin ? "Administrator scan  ·  " : "Deep scan  ·  ") + drive
        : view.scan.root.path
      state.stringValue = ""
    }
    trail.toolTip = trail.stringValue
  }
  func picks() -> [(Int, URL)] {
    guard ready, let view = rows else { return [] }
    return table.selectedRowIndexes.compactMap { row in
      guard row < view.count else { return nil }
      let id = view.id(row)
      return (id, URL(fileURLWithPath: view.scan.text(id), isDirectory: false))
    }
  }
  @objc func show() {
    let urls = picks().map { $0.1 }
    guard !urls.isEmpty else { return }
    NSWorkspace.shared.activateFileViewerSelecting(urls)
  }
  @objc func paths() {
    let paths = picks().map { $0.1.path }
    guard !paths.isEmpty else { return }
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(paths.joined(separator: "\n"), forType: .string)
  }
  @objc func find() { win.makeFirstResponder(field) }
}
