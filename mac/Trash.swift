import AppKit

struct Move {
  let id: Int
  let from: URL
  let to: URL
  let info: Info
}
enum TrashError: LocalizedError {
  case changed, block, occupied, lock, pack, bin, disk, deny, kept
  var errorDescription: String? {
    switch self {
    case .changed: return "The file changed or disappeared. Scan again."
    case .block:
      return "Wipey keeps system and shared application files in place."
    case .lock: return "This file is locked. Review Locked in Finder’s Get Info window."
    case .pack: return "This file is inside a package. Removing it could damage the package."
    case .bin: return "This file is already in the Trash."
    case .disk: return "This volume is read-only."
    case .deny:
      return
        "macOS denied the move. Check the folder’s Sharing & Permissions in Finder and Wipey’s access in System Settings. Administrator scans only grant read access."
    case .kept: return "The volume did not return a Trash location. Check the file in Finder."
    case .occupied: return "The original path is already occupied."
    }
  }
}
extension App {
  func alert(_ title: String, _ sub: String) {
    let sheet = NSAlert()
    sheet.messageText = title
    sheet.informativeText = sub
    sheet.beginSheetModal(for: win)
  }
  @objc func trash() {
    guard let job, ready else { return }
    let batch = picks()
    guard !batch.isEmpty else { return }
    let sheet = NSAlert()
    sheet.messageText =
      batch.count == 1
      ? "Move “" + batch[0].1.lastPathComponent + "” to the Trash?"
      : "Move " + tally(batch.count) + " to the Trash?"
    let lines = batch.prefix(4).map { $0.1.path }.joined(separator: "\n")
    sheet.informativeText =
      lines + (batch.count > 4 ? "\n…and \(batch.count-4) more" : "")
      + "\n\nYou can restore these files from the Trash until it’s emptied."
    sheet.addButton(withTitle: "Cancel").keyEquivalent = "\r"
    let ok = sheet.addButton(withTitle: "Move to Trash")
    ok.hasDestructiveAction = true
    ok.keyEquivalent = ""
    sheet.beginSheetModal(for: win) { [weak self] pick in
      guard let self, pick == .alertSecondButtonReturn, self.job === job else { return }
      self.apply(job, batch: batch, undo: [])
    }
  }
  @objc func back() {
    guard !moves.isEmpty, let job, !waits else { return }
    apply(job, batch: [], undo: moves)
  }
  static func test(_ job: Scan, _ id: Int, _ src: URL) throws -> URL {
    guard src.path.utf8.elementsEqual(job.text(id).utf8) else { throw TrashError.changed }
    let base = "/System/Volumes/Data"
    let url =
      src.path.hasPrefix(base + "/Users/")
      ? URL(fileURLWithPath: String(src.path.dropFirst(base.count)), isDirectory: false) : src
    let path = url.path
    let block = [
      "/System/", "/bin/", "/sbin/", "/usr/", "/private/", "/Library/", "/Applications/",
    ]
    let packs = [
      ".app", ".framework", ".bundle", ".plugin", ".photoslibrary", ".xcodeproj", ".xcworkspace",
      ".kext", ".pkg", ".musiclibrary", ".sparsebundle", ".rtfd", ".pages", ".numbers", ".key",
      ".playground", ".appex",
    ]
    let parts = url.deletingLastPathComponent().pathComponents.map { $0.lowercased() }
    if parts.contains(".trash") || parts.contains(".trashes") { throw TrashError.bin }
    if parts.contains(where: { p in packs.contains(where: p.hasSuffix) }) { throw TrashError.pack }
    guard !block.contains(where: path.hasPrefix) else { throw TrashError.block }
    var st = stat()
    if lstat(path, &st) != 0 {
      if errno == EACCES || errno == EPERM { throw TrashError.deny }
      throw TrashError.changed
    }
    let info = winfo(job.ref, id)
    guard (st.st_mode & S_IFMT) == S_IFREG, st.st_ino == info.ino,
      UInt64(UInt32(bitPattern: st.st_dev)) == info.dev,
      canon(url).path == path, wsame(job.ref, id)
    else { throw TrashError.changed }
    if st.st_flags & UInt32(UF_IMMUTABLE | SF_IMMUTABLE) != 0 { throw TrashError.lock }
    if (try? url.resourceValues(forKeys: [.volumeIsReadOnlyKey]))?.volumeIsReadOnly == true {
      throw TrashError.disk
    }
    return url
  }
  static func why(_ err: Error) -> String {
    let e = err as NSError
    if (e.domain == NSCocoaErrorDomain && [257, 513].contains(e.code))
      || (e.domain == NSPOSIXErrorDomain && [Int(EACCES), Int(EPERM)].contains(e.code))
    {
      return TrashError.deny.localizedDescription
    }
    return err.localizedDescription
  }
  static func move(
    _ job: Scan, _ list: [(Int, URL)], _ end: @escaping ([Move], [(URL, String)]) -> Void
  ) {
    var items = [(Int, URL)]()
    var skip = [(URL, String)]()
    for (id, src) in list {
      do { items.append((id, try test(job, id, src))) } catch { skip.append((src, why(error))) }
    }
    guard !items.isEmpty else {
      end([], skip)
      return
    }
    let valid = items
    let prior = skip
    NSWorkspace.shared.recycle(valid.map { $0.1 }) { map, err in
      var ok = [Move]()
      var bad = prior
      for (id, src) in valid {
        if let dest = map[src] {
          whide(job.ref, id, true)
          ok.append(Move(id: id, from: src, to: dest, info: winfo(job.ref, id)))
        } else {
          bad.append((src, why(err ?? TrashError.kept)))
        }
      }
      end(ok, bad)
    }
  }
  static func undo(_ job: Scan, _ m: Move) throws {
    var s = stat()
    guard lstat(m.to.path, &s) == 0, UInt64(s.st_ino) == m.info.ino,
      UInt64(UInt32(bitPattern: s.st_dev)) == m.info.dev,
      (s.st_mode & S_IFMT) == S_IFREG, m.from.resolvingSymlinksInPath().path == m.from.path
    else { throw TrashError.changed }
    guard !FileManager.default.fileExists(atPath: m.from.path) else { throw TrashError.occupied }
    try FileManager.default.moveItem(at: m.to, to: m.from)
    whide(job.ref, m.id, false)
  }
  func apply(_ scan: Scan, batch: [(Int, URL)], undo: [Move]) {
    busy = true
    waits = true
    field.isEnabled = false
    spin.startAnimation(nil)
    sync()
    let end: ([Move], [(URL, String)]) -> Void = { done, fails in
      DispatchQueue.main.async {
        self.busy = false
        self.field.isEnabled = true
        if !done.isEmpty || !undo.isEmpty { self.moves = done }
        self.query()
        guard let first = fails.first else { return }
        let sheet = NSAlert()
        sheet.messageText = "Couldn’t " + (undo.isEmpty ? "move " : "restore ") + tally(fails.count)
        sheet.informativeText = fails.prefix(4).map { $0.0.path + "\n" + $0.1 }.joined(
          separator: "\n\n")
        sheet.addButton(withTitle: "Done")
        sheet.addButton(withTitle: "Show in Finder")
        if fails.contains(where: { $0.1 == TrashError.deny.localizedDescription }) {
          sheet.addButton(withTitle: "Disk Access…")
        }
        sheet.beginSheetModal(for: self.win) { choice in
          if choice == .alertSecondButtonReturn {
            NSWorkspace.shared.activateFileViewerSelecting([first.0])
          }
          if choice == .alertThirdButtonReturn { self.grant() }
        }
      }
    }
    queue.async {
      if !batch.isEmpty {
        Self.move(scan, batch, end)
        return
      }
      var left = [Move]()
      var bad = [(URL, String)]()
      for m in undo {
        do { try Self.undo(scan, m) } catch {
          left.append(m)
          bad.append((m.to, Self.why(error)))
        }
      }
      end(left, bad)
    }
  }
}
