#!/usr/bin/env python3
"""MIND QUEST 콘텐츠 빌드·검증 도구.

1) tools/authoring/_codex/*.json 을 합쳐 content/codex.json 을 만든다(--build).
2) content/*.json 의 구조·참조 무결성·문항 품질 규칙을 검사한다.
종료 코드 0 = 통과, 1 = 오류 있음. 경고는 통과를 막지 않는다.
"""
import json, os, re, sys, glob, collections

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
C = os.path.join(ROOT, "content")
FAC = ["math", "science", "library", "museum", "digital", "workshop"]
TYPES = {"choice", "ox", "number", "text", "order", "match"}
GEN_TOPICS = {"m1_addsub", "m1_multable", "m1_pattern", "m1_clock", "m2_bigops", "m2_muldiv", "m2_fraction",
              "m2_angles", "m2_logic", "m3_factor", "m3_fracops", "m3_ratio", "m3_area", "m3_mixed"}
MIN_BANK = 20  # 1.1.0: 생성기가 없는 주제는 20문항 이상
MIN_PER_DIFF = 6  # 난이도(1·2·3)마다 최소 문항 수
errors, warnings = [], []


def err(m):
    errors.append(m)


def warn(m):
    warnings.append(m)


def load(rel):
    with open(os.path.join(C, rel), encoding="utf-8") as f:
        return json.load(f)


def build_codex():
    out = []
    for fac in FAC:
        p = os.path.join(ROOT, "tools", "authoring", "_codex", fac + ".json")
        if os.path.exists(p):
            with open(p, encoding="utf-8") as f:
                out.extend(json.load(f))
    with open(os.path.join(C, "codex.json"), "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, indent=1)
        f.write("\n")
    return len(out)


BAD = re.compile(r"https?://|www\.|@|\b\d{6,}\b")


def check_text(where, s, limit):
    if not isinstance(s, str) or not s.strip():
        err("%s: 빈 텍스트" % where)
        return
    if len(s) > limit:
        warn("%s: %d자(권장 %d자 이하)" % (where, len(s), limit))
    if BAD.search(s):
        err("%s: 링크·이메일·긴 숫자열 금지 위반 '%s'" % (where, s[:40]))


def check_question(q, topics):
    qid = q.get("id", "?")
    t = q.get("type")
    if t not in TYPES:
        err("%s: 알 수 없는 유형 %s" % (qid, t))
        return
    if q.get("topic") not in topics:
        err("%s: 없는 주제 %s" % (qid, q.get("topic")))
    if q.get("difficulty") not in (1, 2, 3):
        err("%s: 난이도는 1~3" % qid)
    check_text(qid + ".prompt", q.get("prompt"), 220)
    check_text(qid + ".explanation", q.get("explanation"), 160)
    hints = q.get("hints", [])
    if not hints:
        err("%s: 힌트 없음" % qid)
    for i, h in enumerate(hints):
        check_text("%s.hint%d" % (qid, i), h, 80)
    if not q.get("basis"):
        err("%s: 교육과정 근거(basis) 없음" % qid)
    a = q.get("answer")
    if t == "choice":
        ch = q.get("choices", [])
        if len(ch) < 3:
            err("%s: 보기 3개 이상 필요" % qid)
        if len(set(ch)) != len(ch):
            err("%s: 중복 보기" % qid)
        if not isinstance(a, int) or not (0 <= a < len(ch)):
            err("%s: 정답 인덱스 오류" % qid)
        for c in ch:
            check_text(qid + ".choice", c, 60)
        band = int(q["topic"][1])
        if band == 1 and len(ch) > 3:
            warn("%s: 1~2학년 문항은 보기 3개 권장" % qid)
    elif t == "ox":
        if a not in ("O", "X"):
            err("%s: OX 정답 오류" % qid)
    elif t == "number":
        if not isinstance(a, (int, float)):
            err("%s: 숫자 정답 오류" % qid)
    elif t == "text":
        if not isinstance(a, list) or not a:
            err("%s: 텍스트 정답 목록 필요" % qid)
    elif t == "order":
        if not isinstance(a, list) or len(a) < 2 or len(set(a)) != len(a):
            err("%s: 순서 정답 오류" % qid)
    elif t == "match":
        if not isinstance(a, list) or len(a) < 2:
            err("%s: 짝 정답 2쌍 이상" % qid)
        else:
            left = [p[0] for p in a]
            right = [p[1] for p in a]
            if len(set(left)) != len(left):
                err("%s: 왼쪽 항목 중복" % qid)
            if len(set(right)) != len(right):
                warn("%s: 오른쪽 항목 중복(같은 값으로 이어도 정답 처리됨)" % qid)


def main():
    build = "--build" in sys.argv
    if build:
        n = build_codex()
        print("codex.json: %d 항목" % n)
    facs = load("facilities.json")
    topics = {}
    for f in facs:
        if f["id"] not in FAC:
            err("알 수 없는 시설 %s" % f["id"])
        for t in f["topics"]:
            if t["id"] in topics:
                err("주제 id 중복 %s" % t["id"])
            if t["band"] not in (1, 2, 3):
                err("%s: band 오류" % t["id"])
            topics[t["id"]] = dict(t, facility=f["id"])
    ids = set()
    per_topic = collections.defaultdict(list)
    total = 0
    for fac in FAC:
        doc = load("questions/%s.json" % fac)
        for q in doc["questions"]:
            total += 1
            if q["id"] in ids:
                err("문항 id 중복 %s" % q["id"])
            ids.add(q["id"])
            check_question(q, topics)
            if q.get("topic") in topics and topics[q["topic"]]["facility"] != fac:
                err("%s: 시설 파일 불일치" % q["id"])
            per_topic[q.get("topic")].append(q)
    for tid, t in topics.items():
        qs = per_topic.get(tid, [])
        is_gen = tid in GEN_TOPICS
        if t.get("generator") and not is_gen:
            err("%s: generator 표시지만 생성기가 없음" % tid)
        if is_gen and not t.get("generator"):
            err("%s: 생성기 주제인데 generator 표시 없음" % tid)
        if not is_gen and len(qs) < MIN_BANK:
            err("%s: 문항 %d개(최소 %d)" % (tid, len(qs), MIN_BANK))
        if not is_gen:
            ds = {q["difficulty"] for q in qs}
            if ds != {1, 2, 3} and len(qs) >= MIN_BANK:
                warn("%s: 난이도 분포 %s" % (tid, sorted(ds)))
            for d in (1, 2, 3):
                nd = len([q for q in qs if q["difficulty"] == d])
                if nd < MIN_PER_DIFF:
                    err("%s: 난이도 %d 문항 %d개(최소 %d)" % (tid, d, nd, MIN_PER_DIFF))
    codex = load("codex.json")
    cids = set()
    ctopics = set()
    for c in codex:
        if c["id"] in cids:
            err("도감 id 중복 %s" % c["id"])
        cids.add(c["id"])
        if c.get("topic"):
            if c["topic"] not in topics:
                err("도감 %s: 없는 주제" % c["id"])
            ctopics.add(c["topic"])
        check_text(c["id"] + ".body", c.get("body"), 140)
    for tid in topics:
        if tid not in ctopics:
            err("%s: 도감 항목 없음" % tid)
    items = {i["id"]: i for i in load("items.json")}
    npcs = {n["id"] for n in load("npcs.json")}
    for f in facs:
        if f.get("teacher") and f["teacher"] not in npcs:
            err("%s: 선생님 NPC %s 없음" % (f["id"], f["teacher"]))
    mgs = load("minigames.json")
    for mg in mgs:
        if mg["facility"] not in FAC:
            err("%s: 시설 오류" % mg["id"])
        p = mg["script"].replace("res://", "")
        if not os.path.exists(os.path.join(ROOT, p)):
            (err if "--strict" in sys.argv else warn)("%s: 스크립트 없음 %s" % (mg["id"], p))
    for a in load("achievements.json"):
        r = a.get("reward", {})
        if r.get("item") and r["item"] not in items:
            err("업적 %s: 보상 아이템 %s 없음" % (a["id"], r["item"]))
    ms = load("missions.json")
    for m in ms.get("main", []) + ms.get("daily_pool", []):
        r = m.get("reward", {})
        if r.get("item") and r["item"] not in items:
            err("미션 %s: 보상 아이템 %s 없음" % (m["id"], r["item"]))
    for it in items.values():
        if it.get("price", 0) < 0:
            err("아이템 %s: 음수 가격" % it["id"])
        if it.get("currency", "coin") != "coin":
            err("아이템 %s: 게임 코인 외 결제 금지" % it["id"])
    print("시설 %d · 주제 %d(생성기 %d) · 문항 %d · 도감 %d · 아이템 %d · 미니게임/활동 %d" % (
        len(facs), len(topics), len([t for t in topics if t in GEN_TOPICS]), total, len(codex), len(items), len(mgs)))
    for w in warnings:
        print("경고:", w)
    for e in errors:
        print("오류:", e)
    print("결과:", "FAIL (%d 오류)" % len(errors) if errors else "PASS", "· 경고 %d" % len(warnings))
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
