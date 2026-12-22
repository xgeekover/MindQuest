#!/usr/bin/env python3
"""Q6(PLAN_Q): 검토 촬영(tools/capture_review.gd)이 남긴 review_stats.json으로 드로우콜 예산을 본다.

예산(PLAN_Q 안정성): 마을 ≤ 250, 섬 ≤ 120, 공방 ≤ 140. 실제 그래픽 장치가 있어야 재므로 CI가 아니라
촬영 뒤에 손으로 돌린다:  python3 tools/check_draw_budget.py /tmp/reviewshots/review_stats.json
"""
import json
import re
import sys

BUDGET = {"town": 250, "island": 120, "maker": 140}


def kind(name: str) -> str:
    if name.startswith(("c05", "d02")):
        return "maker"          # 복습 숲·공방 (d03 설계 과제 창은 Q7부터 마을에서 연다)
    if name.startswith(("c02", "c03", "c04")) or re.search(r"_e\d_", name):
        return "island"         # 섬·보스 마당·섬 만남 카드
    return "town"               # 처음 화면·마을·퀴즈 창·내 땅


def main(path: str) -> int:
    with open(path, encoding="utf-8") as f:
        stats = json.load(f)
    worst = {}
    bad = []
    for name, v in sorted(stats.items()):
        if not isinstance(v, dict) or "draw" not in v:
            continue
        k = kind(name)
        d = int(v["draw"])
        if d > worst.get(k, (0, ""))[0]:
            worst[k] = (d, name)
        if d > BUDGET[k]:
            bad.append("%s: %d > %d (%s)" % (name, d, BUDGET[k], k))
    for k in BUDGET:
        d, n = worst.get(k, (0, "-"))
        print("%s: 최대 %d (%s), 예산 %d" % (k, d, n, BUDGET[k]))
    for b in bad:
        print("넘음 " + b)
    print("결과: " + ("PASS" if not bad else "FAIL"))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else "review_stats.json"))
