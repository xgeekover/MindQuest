#!/usr/bin/env python3
"""교사 검수 목록(3.8.0 눈꽃 마을) 만들기.

    python3 tools/make_review_list_380.py [출력 경로]
기본 출력: docs/review/교사_검수_목록_3.8.0.xlsx

3.8.0(PLAN_S)에서 눈꽃 마을 배움터 네 곳(과학·수학·세시풍속·국어)에 새로 넣은 주제 12개의 문항 240개만 모은다.
- 확인할 점: AI 작성·검토가 판단을 사람에게 남긴 문항
- 새 주제: 학년군·학습 목표·교과 근거
- 새 문항 전체: 보기별 "왜 아닐까요"까지
콘텐츠 파일은 읽기만 한다. 입력 칸은 노란 '검수 결과'(통과/고침/빼기)와 '의견'뿐이다.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_review_list as base  # noqa: E402
import make_review_list_340 as r340  # noqa: E402

from openpyxl import Workbook  # noqa: E402
from openpyxl.styles import Alignment, Font  # noqa: E402

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(base.ROOT, "docs", "review", "교사_검수_목록_3.8.0.xlsx")
FONT = base.FONT

NEW_TOPICS = [
    "sn_s1_winter", "sn_s2_water", "sn_s3_weather",
    "sn_m1_pattern", "sn_m2_move", "sn_m3_symmetry",
    "sn_c1_play", "sn_c2_customs", "sn_c3_winterlife",
    "sn_l1_mimetic", "sn_l2_poem", "sn_l3_story",
]
CHECKS = [
    ("sn_s1_winter_11", "'겨울에는 해가 일찍 진다'(낮 길이)가 1~2학년 통합 교과(겨울) 범위에 맞는지."),
    ("sn_s2_water_19", "'하얀 김은 수증기가 아니라 작은 물방울'의 표현이 아이에게 헷갈리지 않는지."),
    ("sn_s3_weather_07 · 19", "서리를 '수증기가 물체 표면에서 얼음 알갱이가 된다'로 줄여 말했어요. 지금 5~6학년 교과서에서 다루는지."),
    ("sn_s3_weather_18", "계절별 공기 덩어리('기단' 낱말은 안 씀)가 2022 개정 5~6학년 '날씨와 우리 생활'에 남아 있는지."),
    ("sn_m1_pattern_13 · 19 · 20", "눈덩이 2개씩(2씩 뛰어 세기), 달력 규칙, 차가 1·2·3·4로 늘어나는 수 배열이 1~2학년군에 맞는지."),
    ("sn_m2_move_05 · 09 · 13 · 16 · 17 · 18", "ㅗ·ㅏ·ㄱ을 도형처럼 돌리고 뒤집어요. 게임 글꼴에서 모양이 또렷한지(실제 화면으로)."),
    ("sn_m2_move_15", "'시계 방향 270° = 시계 반대 방향 90°'가 4학년에서 다루는 범위인지."),
    ("sn_m3_symmetry_08 · 14 · 17 · 19", "원의 대칭축 '셀 수 없이 많아요'(교과서: 무수히 많다), 영어 대문자 Z·H 예시, 사각형 네 각의 합을 함께 쓰는 각 구하기의 난이도."),
    ("sn_c2_customs_18", "애동지(음력 11월 초순)에 팥죽 대신 팥떡을 먹기도 한 풍속. 지역·집안마다 달라요."),
    ("sn_c2_customs_20", "차례를 지내지 않는 집도 있다는 해설 표현이 모든 가정에 괜찮은지."),
    ("sn_c3_winterlife (온돌·아궁이)", "불 때는 옛 생활 설명이라 안전 안내를 넣지 않았어요. 넣을지."),
    ("sn_l1_mimetic (타닥타닥·덜덜·꽁꽁·쌩쌩)", "'타닥타닥'을 장작 타는 소리로, '덜덜'·'꽁꽁'을 모양을 흉내 내는 말로 묶었어요. 사전·교과서 분류와 같은지."),
    ("sn_l2_poem_05 · 09 · 16", "'살갗으로 느낀 표현'이라는 말, '얼음꽃'(성에꽃으로 바꿀지), 동시 쓰는 차례."),
    ("sn_l3_story_15 · 17 · 20", "(다)를 절정으로 본 판단, 처음 마음 '서운함', 강아지를 인물로 세는 것."),
]


def topic_index():
    out = base.topic_index()
    for f in base.load("packs/snow_town/facilities.json"):
        for t in f.get("topics", []):
            out[t["id"]] = dict(t, facility=f["name"], facility_id=f["id"])
    return out


def new_questions():
    out = []
    for rel in base.pack_files("snow_town", "questions"):
        for q in base.load(rel)["questions"]:
            if q["topic"] in NEW_TOPICS:
                out.append(q)
    return out


def main():
    topics = topic_index()
    wb = Workbook()
    guide = wb.active
    guide.title = "안내"
    summary = []

    ws = wb.create_sheet("확인할 점")
    last = base.write_table(ws, ["문항·주제", "확인할 점", "검수 결과", "의견"], [[a, b, "", ""] for a, b in CHECKS],
                            [26, 90, 10, 34], [3, 4], "AI 작성·검토가 고치지 않고 사람 판단으로 남긴 것.")
    summary.append((ws.title, "C", last, "1"))

    ws = wb.create_sheet("새 주제")
    rows = []
    for tid in NEW_TOPICS:
        t = topics[tid]
        rows.append([tid, t["facility"], t["name"], base.BAND.get(t["band"], ""), t.get("goal", ""), " · ".join(t.get("std", [])), "", ""])
    last = base.write_table(ws, ["id", "배움터", "이름", "학년군", "학습 목표", "교과 근거", "검수 결과", "의견"], rows,
                            [16, 14, 20, 10, 50, 40, 10, 34], [7, 8],
                            "새 주제 %d개. 성취기준 번호는 AI가 지어내지 않았다. '고침'이면 맞는 학년군이나 성취기준을 적어 주세요." % len(rows))
    summary.append((ws.title, "G", last, "2"))

    ws = wb.create_sheet("새 문항(3.8.0)")
    qs = new_questions()
    rows = []
    for q in qs:
        t = topics.get(q["topic"], {})
        rows.append([q["id"], t.get("facility", ""), t.get("name", q["topic"]), base.BAND.get(t.get("band"), ""),
                     q.get("difficulty", ""), base.TYPE.get(q["type"], q["type"]), q["prompt"], base.q_choices(q), base.q_answer(q),
                     q.get("explanation", ""), " / ".join(q.get("hints", [])), q.get("basis", ""), r340.why_text(q), "", ""])
    last = base.write_table(ws, ["문항 id", "배움터", "주제", "학년군", "난이도", "유형", "문제", "보기", "정답", "해설", "힌트",
                                 "교육과정 근거", "보기별 왜 아닐까요", "검수 결과", "의견"], rows,
                            [18, 14, 18, 9, 7, 8, 40, 36, 22, 40, 34, 30, 50, 10, 30], [14, 15],
                            "3.8.0에서 새로 넣은 문항 %d개. 보기별 이유의 번호는 보기 칸 번호와 같다." % len(rows))
    summary.append((ws.title, "N", last, "3"))

    g = guide
    g.column_dimensions["A"].width = 26
    for col in "BCDEFG":
        g.column_dimensions[col].width = 12
    g["A1"] = "MIND QUEST 3.8.0 교사 검수 목록(눈꽃 마을)"
    g["A1"].font = Font(name=FONT, size=14, bold=True)
    notes = [
        "3.8.0에서 눈꽃 마을 배움터 네 곳에 새로 넣은 주제의 문항만 모았어요. 콘텐츠 JSON에서 자동으로 만들었어요(tools/make_review_list_380.py).",
        "입력하는 곳: 각 시트의 노란 칸 두 개('검수 결과', '의견')만 채워 주세요.",
        "검수 결과: 통과 / 고침(의견에 고칠 내용) / 빼기 중 하나를 목록에서 골라요.",
        "예시: 검수 결과 '고침', 의견 '보기 3도 맞는 답이 될 수 있어요. 다른 낱말로 바꿔 주세요.'",
        "문항은 AI가 쓰고, 다른 AI가 교사 역할로 따로 검토해 고쳤어요. 실제 교사 검수는 이 목록이 처음이에요.",
    ]
    for i, t in enumerate(notes, start=3):
        g.cell(row=i, column=1, value=t).font = Font(name=FONT, size=10)
        g.merge_cells(start_row=i, start_column=1, end_row=i, end_column=7)
        g.cell(row=i, column=1).alignment = Alignment(wrap_text=True, vertical="top")
        g.row_dimensions[i].height = 30
    hr = 3 + len(notes) + 1
    for c, h in enumerate(["시트", "우선순위", "전체", "통과", "고침", "빼기", "남음"], start=1):
        cell = g.cell(row=hr, column=c, value=h)
        cell.font = Font(name=FONT, size=10, bold=True)
        cell.fill = base.HEAD_FILL
        cell.border = base.BORDER
    for k, (name, col, last, pri) in enumerate(summary, start=1):
        r = hr + k
        rng = "'%s'!$%s$3:$%s$%d" % (name, col, col, last)
        vals = [name, pri, "=ROWS(%s)" % rng, '=COUNTIF(%s,"통과")' % rng, '=COUNTIF(%s,"고침")' % rng,
                '=COUNTIF(%s,"빼기")' % rng, "=C{r}-D{r}-E{r}-F{r}".format(r=r)]
        for c, v in enumerate(vals, start=1):
            cell = g.cell(row=r, column=c, value=v)
            cell.font = Font(name=FONT, size=10)
            cell.border = base.BORDER
            if c >= 3:
                cell.number_format = "#,##0"
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    wb.save(OUT)
    print(OUT)
    for name, col, last, pri in summary:
        print("%s: %d행 (우선순위 %s)" % (name, last - 2, pri))


if __name__ == "__main__":
    main()
