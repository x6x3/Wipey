#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build docs
for name in launch dusk scan0 scan scan2; do
  if [[ ! -s build/dial.dat || ! -s "build/$name.dat" || ! -s "build/$name-ui.png" ]]; then bash ./scripts/qa.sh; break; fi
done
swiftc -D PREVIEW -O -parse-as-library scripts/Motion.swift mac/{Board,Dial,Mark,Style,Ink}.swift -o build/reel
build/reel | ffmpeg -hide_banner -loglevel error -y -f rawvideo -pix_fmt rgba -s 1422x900 -r 60 -i - -c:v libx264 -preset fast -crf 15 -pix_fmt yuv420p build/reel.mp4
ffmpeg -hide_banner -loglevel error -y -i build/reel.mp4 -i mac/Audio/in.wav -i mac/Audio/done.wav \
  -filter_complex '[1:a]adelay=3000[a];[2:a]adelay=6000[b];[a][b]amix=inputs=2:normalize=0,apad=whole_dur=8[out]' \
  -map 0:v -map '[out]' -c:v copy -c:a aac -b:a 160k -movflags +faststart docs/Motion.mp4
ffmpeg -hide_banner -loglevel error -y -i mac/Audio/in.wav -i mac/Audio/done.wav -i mac/Audio/stop.wav \
  -filter_complex '[0:a]adelay=170[a];[1:a]adelay=1040[b];[2:a]adelay=1910[c];[a][b][c]amix=inputs=3:normalize=0,apad=whole_dur=2.55' docs/Sounds.wav
