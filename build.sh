#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export MACOSX_DEPLOYMENT_TARGET=14.0
export RUSTFLAGS="${RUSTFLAGS:-} --remap-path-prefix=$HOME=~"
cargo build --release --locked
app="$PWD/Wipey.app"
flags=(-O)
if [[ "${1:-}" == "--qa" ]]; then
  app="$PWD/build/Test.app"
  flags=(-D QA -O)
fi
bin="$app/Contents/MacOS"
res="$app/Contents/Resources"
mkdir -p build/Wipey.iconset "$bin" "$res"
swiftc -parse-as-library scripts/Icon.swift mac/Mark.swift -o build/artwork
build/artwork
cp mac/Audio/*.wav "$res/"
iconutil -c icns build/Wipey.iconset -o "$res/Wipey.icns"
cp mac/Info.plist "$app/Contents/"
if [[ "${1:-}" == "--qa" ]]; then
  plutil -replace CFBundleIdentifier -string local.wipey.qa "$app/Contents/Info.plist"
  plutil -replace CFBundleName -string "Wipey Tests" "$app/Contents/Info.plist"
  plutil -insert LSUIElement -bool true "$app/Contents/Info.plist"
fi
cp target/release/wipey "$bin/WipeyScan"
codesign -f -s - --options runtime "$bin/WipeyScan"
hash=$(/usr/bin/shasum -a 256 "$bin/WipeyScan" | cut -d' ' -f1)
echo "let sha = \"$hash\"" > build/Digest.swift
swiftc -j 6 "${flags[@]}" -swift-version 5 -import-objc-header mac/Bridge.h mac/*.swift build/Digest.swift target/release/libwipey.a -o "$bin/Wipey"
codesign -f -s - --options runtime "$app"
codesign --verify --deep --strict "$app"
echo "$app"
