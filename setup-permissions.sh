#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
APP="$PWD/Wipey.app"
if [[ "$EUID" == 0 ]]; then
  echo "Run this script as your normal Mac user, without sudo." >&2
  exit 1
fi
if [[ ! -x "$APP/Contents/MacOS/Wipey" || ! -x "$APP/Contents/MacOS/WipeyScan" ]]; then
  echo "Keep setup-permissions.sh next to the Wipey.app you want to use." >&2
  exit 1
fi
if [[ "$(plutil -extract CFBundleIdentifier raw "$APP/Contents/Info.plist")" != local.wipey.app ]]; then
  echo "Select the release build of Wipey." >&2
  exit 1
fi
/usr/bin/codesign --verify --deep --strict "$APP"
echo "Verified the local signature for $APP"
if [[ "${1:-}" == "--check" ]]; then exit 0; fi
cat <<'TEXT'
1. In Full Disk Access, click + and choose the Wipey.app selected in Finder.
   If Wipey is already listed, turn on its switch.
2. Quit and reopen Wipey if macOS requests it.
3. Choose Deep Scan. It uses Wipey’s own access without osascript.
Only Wipey needs to be selected here. The script cannot grant consent for you.
TEXT
/usr/bin/open "$APP"
/usr/bin/open -R "$APP"
/usr/bin/open 'x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles' || /usr/bin/open -a 'System Settings'
