<p align="center">
  <img src="docs/Icon.png" width="92" alt="">
</p>
<h1 align="center">Wipey</h1>
<p align="center">Find the biggest files on your Mac and decide what to keep.</p>
<p align="center">1.0.0 · macOS 14 or later · Apple silicon</p>

![Wipey showing files sorted by size](docs/Files.png)

Wipey scans file metadata locally, sorts files by size and shows where each one lives. Search by filename or folder, filter by type or minimum size, then reveal a file in Finder or move it to the Trash.

[Scan preview](docs/Motion.mp4) · [Light mode](docs/Launch.png) · [Dark mode](docs/Filtered.png) · [Build from source](#build-from-source)

## Get started

Download [**Wipey-1.0.0-macOS-arm64.zip**](https://github.com/x6x3/Wipey/releases/download/v1.0.0/Wipey-1.0.0-macOS-arm64.zip) and extract it. [Release notes and checksum](https://github.com/x6x3/Wipey/releases/tag/v1.0.0) are available on GitHub. Move **Wipey.app** to Applications. The build is ad-hoc signed and has no Apple notarization. macOS may block the downloaded app. You can also build from source below.

1. Click **Choose folder** or drag a folder onto the window. Use **Deep scan** for the startup disk.
2. Click **Size** to reverse the order. Select a file type or use **Any size** to set a minimum. **All files** clears the filters and search.
3. Double-click a result to see it in Finder. Check the path before confirming **Move to Trash**. Use **⌘Z** to undo the last move during the current scan, or restore it from Finder’s Trash.

![File sizes by type during a scan](docs/Scan.png)

The six groups compare logical bytes by file type. **Stop** keeps the results collected so far. Open **Scan details** to check skipped locations. The preview uses sample files and simulated timing. Wipey follows the Mac’s Reduce Motion and sound settings.

## Access and privacy

Folder scans use your account’s permissions. If protected folders are skipped, choose **Disk access → Open Settings**, enable Wipey in Full Disk Access, then quit and reopen it. The optional `setup-permissions.sh` opens the same settings. It cannot grant access for you.

**File → Scan as Administrator** asks macOS for one-time approval to run a read-only helper. Deep scan works independently of this helper. Trash operations always use your own account. Wipey checks the file identity, size and modification time before moving it, protects system locations and common package contents, and never empties the Trash.

The index stays in memory. Wipey reads metadata, including hidden files and package contents, and skips symbolic links and unrelated volumes. Scan external drives separately. Some locations can remain inaccessible. Logical sizes can differ from the storage you recover because of APFS clones, hard links, sparse files and cloud placeholders.

## Keyboard shortcuts

| Action | Shortcut |
|---|---|
| New scan | ⌘N |
| Choose folder | ⌘O |
| Deep scan | ⇧⌘D |
| Rescan | ⇧⌘R |
| Stop | ⌘. |
| Find | ⌘F |
| Reset filters | ⌘0 |
| Filter by type | ⌘1 through ⌘6 |
| Show in Finder | ⌘R |
| Copy path | ⌥⌘C |
| Move to Trash | ⌘Delete |
| Undo last move | ⌘Z |
| Scan details | ⌘I |

## Build from source

Use an Apple silicon Mac with Xcode, Rust and Cargo. From the project directory, run these commands.

```sh
bash build.sh
open Wipey.app
```

The Rust scanner and search index live in `src/`. The AppKit interface and Swift bridge live in `mac/`. The native tests use Python 3 and a graphical macOS session. They create disposable sample files and exercise Trash and restore.

```sh
cargo test --release --locked --lib -- --include-ignored
bash scripts/qa.sh
bash scripts/release.sh
```

The release script builds the app, verifies its local signature and writes a ZIP and SHA-256 checksum. To regenerate the optional video preview, install FFmpeg and run `bash scripts/motion.sh`.

## Credits

Switch sounds adapted from [Switch #5 by Joseph Sardin](https://bigsoundbank.com/switch-5-s0321.html) (CC0). The scan illustration draws on [iFixit’s MacBook Pro teardown](https://www.ifixit.com/News/54122/macbook-pro-2021-teardown). Design references include [Apple’s macOS guidelines](https://developer.apple.com/design/human-interface-guidelines/designing-for-macos) and [Unslop by Damir Sokolovsky](https://heydamir.design/unslop) (CC BY 4.0).
