#!/usr/bin/env python3
"""validate_content.py 자체 검사: 콘텐츠 사본에 규칙 위반을 하나씩 넣고 검증기가 잡는지 본다."""
import json, os, shutil, subprocess, sys, tempfile

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
VAL = os.path.join(ROOT, "tools", "validate_content.py")
BASE = os.path.join(ROOT, "tools", "question_ids_baseline.json")


def run(cdir, base):
    # 자식은 늘 UTF-8로 쓰고 부모도 늘 UTF-8로 읽는다(한국어 Windows의 cp949·PYTHONIOENCODING과 상관없이, 3.12.4)
    env = dict(os.environ, MQ_CONTENT_DIR=cdir, MQ_BASELINE=base, PYTHONIOENCODING="utf-8", PYTHONUTF8="1")
    r = subprocess.run([sys.executable, VAL], env=env, capture_output=True, encoding="utf-8", errors="replace")
    return r.returncode, r.stdout or ""


def case(name, mutate, expect):
    tmp = tempfile.mkdtemp(prefix="mqval_")
    cdir = os.path.join(tmp, "content")
    shutil.copytree(os.path.join(ROOT, "content"), cdir)
    base = os.path.join(tmp, "baseline.json")
    shutil.copy(BASE, base)
    mutate(cdir)
    code, out = run(cdir, base)
    shutil.rmtree(tmp)
    hit = expect in out
    print(("PASS" if (hit and code != 0) else "FAIL"), name)
    return hit and code != 0


def edit(cdir, rel, fn):
    p = os.path.join(cdir, rel)
    with open(p, encoding="utf-8") as f:
        d = json.load(f)
    fn(d)
    with open(p, "w", encoding="utf-8") as f:
        json.dump(d, f, ensure_ascii=False)


def add_pack(cdir, pid, files, manifest_extra=None):
    os.makedirs(os.path.join(cdir, "packs", pid), exist_ok=True)
    man = {"version": 1, "requires": ["core"], "files": {}}
    for kind, (rel, content) in files.items():
        with open(os.path.join(cdir, "packs", pid, rel), "w", encoding="utf-8") as f:
            json.dump(content, f, ensure_ascii=False)
        man["files"][kind] = [rel]
    with open(os.path.join(cdir, "packs", pid, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(man, f)
    edit(cdir, "manifest.json", lambda m: m["load_order"].append(pid))


def main():
    code, out = run(os.path.join(ROOT, "content"), BASE)
    ok = [code == 0]
    print(("PASS" if code == 0 else "FAIL"), "원본 콘텐츠 통과")
    ok.append(case("확률 보상 키(CP-03)", lambda c: edit(c, "items.json", lambda d: d[0].update({"drop_chance": 0.1})), "CP-03"))
    ok.append(case("스트릭 키(CP-05)", lambda c: edit(c, "missions.json", lambda d: d["daily_pool"][0].update({"login_streak": 7})), "CP-05"))
    ok.append(case("외부 링크(CP-08)", lambda c: edit(c, "items.json", lambda d: d[0].update({"desc": "자세한 건 www.example.com"})), "CP-08"))
    ok.append(case("스크립트 경로 제한", lambda c: edit(c, "minigames.json", lambda d: d[0].update({"script": "res://scripts/autoload/game.gd"})), "script는"))
    ok.append(case("문항 id 삭제(R-08)", lambda c: edit(c, "questions/science.json", lambda d: d["questions"].pop(0)), "R-08"))
    ok.append(case("가구 규격(E5)", lambda c: edit(c, "packs/studio/items.json", lambda d: d[6]["home"].update({"size": [4, 1]})), "home.size"))
    ok.append(case("전시 가구 종류(E5)", lambda c: edit(c, "packs/studio/items.json", lambda d: d[15]["home"].update({"display": "video"})), "display는"))
    ok.append(case("가구 확률 키(E5, CP-03)", lambda c: edit(c, "packs/studio/items.json", lambda d: d[7].update({"random_reward": True})), "CP-03"))
    ok.append(case("아이템 종류(E5)", lambda c: edit(c, "packs/studio/items.json", lambda d: d[7].update({"kind": "box"})), "모르는 종류"))
    ok.append(case("팩 간 id 충돌", lambda c: add_pack(c, "dup", {"items": ("items.json", [{"id": "hat_cap", "kind": "hat", "price": 1}])}), "덮어쓰기 금지"))
    ok.append(case("core 표시는 core 팩만", lambda c: add_pack(c, "frontier", {"facilities": ("facilities.json", [{"id": "frontier_lab", "core": True, "name": "숲", "topics": []}])}), "core 표시"))
    tl = "packs/town_life/"
    ok.append(case("부탁에 보상 금액 금지(ADR-014)", lambda c: edit(c, tl + "requests.json", lambda d: d[0].update({"coins": 50})), "ADR-014"))
    ok.append(case("부탁 미니게임 없음", lambda c: edit(c, tl + "requests.json", lambda d: [r["cond"].update({"id": "mg_nope"}) for r in d if r["kind"] == "minigame"][:1]), "없는 미니게임"))
    ok.append(case("전달 부탁 자기 자신", lambda c: edit(c, tl + "requests.json", lambda d: [r["cond"].update({"npc": r["npc"]}) for r in d if r["kind"] == "talk"][:1]), "부탁한 주민에게"))
    ok.append(case("시설 발전에 완전 복구 조건 필수", lambda c: edit(c, tl + "upgrades.json", lambda d: d[0].update({"cond": {"type": "td_level", "n": 4}})), "facility_stage 3"))
    # E3부터 어휘 전체가 판정되므로(visit 포함) "판정 전 조건" 대신 어휘 밖 조건을 넣어 본다.
    ok.append(case("어휘 밖 조건 금지", lambda c: edit(c, tl + "upgrades.json", lambda d: d[0]["cond"]["of"].append({"type": "script", "code": "x"})), "모르는 조건 type"))
    ok.append(case("마을 소품 모델", lambda c: edit(c, tl + "town_props.json", lambda d: d[0].update({"model": "rocket"})), "모르는 모델"))
    ok.append(case("부딪히는 소품이 길 위", lambda c: edit(c, tl + "town_props.json", lambda d: d[0].update({"pos": [10.0, -5.8], "solid": True})), "가는 길 위"))
    ok.append(case("친밀도 학년군 대사 누락", lambda c: edit(c, tl + "bonds.json", lambda d: d[0]["heart_lines"]["1"].pop("2")), "학년군 2 대사 없음"))
    qw = "packs/quest_world/quests.json"
    def q(d, qid):
        return [x for x in d if x["id"] == qid][0]
    ok.append(case("퀘스트 학년군 주제 불일치", lambda c: edit(c, qw, lambda d: q(d, "q_math_1")["steps"][0]["band_alt"].pop("3")), "학년군 3에 주제"))
    ok.append(case("퀘스트 깃발을 켜는 곳 없음", lambda c: edit(c, qw, lambda d: q(d, "q_math_2")["requires"].append({"type": "flag", "name": "nobody_sets_this"})), "켜는 곳이 없음"))
    ok.append(case("퀘스트 깃발 순환", lambda c: edit(c, qw, lambda d: q(d, "q_math_1")["requires"].append({"type": "flag", "name": "done_q_math_2"})), "시작할 길이 없음"))
    ok.append(case("퀘스트 모르는 행동", lambda c: edit(c, qw, lambda d: q(d, "q_math_1")["rewards"].append({"type": "run_script", "code": "x"})), "모르는 행동"))
    ok.append(case("퀘스트 확률 보상(CP-03)", lambda c: edit(c, qw, lambda d: q(d, "q_math_1")["rewards"][0].update({"drop_chance": 0.5})), "CP-03"))
    ok.append(case("퀘스트 코인 상한(ADR-014)", lambda c: edit(c, qw, lambda d: q(d, "q_math_1")["rewards"][0].update({"amount": 500})), "ADR-014"))
    ok.append(case("퀘스트 없는 퀘스트 시작", lambda c: edit(c, qw, lambda d: q(d, "q_ch2_1")["rewards"].append({"type": "start_quest", "id": "q_nope"})), "없는 퀘스트"))
    ok.append(case("퀘스트 없는 NPC", lambda c: edit(c, qw, lambda d: q(d, "q_math_1")["steps"][2]["cond"].update({"npc": "npc_ghost"})), "없는 NPC"))
    ok.append(case("퀘스트 이사 전 주민", lambda c: edit(c, qw, lambda d: q(d, "q_math_1")["steps"][2]["cond"].update({"npc": "npc_saebom"})), "이사 오는데"))
    ok.append(case("퀘스트 만들기 조건에 미니게임", lambda c: edit(c, qw, lambda d: q(d, "q_workshop_1")["steps"][1]["cond"].update({"activity": "mg_calc_rush"})), "쓸 수 없음"))
    ok.append(case("퀘스트 없는 장소", lambda c: edit(c, qw, lambda d: q(d, "q_museum_1")["steps"][0]["cond"].update({"spot": "castle"})), "없는 장소"))
    pj = "packs/projects/projects.json"
    def pp(d, pid):
        return [x for x in d if x["id"] == pid][0]
    ok.append(case("프로젝트 없는 주제", lambda c: edit(c, pj, lambda d: pp(d, "p_garden")["topics"].__setitem__(0, "s1_nope")), "없는 주제"))
    ok.append(case("프로젝트 학년군 다른 주제", lambda c: edit(c, pj, lambda d: pp(d, "p_garden")["topics"].__setitem__(0, "s2_lifecycle")), "프로젝트 학년군"))
    ok.append(case("프로젝트 단계 순서", lambda c: edit(c, pj, lambda d: pp(d, "p_garden")["steps"].reverse()), "준비·조사·만들기·발표"))
    ok.append(case("프로젝트 보상에 자기 평가(OD-08)", lambda c: edit(c, pj, lambda d: pp(d, "p_garden")["rewards"][0].update({"self_rating": 3})), "OD-08"))
    ok.append(case("프로젝트 확률 보상(CP-03)", lambda c: edit(c, pj, lambda d: pp(d, "p_garden")["rewards"][0].update({"drop_chance": 0.5})), "CP-03"))
    ok.append(case("프로젝트 검수 상태 누락(OD-09)", lambda c: edit(c, "packs/projects/manifest.json", lambda d: d.pop("review")), "OD-09"))
    ok.append(case("프로젝트 만들기 정답 범위", lambda c: edit(c, pj, lambda d: pp(d, "p_festival")["activity"]["rounds"][1].update({"answer": 9})), "answer가 보기 범위 밖"))
    ok.append(case("프로젝트 기록 카드 없음", lambda c: edit(c, pj, lambda d: pp(d, "p_garden")["rewards"].__setitem__(4, {"type": "give_exp", "amount": 1})), "프로젝트 기록"))
    kw = "packs/knowledge_world/"
    ok.append(case("지역 문항 출처 없음(E7)", lambda c: edit(c, kw + "questions/forest.json", lambda d: d["questions"][0].pop("source")), "문항 출처"))
    ok.append(case("지역 주제 출처 없음(E7)", lambda c: edit(c, kw + "facilities.json", lambda d: d[0]["topics"][0].update({"source": "src_nope"})), "출처 src_nope 없음"))
    ok.append(case("지역 학습소를 core로(E7)", lambda c: edit(c, kw + "facilities.json", lambda d: d[0].update({"core": True})), "지역 학습소는 core가 아니어야"))
    ok.append(case("지역 표식 수(E7)", lambda c: edit(c, kw + "regions.json", lambda d: d[0].__setitem__("markers", d[0]["markers"][:5])), "표식 5개"))
    ok.append(case("지역 표식 지역 밖(E7)", lambda c: edit(c, kw + "regions.json", lambda d: d[1]["markers"][0].update({"pos": [30, 0]})), "지역 밖 위치"))
    ok.append(case("지역 해금 조건 어휘(E7)", lambda c: edit(c, kw + "regions.json", lambda d: d[0].update({"unlock": {"type": "pay", "n": 3}})), "모르는 조건 type"))
    ok.append(case("지역 없는 학습소(E7)", lambda c: edit(c, kw + "regions.json", lambda d: d[0].update({"facility": "nope_lab"})), "지역 학습소 nope_lab 없음"))
    ok.append(case("지역 검수 상태 누락(E7, OD-09)", lambda c: edit(c, kw + "manifest.json", lambda d: d.pop("review")), "교사 검수 상태"))
    ok.append(case("출처 외부 링크(E7, CP-08)", lambda c: edit(c, kw + "sources.json", lambda d: d[1]["refs"].append("https://example.com/a")), "CP-08"))
    # A4: 모험 모드 규칙(ADV-01~09)
    av = "packs/adventure/"
    def stg(d, sid):
        return [x for x in d if x["id"] == sid][0]
    def rows_edit(sid, fn):
        return lambda c: edit(c, av + "stages.json", lambda d: stg(d, sid).update({"rows": fn(stg(d, sid)["rows"])}))
    ok.append(case("모험 줄 길이(ADV-01)", rows_edit("w1_s1", lambda r: r[:3] + [r[3] + "."] + r[4:]), "ADV-01"))
    ok.append(case("모험 모르는 글자(ADV-02)", rows_edit("w1_s1", lambda r: r[:2] + ["Z" + r[2][1:]] + r[3:]), "모르는 지도 글자"))
    ok.append(case("모험 출발 자리 공중(ADV-02)", lambda c: edit(c, av + "stages.json", lambda d: stg(d, "w1_s1").update({"spawn": [1, 3]})), "바로 아래가 땅이 아님"))
    ok.append(case("모험 문지기 자리에 보통 흐림이(ADV-03)", lambda c: edit(c, av + "stages.json", lambda d: stg(d, "w1_s1")["enemies"].update({"G": "hurimi"})), "role이 gate가 아님"))
    ok.append(case("모험 도감 카드 두 장(ADV-03)", rows_edit("w1_s1", lambda r: r[:2] + ["C" + r[2][1:]] + r[3:]), "C가 2개"))
    ok.append(case("모험 넓은 구멍(ADV-04)", rows_edit("w1_s1", lambda r: r[:10] + [x[:30] + "....." + x[35:] for x in r[10:]]), "구멍이"))
    ok.append(case("모험 주제 학년군 불일치(ADV-05)", lambda c: edit(c, av + "stages.json", lambda d: stg(d, "w1_s1")["topics"].update({"1": ["m3_ratio"]})), "ADV-05"))
    ok.append(case("모험 보상 수치 금지(ADV-07)", lambda c: edit(c, av + "stages.json", lambda d: stg(d, "w1_s1").update({"coins": 99})), "ADV-07"))
    ok.append(case("모험 다른 게임 이름(ADV-08)", lambda c: edit(c, av + "enemies.json", lambda d: d[0].update({"desc": "마리오처럼 뛰어요"})), "ADV-08"))
    ok.append(case("모험 보스 게이지(ADV-03)", lambda c: edit(c, av + "enemies.json", lambda d: [e["boss"]["gauge"].update({"1": 9}) for e in d if e.get("role") == "boss"]), "BossRules.GAUGE"))
    ok.append(case("모험 보스 스테이지 순서(ADV-09)", lambda c: edit(c, av + "stages.json", lambda d: stg(d, "w1_boss").update({"order": 0})), "ADV-09"))
    ok.append(case("모험 세계 보상 도구(A4)", lambda c: edit(c, av + "worlds.json", lambda d: d[0].update({"reward_tool": "hat_cap"})), "도구 아이템이 아님"))
    ok.append(case("모험 퀘스트 조건 스테이지(A4)", lambda c: edit(c, av + "quests.json", lambda d: d[0]["steps"][1]["cond"].update({"id": "w9_s9"})), "w9_s9"))
    # A5: 새 장치·모습·저울
    ok.append(case("모험 모르는 흐림이 모습(A5)", lambda c: edit(c, av + "enemies.json", lambda d: d[0].update({"look": "star"})), "모르는 모습"))
    ok.append(case("모험 저울 접시가 땅과 겹침(A5)", lambda c: edit(c, av + "stages.json", lambda d: stg(d, "w1_s3")["scales"][0].update({"a": [47, 10]})), "땅과 겹침"))
    ok.append(case("모험 구름 다리 없앰 → 넓은 구멍(A5)", rows_edit("w2_s1", lambda r: [x.replace("%", ".") for x in r]), "구멍이"))
    ok.append(case("모험 바람 구멍 없앰 → 높은 오르막(A5)", rows_edit("w3_s1", lambda r: [x.replace("w", ".") for x in r]), "높아짐"))
    ok.append(case("모험 도구 모델(A5)", lambda c: edit(c, av + "items.json", lambda d: [x["params"].update({"model": "torch"}) for x in d if x["id"] == "tool_lantern"]), "모르는 도구 모델"))
    bb = "packs/build/blocks.json"
    blk = lambda d, bid: [b for b in d if b["id"] == bid][0]
    ok.append(case("블록 번호 겹침(W2)", lambda c: edit(c, bb, lambda d: blk(d, "sand").update({"num": 6})), "num 6을"))
    ok.append(case("블록 번호 바꿈(W2 고정표)", lambda c: edit(c, bb, lambda d: blk(d, "glass").update({"num": 40})), "바꾸면 안 됨"))
    ok.append(case("블록 빠짐(W2 고정표)", lambda c: edit(c, bb, lambda d: d.remove(blk(d, "roof"))), "없어짐"))
    ok.append(case("블록 물인데 단단함(W2)", lambda c: edit(c, bb, lambda d: blk(d, "water").update({"solid": True})), "물은 단단하지"))
    ok.append(case("블록 색 형식(W2)", lambda c: edit(c, bb, lambda d: blk(d, "plank").update({"color": "red"})), "color 형식"))
    ok.append(case("블록 단단한 바닥 부수기(W2)", lambda c: edit(c, bb, lambda d: blk(d, "bedrock").update({"breakable": True})), "단단한 바닥은"))
    ok.append(case("블록 확률 키(W2, CP-03)", lambda c: edit(c, bb, lambda d: blk(d, "leaves").update({"drop_chance": 0.2})), "CP-03"))
    ok.append(case("블록 생김새 잘못(W3)", lambda c: edit(c, bb, lambda d: blk(d, "plank").update({"look": "fire"})), "look은"))
    bs = "packs/build/shop.json"
    sh = lambda d, sid: [x for x in d if x["id"] == sid][0]
    ok.append(case("블록 가게 현금 결제(W3)", lambda c: edit(c, bs, lambda d: sh(d, "shop_plank").update({"currency": "won"})), "게임 코인 외"))
    ok.append(case("블록 가게 값 범위(W3)", lambda c: edit(c, bs, lambda d: sh(d, "shop_glass").update({"price": 0})), "코인 1~200"))
    ok.append(case("블록 가게 없는 블록(W3)", lambda c: edit(c, bs, lambda d: sh(d, "shop_brick").update({"block": "gold"})), "없는 블록"))
    ok.append(case("블록 가게 날기 시간(W3)", lambda c: edit(c, bs, lambda d: sh(d, "shop_fly").update({"seconds": 3600})), "날기 시간"))
    ia = "packs/adventure/islands.json"
    z0 = lambda d: d[0]["zones"][0]
    ok.append(case("섬 큰 흐림이 둘(W4)", lambda c: edit(c, ia, lambda d: z0(d)["enemies"][0].update({"kind": [e for e in z0(d)["enemies"] if e.get("at")][0]["kind"], "at": z0(d)["enemies"][0]["a"]})), "큰 흐림이는 하나"))
    ok.append(case("섬 빛 조각 모자람(W4)", lambda c: edit(c, ia, lambda d: z0(d).update({"shards": z0(d)["shards"][:3]})), "빛 조각은 4개"))
    ok.append(case("섬 다리 없음(W4)", lambda c: edit(c, ia, lambda d: z0(d).pop("bridge")), "다리 없음"))
    ok.append(case("섬 구역 밖 조각(W4)", lambda c: edit(c, ia, lambda d: z0(d)["shards"][0].__setitem__(0, 40)), "구역 밖"))
    ok.append(case("섬 상자에 기본 블록(W4)", lambda c: edit(c, ia, lambda d: z0(d)["chest"].update({"block": "plank"})), "탐험으로 여는"))
    ok.append(case("섬 색 순서 빠짐(W4)", lambda c: edit(c, ia, lambda d: d[0]["piece_order"].pop()), "한 번씩"))
    ok.append(case("섬 보스 문 스테이지(W4)", lambda c: edit(c, ia, lambda d: d[0]["boss_door"].update({"stage": "w1_s1"})), "보스 문은"))
    i2 = lambda d: [x for x in d if x["id"] == "isl_w2"][0]
    ok.append(case("섬 도구 발판이 땅과 겹침(W5)", lambda c: edit(c, ia, lambda d: i2(d)["tool_cells"][0]["cells"].append([5, 1, 5])), "지도 상자와 겹침"))
    ok.append(case("섬 도구 발판 도구 다름(W5)", lambda c: edit(c, ia, lambda d: i2(d)["tool_cells"][0].update({"tool": "tool_vine_gloves"})), "도감 카드 도구"))
    ok.append(case("섬 보스 블록이 모양 블록 아님(W5)", lambda c: edit(c, ia, lambda d: i2(d).update({"boss_blocks": ["moss", "fence_white", "lattice_white"]})), "boss_blocks"))
    ok.append(case("섬 블록 묶음 겹침(W5)", lambda c: edit(c, ia, lambda d: i2(d).update({"block_group": "color"})), "block_group"))
    ok.append(case("모양 블록 생김새 없음(W5)", lambda c: edit(c, bb, lambda d: blk(d, "fence_wood").pop("look")), "모양 블록은 look"))
    ok.append(case("보스 블록이 모양 묶음 아님(W5)", lambda c: edit(c, bb, lambda d: blk(d, "pillar_white").update({"group": "basic"})), "모양 블록 묶음"))
    ok.append(case("블록 가게 색 묶음 개수(W4)", lambda c: edit(c, bs, lambda d: sh(d, "shop_colors").update({"count": 0})), "개수는 1~64"))
    print("결과:", "PASS" if all(ok) else "FAIL")
    return 0 if all(ok) else 1


if __name__ == "__main__":
    sys.exit(main())
