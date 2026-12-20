#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
bash ./build.sh
plist=Wipey.app/Contents/Info.plist
plutil -lint "$plist"
ver=$(plutil -extract CFBundleShortVersionString raw "$plist")
grep -Fxq "version = \"$ver\"" Cargo.toml
codesign --verify --deep --strict --verbose=2 Wipey.app
file Wipey.app/Contents/MacOS/*
hash=$(/usr/bin/shasum -a 256 Wipey.app/Contents/MacOS/WipeyScan | cut -d' ' -f1)
grep -q "$hash" build/Digest.swift
bash ./setup-permissions.sh --check
name="Wipey-$ver-macOS-$(uname -m).zip"
tmp=$(mktemp -d "$PWD/build/release.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
ditto -c -k --norsrc --keepParent Wipey.app "$tmp/$name"
install -m 755 setup-permissions.sh "$tmp/"
(cd "$tmp" && /usr/bin/zip -qX "$name" setup-permissions.sh)
unzip -tq "$tmp/$name"
mv "$tmp/$name" "$name"
shasum -a 256 "$name" > "$name.sha256"
