#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
bash ./build.sh --qa
tmp=$(mktemp -d "${TMPDIR:-/tmp}/wipey-run.XXXXXXXX")
trap 'rm -rf build/Test.app "$tmp"' EXIT
run() {
  local log="build/$1.log"
  WIPEY_QA=1 WIPEY_REDUCE_MOTION="$2" build/Test.app/Contents/MacOS/Wipey >"$log" 2>&1 || { cat "$log"; exit 1; }
  cat "$log"
  grep -q "App smoke tests OK" "$log"
}
mkdir "$tmp/build"
exe="$PWD/build/Test.app/Contents/MacOS/Wipey"
(cd "$tmp" && WIPEY_QA=1 WIPEY_REDUCE_MOTION=1 "$exe") >build/temp.log 2>&1 || { cat build/temp.log; exit 1; }
cat build/temp.log
grep -q "App smoke tests OK" build/temp.log
run reduced 1
run qa 0
for name in launch scan files dark dusk; do
  sips -Z 1050 build/$name.png --out build/$name-small.png >/dev/null
done
cargo build --release --locked --example fixture-helper
cp target/release/examples/fixture-helper build/fixture-helper
python3 scripts/transport.py
