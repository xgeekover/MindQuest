#!/usr/bin/env python3
"""E2 경제 시뮬레이션(T-E2-01, ADR-014).

하루 20분씩 30일 플레이한다고 가정하고, 학년군·실력별로 코인·마을 발전도(TD)·친밀도가 어떻게 쌓이는지 계산한다.
점수표는 GDScript 원본(scripts/domain/*.gd)에서 정규식으로 읽어 같은 표를 두 번 쓰지 않는다.
보상 함수(RewardRules)는 계산식이라 여기 옮겨 적었다. tests/unit/test_economy.gd가 fixture로 두 쪽이 같은지 확인한다.

    python3 tools/economy_sim.py            # 표 출력
    python3 tools/economy_sim.py --write    # docs/expansion/E2_ECONOMY.md 표 갱신 + tests/fixtures/economy_e2.json
"""
import json, os, re, statistics, sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
DOM = os.path.join(ROOT, "scripts", "domain")
DAYS = 30


def gd_const(fname, name):
    src = open(os.path.join(DOM, fname), encoding="utf-8").read()
    m = re.search(r"const %s := (\[.*?\]|\{.*?\}|\d+)\s*(?:#.*)?\n" % name, src, re.S)
    if not m:
        sys.exit("상수 %s를 %s에서 못 찾음" % (name, fname))
    txt = m.group(1)
    txt = re.sub(r"#.*", "", txt)
    txt = re.sub(r",\s*([\]}])", r"\1", txt)
    txt = re.sub(r"([{,]\s*)(\d+)\s*:", r'\1"\2":', txt)   # {1: 5} 같은 정수 키
    return json.loads(txt)


LEVEL_POINTS = gd_const("town_dev_rules.gd", "LEVEL_POINTS")
POINTS = gd_const("town_dev_rules.gd", "POINTS")
HEART_POINTS = gd_const("bond_rules.gd", "HEART_POINTS")
TALK_POINTS = gd_const("bond_rules.gd", "TALK_POINTS")
REQUEST_HEART = gd_const("bond_rules.gd", "REQUEST_POINTS")
REQUEST_REWARDS = gd_const("reward_rules.gd", "REQUEST_REWARDS")
STAGE_THRESHOLDS = gd_const("star_rules.gd", "STAGE_THRESHOLDS")
SESSION_LENGTH = {1: 4, 2: 5, 3: 6}  # Learning.SESSION_LENGTH
# 모험 모드(A4) 보상표: AdventureRewards 원본에서 읽는다.
ADV_REWARDS = {k: gd_const(os.path.join("adventure", "adventure_rewards.gd"), k) for k in (
    "STAGE_FIRST_EXP", "STAGE_FIRST_COINS", "STAGE_REPEAT_EXP", "STAGE_REPEAT_COINS",
    "BOSS_FIRST_EXP", "BOSS_FIRST_COINS", "BOSS_REPEAT_EXP", "BOSS_REPEAT_COINS")}
BOSS_GAUGE = gd_const(os.path.join("adventure", "boss_rules.gd"), "GAUGE")


# ---------- RewardRules 옮긴 식(테스트가 원본과 비교) ----------
def answer_coins(correct, hints=0):
    return (3 if hints else 5) if correct else 0


def session_bonus_coins(correct, total):
    return 10 + (10 if total > 0 and correct >= total else 0)


def minigame_coins(r):
    r = max(0.0, min(1.0, r))
    return 4 + int(round(16.0 * r))  # 파이썬 round는 짝수 반올림이라 .5 경계는 테스트에서 피한다


def level_for(points):
    lv = 1
    for i, need in enumerate(LEVEL_POINTS):
        if points >= need:
            lv = i + 1
    return lv


def hearts_for(pts):
    h = 0
    for i, need in enumerate(HEART_POINTS):
        if pts >= need:
            h = i
    return h


def stars_for(correct):
    # StarRules.stars_for를 단순화: 어려운 문제 조건은 정답이 쌓이면 채워진다고 본다(보수적으로 3별은 24개).
    return 3 if correct >= 24 else 2 if correct >= 12 else 1 if correct >= 5 else 0


def stage_for(star_sum):
    return sum(1 for t in STAGE_THRESHOLDS if star_sum >= t)


def load_world(band):
    fac = json.load(open(os.path.join(ROOT, "content", "facilities.json"), encoding="utf-8"))
    topics = []  # 시설을 번갈아 가며 도는 순서
    per = {f["id"]: [t["id"] for t in f["topics"] if t["band"] == band] for f in fac if f.get("core")}
    i = 0
    while any(per.values()):
        for fid in per:
            if per[fid]:
                topics.append((fid, per[fid].pop(0)))
        i += 1
    return [f["id"] for f in fac if f.get("core")], topics


# 하루 20분 기본 일과: 학습 세션 2번(학년군별 4~6문제), 미니게임 2번, 주민 말 걸기, 부탁 해결.
# adv_runs: 모험 모드(A4)에서 하루에 하는 판 수(가정). E2 표(위 활동)에는 쓰지 않고 모험 표에만 쓴다.
PROFILES = {
    "보통(정답 75%, 부탁 3개)": {"acc": 0.75, "sessions": 2, "minigames": 2, "requests": 3, "creations": 0.3, "adv_runs": 2},
    "천천히(정답 60%, 부탁 1개)": {"acc": 0.60, "sessions": 2, "minigames": 1, "requests": 1, "creations": 0.0, "adv_runs": 1},
    "열심히(정답 90%, 부탁 3개)": {"acc": 0.90, "sessions": 3, "minigames": 2, "requests": 3, "creations": 0.5, "adv_runs": 3},
}
RESIDENTS = [("npc_bori", 1), ("npc_daon", 1), ("npc_haram", 1), ("npc_saebom", 4)]


def simulate(band, prof):
    fids, order = load_world(band)
    n = SESSION_LENGTH[band]
    acc = prof["acc"]
    correct_per = round(n * acc)
    perfect = correct_per >= n
    topic_correct = {}
    stage = {f: 0 for f in fids}
    upgrades = set()
    heart_pts = {r: 0 for r, _ in RESIDENTS}
    td = 0
    coins_total = 0
    codex = 0
    req_kinds = ["study", "minigame", "talk"]
    days = []
    level_day = {}
    cursor = 0
    creation_acc = 0.0
    for day in range(1, DAYS + 1):
        coins = 0
        lv = level_for(td)
        present = [r for r, m in RESIDENTS if m <= lv]
        # 학습 세션: 3별이 될 때까지 한 주제를 하고 다음 주제(시설을 번갈아).
        for _ in range(prof["sessions"]):
            if cursor >= len(order):
                cursor = 0
            fid, tid = order[cursor]
            before = stars_for(topic_correct.get(tid, 0))
            topic_correct[tid] = topic_correct.get(tid, 0) + correct_per
            after = stars_for(topic_correct[tid])
            if after >= 3:
                cursor += 1
            if before == 0 and after >= 1:
                codex += 1
                td += POINTS["codex"]
            coins += correct_per * answer_coins(True) + session_bonus_coins(correct_per, n)
            td += POINTS["session"]
            ss = sum(stars_for(topic_correct.get(t, 0)) for f2, t in order if f2 == fid)
            new_stage = stage_for(ss)
            if new_stage > stage[fid]:
                td += POINTS["facility_step"] * (new_stage - stage[fid])
                stage[fid] = new_stage
        for _ in range(prof["minigames"]):
            coins += minigame_coins(acc)
            td += POINTS["minigame"]
        creation_acc += prof["creations"]
        while creation_acc >= 1.0:
            creation_acc -= 1.0
            coins += 10
            td += POINTS["creation"]
        # 말 걸기: 하루 한 번 주민마다 친밀도 1.
        for r in present:
            before = hearts_for(heart_pts[r])
            heart_pts[r] += TALK_POINTS
            td += POINTS["heart"] * (hearts_for(heart_pts[r]) - before)
        # 부탁: 하루 3개 중 프로필 수만큼 해결. 부탁한 주민은 돌아가며.
        for k in range(prof["requests"]):
            kind = req_kinds[k % 3]
            coins += REQUEST_REWARDS[kind]["coins"]
            td += POINTS["request"]
            r = present[(day + k) % len(present)]
            before = hearts_for(heart_pts[r])
            heart_pts[r] += REQUEST_HEART
            td += POINTS["heart"] * (hearts_for(heart_pts[r]) - before)
        # 시설 발전 4·5단계: 완전 복구 + TD 4/7(upgrades.json 조건과 같음).
        changed = True
        while changed:
            changed = False
            lv = level_for(td)
            for f in fids:
                for st, need in ((4, 4), (5, 7)):
                    if (f, st) not in upgrades and stage[f] >= 3 and lv >= need and (st == 4 or (f, 4) in upgrades):
                        upgrades.add((f, st))
                        td += POINTS["upgrade"]
                        changed = True
        coins_total += coins
        lv = level_for(td)
        for L in range(2, lv + 1):
            level_day.setdefault(L, day)
        days.append({"day": day, "coins": coins, "td": td, "level": lv})
    return {
        "coins_per_day": round(coins_total / DAYS, 1),
        "coins_30": coins_total,
        "td_30": td,
        "level_30": level_for(td),
        "level_day": level_day,
        "hearts": {r: hearts_for(p) for r, p in heart_pts.items()},
        "stages_full": sum(1 for s in stage.values() if s >= 3),
        "upgrades": len(upgrades),
        "codex": codex,
        "session_coins": correct_per * answer_coins(True) + session_bonus_coins(correct_per, n),
        "td_day1": days[0]["td"],
    }


def adventure_world():
    """첫 세계 콘텐츠에서 한 판의 흐림이 수, 한 번만 받는 업적·퀘스트 코인을 읽는다."""
    pack = os.path.join(ROOT, "content", "packs", "adventure")
    stages = json.load(open(os.path.join(pack, "stages.json"), encoding="utf-8"))
    achs = json.load(open(os.path.join(pack, "achievements.json"), encoding="utf-8"))
    quests = json.load(open(os.path.join(pack, "quests.json"), encoding="utf-8"))
    normal = [st for st in stages if st.get("kind", "stage") == "stage"]
    enemies = sum("".join(st["rows"]).count("E") + "".join(st["rows"]).count("G") for st in normal)
    return {"stages": len(normal), "bosses": len(stages) - len(normal), "enemies": enemies,
            "ach_coins": sum(a.get("coins", 20) for a in achs),
            "quest_coins": sum(r.get("amount", 0) for q in quests for r in q.get("rewards", [])
                               if r.get("type") == "give_coins")}


def simulate_adventure(band, prof, base):
    """모험 모드(A4)를 E2 하루 활동에 더했을 때(단순화, E2_ECONOMY.md 5절).
    - 첫 세계만 있다(스테이지 1 + 보스 1). 첫날 스테이지를 처음 깨고 보스와 친구가 된다고 본다.
    - 한 판에서 흐림이마다 문제 하나를 맞히거나 넘긴다(정답률 acc). 문제 코인은 학습과 같은 식.
    - 보스는 게이지 칸 수만큼 맞혀야 이긴다(틀린 답은 코인 0). 하루 판 수는 보스 1판 + 나머지 스테이지.
    - 문제 코인 외의 모험 코인은 처음 한 번만 들어온다(OD-A10 A). 다시 깨면 0.
    """
    w = adventure_world()
    acc = prof["acc"]
    once = (ADV_REWARDS["STAGE_FIRST_COINS"] * w["stages"] + ADV_REWARDS["BOSS_FIRST_COINS"] * w["bosses"]
            + w["ach_coins"] + w["quest_coins"])
    stage_run = round(w["enemies"] / max(1, w["stages"]) * acc) * answer_coins(True) + ADV_REWARDS["STAGE_REPEAT_COINS"]
    boss_run = BOSS_GAUGE[str(band)] * answer_coins(True) + ADV_REWARDS["BOSS_REPEAT_COINS"]
    runs = prof["adv_runs"]
    per_day = boss_run + (runs - 1) * stage_run if runs > 0 else 0
    total30 = once + per_day * DAYS
    return {"once": once, "stage_run": stage_run, "boss_run": boss_run, "per_day": per_day,
            "total_30": total30, "base_30": base["coins_30"],
            "rise_pct": round(100.0 * total30 / max(1, base["coins_30"]), 1),
            "session_coins": base["session_coins"]}


def adv_table(res):
    lines = ["| 학년군 | 플레이 | 모험 판/일 | 한 번만 받는 코인 | 스테이지 한 판 | 보스 한 판 | 모험 하루 코인 | 학습 세션 한 번 | 30일 모험 코인 | E2 30일 코인 대비 |",
             "|---|---|---|---|---|---|---|---|---|---|"]
    for key, r in res.items():
        band, name = key.split("|")
        lines.append("| %s~%s학년 | %s | %d | %d | %d | %d | %d | %d | %d | +%s%% |" % (
            int(band) * 2 - 1, int(band) * 2, name, PROFILES[name]["adv_runs"], r["once"], r["stage_run"], r["boss_run"],
            r["per_day"], r["session_coins"], r["total_30"], r["rise_pct"]))
    w = adventure_world()
    lines.append("")
    lines.append("모험 보상표(AdventureRewards): 스테이지 처음 %d코인·다시 %d코인, 보스 처음 %d코인·다시 %d코인. 첫 세계 업적 %d코인·퀘스트 %d코인. 스테이지 흐림이 %d마리." % (
        ADV_REWARDS["STAGE_FIRST_COINS"], ADV_REWARDS["STAGE_REPEAT_COINS"], ADV_REWARDS["BOSS_FIRST_COINS"],
        ADV_REWARDS["BOSS_REPEAT_COINS"], w["ach_coins"], w["quest_coins"], w["enemies"]))
    return "\n".join(lines)


def shop_prices():
    items = json.load(open(os.path.join(ROOT, "content", "items.json"), encoding="utf-8"))
    prices = [i["price"] for i in items if i.get("price", 0) > 0]
    return {"count": len(prices), "min": min(prices), "median": statistics.median(prices), "max": max(prices),
            "total": sum(prices)}


def run():
    out = {}
    for band in (1, 2, 3):
        for name, prof in PROFILES.items():
            out["%d|%s" % (band, name)] = simulate(band, prof)
    return out


def table(res, shop):
    lines = ["| 학년군 | 플레이 | 하루 코인 | 30일 코인 | 30일 TD | 30일 단계 | 2단계 | 4단계 | 7단계 | 10단계 | 완전 복구 시설 | 시설 발전 | 하트(보리·다온·하람·새봄) |",
             "|---|---|---|---|---|---|---|---|---|---|---|---|---|"]
    for key, r in res.items():
        band, name = key.split("|")
        ld = r["level_day"]
        day = lambda L: ("%d일" % ld[L]) if L in ld else "-"
        h = r["hearts"]
        lines.append("| %s~%s학년 | %s | %s | %s | %d | %d | %s | %s | %s | %s | %d/6 | %d/12 | %d·%d·%d·%d |" % (
            int(band) * 2 - 1, int(band) * 2, name, r["coins_per_day"], r["coins_30"], r["td_30"], r["level_30"],
            day(2), day(4), day(7), day(10), r["stages_full"], r["upgrades"],
            h["npc_bori"], h["npc_daon"], h["npc_haram"], h["npc_saebom"]))
    lines.append("")
    lines.append("상점(기존 1.1.0 상품 %d개): 최저 %d · 중간 %s · 최고 %d · 전부 사면 %d코인. E2는 새 상품을 더하지 않는다." % (
        shop["count"], shop["min"], shop["median"], shop["max"], shop["total"]))
    return "\n".join(lines)


def fixture(res):
    """GDScript 테스트가 원본 규칙과 비교할 값."""
    return {
        "points": POINTS, "level_points": LEVEL_POINTS, "heart_points": HEART_POINTS,
        "talk_points": TALK_POINTS, "request_heart": REQUEST_HEART, "request_rewards": REQUEST_REWARDS,
        "session_length": {str(k): v for k, v in SESSION_LENGTH.items()},
        "coin_samples": [
            {"fn": "answer_coins", "correct": True, "hints": 0, "out": answer_coins(True, 0)},
            {"fn": "answer_coins", "correct": True, "hints": 1, "out": answer_coins(True, 1)},
            {"fn": "session_bonus", "correct": 4, "total": 4, "out": session_bonus_coins(4, 4)},
            {"fn": "session_bonus", "correct": 3, "total": 5, "out": session_bonus_coins(3, 5)},
            {"fn": "minigame", "ratio": 0.0, "out": minigame_coins(0.0)},
            {"fn": "minigame", "ratio": 0.75, "out": minigame_coins(0.75)},
            {"fn": "minigame", "ratio": 1.0, "out": minigame_coins(1.0)},
        ],
        "summary": {k: {"level_30": v["level_30"], "td_30": v["td_30"], "coins_per_day": v["coins_per_day"]}
                    for k, v in res.items()},
        "adventure": {"rewards": ADV_REWARDS, "boss_gauge": BOSS_GAUGE,
                      "summary": {k: {"once": v["once"], "stage_run": v["stage_run"], "boss_run": v["boss_run"],
                                      "session_coins": v["session_coins"], "rise_pct": v["rise_pct"]}
                                  for k, v in adv_run(res).items()}},
    }


def adv_run(res):
    out = {}
    for key, base in res.items():
        band, name = key.split("|")
        out[key] = simulate_adventure(int(band), PROFILES[name], base)
    return out


def main():
    res = run()
    shop = shop_prices()
    t = table(res, shop)
    print(t)
    at = adv_table(adv_run(res))
    print()
    print(at)
    # 원칙 확인(ADR-014 3항): 부탁 보상은 학습 세션 한 번보다 작다.
    worst = min(r["session_coins"] for r in res.values())
    for kind, rw in REQUEST_REWARDS.items():
        if rw["coins"] >= worst:
            print("경고: 부탁 %s 보상 %d ≥ 가장 적은 세션 코인 %d" % (kind, rw["coins"], worst))
    if "--write" in sys.argv:
        fx = os.path.join(ROOT, "tests", "fixtures", "economy_e2.json")
        os.makedirs(os.path.dirname(fx), exist_ok=True)
        json.dump(fixture(res), open(fx, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
        doc = os.path.join(ROOT, "docs", "expansion", "E2_ECONOMY.md")
        if os.path.exists(doc):
            s = open(doc, encoding="utf-8").read()
            s = re.sub(r"<!-- SIM:BEGIN -->.*<!-- SIM:END -->", "<!-- SIM:BEGIN -->\n" + t + "\n<!-- SIM:END -->", s, flags=re.S)
            if "<!-- ADV:BEGIN -->" in s:
                s = re.sub(r"<!-- ADV:BEGIN -->.*<!-- ADV:END -->", "<!-- ADV:BEGIN -->\n" + at + "\n<!-- ADV:END -->", s, flags=re.S)
            open(doc, "w", encoding="utf-8").write(s)
        print("fixture·문서 표 갱신")


if __name__ == "__main__":
    main()
