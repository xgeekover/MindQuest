#!/usr/bin/env bash
# README용 GIF 만들기: 게임을 실제로 실행해 프레임을 녹화한 뒤 ffmpeg로 GIF를 만든다.
# 필요: godot 4.8, xvfb-run, ffmpeg (Linux). 결과: docs/gifs/*.gif
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
RAW="$(mktemp -d /tmp/mq_gifraw.XXXXXX)"
OUT="$ROOT/docs/gifs"
mkdir -p "$OUT"

xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --fixed-fps 12 \
  --path "$ROOT" -s res://tools/gif_capture.gd -- "$RAW"

# 이름 너비 fps 색수 (3D 배경이 계속 움직이는 장면은 작게 줄여 용량을 맞춘다)
# -nostdin: ffmpeg가 아래 목록(표준 입력)을 읽어 버리면 두 번째 줄부터 이름이 깨진다
while read -r name width fps colors; do
  ffmpeg -nostdin -loglevel error -y -framerate 12 -i "$RAW/$name/%04d.png" \
    -vf "fps=$fps,scale=$width:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=$colors:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=5:diff_mode=rectangle" \
    -loop 0 "$OUT/$name.gif"
  echo "$OUT/$name.gif $(stat -c%s "$OUT/$name.gif") bytes"
done <<'LIST'
01_start 720 10 96
02_town 720 10 96
03_study 800 12 128
04_restore 800 12 128
05_adventure 720 10 96
06_boss 720 10 96
LIST

rm -r -- "$RAW"
