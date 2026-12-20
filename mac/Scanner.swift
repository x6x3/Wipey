import Foundation

func canon(_ url: URL) -> URL {
  guard let path = realpath(url.path, nil) else { return url }
  defer { free(path) }
  return URL(fileURLWithFileSystemRepresentation: path, isDirectory: true, relativeTo: nil)
}

final class Scan {
  #if QA
    var ramp: ((Double) -> Double)?
  #endif
  let ref = wnew()
  let root: URL
  let deep: Bool
  let admin: Bool
  init(_ root: URL, deep: Bool, admin: Bool = false) {
    self.admin = admin && deep && root.path == "/"
    self.root = canon(root)
    self.deep = deep || self.root.path == "/"
  }
  deinit {
    if count > 50_000 && Thread.isMainThread {
      let ptr = UInt(bitPattern: ref)
      DispatchQueue.global(qos: .utility).async {
        if let p = OpaquePointer(bitPattern: ptr) { wdrop(p) }
      }
    } else {
      wdrop(ref)
    }
  }
  func text(_ id: Int, _ key: Int32 = 2) -> String {
    let p = wtext(ref, id, key)
    defer { wfree(p) }
    return String(cString: p)
  }
  var count: UInt64 { wlive(ref, 0) }
  var bins: [UInt64] { (4...9).map { wlive(ref, $0) } }
  var bytes: UInt64 { wlive(ref, 1) }
  var deny: UInt64 { wlive(ref, 3) }
  var skip: UInt64 { wlive(ref, 2) }
  func stop() { wstop(ref) }

  enum StartError: LocalizedError {
    case invalidHelper, approval, lost, slow, access
    case launch(Int)
    var errorDescription: String? {
      switch self {
      case .invalidHelper:
        return
          "The scan helper is missing or doesn’t match this build. Rebuild Wipey or unpack a fresh copy."
      case .lost:
        return
          "The helper disconnected while reading the disk. You can review the files already found."
      case .slow:
        return "The helper stopped responding. Try Deep Scan or choose a folder."
      case .access:
        return
          "macOS blocked the helper. Check Wipey in Full Disk Access, reopen it, then use Deep Scan."
      case .approval:
        return
          "macOS denied administrator approval. Choose Deep Scan to use Wipey’s own permissions."
      case .launch(let code):
        return
          "The scan helper stopped before it connected (code \(code)). Reopen Wipey from a local folder and retry."
      }
    }
  }

  func run() throws -> Int32 {
    if !admin {
      let rc = wscan(ref, root.path, false)
      if rc == 2 {
        let code = Int32(clamping: wlive(ref, 10))
        if code > 0 {
          throw NSError(
            domain: NSPOSIXErrorDomain, code: Int(code),
            userInfo: [NSFilePathErrorKey: root.path])
        }
      }
      return rc
    }
    var name = Array("/private/tmp/wipey.XXXXXXXX".utf8CString)
    guard mkdtemp(&name) != nil else { throw CocoaError(.fileWriteUnknown) }
    let dir = String(cString: name)
    defer { try? FileManager.default.removeItem(atPath: dir) }
    let sock = dir + "/scan"
    guard wbind(ref, sock) else { throw CocoaError(.fileWriteUnknown) }
    guard let bin = Bundle.main.url(forAuxiliaryExecutable: "WipeyScan"),
      FileManager.default.isExecutableFile(atPath: bin.path)
    else {
      throw StartError.invalidHelper
    }
    let copy = dir + "/helper"
    do {
      try FileManager.default.copyItem(atPath: bin.path, toPath: copy)
    } catch { throw StartError.invalidHelper }
    let tool = Process()
    let pipe = Pipe()
    tool.standardOutput = pipe
    tool.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
    let osa = """
      on run argv
        set bin to quoted form of (item 1 of argv)
        set sock to quoted form of (item 2 of argv)
        set uid to quoted form of (item 3 of argv)
        set cmd to "set -eu; umask 077; d=$(/usr/bin/mktemp -d /private/tmp/wipey-root.XXXXXXXX); trap '/bin/rm -f $d/scan; /bin/rmdir $d' EXIT; /bin/cat " & bin & " > $d/scan; set -- $(/usr/bin/shasum -a 256 $d/scan); test $1 = \(sha) || exit 66; /bin/chmod 500 $d/scan; $d/scan " & sock & " " & uid
        try
          with timeout of 36000 seconds
            do shell script cmd with administrator privileges
          end timeout
          return "0"
        on error msg number rc
          return rc as text
        end try
      end run
      """
    tool.arguments = ["-e", osa, copy, sock, String(getuid())]
    tool.terminationHandler = { [self] _ in wfail(ref) }
    try tool.run()
    let state = wscan(ref, "/", true)
    if state == 1 && tool.isRunning { tool.terminate() }
    if state == 2 {
      if wlive(ref, 10) == UInt64(ETIMEDOUT) {
        if tool.isRunning { tool.terminate() }
        throw StartError.slow
      }
      if wlive(ref, 11) == 1 { throw StartError.lost }

      for _ in 0..<40 where tool.isRunning { Thread.sleep(forTimeInterval: 0.025) }
      guard !tool.isRunning else { throw StartError.launch(-1) }
      let reply = pipe.fileHandleForReading.readDataToEndOfFile()
      let code =
        Int(String(decoding: reply, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines))
        ?? Int(tool.terminationStatus)
      switch code {
      case -128, -60006: return 1
      case -60005, -1743: throw StartError.approval
      case 66: throw StartError.invalidHelper
      case 13, 126: throw StartError.access
      case 0: throw StartError.lost
      default: throw StartError.launch(code)
      }
    }
    return state
  }
}

final class Results {
  let scan: Scan
  let view: OpaquePointer
  init(
    _ scan: Scan, _ term: String, _ kind: Int, _ sort: Int, _ asc: Bool, _ floor: UInt64 = 0
  ) {
    self.scan = scan
    view = wfind(scan.ref, term, Int32(kind), Int32(sort), asc, floor)
  }
  deinit { wend(view) }
  var count: Int { Int(wsum(view, 6, true)) }
  func id(_ row: Int) -> Int { wid(view, row) }
  func size(_ kind: Int = 6) -> UInt64 { wsum(view, kind, false) }
  func files(_ kind: Int) -> UInt64 { wsum(view, kind, true) }
}
