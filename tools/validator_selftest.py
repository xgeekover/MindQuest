#!/usr/bin/env python3
"""validate_content.py 자체 검사: 콘텐츠 사본에 규칙 위반을 하나씩 넣고 검증기가 잡는지 본다."""
import json, os, shutil, subprocess, sys, tempfile

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
VAL = os.path.join(ROOT, "tools", "validate_content.py")
BASE = os.path.join(ROOT, "tools", "question_ids_baseline.json")


def run(cdir, base):
    env = dict(os.environ, MQ_CONTENT_DIR=cdir, MQ_BASELINE=base)
    r = subprocess.run([sys.executable, VAL], env=env, capture_output=True, text=True)
    return r.returncode, r.stdout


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
    print("결과:", "PASS" if all(ok) else "FAIL")
    return 0 if all(ok) else 1


if __name__ == "__main__":
    sys.exit(main())
