#!/usr/bin/env python3
"""MIND QUEST 콘텐츠 빌드·검증 도구.

1) tools/authoring/_codex/*.json 을 합쳐 content/codex.json 을 만든다(--build).
2) content/manifest.json 의 팩을 load_order대로 읽어 구조·참조 무결성·문항 품질 규칙을 검사한다.
   (GDScript ContentRegistry와 같은 규칙: id가 겹치면 덮어쓰지 않고 오류)
3) 아동 보호 규칙(CP-03 확률 보상, CP-05 스트릭, CP-08 외부 링크)과 스크립트 경로 제한을 검사한다.
4) 문항 id 기준선(tools/question_ids_baseline.json)과 비교해 id 삭제·주제 이동을 잡는다(R-08).
   --update-baseline 으로 기준선을 다시 쓴다(문항을 일부러 고친 뒤에만).
종료 코드 0 = 통과, 1 = 오류 있음. 경고는 통과를 막지 않는다.
"""
import json, os, re, sys, glob, collections, hashlib

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
C = os.environ.get("MQ_CONTENT_DIR") or os.path.join(ROOT, "content")
BASELINE = os.environ.get("MQ_BASELINE") or os.path.join(ROOT, "tools", "question_ids_baseline.json")
KINDS = ["facilities", "questions", "codex", "items", "achievements", "missions", "npcs", "minigames",
         "bonds", "requests", "upgrades", "town_props", "quests", "projects", "pets", "regions", "sources",
         "adv_worlds", "adv_stages", "adv_enemies", "build_blocks", "build_shop", "adv_islands", "towns"]
TOWN_THEMES = ("meadow", "snow", "desert", "cloud", "sea", "dino", "cave")
TOWN_TRAVEL = ("train", "balloon", "submarine", "timemachine", "tunnel")   # C1: 구름 마을은 열기구로, O1: 바닷속 마을은 잠수함으로, J1: 쥐라기 마을은 타임머신으로, U1: 땅속 마을은 지하터널 열차로 간다
# 한 마을(port)에서만 떠나는 탈것(잠수함·타임머신): towns.json port가 필요하다
PORT_TRAVEL = ("submarine", "timemachine", "balloon", "tunnel")  # 3.12.1: 열기구도 정류장 마을(마인드 타운)과만 오간다
SCRIPT_DIRS = ("res://scripts/ui/minigames/", "res://scripts/ui/activities/")
# CP-03: 무작위 보상(확률형) 금지. CP-05: 연속 접속·스트릭 보상 금지. 콘텐츠 키 이름으로 막는다.
PROB_KEYS = re.compile(r"(chance|probab|odds|drop_rate|droprate|random_reward|gacha|loot|lottery|weight_table)", re.I)
STREAK_KEYS = re.compile(r"(streak|login_bonus|consecutive|attendance)", re.I)
# ADV-08(CP-15, docs/adventure/07 §4): 참고한 게임·회사·캐릭터·세계 이름을 콘텐츠 글에 쓰지 않는다.
# 짧은 이름은 앞뒤에 한글이 붙지 않은 경우만 본다("필요시" 같은 낱말을 막지 않으려고).
OTHER_GAME_NAMES = re.compile(
    r"마리오|루이지|키노피오|커비|디디디|메타나이트|닌텐도|드림랜드|버섯 왕국|스타 ?얼라이즈|와들디|"
    r"(?<![가-힣])(요시|쿠파|굼바)(?![가-힣])|"
    r"\b(nintendo|mario|luigi|bowser|yoshi|goomba|kirby|dedede|waddle ?dee|meta ?knight|star allies|hal laboratory|dream ?land|mushroom kingdom)\b|"
    # 그래픽 개편(docs/visual/07): 참고한 블록 장난감·게임 세 가지와 회사 이름
    r"로블록스|마인크래프트|미니피겨|로벅스|(?<![가-힣])(모장|레고)|"
    r"\b(roblox|robux|minecraft|mojang|lego|minifig(ure)?s?)\b",
    re.I)
# VT-05(docs/visual/02 §6): 꾸미기 아이템 이름·설명에 성별 표시를 쓰지 않는다(부품은 누구나 고른다).
GENDER_WORDS = re.compile(r"남자용|여자용|남아용|여아용|남자 ?전용|여자 ?전용|소년용|소녀용")
WEAR_KINDS = {"hat", "outfit", "hair", "accessory", "shoes", "pattern"}
URL = re.compile(r"https?://|www\.|\.(com|net|kr|org|io)(/|\b)", re.I)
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
    for fac in [f["id"] for f in load("facilities.json")]:
        p = os.path.join(ROOT, "tools", "authoring", "_codex", fac + ".json")
        if os.path.exists(p):
            with open(p, encoding="utf-8") as f:
                out.extend(json.load(f))
    with open(os.path.join(C, "codex.json"), "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, indent=1)
        f.write("\n")
    return len(out)


PACK_REVIEW = {}   # 팩 id -> manifest review (E4: OD-09)
REVIEW_VALUES = {"drafted", "ai_reviewed", "reviewed"}   # ai_reviewed = AI 교사 2인 검수(2.0.0, OD-09 바꿈)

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
        band = topics.get(q["topic"], {}).get("band", 0)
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


def load_packs():
    """manifest의 load_order대로 팩을 읽어 종류별로 합친다. 반환: (data, pack_of)"""
    man = load("manifest.json")
    data = {k: [] for k in KINDS}
    data["missions"] = {"main": [], "daily_pool": []}
    seen = {}
    files_read = []
    loaded = []
    PACK_REVIEW.clear()
    defs = man.get("packs", {})
    optional = man.get("optional", [])
    for pid in optional:
        if pid not in man.get("load_order", []):
            err("manifest optional의 %s가 load_order에 없음" % pid)
    for pid in man.get("load_order", []):
        d = defs.get(pid)
        base = ""
        if d is None:
            base = "packs/%s/" % pid
            try:
                d = load(base + "manifest.json")
            except FileNotFoundError:
                if pid in optional:
                    warn("선택 팩 %s 없음: 건너뜀(검수 전 팩을 뺀 빌드용)" % pid)
                else:
                    err("팩 %s: manifest 없음" % pid)
                continue
        for req in d.get("requires", []):
            if req not in loaded:
                err("팩 %s: 먼저 읽어야 할 팩 %s 없음" % (pid, req))
        loaded.append(pid)
        PACK_REVIEW[pid] = d.get("review", "")
        for kind, rels in d.get("files", {}).items():
            if kind not in KINDS:
                err("팩 %s: 알 수 없는 종류 %s" % (pid, kind))
                continue
            for rel in rels:
                path = base + rel
                files_read.append(path)
                doc = load(path)
                def claim(k, e):
                    key = (k, e.get("id"))
                    if e.get("id") is None:
                        err("%s: id 없는 %s 항목" % (path, k))
                        return False
                    if key in seen:
                        err("%s id %s: 팩 %s가 이미 정의함(덮어쓰기 금지)" % (k, e["id"], seen[key]))
                        return False
                    seen[key] = pid
                    return True
                if kind == "missions":
                    for ln in ("main", "daily_pool"):
                        for m in doc.get(ln, []):
                            if claim("mission", m):
                                data["missions"][ln].append(m)
                elif kind == "questions":
                    for q in doc.get("questions", []):
                        if claim("question", q):
                            q["_file"] = path
                            data["questions"].append(q)
                else:
                    for e in doc:
                        if claim(kind, e):
                            if kind in ("facilities", "projects"):
                                e["_pack"] = pid
                            if kind == "facilities":
                                e["topics"] = [t for t in e.get("topics", []) if claim("topic", t)]
                            data[kind].append(e)
    return data, files_read


# ---------------------------------------------------------------- 살아있는 마을(E2) 검사
COND_SRC = os.path.join(ROOT, "scripts", "domain", "condition_eval.gd")
TD_MAX = 10
PROP_ROAD_CLEAR = 2.6   # 길 중심선에서(길 반폭 1.6 + 1.0)
PROP_SITE_CLEAR = 9.0   # 시설 중심에서(건물 + 발전 건물 자리)
PROP_MODELS = {"lamp", "bench", "flowerbed", "flower_cart", "fountain", "shop", "banners", "festival"}
REQ_KINDS = {"study": "study", "minigame": "minigame", "talk": "talk"}
ACH_KINDS = {"stat", "level", "codex", "items", "facility_stage", "stage_sum", "minigame_kinds", "stars3",
             "td_level", "max_hearts", "friends", "upgrades", "pet_stage"}
REWARD_KEYS = {"coins", "exp", "reward", "rewards", "price"}


def cond_vocab():
    """GDScript ConditionEval의 TYPES·IMPLEMENTED를 읽는다(같은 표를 두 번 쓰지 않으려고)."""
    src = open(COND_SRC, encoding="utf-8").read()
    types_block = re.search(r"const TYPES := \{(.*?)\n\}", src, re.S).group(1)
    types = {m.group(1): re.findall(r'"(\w+)"', m.group(2)) for m in re.finditer(r'"(\w+)":\s*\[(.*?)\]', types_block)}
    impl = re.findall(r'"(\w+)"', re.search(r"const IMPLEMENTED := \[(.*?)\]", src, re.S).group(1))
    return types, set(impl)


def check_cond(where, c, types, impl, depth=0):
    if depth > 6:
        err("%s: 조건이 너무 깊음" % where); return []
    if not isinstance(c, dict):
        err("%s: 조건은 객체여야 함" % where); return []
    t = c.get("type")
    if t not in types:
        err("%s: 모르는 조건 type %s" % (where, t)); return []
    if t not in impl:
        err("%s: 아직 판정을 만들지 않은 조건 %s(늘 거짓이 됨)" % (where, t))
    for k in types[t]:
        if k not in c:
            err("%s: %s 조건에 %s 없음" % (where, t, k))
    used = [c]
    if t in ("all", "any"):
        if not isinstance(c.get("of"), list) or not c.get("of"):
            err("%s: %s.of는 비어 있지 않은 배열" % (where, t))
        else:
            for i, sub in enumerate(c["of"]):
                used += check_cond("%s.of[%d]" % (where, i), sub, types, impl, depth + 1)
    if "min_ratio" in c and not (isinstance(c["min_ratio"], (int, float)) and 0 <= c["min_ratio"] <= 1):
        err("%s: min_ratio는 0~1" % where)
    return used


def check_town(data, topics, items):
    types, impl = cond_vocab()
    npcs = {n["id"]: n for n in data["npcs"]}
    mgs = {m["id"]: m for m in data["minigames"]}
    core = {f["id"] for f in data["facilities"] if f.get("core")}
    def npc_td(nid):
        return int(npcs.get(nid, {}).get("min_td", 1))
    for n in data["npcs"]:
        if "min_td" in n and not (isinstance(n["min_td"], int) and 1 <= n["min_td"] <= TD_MAX):
            err("NPC %s: min_td는 1~%d" % (n["id"], TD_MAX))
        for key in ("lines", "lines_restored"):
            for b, lines in n.get(key, {}).items():
                for i, l in enumerate(lines):
                    check_text("%s.%s.%s[%d]" % (n["id"], key, b, i), l, 80)
    bond_npcs = set()
    for b in data["bonds"]:
        if b.get("npc") not in npcs:
            err("친밀도 %s: 없는 NPC %s" % (b["id"], b.get("npc"))); continue
        if b["npc"] in bond_npcs:
            err("친밀도 %s: NPC %s 중복" % (b["id"], b["npc"]))
        bond_npcs.add(b["npc"])
        hl = b.get("heart_lines", {})
        if not hl:
            err("친밀도 %s: heart_lines 없음" % b["id"])
        for k, sets in hl.items():
            if k not in ("1", "2", "3", "4", "5"):
                err("친밀도 %s: 하트 키 %s(1~5)" % (b["id"], k))
            for band in ("1", "2", "3"):
                lines = sets.get(band, [])
                if not lines:
                    err("친밀도 %s: 하트 %s 학년군 %s 대사 없음" % (b["id"], k, band))
                for i, l in enumerate(lines):
                    check_text("%s.%s.%s[%d]" % (b["id"], k, band, i), l, 80)
    req_ids = set()
    per_kind = collections.Counter()
    for r in data["requests"]:
        rid = r["id"]
        req_ids.add(rid)
        if r.get("npc") not in npcs:
            err("부탁 %s: 없는 NPC %s" % (rid, r.get("npc"))); continue
        if r["npc"] not in bond_npcs:
            err("부탁 %s: 친밀도가 없는 NPC %s(부탁은 주민만)" % (rid, r["npc"]))
        kind = r.get("kind")
        if kind not in REQ_KINDS:
            err("부탁 %s: kind %s" % (rid, kind)); continue
        per_kind[kind] += 1
        for k in r:
            if k in REWARD_KEYS:
                err("부탁 %s: 보상은 코드(RewardRules.REQUEST_REWARDS)에 고정. 콘텐츠에 %s 금지(ADR-014)" % (rid, k))
        mt = r.get("min_td", 1)
        if not (isinstance(mt, int) and 1 <= mt <= TD_MAX):
            err("부탁 %s: min_td 1~%d" % (rid, TD_MAX))
        if mt < npc_td(r["npc"]):
            err("부탁 %s: 주민이 이사 오기 전(min_td %d < %d)" % (rid, mt, npc_td(r["npc"])))
        text = r.get("text", "")
        check_text(rid + ".text", text, 120)
        if kind == "study":
            if "{topic}" not in text:
                err("부탁 %s: 학습 부탁 글에 {topic} 없음" % rid)
            cbb = r.get("cond_by_band", {})
            for band in ("1", "2", "3"):
                c = cbb.get(band)
                if c is None:
                    err("부탁 %s: 학년군 %s 조건 없음" % (rid, band)); continue
                check_cond("%s.cond_by_band.%s" % (rid, band), c, types, impl)
                if c.get("type") != "study":
                    err("부탁 %s: 학습 부탁 조건은 study" % rid)
                t = topics.get(c.get("topic"))
                if t is None:
                    err("부탁 %s: 없는 주제 %s" % (rid, c.get("topic")))
                elif str(t["band"]) != band:
                    err("부탁 %s: 주제 %s는 학년군 %s가 아님" % (rid, c["topic"], band))
        else:
            if "cond_by_band" in r:
                err("부탁 %s: cond_by_band는 학습 부탁만" % rid)
            c = r.get("cond", {})
            check_cond(rid + ".cond", c, types, impl)
            if c.get("type") != REQ_KINDS[kind]:
                err("부탁 %s: %s 부탁의 조건 type은 %s" % (rid, kind, REQ_KINDS[kind]))
            if kind == "minigame":
                m = mgs.get(c.get("id"))
                if m is None:
                    err("부탁 %s: 없는 미니게임 %s" % (rid, c.get("id")))
                elif m.get("kind") != "minigame":
                    err("부탁 %s: 점수가 있는 미니게임만(%s는 %s)" % (rid, m["id"], m.get("kind")))
            if kind == "talk":
                to = c.get("npc")
                if to not in npcs:
                    err("부탁 %s: 받는 NPC %s 없음" % (rid, to))
                elif to == r["npc"]:
                    err("부탁 %s: 부탁한 주민에게 전달할 수 없음" % rid)
                elif npc_td(to) > mt:
                    err("부탁 %s: 받는 주민이 이사 오기 전" % rid)
    for k in REQ_KINDS:
        if per_kind[k] < 3 and data["requests"]:
            err("부탁 종류 %s가 %d개(하루 3개를 고르려면 종류마다 3개 이상)" % (k, per_kind[k]))
    ups = collections.defaultdict(list)
    for u in data["upgrades"]:
        if u.get("facility") not in core:
            err("시설 발전 %s: core 시설이 아님 %s" % (u["id"], u.get("facility"))); continue
        if u.get("stage") not in (4, 5):
            err("시설 발전 %s: stage는 4 또는 5" % u["id"])
        ups[u["facility"]].append(u.get("stage"))
        used = check_cond(u["id"] + ".cond", u.get("cond", {}), types, impl)
        if not any(x.get("type") == "facility_stage" and x.get("id") == u["facility"] and x.get("n") == 3 for x in used):
            err("시설 발전 %s: 완전 복구(facility_stage 3) 조건이 있어야 함(ADR-008)" % u["id"])
        for k in u:
            if k in REWARD_KEYS:
                err("시설 발전 %s: 코인으로 열 수 없음(ADR-014 큰 해금)" % u["id"])
        check_text(u["id"] + ".name", u.get("name"), 40)
    for fid, stages in ups.items():
        if sorted(stages) != [4, 5]:
            err("시설 발전 %s: 단계 4·5가 하나씩 있어야 함(지금 %s)" % (fid, sorted(stages)))
    for p in data["town_props"]:
        if p.get("model") not in PROP_MODELS:
            err("마을 소품 %s: 모르는 모델 %s" % (p["id"], p.get("model")))
        mt = p.get("min_td")
        if not (isinstance(mt, int) and 2 <= mt <= TD_MAX):
            err("마을 소품 %s: min_td 2~%d" % (p["id"], TD_MAX))
        pos = p.get("pos")
        if not (isinstance(pos, list) and len(pos) == 2 and all(isinstance(v, (int, float)) for v in pos)) \
                or (pos[0] ** 2 + pos[1] ** 2) ** 0.5 > 38:
            err("마을 소품 %s: pos는 울타리 안 [x, z]" % p["id"])
        elif p.get("solid"):
            # 부딪히는 소품은 길(광장 7m에서 시설까지, 폭 3.2m)과 시설 건물을 막지 않아야 한다.
            # 마을은 직선 이동이라(OD-05) 길 위에 놓이면 아이가 시설까지 못 갈 수 있다.
            x, z = float(pos[0]), float(pos[1])
            if (x * x + z * z) ** 0.5 < 9.0:
                err("마을 소품 %s: 부딪히는 소품은 광장(반지름 9m) 밖에" % p["id"])
            for f in data["facilities"]:
                if not f.get("core") or f.get("region", "town") != "town" or not isinstance(f.get("pos"), list) or len(f["pos"]) < 2:
                    continue
                fx, fz = float(f["pos"][0]), float(f["pos"][-1])
                ln = (fx * fx + fz * fz) ** 0.5
                if ln < 1e-6:
                    continue
                dx, dz = fx / ln, fz / ln
                t = max(7.0, min(ln, x * dx + z * dz))
                if ((x - dx * t) ** 2 + (z - dz * t) ** 2) ** 0.5 < PROP_ROAD_CLEAR:
                    err("마을 소품 %s: 부딪히는 소품이 %s 가는 길 위에 있음" % (p["id"], f["id"]))
                if ((x - fx) ** 2 + (z - fz) ** 2) ** 0.5 < PROP_SITE_CLEAR:
                    err("마을 소품 %s: 부딪히는 소품이 %s 건물에 너무 가까움" % (p["id"], f["id"]))
        if p.get("label"):
            check_text(p["id"] + ".label", p["label"], 20)
    for a in data["achievements"]:
        if a.get("kind", "stat") not in ACH_KINDS:
            err("업적 %s: 모르는 kind %s" % (a["id"], a.get("kind")))
        if a.get("kind") == "items":
            for k in a.get("item_kinds", []):
                if k not in {i.get("kind") for i in items.values()}:
                    err("업적 %s: 없는 아이템 종류 %s" % (a["id"], k))
    return len(data["bonds"]), len(data["requests"]), len(data["upgrades"]), len(data["town_props"])


# ---------------------------------------------------------------- 퀘스트 세계(E3) 검사
QUEST_SRC = os.path.join(ROOT, "scripts", "domain", "quest_rules.gd")
QUEST_KINDS = {"main", "facility", "resident", "adventure"}   # adventure: 모험 안내(A4)
QUEST_REGIONS = {"town", "adv_map"}   # E3 시점 지역 + 모험 지도(A4). 새 지역이 생기면 여기에 더한다.
QUEST_MAX_COINS = 150             # 퀘스트 하나의 코인 보상 상한(ADR-014: 학습이 가장 큰 수입원)
QUEST_MAX_STEPS = 20
SYSTEM_FLAGS = {"ch1_done", "adv_open", "snow_town_arrived", "snow_town_snowman", "snow_town_festival", "desert_town_arrived", "desert_town_bottle", "desert_town_waterway", "desert_town_festival", "cloud_town_arrived", "cloud_town_decor", "cloud_town_festival", "sea_town_arrived", "sea_town_decor", "sea_town_festival", "dino_town_arrived", "dino_town_decor", "dino_town_festival", "cave_town_arrived", "cave_town_decor", "cave_town_festival"}   # Quests가 1장 진행을 옮겨 적는 깃발(+ mission_done:<메인 미션 id>),
                                        # adv_open: 첫 모험 세계가 열리면 Adventure가 켠다(A4)
                                        # <마을>_arrived·_snowman·_festival: 다른 마을에서 TownTravel.mark가 켠다(S5)


def action_vocab():
    """GDScript QuestRules.ACTIONS를 읽는다."""
    src = open(QUEST_SRC, encoding="utf-8").read()
    block = re.search(r"const ACTIONS := \{(.*?)\n\}", src, re.S).group(1)
    return {m.group(1): re.findall(r'"(\w+)"', m.group(2)) for m in re.finditer(r'"(\w+)":\s*\[(.*?)\]', block)}


def resolve(step, band):
    c = dict(step.get("cond", {}))
    alt = step.get("band_alt", {}).get(str(band))
    if isinstance(alt, dict):
        c.update(alt)
    return c


def walk_cond(c):
    if not isinstance(c, dict):
        return
    yield c
    if c.get("type") in ("all", "any"):
        for sub in c.get("of", []) or []:
            yield from walk_cond(sub)


def check_quests(data, topics, items):
    types, impl = cond_vocab()
    acts = action_vocab()
    quests = data["quests"]
    qids = {q["id"] for q in quests}
    npcs = {n["id"]: n for n in data["npcs"]}
    bonds = {b["npc"] for b in data["bonds"]}
    mgs = {m["id"]: m for m in data["minigames"]}
    facs = {f["id"] for f in data["facilities"]}
    codex = {c["id"] for c in data["codex"]}
    mains = [m["id"] for m in data["missions"].get("main", [])]
    produced = set(SYSTEM_FLAGS) | {"mission_done:" + m for m in mains}
    pids = {p.get("id") for p in data.get("projects", [])}
    adv_stage_ids = {st.get("id") for st in data.get("adv_stages", [])}
    adv_world_ids = {w.get("id") for w in data.get("adv_worlds", [])}
    for q in quests + data.get("projects", []):
        for a in q.get("rewards", []) or []:
            if isinstance(a, dict) and a.get("type") == "set_flag":
                produced.add(a.get("name"))
    coin_total = {1: 0, 2: 0, 3: 0}

    def ref_check(where, c, band):
        t = c.get("type")
        if t in ("study", "stars"):
            tp = topics.get(c.get("topic"))
            if not tp:
                err("%s: 없는 주제 %s" % (where, c.get("topic")))
            elif tp["band"] != band:
                err("%s: 학년군 %d에 주제 %s(학년군 %d)가 걸림. band_alt로 그 학년군 주제를 주세요" % (where, band, tp["id"], tp["band"]))
        elif t == "talk":
            if c.get("npc") not in npcs:
                err("%s: 없는 NPC %s" % (where, c.get("npc")))
        elif t in ("minigame", "creation"):
            mid = c.get("id") if t == "minigame" else c.get("activity")
            m = mgs.get(mid)
            if not m:
                err("%s: 없는 놀이 %s" % (where, mid))
            else:
                if band not in m.get("bands", [1, 2, 3]):
                    err("%s: 학년군 %d에 없는 놀이 %s" % (where, band, mid))
                if (m.get("kind") == "creation") != (t == "creation"):
                    err("%s: %s는 %s 조건에 쓸 수 없음(kind %s)" % (where, mid, t, m.get("kind")))
        elif t == "visit":
            if c.get("region") not in QUEST_REGIONS:
                err("%s: 없는 지역 %s" % (where, c.get("region")))
            if c.get("spot") and c["spot"] not in facs:
                err("%s: 없는 장소 %s" % (where, c["spot"]))
        elif t == "facility_stage":
            if c.get("id") not in facs:
                err("%s: 없는 시설 %s" % (where, c.get("id")))
            elif not 1 <= c.get("n", 1) <= 3:
                err("%s: 시설 단계는 1~3" % where)
        elif t == "td_level":
            if not 1 <= c.get("n", 1) <= TD_MAX:
                err("%s: 마을 발전도 단계는 1~%d" % (where, TD_MAX))
        elif t == "has_item":
            if c.get("id") not in items:
                err("%s: 없는 아이템 %s" % (where, c.get("id")))
        elif t == "hearts":
            if c.get("npc") not in bonds:
                err("%s: 친밀도가 없는 NPC %s" % (where, c.get("npc")))
            elif not 1 <= c.get("n", 1) <= 5:
                err("%s: 하트는 1~5" % where)
        elif t == "flag":
            if c.get("name") not in produced:
                err("%s: 깃발 %s를 켜는 곳이 없음(막다른 퀘스트)" % (where, c.get("name")))
        elif t == "project_done":
            if c.get("id") not in pids:
                err("%s: 없는 프로젝트 %s" % (where, c.get("id")))
        elif t == "adv_stage":
            if c.get("id") not in adv_stage_ids:
                err("%s: 없는 모험 스테이지 %s" % (where, c.get("id")))
        elif t == "adv_boss":
            if c.get("world") not in adv_world_ids:
                err("%s: 없는 모험 세계 %s" % (where, c.get("world")))

    for q in quests:
        qid = q.get("id", "?")
        if not str(qid).startswith("q_"):
            err("퀘스트 %s: id는 q_로 시작" % qid)
        kind = q.get("kind")
        if kind not in QUEST_KINDS:
            err("퀘스트 %s: kind는 %s 중 하나" % (qid, sorted(QUEST_KINDS)))
        check_text(qid + ".title", q.get("title"), 20)
        check_text(qid + ".desc", q.get("desc"), 60)
        for key in ("intro", "outro"):
            for i, line in enumerate(q.get(key, []) or []):
                check_text("%s.%s[%d]" % (qid, key, i), line, 80)
        giver = q.get("giver")
        if giver not in npcs:
            err("퀘스트 %s: 퀘스트를 주는 NPC %s 없음" % (qid, giver))
        if kind == "main" and not isinstance(q.get("chapter"), int):
            err("퀘스트 %s: 이야기 퀘스트는 chapter(정수)가 필요" % qid)
        if kind == "resident" and giver not in bonds:
            err("퀘스트 %s: 주민 퀘스트는 친밀도가 있는 주민이 줘야 함" % qid)
        bands = q.get("band") or [1, 2, 3]
        if not set(bands) <= {1, 2, 3}:
            err("퀘스트 %s: band는 1~3" % qid)
            bands = [b for b in bands if b in (1, 2, 3)]
        req = q.get("requires", []) or []
        # 진행하려면 마을에 있어야 하는 주민(새 주민은 마을 발전도 단계가 되어야 이사 온다)
        req_td = max([c.get("n", 0) for r in req for c in walk_cond(r) if c.get("type") == "td_level"] + [0])
        req_hearts = {c.get("npc") for r in req for c in walk_cond(r) if c.get("type") == "hearts"}
        for i, r in enumerate(req):
            check_cond("%s.requires[%d]" % (qid, i), r, types, impl)
            for b in bands:
                for c in walk_cond(r):
                    ref_check("%s.requires[%d]" % (qid, i), c, b)
        steps = q.get("steps")
        if not isinstance(steps, list) or not steps:
            err("퀘스트 %s: 단계 없음" % qid)
            steps = []
        if len(steps) > QUEST_MAX_STEPS:
            err("퀘스트 %s: 단계는 %d개까지" % (qid, QUEST_MAX_STEPS))
        sids = set()
        for i, st in enumerate(steps):
            where = "%s.steps[%d]" % (qid, i)
            if st.get("id") in sids or not st.get("id"):
                err("%s: 단계 id 없음 또는 중복" % where)
            sids.add(st.get("id"))
            if "text" in st:
                check_text(where + ".text", st["text"], 50)
            alt = st.get("band_alt", {})
            if not isinstance(alt, dict) or not set(alt) <= {"1", "2", "3"}:
                err("%s: band_alt 키는 \"1\"~\"3\"" % where)
                alt = {}
            check_cond(where + ".cond", st.get("cond"), types, impl)
            for b in bands:
                rc = resolve(st, b)
                if str(b) in alt:
                    check_cond("%s.band_alt[%d]" % (where, b), rc, types, impl)
                for c in walk_cond(rc):
                    ref_check("%s(학년군 %d)" % (where, b), c, b)
                    if c.get("type") == "talk":
                        n = npcs.get(c.get("npc"), {})
                        if n.get("min_td", 1) > max(req_td, 1) and c.get("npc") not in req_hearts \
                                and c.get("npc") != giver:
                            err("%s: %s는 마을 발전도 %d단계에 이사 오는데 시작 조건이 그걸 보장하지 않음" % (where, c.get("npc"), n["min_td"]))
        rewards = q.get("rewards", [])
        coins = 0
        for i, a in enumerate(rewards if isinstance(rewards, list) else []):
            where = "%s.rewards[%d]" % (qid, i)
            t = a.get("type") if isinstance(a, dict) else None
            if t not in acts:
                err("%s: 모르는 행동 %s" % (where, t))
                continue
            for k in acts[t]:
                if k not in a:
                    err("%s: %s 행동에 %s 없음" % (where, t, k))
            if "amount" in a and not (isinstance(a["amount"], (int, float)) and a["amount"] >= 0):
                err("%s: amount는 0 이상" % where)
            if t == "give_coins":
                coins += a.get("amount", 0)
            if t == "give_item" and a.get("id") not in items:
                err("%s: 없는 아이템 %s" % (where, a.get("id")))
            if t == "add_heart" and a.get("npc") not in bonds:
                err("%s: 친밀도가 없는 NPC %s" % (where, a.get("npc")))
            if t == "start_quest" and a.get("id") not in qids:
                err("%s: 없는 퀘스트 %s" % (where, a.get("id")))
            if t == "unlock_codex" and a.get("id") not in codex:
                err("%s: 없는 도감 %s" % (where, a.get("id")))
            if t == "unlock_region" and a.get("id") not in QUEST_REGIONS:
                err("%s: 없는 지역 %s" % (where, a.get("id")))
            if t == "show_dialogue":
                lines = a.get("lines")
                if not isinstance(lines, list) or not lines:
                    err("%s: lines는 비어 있지 않은 배열" % where)
                for j, line in enumerate(lines or []):
                    check_text("%s.lines[%d]" % (where, j), line, 80)
        if coins > QUEST_MAX_COINS:
            err("퀘스트 %s: 코인 보상 %d(상한 %d, ADR-014)" % (qid, coins, QUEST_MAX_COINS))
        for b in bands:
            coin_total[b] += coins
    # 도달성: 시스템 깃발에서 시작해 시작할 수 있는 퀘스트를 늘려 간다. 끝까지 못 여는 퀘스트는 막다른 퀘스트.
    have = set(SYSTEM_FLAGS) | {"mission_done:" + m for m in mains}
    for p in data.get("projects", []):   # 프로젝트는 시설 단계로 시작하므로 그 깃발도 켜질 수 있다
        for a in p.get("rewards", []) or []:
            if isinstance(a, dict) and a.get("type") == "set_flag":
                have.add(a.get("name"))
    reach = set()
    changed = True
    while changed:
        changed = False
        for q in quests:
            if q["id"] in reach:
                continue
            flags = [c.get("name") for r in q.get("requires", []) or [] for c in walk_cond(r)
                     if c.get("type") == "flag" and c.get("value", True) is not False]
            started_by = any(a.get("type") == "start_quest" and a.get("id") == q["id"]
                             for p in quests if p["id"] in reach for a in p.get("rewards", []) if isinstance(a, dict))
            if all(f in have for f in flags) or started_by:
                reach.add(q["id"])
                for a in q.get("rewards", []):
                    if isinstance(a, dict) and a.get("type") == "set_flag":
                        have.add(a.get("name"))
                changed = True
    for q in quests:
        if q["id"] not in reach:
            err("퀘스트 %s: 시작할 길이 없음(깃발이 순환하거나 켜지지 않음)" % q["id"])
    kinds = collections.Counter(q.get("kind") for q in quests)
    return len(quests), kinds.get("main", 0), kinds.get("facility", 0), kinds.get("resident", 0), max(coin_total.values() or [0])


# ---------------------------------------------------------------- 통합 프로젝트(E4) 검사
PROJECT_PHASES = ["prepare", "research", "make", "present"]
PROJECT_BUILDINGS = {"b_garden", "b_newspaper", "b_festival"}   # town_world.gd가 그리는 결과물
SESSION_LENGTH = {1: 4, 2: 5, 3: 6}                              # learning.gd와 같은 값
SELF_KEYS = {"self", "self_rating", "rating", "score"}           # 자기 평가는 보상에 쓰지 않는다(OD-08)


def check_projects(data, topics, items):
    types, impl = cond_vocab()
    acts = action_vocab()
    projects = data["projects"]
    npcs = {n["id"]: n for n in data["npcs"]}
    facs = {f["id"] for f in data["facilities"]}
    codex = {c["id"]: c for c in data["codex"]}
    mgs = {m["id"] for m in data["minigames"]}
    act_ids = set()
    band_seen = collections.Counter()
    for pack in {p.get("_pack") for p in projects}:
        if PACK_REVIEW.get(pack) not in REVIEW_VALUES:
            err("팩 %s: review는 %s 중 하나(교사 검수 상태, OD-09)" % (pack, sorted(REVIEW_VALUES)))
    for p in projects:
        pid = p.get("id", "?")
        if not str(pid).startswith("p_"):
            err("프로젝트 %s: id는 p_로 시작" % pid)
        check_text(pid + ".title", p.get("title"), 20)
        check_text(pid + ".desc", p.get("desc"), 60)
        check_text(pid + ".result", p.get("result"), 20)
        for key in ("intro", "present_lines", "outro"):
            lines = p.get(key, []) or []
            if not lines:
                err("프로젝트 %s: %s 대사 없음" % (pid, key))
            for i, line in enumerate(lines):
                check_text("%s.%s[%d]" % (pid, key, i), line, 80)
        if p.get("giver") not in npcs:
            err("프로젝트 %s: 주는 NPC %s 없음" % (pid, p.get("giver")))
        bands = p.get("band") or []
        if not bands or not set(bands) <= {1, 2, 3}:
            err("프로젝트 %s: band는 1~3 중 하나 이상" % pid)
            bands = [b for b in bands if b in (1, 2, 3)]
        for b in bands:
            band_seen[b] += 1
        tps = p.get("topics") or []
        if len(tps) < 2:
            err("프로젝트 %s: 엮는 주제는 2개 이상" % pid)
        if len({topics.get(t, {}).get("facility") for t in tps}) != len(tps):
            err("프로젝트 %s: 주제는 서로 다른 배움터에서 골라야 함(융합)" % pid)
        for t in tps:
            tp = topics.get(t)
            if not tp:
                err("프로젝트 %s: 없는 주제 %s" % (pid, t))
            elif tp["band"] not in bands:
                err("프로젝트 %s: 주제 %s(학년군 %d)가 프로젝트 학년군 %s와 다름" % (pid, t, tp["band"], bands))
        for i, r in enumerate(p.get("requires", []) or []):
            check_cond("%s.requires[%d]" % (pid, i), r, types, impl)
            for c in walk_cond(r):
                if c.get("type") == "facility_stage" and c.get("id") not in facs:
                    err("%s.requires[%d]: 없는 시설 %s" % (pid, i, c.get("id")))
                if c.get("type") not in ("facility_stage", "td_level", "all", "project_done"):
                    err("%s.requires[%d]: 프로젝트 시작 조건은 시설 단계·마을 발전도·다른 프로젝트만" % (pid, i))
        steps = p.get("steps") or []
        phases = [s.get("phase") for s in steps]
        if phases != PROJECT_PHASES:
            err("프로젝트 %s: 단계는 준비·조사·만들기·발표 순서(지금 %s)" % (pid, phases))
            continue
        for i, st in enumerate(steps):
            where = "%s.steps[%d]" % (pid, i)
            check_text(where + ".text", st.get("text"), 50)
            check_cond(where + ".cond", st.get("cond"), types, impl)
            if "band_alt" in st:
                err("%s: 프로젝트는 band_alt를 쓰지 않음" % where)
        prep = steps[0]["cond"]
        if prep.get("type") != "talk" or prep.get("npc") not in npcs:
            err("프로젝트 %s: 준비 단계는 있는 주민과 talk" % pid)
        elif npcs[prep["npc"]].get("min_td", 1) > 1:
            err("프로젝트 %s: 준비 단계 주민 %s는 나중에 이사 옴" % (pid, prep["npc"]))
        rc = steps[1]["cond"]
        subs = rc.get("of", []) if rc.get("type") == "all" else []
        if rc.get("type") != "all" or any(s.get("type") != "study" for s in subs):
            err("프로젝트 %s: 조사 단계는 study 조건들의 all" % pid)
        if sorted(s.get("topic") for s in subs) != sorted(tps):
            err("프로젝트 %s: 조사 단계 주제가 엮는 주제와 다름" % pid)
        for s in subs:
            mc = s.get("min_correct", 1)
            for b in bands:
                if not (isinstance(mc, int) and 1 <= mc <= SESSION_LENGTH[b]):
                    err("프로젝트 %s: %s의 min_correct %s(학년군 %d 한 번 문항 %d개)" % (pid, s.get("topic"), mc, b, SESSION_LENGTH[b]))
        act = p.get("activity") or {}
        aid = act.get("id")
        if not str(aid).startswith("pa_"):
            err("프로젝트 %s: 만들기 활동 id는 pa_로 시작" % pid)
        if aid in act_ids or aid in mgs:
            err("프로젝트 %s: 만들기 활동 id %s가 겹침" % (pid, aid))
        act_ids.add(aid)
        check_text(pid + ".activity.name", act.get("name"), 20)
        check_text(pid + ".activity.desc", act.get("desc"), 60)
        mk = steps[2]["cond"]
        if mk.get("type") != "minigame" or mk.get("id") != aid:
            err("프로젝트 %s: 만들기 단계는 자기 활동(%s)의 minigame 조건" % (pid, aid))
        rounds = act.get("rounds") or []
        if not 3 <= len(rounds) <= 8:
            err("프로젝트 %s: 만들기 라운드는 3~8개" % pid)
        for i, r in enumerate(rounds):
            w = "%s.activity.rounds[%d]" % (pid, i)
            check_text(w + ".title", r.get("title"), 20)
            check_text(w + ".prompt", r.get("prompt"), 60)
            check_text(w + ".note", r.get("note"), 80)
            k = r.get("kind")
            if k == "order":
                cards = r.get("cards") or []
                if not 3 <= len(cards) <= 6 or len(set(cards)) != len(cards):
                    err("%s: 순서 카드 3~6장, 겹치지 않게" % w)
                for c in cards:
                    check_text(w + ".card", c, 32)   # 기사 짜임처럼 문장 카드도 있다
            elif k == "choose":
                opts = r.get("options") or []
                if not 2 <= len(opts) <= 4 or len(set(opts)) != len(opts):
                    err("%s: 보기 2~4개, 겹치지 않게" % w)
                a = r.get("answer")
                if not isinstance(a, int) or not 0 <= a < len(opts):
                    err("%s: answer가 보기 범위 밖" % w)
                for o in opts:
                    check_text(w + ".option", o, 20)
            else:
                err("%s: kind는 order 또는 choose" % w)
        pr = steps[3]
        if pr["cond"].get("type") != "flag" or pr["cond"].get("name") != "presented:" + pid:
            err("프로젝트 %s: 발표 단계는 flag presented:%s" % (pid, pid))
        if pr.get("npc") not in npcs:
            err("프로젝트 %s: 발표를 들을 주민 %s 없음" % (pid, pr.get("npc")))
        elif npcs[pr["npc"]].get("min_td", 1) > 1:
            err("프로젝트 %s: 발표 주민 %s는 나중에 이사 옴" % (pid, pr["npc"]))
        coins = 0
        has_codex = False
        for i, a in enumerate(p.get("rewards", []) or []):
            where = "%s.rewards[%d]" % (pid, i)
            if not isinstance(a, dict) or a.get("type") not in acts:
                err("%s: 모르는 행동 %s" % (where, a.get("type") if isinstance(a, dict) else a))
                continue
            t = a["type"]
            for k in acts[t]:
                if k not in a:
                    err("%s: %s 행동에 %s 없음" % (where, t, k))
            bad = SELF_KEYS & set(a.keys())
            if bad:
                err("%s: 보상에 자기 평가·점수 키 %s 금지(OD-08)" % (where, sorted(bad)))
            if t == "give_coins":
                coins += a.get("amount", 0)
            if t in ("start_quest", "show_dialogue", "unlock_region"):
                err("%s: 프로젝트 보상에 %s는 쓰지 않음" % (where, t))
            if t == "give_item" and a.get("id") not in items:
                err("%s: 없는 아이템 %s" % (where, a.get("id")))
            if t == "unlock_building" and a.get("id") not in PROJECT_BUILDINGS:
                err("%s: 마을에 그릴 수 없는 건물 %s" % (where, a.get("id")))
            if t == "unlock_codex":
                cx = codex.get(a.get("id"))
                if not cx:
                    err("%s: 없는 도감 %s" % (where, a.get("id")))
                elif cx.get("project") != pid or cx.get("facility") != "project":
                    err("%s: 도감 %s는 이 프로젝트의 기록 카드가 아님" % (where, a.get("id")))
                else:
                    has_codex = True
        if not has_codex:
            err("프로젝트 %s: 완성 보상에 '프로젝트 기록' 도감 카드가 없음" % pid)
        if coins > QUEST_MAX_COINS:
            err("프로젝트 %s: 코인 보상 %d(상한 %d, ADR-014)" % (pid, coins, QUEST_MAX_COINS))
    for c in data["codex"]:
        if c.get("facility") == "project" and c.get("project") not in {p.get("id") for p in projects}:
            err("도감 %s: 없는 프로젝트 %s" % (c["id"], c.get("project")))
    reviews = sorted({PACK_REVIEW.get(p.get("_pack"), "") for p in projects})
    return len(projects), "·".join("%d" % band_seen[b] for b in (1, 2, 3)), "/".join(reviews) or "-"


ITEM_KINDS = {"hat", "outfit", "hair", "pet", "decor", "furniture", "floor", "accessory", "shoes", "tool", "pattern", "snowman", "cloud_decor", "sea_decor", "dino_decor", "cave_decor"}
# S4 눈사람 소품. scripts/domain/snowman_rules.gd SLOTS·scripts/world/travel/snowman_kit.gd가 그릴 줄 아는 모델과 같다.
SNOWMAN_MODELS = {"hat_knit": "hat", "hat_bucket": "hat", "hat_flower": "hat", "scarf": "scarf", "buttons": "buttons"}
# C3 구름 마을 꾸미기 소품. scripts/domain/cloud_decor_rules.gd MODELS·scripts/world/travel/cloud_decor_kit.gd와 같다.
CLOUD_DECOR_MODELS = {"bench", "star_lamp", "balloons", "cotton_tree", "pinwheel", "moon_swing", "candy_cart", "mini_rainbow"}
# O3 바닷속 마을 꾸미기 소품. scripts/domain/cloud_decor_rules.gd SEA_MODELS·scripts/world/travel/sea_decor_kit.gd와 같다.
SEA_DECOR_MODELS = {"shell_chair", "starfish_lamp", "bubble_pillar", "coral_tree", "kelp", "treasure", "turtle_slide", "whale_fountain"}
# J3 쥐라기 마을 꾸미기 소품. scripts/domain/cloud_decor_rules.gd DINO_MODELS·scripts/world/travel/dino_decor_kit.gd와 같다.
DINO_DECOR_MODELS = {"fossil_bench", "egg_lamp", "fern_arch", "volcano_fountain", "footprint_path", "bone_swing", "amber_lantern", "dino_slide"}
# U3 땅속 마을 꾸미기 소품. scripts/domain/cloud_decor_rules.gd CAVE_MODELS·scripts/world/travel/cave_decor_kit.gd와 같다.
CAVE_DECOR_MODELS = {"crystal_bench", "mushroom_lamp", "root_arch", "gem_path", "glow_jar", "mine_cart", "spring_fountain", "mole_slide"}
HOME_KINDS = {"furniture", "floor", "decor"}
DISPLAY_KINDS = {"paint", "music", "flipbook"}
# scripts/world/home_kit.gd가 그릴 줄 아는 모델(E5). 새 모델을 더하면 여기에도 넣는다.
HOME_MODELS = {"floor", "wall", "fence", "bed", "desk", "chair", "bookshelf", "sofa", "table", "plant", "standlamp",
               "rug", "frame", "musicbox", "projector", "globe", "microscope", "robot"}


def check_studio(data, items):
    """창작 스튜디오(E5): 내 집에 놓는 물건의 규격과 배움 조건."""
    types, impl = cond_vocab()
    furn = floors = displays = locked = 0
    shown = set()
    for it in items.values():
        iid = it["id"]
        kind = it.get("kind")
        if kind not in ITEM_KINDS:
            err("아이템 %s: 모르는 종류 %s" % (iid, kind))
            continue
        if "desc" in it:
            check_text(iid + ".desc", it.get("desc"), 40)
        for i, r in enumerate(it.get("requires", [])):
            check_cond("%s.requires[%d]" % (iid, i), r, types, impl)
        if it.get("requires"):
            locked += 1
            if not it.get("desc"):
                err("아이템 %s: 배움 조건이 있으면 desc로 여는 방법을 알려야 함" % iid)
        if kind == "snowman":
            model = it.get("params", {}).get("model")
            if model not in SNOWMAN_MODELS:
                err("아이템 %s: 모르는 눈사람 소품 모델 %s" % (iid, model))
            if it.get("price", 0) <= 0:
                err("아이템 %s: 눈사람 소품은 코인 가격이 있어야 함" % iid)
        if kind == "cloud_decor":
            model = it.get("params", {}).get("model")
            if model not in CLOUD_DECOR_MODELS:
                err("아이템 %s: 모르는 구름 꾸미기 소품 모델 %s" % (iid, model))
            if it.get("price", 0) <= 0:
                err("아이템 %s: 구름 꾸미기 소품은 코인 가격이 있어야 함" % iid)
            if not iid.startswith("cd_"):
                err("아이템 %s: 구름 꾸미기 소품 id는 cd_로 시작" % iid)
        if kind == "sea_decor":
            model = it.get("params", {}).get("model")
            if model not in SEA_DECOR_MODELS:
                err("아이템 %s: 모르는 바닷속 꾸미기 소품 모델 %s" % (iid, model))
            if it.get("price", 0) <= 0:
                err("아이템 %s: 바닷속 꾸미기 소품은 코인 가격이 있어야 함" % iid)
            if not iid.startswith("sd_"):
                err("아이템 %s: 바닷속 꾸미기 소품 id는 sd_로 시작" % iid)
        if kind == "dino_decor":
            model = it.get("params", {}).get("model")
            if model not in DINO_DECOR_MODELS:
                err("아이템 %s: 모르는 쥐라기 꾸미기 소품 모델 %s" % (iid, model))
            if it.get("price", 0) <= 0:
                err("아이템 %s: 쥐라기 꾸미기 소품은 코인 가격이 있어야 함" % iid)
            if not iid.startswith("jd_"):
                err("아이템 %s: 쥐라기 꾸미기 소품 id는 jd_로 시작" % iid)
        if kind == "cave_decor":
            model = it.get("params", {}).get("model")
            if model not in CAVE_DECOR_MODELS:
                err("아이템 %s: 모르는 땅속 꾸미기 소품 모델 %s" % (iid, model))
            if it.get("price", 0) <= 0:
                err("아이템 %s: 땅속 꾸미기 소품은 코인 가격이 있어야 함" % iid)
            if not iid.startswith("ud_"):
                err("아이템 %s: 땅속 꾸미기 소품 id는 ud_로 시작" % iid)
        h = it.get("home")
        if kind not in HOME_KINDS:
            if h is not None:
                err("아이템 %s: %s에는 home을 쓰지 않음" % (iid, kind))
            continue
        if kind == "decor" and h is None:
            continue
        if not isinstance(h, dict):
            err("아이템 %s: home 규격 없음" % iid); continue
        size = h.get("size")
        if not (isinstance(size, list) and len(size) == 2 and all(isinstance(v, int) and 1 <= v <= 3 for v in size)):
            err("아이템 %s: home.size는 [가로, 세로] 1~3칸" % iid)
        if kind == "floor":
            floors += 1
            if size != [1, 1] or h.get("solid") or h.get("display"):
                err("아이템 %s: 바닥은 1×1, 지나갈 수 있고 전시하지 않음" % iid)
        else:
            furn += 1
        if "display" in h:
            if h["display"] not in DISPLAY_KINDS:
                err("아이템 %s: display는 %s 중 하나" % (iid, "·".join(sorted(DISPLAY_KINDS))))
            else:
                displays += 1
                shown.add(h["display"])
        if kind in ("furniture", "floor") and it.get("params", {}).get("model") not in HOME_MODELS:
            err("아이템 %s: 모르는 모델 %s" % (iid, it.get("params", {}).get("model")))
        if it.get("price", 0) <= 0 and kind in ("furniture", "floor"):
            err("아이템 %s: 가구·바닥은 정해진 코인 가격이 있어야 함" % iid)
    if furn and shown != DISPLAY_KINDS:
        err("전시 가구가 그림·노래·플립북을 모두 받아야 함(지금 %s)" % "·".join(sorted(shown)))
    return furn, floors, displays, locked


# 캐릭터 생활(E6). scripts/world/avatar_builder.gd가 그릴 줄 아는 모델. 새 모델을 더하면 여기에도 넣는다.
ACCESSORY_MODELS = {"glasses", "ribbon", "scarf", "backpack", "headphones", "badge",
                    "hairpin", "headband", "headscarf", "star_glasses", "bowtie"}   # 뒤 다섯은 그래픽 개편 V2
PATTERN_MODELS = {"stripes", "dots", "stars"}   # 옷 무늬(V2), scripts/domain/avatar_look.gd PATTERNS와 같다
SHOE_MODELS = {"sneaker", "boot", "rain", "star"}
TOOL_MODELS = {"magnifier", "map", "jar", "boots", "lantern", "gloves"}   # boots: 구름 장화(A4), lantern·gloves: 등불 랜턴·덩굴 장갑(A5)
PET_STAGE_COUNT = 3


def check_character(data, items):
    """캐릭터 생활(E6): 액세서리·신발 모델, 퀘스트로만 받는 도구, 펫 성장 단계."""
    acc = shoes = tools = 0
    given = set()
    for q in data["quests"]:
        for a in q.get("rewards", []):
            if a.get("type") == "give_item":
                given.add(a.get("id"))
    for w in data.get("adv_worlds", []):   # 모험 보스를 처음 이기면 주는 도구(A4)
        if w.get("reward_tool"):
            given.add(w["reward_tool"])
    for it in items.values():
        kind = it.get("kind")
        model = it.get("params", {}).get("model")
        if kind == "accessory":
            acc += 1
            if model not in ACCESSORY_MODELS:
                err("아이템 %s: 모르는 액세서리 모델 %s" % (it["id"], model))
        elif kind == "shoes":
            shoes += 1
            if model not in SHOE_MODELS:
                err("아이템 %s: 모르는 신발 모델 %s" % (it["id"], model))
        elif kind == "pattern":
            if model not in PATTERN_MODELS:
                err("아이템 %s: 모르는 옷 무늬 %s" % (it["id"], model))
        elif kind == "tool":
            tools += 1
            if model not in TOOL_MODELS:
                err("아이템 %s: 모르는 도구 모델 %s" % (it["id"], model))
            if it.get("price", 0) != 0:
                err("아이템 %s: 도구는 팔지 않음(가격 0)" % it["id"])
            if it["id"] not in given:
                err("아이템 %s: 도구를 주는 퀘스트·모험 세계가 없음" % it["id"])
            if not it.get("desc"):
                err("아이템 %s: 도구는 desc로 쓰임을 알려야 함" % it["id"])
        else:
            continue
        if kind != "tool" and it.get("price", 0) <= 0:
            err("아이템 %s: 액세서리·신발·무늬는 정해진 코인 가격이 있어야 함" % it["id"])
    pets = {}
    for p in data.get("pets", []):
        if p.get("id") in pets:
            err("펫 성장 %s: 같은 펫이 두 번" % p.get("id"))
        pets[p.get("id")] = p
        if p.get("id") not in items or items[p.get("id")].get("kind") != "pet":
            err("펫 성장 %s: 펫 아이템이 아님" % p.get("id"))
        st = p.get("stages", [])
        if [s.get("stage") for s in st] != list(range(PET_STAGE_COUNT)):
            err("펫 성장 %s: 단계는 0·1·2 순서" % p.get("id"))
            continue
        needs = [s.get("need") for s in st]
        if needs[0] != 0 or any(not isinstance(n, int) for n in needs) or any(b <= a for a, b in zip(needs, needs[1:])):
            err("펫 성장 %s: 필요 점수는 0에서 시작해 늘어나야 함 %s" % (p.get("id"), needs))
    for it in items.values():
        if it.get("kind") == "pet" and it["id"] not in pets:
            err("펫 %s: 성장 단계(pets) 없음" % it["id"])
    for a in data["achievements"]:
        if a.get("kind") == "pet_stage" and a.get("goal") not in range(1, PET_STAGE_COUNT):
            err("업적 %s: pet_stage 목표는 1~%d" % (a["id"], PET_STAGE_COUNT - 1))
    return acc, shoes, tools, len(pets)


# ---------------------------------------------------------------- 지식 세계(E7) 검사
REGION_MARKERS = (10, 20)   # 지역마다 탐험 표식 10~20개(T-E7-02)
REGION_HALF = 19.0          # 지역 땅 반 폭 20m 안쪽


def check_knowledge(data, topics):
    """지역 학습소(core 아닌 시설 + region)·지역·출처를 검사한다. 반환: (지역, 지역 주제, 지역 문항, 표식, 출처)"""
    types, impl = cond_vocab()
    srcs = {}
    for s in data["sources"]:
        srcs[s["id"]] = s
        for k in ("curriculum", "unit", "checked"):
            if not s.get(k):
                err("출처 %s: %s 없음" % (s["id"], k))
        if not s.get("refs") and not s.get("note"):
            err("출처 %s: 참고 자료도 메모도 없음" % s["id"])
    used_src = set()
    town_regions = {t.get("region") for t in data.get("towns", [])}   # S: 다른 마을 배움터는 탐험 학습소가 아님(check_towns)
    reg_facs = {f["id"]: f for f in data["facilities"] if f.get("region") and f.get("region") not in town_regions}
    reg_topics = set()
    for f in reg_facs.values():
        if f.get("core"):
            err("%s: 지역 학습소는 core가 아니어야 함(ADR-008, 마을 등급 불변)" % f["id"])
        if f.get("_pack") and PACK_REVIEW.get(f["_pack"]) not in REVIEW_VALUES:
            err("%s: 지역 학습소 팩에 교사 검수 상태(review) 필요" % f["id"])
        g = f.get("guide", {})
        if not g.get("name") or not all(str(b) in g.get("lines", {}) for b in (1, 2, 3)):
            err("%s: 안내 인물(guide) 이름·학년군 1·2·3 대사 필요" % f["id"])
        for t in f.get("topics", []):
            reg_topics.add(t["id"])
            if t.get("generator"):
                err("%s: 지역 주제는 생성기 없이 검수한 문항만" % t["id"])
            if t.get("source") not in srcs:
                err("%s: 출처 %s 없음" % (t["id"], t.get("source")))
            used_src.add(t.get("source"))
    nq = 0
    for q in data["questions"]:
        if q.get("topic") in reg_topics:
            nq += 1
            if q.get("source") not in srcs:
                err("%s: 문항 출처 %s 없음" % (q["id"], q.get("source")))
            used_src.add(q.get("source"))
    for sid in srcs:
        if sid not in used_src:
            warn("출처 %s: 쓰는 주제·문항 없음" % sid)
    regions = data["regions"]
    seen_fac = set()
    n_markers = 0
    for r in regions:
        rid = r["id"]
        if r.get("facility") not in reg_facs:
            err("지역 %s: 지역 학습소 %s 없음" % (rid, r.get("facility")))
        elif reg_facs[r["facility"]].get("region") != rid:
            err("지역 %s: 학습소 %s의 region이 다름" % (rid, r["facility"]))
        seen_fac.add(r.get("facility"))
        check_text(rid + ".name", r.get("name"), 20)
        check_text(rid + ".desc", r.get("desc"), 120)
        if r.get("theme") not in ("forest", "seashore"):
            err("지역 %s: 모르는 theme %s" % (rid, r.get("theme")))
        if "unlock" not in r:
            err("지역 %s: 해금 조건 없음" % rid)
        else:
            check_cond(rid + ".unlock", r["unlock"], types, impl)
        g = r.get("town_gate")
        if not (isinstance(g, list) and len(g) == 2):
            err("지역 %s: town_gate [x,z] 필요" % rid)
        elif not (20 <= (g[0] ** 2 + g[1] ** 2) ** 0.5 <= 30):
            err("지역 %s: 마을 입구는 중심에서 20~30m(나무 띠 안쪽)" % rid)
        ms = r.get("markers", [])
        n_markers += len(ms)
        if not (REGION_MARKERS[0] <= len(ms) <= REGION_MARKERS[1]):
            err("지역 %s: 표식 %d개(%d~%d)" % (rid, len(ms), *REGION_MARKERS))
        mids = set()
        pts = []
        for m in ms:
            if m["id"] in mids:
                err("지역 %s: 표식 id 중복 %s" % (rid, m["id"]))
            mids.add(m["id"])
            x, z = m["pos"]
            if abs(x) > REGION_HALF or abs(z) > REGION_HALF:
                err("표식 %s: 지역 밖 위치" % m["id"])
            if (x ** 2 + (z + 3) ** 2) ** 0.5 < 5.0:
                err("표식 %s: 학습소 오두막과 너무 가까움" % m["id"])
            if (x ** 2 + (z - 15) ** 2) ** 0.5 < 3.5:
                err("표식 %s: 마을로 가는 문과 너무 가까움" % m["id"])
            for (px, pz, pid) in pts:
                if ((x - px) ** 2 + (z - pz) ** 2) ** 0.5 < 2.5:
                    err("표식 %s·%s: 2.5m보다 가까움" % (m["id"], pid))
            pts.append((x, z, m["id"]))
            check_text(m["id"] + ".title", m.get("title"), 24)
            check_text(m["id"] + ".body", m.get("body"), 140)
    for fid in reg_facs:
        if fid not in seen_fac:
            err("%s: 이 학습소를 쓰는 지역 없음" % fid)
    return (len(regions), len(reg_topics), nq, n_markers, len(srcs))


# ---------------------------------------------------------------- 모험 모드(A4) 검사 ADV-01~09 (docs/adventure/05 §2)
GRID_SRC = os.path.join(ROOT, "scripts", "domain", "adventure", "stage_grid.gd")
BOSS_SRC = os.path.join(ROOT, "scripts", "domain", "adventure", "boss_rules.gd")
ADV_STAGE_KINDS = {"stage", "boss"}
ADV_ROLES = {"normal", "gate", "boss"}
ADV_LETTER_ROLE = {"E": "normal", "G": "gate"}
ADV_BOSS_TYPES = {"order", "match", "number"}   # BossRules.PREFERRED_TYPES와 같음
ADV_MAX_GAP = 2      # 꼭 지나야 하는 구멍 폭(칸). optional_gaps가 있으면 3까지
ADV_MAX_CLIMB = 2    # 한 번에 오르는 땅 높이(칸)
ADV_STAND = {"#", "=", "%", "<", ">", "|"}   # 설 수 있는 칸(A5: 구름·벨트·덩굴 포함). 이런 칸이 있는 열은 구멍이 아님
ADV_GROUND = {"#", "<", ">"}                 # 땅 높이를 재는 칸(바닥부터 이어진 땅·벨트)
ADV_LOOKS = {"normal": {"number", "dots", "leaf"}, "gate": {"number", "dots", "leaf"},
             "boss": {"mungesem", "eolkimi", "owl"}}   # AdvEnemy._add_pattern·AdvBoss.LOOKS와 같음


def grid_vocab():
    """StageGrid의 TILE_CHARS·MARK_CHARS·MAX_W·MAX_H를 읽는다(같은 표를 두 번 쓰지 않으려고)."""
    src = open(GRID_SRC, encoding="utf-8").read()
    tiles = re.findall(r'"(.)":', re.search(r"const TILE_CHARS := \{(.*?)\}", src).group(1))
    marks = dict(re.findall(r'"(.)":\s*"(\w+)"', re.search(r"const MARK_CHARS := \{(.*?)\}", src).group(1)))
    mw = int(re.search(r"const MAX_W := (\d+)", src).group(1))
    mh = int(re.search(r"const MAX_H := (\d+)", src).group(1))
    return set(tiles), marks, mw, mh


def boss_gauge():
    src = open(BOSS_SRC, encoding="utf-8").read()
    g = re.search(r"const GAUGE := \{(.*?)\}", src).group(1)
    return {k: int(v) for k, v in re.findall(r"(\d+):\s*(\d+)", g)}


def check_adventure(data, topics, items, per_topic):
    worlds, stages, enemies = data["adv_worlds"], data["adv_stages"], data["adv_enemies"]
    if not (worlds or stages or enemies):
        return 0, 0, 0
    types, impl = cond_vocab()
    tiles, marks, max_w, max_h = grid_vocab()
    gauge = boss_gauge()
    codex = {c["id"]: c for c in data["codex"]}
    en = {}
    for e in enemies:
        en[e["id"]] = e
        if e.get("role") not in ADV_ROLES:
            err("흐림이 %s: role은 %s 중 하나" % (e["id"], "·".join(sorted(ADV_ROLES))))
        check_text(e["id"] + ".name", e.get("name"), 12)
        check_text(e["id"] + ".desc", e.get("desc"), 80)
        look = e.get("look")
        if look is not None and look not in ADV_LOOKS.get(e.get("role"), set()):
            err("흐림이 %s: 모르는 모습 look %s (%s)" % (e["id"], look, e.get("role")))
        if e.get("role") == "boss":
            check_text(e["id"] + ".win_line", (e.get("boss") or {}).get("win_line", "뒤죽박죽"), 60)
            g = (e.get("boss") or {}).get("gauge", {})
            if {k: v for k, v in g.items()} != {str(k): v for k, v in gauge.items()}:
                err("흐림이 %s: 보스 게이지 %s가 BossRules.GAUGE %s와 다름" % (e["id"], g, gauge))
    wids = {w["id"] for w in worlds}
    by_world = collections.defaultdict(list)
    for st in stages:
        by_world[st.get("world")].append(st)
    orders = []
    for w in worlds:
        wid = w["id"]
        orders.append(w.get("order"))
        check_text(wid + ".title", w.get("title"), 12)
        check_text(wid + ".desc", w.get("desc"), 60)
        if w.get("facility") not in {f["id"] for f in data["facilities"]}:
            err("모험 세계 %s: 없는 시설 %s" % (wid, w.get("facility")))
        if "unlock" in w:
            for c in check_cond(wid + ".unlock", w["unlock"], types, impl):
                if c.get("type") == "facility_stage" and c.get("id") not in {f["id"] for f in data["facilities"]}:
                    err("모험 세계 %s: 열림 조건에 없는 시설 %s" % (wid, c.get("id")))
        else:
            err("모험 세계 %s: 열림 조건(unlock) 없음" % wid)
        tool = w.get("reward_tool")
        if tool and items.get(tool, {}).get("kind") != "tool":
            err("모험 세계 %s: 보상 도구 %s가 도구 아이템이 아님" % (wid, tool))
        if w.get("boss_codex") and codex.get(w["boss_codex"], {}).get("facility") != "adventure":
            err("모험 세계 %s: 보스 도감 %s가 없거나 모험 도감이 아님" % (wid, w.get("boss_codex")))
        for k in w:
            if k in REWARD_KEYS:
                err("모험 세계 %s: 보상 수치 %s는 콘텐츠에 두지 않음(AdventureRewards 상수, ADV-07)" % (wid, k))
        # ADV-09: 보스 스테이지 하나, order는 1부터 이어지고 보스가 마지막
        ws = sorted(by_world.get(wid, []), key=lambda x: x.get("order", 0))
        bosses = [x for x in ws if x.get("kind") == "boss"]
        if len(bosses) != 1:
            err("모험 세계 %s: 보스 스테이지가 %d개(1개여야 함, ADV-09)" % (wid, len(bosses)))
        elif bosses[0]["id"] != w.get("boss_stage"):
            err("모험 세계 %s: boss_stage %s가 보스 스테이지 %s와 다름" % (wid, w.get("boss_stage"), bosses[0]["id"]))
        if [x.get("order") for x in ws] != list(range(1, len(ws) + 1)):
            err("모험 세계 %s: 스테이지 order가 1부터 이어지지 않음 %s (ADV-09)" % (wid, [x.get("order") for x in ws]))
        if ws and ws[-1].get("kind") != "boss":
            err("모험 세계 %s: 보스 스테이지가 마지막이 아님 (ADV-09)" % wid)
    if sorted(orders) != list(range(1, len(orders) + 1)):
        err("모험 세계 order가 1부터 이어지지 않음 %s" % orders)
    sids = set()
    for st in stages:
        sid = st.get("id")
        where = "모험 스테이지 %s" % sid
        if sid in sids:
            err("%s: id 중복" % where)
        sids.add(sid)
        if st.get("world") not in wids:
            err("%s: 없는 세계 %s" % (where, st.get("world")))
        if st.get("kind") not in ADV_STAGE_KINDS:
            err("%s: kind는 stage·boss" % where)
        check_text(where + ".title", st.get("title"), 12)
        for k in st:
            if k in REWARD_KEYS:
                err("%s: 보상 수치 %s는 콘텐츠에 두지 않음(ADV-07)" % (where, k))
        rows = st.get("rows") or []
        # ADV-01
        if not rows or len({len(r) for r in rows}) != 1:
            err("%s: 줄 길이가 모두 같아야 함 (ADV-01)" % where)
            continue
        wdt, hgt = len(rows[0]), len(rows)
        if wdt > max_w or hgt > max_h:
            err("%s: 크기 %d×%d(최대 %d×%d, ADV-01)" % (where, wdt, hgt, max_w, max_h))
        # ADV-02
        found = collections.Counter()
        for r, line in enumerate(rows):
            for c, ch in enumerate(line):
                if ch not in tiles and ch not in marks:
                    err("%s: 모르는 지도 글자 '%s' (%d,%d) (ADV-02)" % (where, ch, c, r))
                elif ch in marks:
                    found[ch] += 1

        def tile(c, r):
            if 0 <= r < hgt and 0 <= c < wdt:
                ch = rows[r][c]
                return ch if ch in tiles else "."
            return "."

        def free_cell(key):
            cell = st.get(key)
            if not (isinstance(cell, list) and len(cell) == 2):
                err("%s: %s 자리 [열, 줄]가 없음 (ADV-02)" % (where, key))
                return
            c, r = cell
            if not (0 <= c < wdt and 0 <= r < hgt):
                err("%s: %s %s가 지도 밖 (ADV-02)" % (where, key, cell))
            elif tile(c, r) != "." or tile(c, r - 1) != ".":
                err("%s: %s %s 자리가 비어 있지 않음 (ADV-02)" % (where, key, cell))
            elif tile(c, r + 1) not in ("#", "=", "<", ">"):
                err("%s: %s %s 바로 아래가 땅이 아님 (ADV-02)" % (where, key, cell))

        free_cell("spawn")
        free_cell("boss" if st.get("kind") == "boss" else "goal")
        # ADV-03: 참조와 id
        emap = st.get("enemies", {})
        for letter, role in ADV_LETTER_ROLE.items():
            if found[letter] and letter not in emap:
                err("%s: 지도에 %s가 있는데 enemies에 종류가 없음 (ADV-03)" % (where, letter))
            if letter in emap:
                e = en.get(emap[letter])
                if not e:
                    err("%s: 없는 흐림이 종류 %s (ADV-03)" % (where, emap[letter]))
                elif e.get("role") != role:
                    err("%s: %s 자리 흐림이 %s의 role이 %s가 아님 (ADV-03)" % (where, letter, emap[letter], role))
        if st.get("kind") == "boss":
            be = en.get(st.get("boss_enemy"))
            if not be or be.get("role") != "boss":
                err("%s: boss_enemy %s가 보스 흐림이가 아님 (ADV-03)" % (where, st.get("boss_enemy")))
        cx = st.get("codex")
        if cx:
            if codex.get(cx, {}).get("facility") != "adventure":
                err("%s: 도감 %s가 없거나 모험 도감이 아님 (ADV-03)" % (where, cx))
            if found["C"] != 1:
                err("%s: 도감 카드 자리 C가 %d개(1개여야 함, ADV-03)" % (where, found["C"]))
            nt = st.get("codex_needs_tool")
            if nt and items.get(nt, {}).get("kind") != "tool":
                err("%s: codex_needs_tool %s가 도구가 아님 (ADV-03)" % (where, nt))
        elif found["C"]:
            err("%s: 도감 카드 자리 C가 있는데 codex가 없음 (ADV-03)" % where)
        mids = [m.get("id") for m in st.get("movers", [])] + [m.get("id") for m in st.get("scales", [])]
        if len(mids) != len(set(mids)):
            err("%s: 움직이는 발판·저울 id 중복 (ADV-03)" % where)
        # A5 저울: 두 접시 자리가 지도 안 빈칸, 폭 1~4, 내려가는 양 0~3칸
        for sc in st.get("scales", []):
            for k in ("a", "b"):
                cell = sc.get(k)
                if not (isinstance(cell, list) and len(cell) == 2 and 0 <= cell[0] < wdt and 0 <= cell[1] < hgt):
                    err("%s: 저울 %s 접시 %s 자리가 지도 밖 (ADV-03)" % (where, sc.get("id"), k))
                    continue
                for dc in range(int(sc.get("w", 2))):
                    if tile(cell[0] + dc, cell[1]) != ".":
                        err("%s: 저울 %s 접시 %s가 땅과 겹침 (ADV-03)" % (where, sc.get("id"), k))
                        break
            if not (1 <= int(sc.get("w", 2)) <= 4) or not (0 < float(sc.get("drop", 2)) <= 3):
                err("%s: 저울 %s 폭(1~4)·내려가는 양(0~3) 범위 밖 (ADV-03)" % (where, sc.get("id")))
        # ADV-04: 정적 근사(땅 줄 기준). 정확한 점프 검사는 Godot 테스트(Reachability)가 한다.
        # A5: 구름·벨트·얇은 발판·덩굴이 있는 열은 구멍이 아님. 바람 구멍 열은 오르막 검사를 새로 시작한다(바람이 올려 줌).
        ground = []
        standable = []
        lift = []
        for c in range(wdt):
            top = None
            r = hgt - 1
            while r >= 0 and tile(c, r) in ADV_GROUND:
                top = r
                r -= 1
            ground.append(-1 if top == 0 else top)   # 꼭대기까지 막힌 열은 벽(-1): 구멍도 오르막도 아님
            standable.append(any(tile(c, r) in ADV_STAND for r in range(hgt)))
            lift.append(any(tile(c, r) == "w" for r in range(hgt)))
        gap = 0
        max_gap = 3 if st.get("optional_gaps") else ADV_MAX_GAP
        for c in range(wdt):
            if ground[c] is None and not standable[c]:
                gap += 1
                if gap > max_gap:
                    err("%s: 꼭 지나야 하는 구멍이 %d칸 넘음 (열 %d, ADV-04)" % (where, max_gap, c))
                    break
            else:
                gap = 0
        prev = None
        for c in range(wdt):
            if lift[c]:
                prev = None
                continue
            if ground[c] is None or ground[c] < 0:
                continue
            if prev is not None and prev - ground[c] > ADV_MAX_CLIMB:
                err("%s: 땅이 한 번에 %d칸 높아짐 (열 %d, ADV-04)" % (where, prev - ground[c], c))
            prev = ground[c]
        # ADV-05: 학년군 1·2·3 주제
        tp = st.get("topics", {})
        if set(tp) != {"1", "2", "3"}:
            err("%s: topics에 학년군 1·2·3이 모두 있어야 함 (ADV-05)" % where)
        n_enemies = found["E"] + found["G"]
        for b, tids in tp.items():
            if not tids:
                err("%s: 학년군 %s 주제 없음 (ADV-05)" % (where, b))
            pool = boss_pool = 0
            inf = False
            for tid in tids:
                t = topics.get(tid)
                if not t:
                    err("%s: 없는 주제 %s (ADV-05)" % (where, tid))
                    continue
                if str(t["band"]) != str(b):
                    err("%s: 학년군 %s에 주제 %s(학년군 %d) (ADV-05)" % (where, b, tid, t["band"]))
                if tid in GEN_TOPICS:
                    inf = True
                qs = per_topic.get(tid, [])
                pool += len(qs)
                boss_pool += len([q for q in qs if q.get("difficulty", 1) >= 2 or q.get("type") in ADV_BOSS_TYPES])
            # ADV-06: 문제 수
            if not inf:
                if st.get("kind") == "boss":
                    need = gauge.get(int(b), 7) * 3
                    if boss_pool < need:
                        err("%s: 학년군 %s 보스 후보 문제 %d개(최소 %d, ADV-06)" % (where, b, boss_pool, need))
                elif pool < n_enemies * 2:
                    err("%s: 학년군 %s 문제 %d개(흐림이 %d × 2 이상, ADV-06)" % (where, b, pool, n_enemies))
    return len(worlds), len(stages), len(enemies)


def scan_safety(path, node, trail=""):
    """모든 콘텐츠 값을 훑어 확률·스트릭 키, URL, 스크립트 경로를 검사한다."""
    if isinstance(node, dict):
        for k, v in node.items():
            here = "%s.%s" % (trail, k) if trail else k
            if PROB_KEYS.search(k):
                err("%s %s: 확률형 보상 키 금지(CP-03)" % (path, here))
            if STREAK_KEYS.search(k):
                err("%s %s: 연속 접속·스트릭 키 금지(CP-05)" % (path, here))
            if k == "script" and isinstance(v, str) and not v.startswith(SCRIPT_DIRS):
                err("%s %s: script는 %s 아래만 허용" % (path, here, " · ".join(SCRIPT_DIRS)))
            scan_safety(path, v, here)
    elif isinstance(node, list):
        for i, v in enumerate(node):
            scan_safety(path, v, "%s[%d]" % (trail, i))
    elif isinstance(node, str):
        if URL.search(node):
            err("%s %s: 외부 링크 금지(CP-08) '%s'" % (path, trail, node[:40]))
        m = OTHER_GAME_NAMES.search(node)
        if m:
            err("%s %s: 다른 게임·회사·캐릭터 이름 '%s' 금지(ADV-08, CP-15)" % (path, trail, m.group(0)))


def q_sig(q):
    return {"topic": q.get("topic"), "prompt": hashlib.sha1(q.get("prompt", "").encode("utf-8")).hexdigest()[:10]}


def check_baseline(questions, update):
    cur = {q["id"]: q_sig(q) for q in questions}
    if update or not os.path.exists(BASELINE):
        with open(BASELINE, "w", encoding="utf-8") as f:
            json.dump(dict(sorted(cur.items())), f, ensure_ascii=False, indent=0)
            f.write("\n")
        print("문항 id 기준선: %d개 기록" % len(cur))
        return
    with open(BASELINE, encoding="utf-8") as f:
        base = json.load(f)
    for qid, sig in base.items():
        if qid not in cur:
            err("%s: 기준선에 있던 문항 id가 사라짐. 문항 id는 지우거나 재사용하지 않는다(R-08)" % qid)
        elif cur[qid]["topic"] != sig["topic"]:
            err("%s: 주제가 %s → %s로 바뀜. 새 id를 쓴다(R-08)" % (qid, sig["topic"], cur[qid]["topic"]))
        elif cur[qid]["prompt"] != sig["prompt"]:
            warn("%s: 문제 글이 바뀜. 뜻이 달라졌다면 새 id를 쓴다(R-08)" % qid)


BLOCK_BASELINE = os.environ.get("MQ_BLOCK_BASELINE") or os.path.join(ROOT, "tools", "build_block_numbers.json")
BLOCK_SHAPES = {"cube", "cross", "deco"}
CROSS_LOOKS = {"plant", "fire", "flower", "mushroom"}   # W3·W5 십자 모양(작은 장식)
DECO_LOOKS = {"pillar", "fence", "window", "lattice"}    # W5 모양 블록, scripts/domain/build/block_types.gd LOOKS와 같다
BLOCK_GROUPS = {"terrain", "basic", "nature", "color", "light", "shape", "furniture"}
BLOCK_UNLOCKS = {"start", "dig", "tree", "none", "explore", "shop", "boss"}
HEX = re.compile(r"^#[0-9a-fA-F]{6}$")


ISLAND_OPS = {"box", "clear"}


def _xyz(v):
    return isinstance(v, list) and len(v) == 3 and all(isinstance(n, int) for n in v)


def check_islands(data):
    """W4 3D 탐험 섬(adv_islands). 길이 이어지는지(도달 검사)는 GDScript 시험(test_island_reach)이 실제 땅으로 본다."""
    blocks = {b.get("id"): b for b in data.get("build_blocks", [])}
    stages = {s.get("id"): s for s in data.get("adv_stages", [])}
    worlds = {w.get("id"): w for w in data.get("adv_worlds", [])}
    enemies = {e.get("id"): e for e in data.get("adv_enemies", [])}
    colors = sorted(b for b, d in blocks.items() if d.get("group") == "color" and d.get("unlock") == "explore")
    explore_groups = sorted({d.get("group") for d in blocks.values() if d.get("unlock") == "explore"})
    boss_shapes = sorted(b for b, d in blocks.items() if d.get("unlock") == "boss")
    tools = {"tool_cloud_boots", "tool_lantern", "tool_vine_gloves"}   # scripts/autoload/adventure.gd BOOTS·LANTERN·GLOVES
    seen_ids = set()
    seen_groups = []
    seen_boss_blocks = []
    n_zones = 0
    for isl in data.get("adv_islands", []):
        iid = isl.get("id")
        if not re.match(r"^isl_[a-z0-9_]+$", str(iid)):
            err("섬 id 형식 오류: %s" % iid)
        check_text("island %s.title" % iid, isl.get("title"), 16)
        w = worlds.get(isl.get("world"))
        if w is None:
            err("섬 %s: 없는 세계 %s" % (iid, isl.get("world")))
            continue
        for o in isl.get("ops", []):
            if o.get("op") not in ISLAND_OPS or not _xyz(o.get("a")) or not _xyz(o.get("b")):
                err("섬 %s: 잘못된 op %s" % (iid, o))
                continue
            if o["op"] == "box":
                b = blocks.get(o.get("block"))
                if b is None:
                    err("섬 %s: 없는 블록 %s" % (iid, o.get("block")))
                elif b.get("unlock") == "none":
                    err("섬 %s: 놓을 수 없는 블록 %s" % (iid, o.get("block")))
            for v in (o["a"], o["b"]):
                if not (-2048 <= v[0] <= 2047 and -31 <= v[1] <= 120 and -2048 <= v[2] <= 2047):
                    err("섬 %s: 땅 밖 좌표 %s" % (iid, v))
        group = isl.get("block_group", "color")
        if group not in explore_groups:
            err("섬 %s: block_group %s는 탐험으로 여는 블록 묶음(%s)이어야 함" % (iid, group, "·".join(explore_groups)))
        elif group in seen_groups:
            err("섬 %s: block_group %s를 다른 섬도 씀" % (iid, group))
        seen_groups.append(group)
        group_blocks = sorted(b for b, d in blocks.items() if d.get("group") == group and d.get("unlock") == "explore")
        for tc in isl.get("tool_cells", []):
            if tc.get("tool") not in tools:
                err("섬 %s: tool_cells 도구 %s 모름" % (iid, tc.get("tool")))
            b = blocks.get(tc.get("block"))
            if b is None or not b.get("solid", True):
                err("섬 %s: tool_cells 블록 %s는 단단한 블록이어야 함" % (iid, tc.get("block")))
            if not tc.get("cells") or not all(_xyz(c) for c in tc.get("cells", [])):
                err("섬 %s: tool_cells 칸 목록 오류" % iid)
                continue
            zr = isl.get("z", [0, 31])
            xs = [z.get("x", [0, 0]) for z in isl.get("zones", [])]
            need = {stages.get(z.get("stage"), {}).get("codex_needs_tool") for z in isl.get("zones", [])}
            if need != {tc.get("tool")}:
                err("섬 %s: tool_cells 도구 %s는 구역 도감 카드 도구(%s)와 같아야 함" % (iid, tc.get("tool"), need))
            for c in tc["cells"]:
                if not (any(x[0] <= c[0] <= x[1] for x in xs) and zr[0] <= c[2] <= zr[1]):
                    err("섬 %s: tool_cells 칸 %s가 섬 밖" % (iid, c))
                # 도구가 없으면 그 칸을 비우므로 지도 상자와 겹치면 땅에 구멍이 난다
                for o in isl.get("ops", []):
                    if o.get("op") == "box" and _xyz(o.get("a")) and _xyz(o.get("b")) and all(
                            min(o["a"][k], o["b"][k]) <= c[k] <= max(o["a"][k], o["b"][k]) for k in range(3)):
                        err("섬 %s: tool_cells 칸 %s가 지도 상자와 겹침" % (iid, c))
                        break
        for bb in isl.get("boss_blocks", []):
            if bb not in boss_shapes:
                err("섬 %s: boss_blocks %s는 보스가 여는 모양 블록이어야 함" % (iid, bb))
            seen_boss_blocks.append(bb)
        yard = isl.get("boss_yard")
        if not isinstance(yard, dict):
            err("섬 %s: boss_yard 없음" % iid)
        else:
            for k in ("floor", "under", "rim"):
                b = blocks.get(yard.get(k))
                if b is None or not b.get("solid", True):
                    err("섬 %s: boss_yard.%s %s는 단단한 블록" % (iid, k, yard.get(k)))
            for d in yard.get("deco", []):
                if d not in blocks or blocks[d].get("liquid") or blocks[d].get("unlock") == "none":
                    err("섬 %s: boss_yard.deco %s는 있는 블록이고 물·놓을 수 없는 블록이 아니어야 함" % (iid, d))
            if "sky" in yard and not HEX.match(str(yard["sky"])):
                err("섬 %s: boss_yard.sky 형식" % iid)
        if "fog_color" in isl and not HEX.match(str(isl["fog_color"])):
            err("섬 %s: fog_color 형식" % iid)
        world_stages = sorted((s for s in stages.values() if s.get("world") == isl.get("world") and s.get("kind", "stage") == "stage"),
                              key=lambda s: s.get("order", 0))
        zones = isl.get("zones", [])
        if [z.get("stage") for z in zones] != [s.get("id") for s in world_stages]:
            err("섬 %s: 구역은 세계 %s의 스테이지와 같은 순서·같은 수여야 함" % (iid, isl.get("world")))
        prev_x = None
        for zi, z in enumerate(zones):
            n_zones += 1
            sid = z.get("stage")
            xr = z.get("x")
            if not (isinstance(xr, list) and len(xr) == 2 and xr[0] <= xr[1]):
                err("섬 %s 구역 %s: x 범위 오류" % (iid, sid))
                continue
            if prev_x is not None and xr[0] <= prev_x:
                err("섬 %s 구역 %s: 구역이 서쪽에서 동쪽 차례로 겹치지 않아야 함" % (iid, sid))
            prev_x = xr[1]
            def inside(v, what):
                if not _xyz(v):
                    err("섬 %s 구역 %s: %s 좌표 오류 %s" % (iid, sid, what, v))
                elif not xr[0] <= v[0] <= xr[1]:
                    err("섬 %s 구역 %s: %s가 구역 밖 %s" % (iid, sid, what, v))
            for k in ("start", "lantern"):
                inside(z.get(k), k)
            gates = 0
            for e in z.get("enemies", []):
                eid = e.get("id")
                if eid in seen_ids:
                    err("섬 %s: 흐림이 id 겹침 %s" % (iid, eid))
                seen_ids.add(eid)
                kind = enemies.get(e.get("kind"))
                if kind is None:
                    err("섬 %s: 없는 흐림이 종류 %s" % (iid, e.get("kind")))
                    continue
                if kind.get("role") == "gate":
                    gates += 1
                    inside(e.get("at"), "큰 흐림이")
                elif kind.get("role") == "normal":
                    inside(e.get("a"), "흐림이 길 시작")
                    inside(e.get("b"), "흐림이 길 끝")
                else:
                    err("섬 %s: 섬에 둘 수 없는 흐림이 %s" % (iid, e.get("kind")))
            if gates != 1:
                err("섬 %s 구역 %s: 큰 흐림이는 하나" % (iid, sid))
            if len(z.get("shards", [])) < 4:
                err("섬 %s 구역 %s: 빛 조각은 4개 이상" % (iid, sid))
            for v in z.get("shards", []):
                inside(v, "빛 조각")
            ch = z.get("chest")
            if ch:
                if ch.get("id") in seen_ids:
                    err("섬 %s: 상자 id 겹침 %s" % (iid, ch.get("id")))
                seen_ids.add(ch.get("id"))
                inside(ch.get("at"), "상자")
                if ch.get("block") not in group_blocks:
                    err("섬 %s: 상자 블록 %s는 탐험으로 여는 %s 묶음 블록이어야 함" % (iid, ch.get("block"), group))
            if stages.get(sid, {}).get("codex"):
                inside(z.get("codex_at"), "도감 카드")
            br = z.get("bridge")
            if zi < len(zones) - 1:
                if not (br and _xyz(br.get("a")) and _xyz(br.get("b")) and br.get("block") in blocks):
                    err("섬 %s 구역 %s: 다음 구역으로 가는 다리 없음" % (iid, sid))
        bd = isl.get("boss_door", {})
        if bd.get("stage") != w.get("boss_stage"):
            err("섬 %s: 보스 문은 세계의 보스 스테이지 %s" % (iid, w.get("boss_stage")))
        order = list(isl.get("piece_order", []))
        chest_blocks = [z["chest"]["block"] for z in zones if z.get("chest")]
        if sorted(order + chest_blocks) != group_blocks:
            err("섬 %s: 조각으로 여는 순서 + 상자 블록은 %s 묶음 블록 %d종을 한 번씩" % (iid, group, len(group_blocks)))
        for k, lo, hi in (("unlock_give", 1, 64), ("pieces_per_block", 1, 10), ("piece_coins", 0, 20)):
            v = isl.get(k)
            if not isinstance(v, int) or not lo <= v <= hi:
                err("섬 %s: %s는 %d~%d" % (iid, k, lo, hi))
    if data.get("adv_islands") and sorted(seen_groups) != explore_groups:
        err("섬 블록 묶음 %s: 탐험으로 여는 묶음(%s)마다 섬 하나" % ("·".join(sorted(seen_groups)), "·".join(explore_groups)))
    if data.get("adv_islands") and sorted(seen_boss_blocks) != boss_shapes:
        err("섬 boss_blocks: 보스가 여는 모양 블록 %d종을 한 번씩" % len(boss_shapes))
    n_explore = sum(1 for d in blocks.values() if d.get("unlock") == "explore")
    return len(data.get("adv_islands", [])), n_zones, n_explore, len(boss_shapes)


def check_build(data, update):
    """W2(ADR-020, docs/world3d/02 §5): 블록 종류. num은 땅 파일에 적히므로 고정 번호표와 맞아야 한다."""
    blocks = data.get("build_blocks", [])
    nums = {}
    ids = {b.get("id") for b in blocks}
    starter_total = 0
    for b in blocks:
        bid = b.get("id")
        n = b.get("num")
        if not isinstance(n, int) or not 1 <= n <= 255:
            err("블록 %s: num은 1~255 정수" % bid)
        elif n in nums:
            err("블록 %s: num %d을 %s도 씀" % (bid, n, nums[n]))
        else:
            nums[n] = bid
        if not re.match(r"^[a-z][a-z0-9_]{1,23}$", str(bid)):
            err("블록 id 형식 오류: %s" % bid)
        check_text("block %s.name" % bid, b.get("name"), 12)
        for k in ("color", "top_color"):
            if k in b and not HEX.match(str(b[k])):
                err("블록 %s: %s 형식(#rrggbb) 오류" % (bid, k))
        if "color" not in b:
            err("블록 %s: color 없음" % bid)
        if b.get("shape", "cube") not in BLOCK_SHAPES:
            err("블록 %s: 모르는 모양 %s" % (bid, b.get("shape")))
        if b.get("group") not in BLOCK_GROUPS:
            err("블록 %s: 모르는 묶음 %s" % (bid, b.get("group")))
        if b.get("unlock") not in BLOCK_UNLOCKS:
            err("블록 %s: 모르는 여는 길 %s" % (bid, b.get("unlock")))
        if b.get("liquid") and (b.get("solid") or not b.get("transparent")):
            err("블록 %s: 물은 단단하지 않고 비쳐야 함" % bid)
        if "look" in b and not ((b.get("shape") == "cross" and b["look"] in CROSS_LOOKS) or (b.get("shape") == "deco" and b["look"] in DECO_LOOKS)):
            err("블록 %s: look은 십자 모양(%s)·모양 블록(%s)에만" % (bid, "·".join(sorted(CROSS_LOOKS)), "·".join(sorted(DECO_LOOKS))))
        if b.get("shape") == "deco" and ("look" not in b or b.get("transparent") or b.get("liquid")):
            err("블록 %s: 모양 블록은 look이 있고 비치거나 물이 아니어야 함" % bid)
        if b.get("unlock") == "boss" and b.get("group") != "shape":
            err("블록 %s: 보스가 여는 블록은 모양 블록 묶음" % bid)
        if b.get("shape") == "cross" and b.get("solid"):
            err("블록 %s: 십자 모양은 단단하지 않아야 함" % bid)
        if not 0.0 <= float(b.get("glow", 0)) <= 1.0:
            err("블록 %s: glow는 0~1" % bid)
        if b.get("drops") not in ids:
            err("블록 %s: 떨어뜨리는 블록 %s 없음" % (bid, b.get("drops")))
        st = b.get("starter", 0)
        if not isinstance(st, int) or not 0 <= st <= 9999:
            err("블록 %s: starter는 0~9999" % bid)
        else:
            starter_total += st
        if st and not b.get("placeable", True):
            err("블록 %s: 놓을 수 없는 블록을 처음 가방에 넣음" % bid)
        g = b.get("grows")
        if g is not None:
            if b.get("shape") != "cross":
                err("블록 %s: 자라는 블록은 십자 모양" % bid)
            for k in ("trunk", "leaves"):
                if g.get(k) not in ids:
                    err("블록 %s: grows.%s %s 없음" % (bid, k, g.get(k)))
            if not 3 <= int(g.get("height", 0)) <= 8:
                err("블록 %s: grows.height는 3~8" % bid)
    portals = [b for b in blocks if b.get("portal")]
    if len(portals) > 1:
        err("순간이동 문 블록이 %d개(하나만)" % len(portals))
    byid = {b.get("id"): b for b in blocks}
    for s in data.get("build_shop", []):
        sid = s.get("id")
        if s.get("kind") not in ("blocks", "fly", "explored_colors"):
            err("블록 가게 %s: 모르는 종류 %s" % (sid, s.get("kind")))
        if not isinstance(s.get("price"), int) or not 1 <= s["price"] <= 200:
            err("블록 가게 %s: 값은 코인 1~200" % sid)
        if s.get("currency", "coin") != "coin":
            err("블록 가게 %s: 게임 코인 외 결제 금지" % sid)
        if s.get("kind") == "blocks":
            b = byid.get(s.get("block"))
            if b is None:
                err("블록 가게 %s: 없는 블록 %s" % (sid, s.get("block")))
            elif not b.get("placeable", True):
                err("블록 가게 %s: 놓을 수 없는 블록" % sid)
            if not isinstance(s.get("count"), int) or not 1 <= s["count"] <= 64:
                err("블록 가게 %s: 개수는 1~64" % sid)
        if s.get("kind") == "explored_colors" and (not isinstance(s.get("count"), int) or not 1 <= s["count"] <= 64):
            err("블록 가게 %s: 개수는 1~64" % sid)
        if s.get("kind") == "fly":
            if not isinstance(s.get("seconds"), int) or not 30 <= s["seconds"] <= 600:
                err("블록 가게 %s: 날기 시간은 30~600초" % sid)
            check_text("build_shop %s.name" % sid, s.get("name"), 12)
    for need in ("grass", "dirt", "stone", "bedrock"):
        if need not in ids:
            err("처음 땅 블록 %s 없음" % need)
    for b in blocks:
        if b.get("id") == "bedrock" and (b.get("breakable", True) or b.get("placeable", True)):
            err("단단한 바닥은 부술 수도 놓을 수도 없어야 함")
    # 고정 번호표: 한 번 적힌 id의 num은 바뀌거나 빠지면 안 된다(옛 땅 파일이 깨짐).
    base = {}
    if os.path.exists(BLOCK_BASELINE):
        base = json.load(open(BLOCK_BASELINE, encoding="utf-8")).get("numbers", {})
    cur = {b["id"]: b["num"] for b in blocks if "id" in b and isinstance(b.get("num"), int)}
    for bid, n in base.items():
        if bid not in cur:
            err("블록 %s(num %d)이 없어짐: 옛 땅 파일을 읽을 수 없게 됨" % (bid, n))
        elif cur[bid] != n:
            err("블록 %s num이 %d → %d로 바뀜: 바꾸면 안 됨" % (bid, n, cur[bid]))
    for bid, n in base.items():
        if bid not in cur and n in nums:
            err("빠진 블록 %s의 num %d을 %s가 다시 씀" % (bid, n, nums[n]))
    new = {k: v for k, v in cur.items() if k not in base}
    if new:
        if update or not base:
            merged = dict(base)
            merged.update(new)
            json.dump({"_doc": "블록 번호 고정표(ADR-020). 땅 파일에 num이 적히므로 한 번 적힌 줄은 바꾸거나 지우지 않는다. 새 블록은 validate_content.py --update-baseline으로 더한다.",
                       "numbers": dict(sorted(merged.items(), key=lambda kv: kv[1]))},
                      open(BLOCK_BASELINE, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
            print("블록 번호표에 %d종 더함" % len(new))
        else:
            warn("블록 번호표에 없는 새 블록 %s: --update-baseline으로 더할 것" % ", ".join(sorted(new)))
    return len(blocks), starter_total


def check_audio():
    """W1(ADR-021): 장면별 배경음악 7곡(S2 눈꽃 마을·S5 눈꽃 축제 포함)과 효과음 11개가 있는지, 곡 크기 합계 예산(3.15.0: 마을 곡이 늘어 15→18MB, ADR-021 보탬) 안인지."""
    base = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
    # 퀴즈·공부는 곡 없음, 처음·마을은 공개 곡(CC0)(Joon 2026-12-19). audio.gd MUSIC_FILES와 같아야 함
    music = ["title_jrpg_piano", "town_wintery_loop", "explore", "boss", "build", "snow", "snow_festival", "desert", "desert_festival", "cloud", "cloud_festival", "sea", "sea_festival", "dino", "dino_festival", "cave", "cave_festival"]
    sfx = ["click", "correct", "wrong", "levelup", "coin", "restore", "open", "close", "step", "achievement", "pop"]
    total = 0
    for m in music:
        f = os.path.join(base, "music", m + ".ogg")
        if not os.path.exists(f):
            err("배경음악 없음: music/%s.ogg" % m)
            continue
        size = os.path.getsize(f)
        total += size
        if size > 3 * 1024 * 1024:
            warn("배경음악 %s.ogg가 3MB를 넘음(%d)" % (m, size))
    if total > 18 * 1024 * 1024:
        err("배경음악 합계 %d바이트 > 18MB 예산" % total)
    for n in sfx:
        if not os.path.exists(os.path.join(base, n + ".wav")):
            err("효과음 없음: %s.wav" % n)
    return len(music), total


def check_towns(data):
    """마을 목록(S, ADR-026)을 검사한다. 반환: (마을 수, 기차로 가는 마을 수, 열기구로 가는 마을 수, 잠수함으로 가는 마을 수, 타임머신으로 가는 마을 수, 지하터널 열차로 가는 마을 수)"""
    towns = data.get("towns", [])
    if not towns:
        return (0, 0, 0, 0, 0, 0)
    seen_order = set()
    has_home = False
    for t in towns:
        tid = t["id"]
        check_text(tid + ".name", t.get("name"), 12)
        check_text(tid + ".desc", t.get("desc"), 60)
        if t.get("theme") not in TOWN_THEMES:
            err("마을 %s: 모르는 theme %s" % (tid, t.get("theme")))
        if not isinstance(t.get("region"), str) or not t["region"]:
            err("마을 %s: region 필요" % tid)
        o = t.get("order")
        if not isinstance(o, int) or o in seen_order:
            err("마을 %s: order는 겹치지 않는 정수" % tid)
        seen_order.add(o)
        u = t.get("unlock", {})
        if u.get("type") == "open":
            if t.get("region") == "town":
                has_home = True
        elif u.get("type") == "core_stage":
            if not (isinstance(u.get("n"), int) and 1 <= u["n"] <= 3):
                err("마을 %s: core_stage n은 1~3" % tid)
        elif u.get("type") == "town_stage":
            ids = {x["id"] for x in towns}
            if u.get("town") not in ids or u.get("town") == tid:
                err("마을 %s: town_stage town은 다른 마을 id" % tid)
            if not (isinstance(u.get("n"), int) and 1 <= u["n"] <= 3):
                err("마을 %s: town_stage n은 1~3" % tid)
        else:
            err("마을 %s: 해금 조건 type은 open·core_stage·town_stage" % tid)
        if t.get("travel", "train") not in TOWN_TRAVEL:
            err("마을 %s: travel은 train·balloon·submarine·timemachine·tunnel" % tid)
        if t.get("travel") in PORT_TRAVEL:
            ids = {x["id"] for x in towns}
            port = t.get("port")
            if port not in ids or port == tid or next((x for x in towns if x["id"] == port), {}).get("travel", "train") in PORT_TRAVEL:
                err("마을 %s: 잠수함·타임머신·열기구·지하터널 열차 마을은 port(탈것이 떠나는 다른 마을 id)가 필요" % tid)
        elif "port" in t:
            err("마을 %s: port는 잠수함·타임머신·열기구·지하터널 열차 마을에만 씀" % tid)
        g = t.get("grades")
        if g is not None and not (isinstance(g, list) and len(g) == 4 and all(isinstance(x, str) and 0 < len(x) <= 14 for x in g)):
            err("마을 %s: grades는 이름 네 개(14자 이하)" % tid)
    if not has_home:
        err("마을 목록: 처음 마을(region town, unlock open)이 없음")
    # 다른 마을의 배움터: core 아님(ADR-008), 그 마을 사람 중 선생님(people.facility)이 하나씩, 자리는 마을 안
    regions = {t.get("region"): t for t in towns}
    for f in data["facilities"]:
        r = f.get("region")
        if r not in regions or r == "town":
            continue
        if f.get("core"):
            err("%s: 다른 마을 배움터는 core가 아니어야 함(ADR-008)" % f["id"])
        if PACK_REVIEW.get(f.get("_pack")) not in REVIEW_VALUES:
            err("%s: 다른 마을 배움터 팩에 교사 검수 상태(review) 필요" % f["id"])
        pos = f.get("pos")
        if not (isinstance(pos, list) and len(pos) == 2 and (pos[0] ** 2 + pos[1] ** 2) ** 0.5 <= 22):
            err("%s: 자리 pos [x,z]는 마을 가운데에서 22m 안" % f["id"])
        teachers = [p for p in regions[r].get("people", []) if p.get("facility") == f["id"]]
        if len(teachers) != 1:
            err("%s: 이 배움터 선생님(people.facility)이 한 명이어야 함(지금 %d)" % (f["id"], len(teachers)))
    for t in towns:
        for p in t.get("people", []):
            check_text(p["id"] + ".name", p.get("name"), 12)
            for b in ("1", "2", "3"):
                for line in p.get("lines", {}).get(b, []):
                    check_text(p["id"] + ".line", line, 80)
            if not all(p.get("lines", {}).get(b) for b in ("1", "2", "3")):
                err("마을 사람 %s: 학년군 1·2·3 말 필요" % p["id"])
    away = [t for t in towns if t.get("region") != "town"]
    return (len(towns), len([t for t in away if t.get("travel", "train") == "train"]), len([t for t in away if t.get("travel") == "balloon"]),
            len([t for t in away if t.get("travel") == "submarine"]), len([t for t in away if t.get("travel") == "timemachine"]),
            len([t for t in away if t.get("travel") == "tunnel"]))


def main():
    build = "--build" in sys.argv
    if build:
        n = build_codex()
        print("codex.json: %d 항목" % n)
    data, files_read = load_packs()
    for rel in ["manifest.json"] + files_read:
        scan_safety(rel, load(rel))
    facs = data["facilities"]
    FAC = [f["id"] for f in facs]
    core = [f for f in facs if f.get("core")]
    for f in core:
        if f.get("_pack") != "core":
            err("%s: core 표시는 core 팩 시설에만(ADR-008)" % f["id"])
    if len(core) != 6:
        err("core 시설이 %d곳. 마을 등급 기준(0/3/7/12/18)은 core 6곳을 전제로 고정되어 있다(ADR-008)" % len(core))
    topics = {}
    for f in facs:
        for t in f["topics"]:
            if t["band"] not in (1, 2, 3):
                err("%s: band 오류" % t["id"])
            topics[t["id"]] = dict(t, facility=f["id"])
    ids = set()
    per_topic = collections.defaultdict(list)
    total = 0
    for q in data["questions"]:
        total += 1
        ids.add(q["id"])
        check_question(q, topics)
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
    codex = data["codex"]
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
    items = {i["id"]: i for i in data["items"]}
    for i in data["items"]:
        if i.get("kind") in WEAR_KINDS:
            for fld in ("name", "desc", "description"):
                m = GENDER_WORDS.search(str(i.get(fld, "")))
                if m:
                    err("아이템 %s %s: 성별 표시 '%s' 금지(VT-05)" % (i["id"], fld, m.group(0)))
    npcs = {n["id"] for n in data["npcs"]}
    for f in facs:
        if f.get("teacher") and f["teacher"] not in npcs:
            err("%s: 선생님 NPC %s 없음" % (f["id"], f["teacher"]))
    mgs = data["minigames"]
    for mg in mgs:
        if mg["facility"] not in FAC:
            err("%s: 시설 오류" % mg["id"])
        p = mg["script"].replace("res://", "")
        if not os.path.exists(os.path.join(ROOT, p)):
            (err if "--strict" in sys.argv else warn)("%s: 스크립트 없음 %s" % (mg["id"], p))
    for a in data["achievements"]:
        r = a.get("reward", {})
        if r.get("item") and r["item"] not in items:
            err("업적 %s: 보상 아이템 %s 없음" % (a["id"], r["item"]))
    ms = data["missions"]
    for m in ms.get("main", []) + ms.get("daily_pool", []):
        r = m.get("reward", {})
        if r.get("item") and r["item"] not in items:
            err("미션 %s: 보상 아이템 %s 없음" % (m["id"], r["item"]))
    for it in items.values():
        if it.get("price", 0) < 0:
            err("아이템 %s: 음수 가격" % it["id"])
        if it.get("currency", "coin") != "coin":
            err("아이템 %s: 게임 코인 외 결제 금지" % it["id"])
    town_counts = check_town(data, topics, items)
    quest_counts = check_quests(data, topics, items)
    project_counts = check_projects(data, topics, items)
    studio_counts = check_studio(data, items)
    character_counts = check_character(data, items)
    knowledge_counts = check_knowledge(data, topics)
    adventure_counts = check_adventure(data, topics, items, per_topic)
    audio_counts = check_audio()
    build_counts = check_build(data, "--update-baseline" in sys.argv)
    island_counts = check_islands(data)
    town_list_counts = check_towns(data)
    check_baseline(data["questions"], "--update-baseline" in sys.argv)
    print("팩 %d · 시설 %d(core %d) · 주제 %d(생성기 %d) · 문항 %d · 도감 %d · 아이템 %d · 미니게임/활동 %d" % (
        len(json.load(open(os.path.join(C, "manifest.json"), encoding="utf-8"))["load_order"]), len(facs), len(core), len(topics), len([t for t in topics if t in GEN_TOPICS]), total, len(codex), len(items), len(mgs)))
    print("살아있는 마을: 친밀도 %d · 부탁 %d · 시설 발전 %d · 마을 소품 %d" % town_counts)
    print("퀘스트 세계: 퀘스트 %d(이야기 %d · 배움터 %d · 주민 %d) · 학년군별 퀘스트 코인 합 최대 %d" % quest_counts)
    print("통합 프로젝트: 프로젝트 %d(학년군 1·2·3별 %s) · 교사 검수 %s" % project_counts)
    print("창작 스튜디오: 가구 %d · 바닥 %d · 전시 가구 %d · 배움 조건 %d" % studio_counts)
    print("캐릭터 생활: 액세서리 %d · 신발 %d · 도구 %d · 펫 성장 %d" % character_counts)
    print("지식 세계: 지역 %d · 지역 주제 %d · 지역 문항 %d · 탐험 표식 %d · 출처 %d" % knowledge_counts)
    print("모험 모드: 세계 %d · 스테이지 %d · 흐림이 종류 %d" % adventure_counts)
    print("배경음악: 장면 %d곡 · 합계 %.1fMB" % (audio_counts[0], audio_counts[1] / 1048576))
    print("블록 땅: 블록 종류 %d · 처음 가방 %d개 · 블록 가게 %d" % (build_counts + (len(data.get("build_shop", [])),)))
    print("3D 탐험 섬: 섬 %d · 구역 %d · 탐험 블록 %d · 보스 모양 블록 %d" % island_counts)
    print("마을 목록: 마을 %d · 기차로 가는 마을 %d · 열기구로 가는 마을 %d · 잠수함으로 가는 마을 %d · 타임머신으로 가는 마을 %d · 지하터널 열차로 가는 마을 %d" % town_list_counts)
    for w in warnings:
        print("경고:", w)
    for e in errors:
        print("오류:", e)
    print("결과:", "FAIL (%d 오류)" % len(errors) if errors else "PASS", "· 경고 %d" % len(warnings))
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
