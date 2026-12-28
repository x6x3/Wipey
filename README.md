<p align="center">
  <img src="docs/Icon.png" width="80" height="80" alt="">
</p>

<h1 align="center">Wipey</h1>

<p align="center">Find the files taking up space on your Mac.</p>

<p align="center">
  <a href="https://github.com/x6x3/Wipey/releases/download/v1.0.0/Wipey-1.0.0-macOS-arm64.zip"><strong>Download</strong></a> · <a href="https://x6x3.github.io/Wipey/">Website</a> · <a href="docs/Motion.mp4">Demo</a>
</p>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/Filtered.png">
  <img src="docs/Files.png" width="100%" alt="Wipey's file list, biggest first">
</picture>

Drag in a folder, or run **Deep scan** on your startup disk. The biggest files come first. Filter by type, size or name, and double-click a file to see it in Finder.

Your file list stays on your Mac, and Wipey never empties the Trash.

## Install

Needs macOS 14 or later on Apple silicon. Unzip the [download](https://github.com/x6x3/Wipey/releases/tag/v1.0.0) and move **Wipey.app** to **Applications**.

Apple hasn't notarized this build, so macOS may block it. You can also [build it yourself](#build-from-source).

## Shortcuts

| | |
| --- | --- |
| Choose folder | <kbd>⌘ O</kbd> |
| Deep scan | <kbd>⇧ ⌘ D</kbd> |
| Stop | <kbd>⌘ .</kbd> |
| Rescan | <kbd>⇧ ⌘ R</kbd> |
| New scan | <kbd>⌘ N</kbd> |
| Scan details | <kbd>⌘ I</kbd> |
| Search | <kbd>⌘ F</kbd> |
| Filter by type | <kbd>⌘ 1</kbd> to <kbd>⌘ 6</kbd> |
| Clear filters | <kbd>⌘ 0</kbd> |
| Show in Finder | <kbd>⌘ R</kbd> |
| Copy path | <kbd>⌥ ⌘ C</kbd> |
| Move to Trash | <kbd>⌘ Delete</kbd> |
| Undo the last move | <kbd>⌘ Z</kbd> |

## Common questions

**Some folders are missing.** Open **Disk access** in Wipey, turn on Full Disk Access and reopen the app.

**A file won't move to the Trash.** If it changed, rescan. If it's locked, check **Get Info** in Finder. Wipey won't move system files.

**I got back less space than it said.** Files in the Trash still take up space. Hard links, APFS clones and cloud files can also throw off the total.

## Build from source

Needs Xcode and Rust.

```sh
git clone https://github.com/x6x3/Wipey.git
cd Wipey
bash build.sh
open Wipey.app
```

To test it, run `cargo test --release --locked --lib -- --include-ignored` and `bash scripts/qa.sh`.

## Credits

Sounds from [Switch #5 by Joseph Sardin](https://bigsoundbank.com/switch-5-s0321.html) (CC0). The scan drawing is based on [iFixit's MacBook Pro teardown](https://www.ifixit.com/News/54122/macbook-pro-2021-teardown). Design notes from [Unslop by Damir Sokolovsky](https://heydamir.design/unslop) (CC BY 4.0).
