#!/usr/bin/env bash
# 헤드리스 테스트: 클래스 캐시 갱신(--import) 후 테스트 러너 실행.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-godot}"
cd /tmp
timeout 300 "$GODOT" --headless --path "$ROOT" --import >/dev/null 2>&1 || true
python3 "$ROOT/tools/validate_content.py"
python3 "$ROOT/tools/validator_selftest.py"
# 실패하면 러너가 1로 끝난다. 출력 거르기(grep)가 종료 코드를 삼키지 않게 따로 받는다.
LOG="$(mktemp)"
set +e
# A5: 모험 세 세계를 봇이 끝까지 도는 통합 시험이 늘어 10분을 넘는다
timeout 1800 "$GODOT" --headless --path "$ROOT" -s res://tests/run_tests.gd -- "${1:-}" >"$LOG" 2>&1
CODE=$?
set -e
grep -v "^Godot Engine" "$LOG" | grep -v "^ *\[[0-9]\]\|GDScript backtrace\|^ *at: " || true
rm -f "$LOG"
exit "$CODE"
