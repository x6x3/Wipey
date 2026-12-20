<p align="center">
  <img src="docs/Icon.png" width="80" height="80" alt="">
</p>

<h1 align="center">Wipey</h1>

<p align="center">Find the files taking up space on your Mac. See where they live before you move them.</p>

<p align="center">
  <a href="https://x6x3.github.io/Wipey/">Website</a> &nbsp; · &nbsp; <strong><a href="https://github.com/x6x3/Wipey/releases/download/v1.0.0/Wipey-1.0.0-macOS-arm64.zip">Download Wipey 1.0.0 ↓</a></strong>
  &nbsp; · &nbsp; <a href="https://github.com/x6x3/Wipey/releases/tag/v1.0.0">Release notes</a>
  &nbsp; · &nbsp; <a href="https://github.com/x6x3/Wipey/raw/main/docs/Motion.mp4">Watch the 8-second demo</a>
</p>

<p align="center"><sub>macOS 14+ &nbsp; · &nbsp; Apple silicon &nbsp; · &nbsp; Swift &amp; Rust</sub></p>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/Filtered.png">
  <img src="docs/Files.png" width="100%" alt="Wipey lists files by size with their folders, modification dates and file-type filters.">
</picture>

## Find a file

Drag a folder into Wipey or choose **Deep scan** for the startup disk. The largest files appear first. Double-click a row to reveal it in Finder.

Looking for a video you exported last week? Choose **Video**, set **Any size** to **1 GB or larger**, then click **Modified** to sort by date. Search also matches folder names, so typing a project name narrows the list even if every export is called `Final.mov`.

> [!TIP]
> You can stop a scan early and keep browsing the files already found. Open **Scan details** to see what was skipped.

<details>
<summary><strong>See the live scan and both appearances</strong></summary>

![Six groups of storage cells show the relative size of each file type during a scan.](docs/Scan.png)

Each group shows the bytes found so far relative to the largest category. The preview uses sample files and simulated timing. Wipey follows macOS Reduce Motion settings.

[Light appearance](docs/Files.png) · [Dark appearance](docs/Filtered.png) · [Startup disk](docs/Launch.png)

</details>

## Install

Extract the [release ZIP](https://github.com/x6x3/Wipey/releases/tag/v1.0.0) and move **Wipey.app** to **Applications**.

> [!IMPORTANT]
> This build is ad-hoc signed and hasn’t been notarized by Apple. macOS may block it from opening. You can also [build from source](#build-from-source).

<details>
<summary>Verify the download</summary>

Save the ZIP and its <a href="https://github.com/x6x3/Wipey/releases/download/v1.0.0/Wipey-1.0.0-macOS-arm64.zip.sha256">checksum</a> in the same folder. Run this command there before extracting the app.

```sh
shasum -a 256 -c Wipey-1.0.0-macOS-arm64.zip.sha256
```

</details>

## Shortcuts

| Scan | Keys | Results | Keys |
| --- | --- | --- | --- |
| Choose folder | <kbd>⌘ O</kbd> | Search | <kbd>⌘ F</kbd> |
| Deep scan | <kbd>⇧ ⌘ D</kbd> | Filter by type | <kbd>⌘ 1</kbd> – <kbd>⌘ 6</kbd> |
| Stop | <kbd>⌘ .</kbd> | Clear filters | <kbd>⌘ 0</kbd> |
| Rescan | <kbd>⇧ ⌘ R</kbd> | Show in Finder | <kbd>⌘ R</kbd> |
| Scan details | <kbd>⌘ I</kbd> | Copy path | <kbd>⌥ ⌘ C</kbd> |
| New scan | <kbd>⌘ N</kbd> | Move to Trash | <kbd>⌘ Delete</kbd> |

Press <kbd>⌘ Z</kbd> to undo the last move during the same scan. After a rescan or relaunch, restore the file from Finder’s Trash.

## Access and privacy

Wipey reads file metadata locally and keeps the index in memory. It never uploads your file list or empties the Trash.

<details>
<summary>Why are some folders missing?</summary>

Folder scans use your account’s permissions. For protected folders, open **Disk access → Open Settings**, enable Wipey in Full Disk Access, then quit and reopen the app. The optional [setup script](setup-permissions.sh) opens the settings page. Only you can grant access.

**File → Scan as Administrator** requests one-time approval for a read-only helper. Deep scan runs without it. Some locations may still be restricted. Scan external volumes separately.

</details>

<details>
<summary>Why can I see a file but not move it to the Trash?</summary>

Trash operations always use your own account. Wipey checks the file’s identity, size and modification time before moving it. It protects system locations and common package contents. If a file changed, rescan. For a locked file, check **Get Info** in Finder.

</details>

<details>
<summary>Why doesn’t the total match the space I get back?</summary>

Wipey counts logical bytes per path, including hidden files and package contents. It skips symbolic links. Hard links, APFS clones, sparse files and cloud placeholders can make the total differ from the physical storage used. Files in the Trash can still occupy space.

</details>

## Build from source

On an Apple silicon Mac with Xcode, Rust and Cargo installed, run the following commands.

```sh
git clone https://github.com/x6x3/Wipey.git
cd Wipey
bash build.sh
open Wipey.app
```

The [Rust scanner](src/walk.rs) feeds the [search index](src/lib.rs). The [AppKit interface](mac/) calls it through a [C bridge](mac/Bridge.h).

<details>
<summary>Tests and packaging</summary>

The native tests require Python 3 and a graphical macOS session. They create disposable files for Trash and restore checks.

```sh
cargo test --release --locked --lib -- --include-ignored
bash scripts/qa.sh
bash scripts/release.sh
```

The release script verifies the local signature and writes a ZIP and SHA-256 checksum. To regenerate the video preview, install FFmpeg and run `bash scripts/motion.sh`.

</details>

<details>
<summary>Credits</summary>

Switch sounds adapted from [Switch #5 by Joseph Sardin](https://bigsoundbank.com/switch-5-s0321.html) (CC0). The scan illustration draws on [iFixit’s MacBook Pro teardown](https://www.ifixit.com/News/54122/macbook-pro-2021-teardown). Design references include [Apple’s macOS guidelines](https://developer.apple.com/design/human-interface-guidelines/designing-for-macos) and [Unslop by Damir Sokolovsky](https://heydamir.design/unslop) (CC BY 4.0).

</details>

---

[Report a bug](https://github.com/x6x3/Wipey/issues/new?template=bug.yml) · [Browse issues](https://github.com/x6x3/Wipey/issues) · [All releases](https://github.com/x6x3/Wipey/releases)
