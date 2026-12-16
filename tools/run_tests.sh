#!/usr/bin/env bash
# 헤드리스 테스트: 클래스 캐시 갱신(--import) 후 테스트 러너 실행.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-godot}"
cd /tmp
timeout 300 "$GODOT" --headless --path "$ROOT" --import >/dev/null 2>&1 || true
python3 "$ROOT/tools/validate_content.py"
timeout 600 "$GODOT" --headless --path "$ROOT" -s res://tests/run_tests.gd -- "${1:-}" 2>&1 \
  | grep -v "^Godot Engine" | grep -v "^ *\[[0-9]\]\|GDScript backtrace\|^ *at: " || true
