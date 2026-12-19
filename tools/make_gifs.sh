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

# 이름 너비 fps 색수 디더 (3D 배경이 계속 움직이는 장면은 작게 줄여 용량을 맞춘다)
# 3.1.0(X): 08 들고 쌓기, 09 물건 그림, 10 카드 모양 창.
# 3.0.0(W6): 05·06은 3D 섬·3D 보스 마당, 07은 내 땅 블록 짓기. 예전 05_adventure·06_boss(옆 시점)는 다시 만들지 않는다.
# 2.2.0: 블록 타일 마을은 칸 경계가 많아 디더를 켜면 용량이 3배가 되어 01·02는 디더를 끈다
# -nostdin: ffmpeg가 아래 목록(표준 입력)을 읽어 버리면 두 번째 줄부터 이름이 깨진다
while read -r name width fps colors dither; do
  ffmpeg -nostdin -loglevel error -y -framerate 12 -i "$RAW/$name/%04d.png" \
    -vf "fps=$fps,scale=$width:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=$colors:stats_mode=diff[p];[b][p]paletteuse=dither=${dither}:diff_mode=rectangle" \
    -loop 0 "$OUT/$name.gif"
  echo "$OUT/$name.gif $(stat -c%s "$OUT/$name.gif") bytes"
done <<'LIST'
01_start 600 6 64 none
02_town 640 8 64 none
03_study 800 12 128 bayer:bayer_scale=5
04_restore 800 12 128 bayer:bayer_scale=5
05_island 640 8 96 bayer:bayer_scale=5
06_boss_yard 720 10 96 bayer:bayer_scale=5
07_build 720 10 96 bayer:bayer_scale=5
08_hold_build 720 10 96 bayer:bayer_scale=5
09_items 720 8 128 bayer:bayer_scale=5
10_popups 720 8 128 bayer:bayer_scale=5
LIST

rm -r -- "$RAW"
