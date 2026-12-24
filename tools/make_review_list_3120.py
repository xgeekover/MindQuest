#!/usr/bin/env python3
"""교사 검수 목록(3.12.0 쥐라기 마을) 만들기.

    python3 tools/make_review_list_3120.py [출력 경로]
기본 출력: docs/review/교사_검수_목록_3.12.0.xlsx

3.12.0(PLAN_J)에서 쥐라기 마을 배움터 네 곳(과학·수학·사회·국어)에 새로 넣은 주제 12개의 문항 240개만 모은다.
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

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(base.ROOT, "docs", "review", "교사_검수_목록_3.12.0.xlsx")
FONT = base.FONT

NEW_TOPICS = [
    "jr_s1_dino", "jr_s2_volcano", "jr_s3_foodchain",
    "jr_m1_calendar", "jr_m2_bignum", "jr_m3_estimate",
    "jr_h1_time", "jr_h2_heritage", "jr_h3_prehistory",
    "jr_l1_sequence", "jr_l2_cause", "jr_l3_present",
]
# 독립 AI 검토(docs/review/ai_review_dino/검토_기록.md)가 고치지 않고 사람 판단으로 남긴 것
CHECKS = [
    ("jr_h3_prehistory 전체", "주제 목표를 구석기·신석기 시대로 좁혔어요. 청동기 생활(반달 돌칼·고인돌) 문항을 더할지, jr_h3_prehistory_07(움집 곱셈)이 역사 문항으로 알맞은지."),
    ("jr_s1_dino_06 · 16", "티라노사우루스 손가락 2개, 스테고사우루스 꼬리 가시 4개(화석마다 다르다는 의견도 있음)를 1~2학년이 외워야 하는 내용으로 둘지."),
    ("1~2학년 공룡 이름", "브라키오사우루스·안킬로사우루스·벨로키랍토르·프테라노돈·익룡 같은 긴 이름이 1~2학년에게 알맞은지."),
    ("jr_s2_volcano_14", "지진의 세기를 '규모'로 나타낸다는 표현이 사용 교과서와 같은지(진도와 구분)."),
    ("jr_s3_foodchain_07", "단풍에 영향을 주는 요소를 '온도'로 둔 표현(낮의 길이도 영향을 줌)이 괜찮은지."),
    ("jr_l2_cause_15", "공룡이 사라진 까닭을 소행성 충돌 설명 하나로 다룬 점('가장 널리 받아들이는 생각'이라는 단서)이 괜찮은지."),
    ("jr_h2_heritage_01 · 02 · 05 · 17", "'국가유산(문화유산·자연유산)' 새 용어와 사용 교과서의 '문화재' 표현이 아이에게 헷갈리지 않는지, 17번이 3~4학년 수준에 맞는지."),
    ("jr_h1_time_17", "기기 → 걷기 차례를 일반적인 성장 차례로 다뤄도 괜찮은지."),
    ("jr_m1_calendar_12", "주먹 손등으로 큰 달을 세는 방법을 1~2학년 교과서에서 다루는지."),
    ("난이도 표시", "jr_h3_prehistory_07, jr_l3_present_07, jr_s2_volcano_16은 학년군에 비해 매우 쉬워요. 난이도 표시를 바꿀지."),
    ("공룡 설명(마을 안 공룡·관찰대)", "scripts/world/travel/dino_kit.gd FACTS 여덟 문장(브라키오사우루스 앞다리, 디플로도쿠스 20미터 넘음, 콤프소그나투스 약 1미터, 람포링쿠스는 익룡 등)이 사실과 맞는지."),
    ("타임머신 장면 연도", "'약 1억 5천만 년 전 · 쥐라기', '6,600만 년 전 · 많은 공룡이 사라진 때', '1억 년 전 · 백악기' 표기가 알맞은지."),
]


def topic_index():
    out = base.topic_index()
    for f in base.load("packs/dino_town/facilities.json"):
        for t in f.get("topics", []):
            out[t["id"]] = dict(t, facility=f["name"], facility_id=f["id"])
    return out


def new_questions():
    out = []
    for rel in base.pack_files("dino_town", "questions"):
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

    ws = wb.create_sheet("새 문항(3.12.0)")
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
                            "3.12.0에서 새로 넣은 문항 %d개. 보기별 이유의 번호는 보기 칸 번호와 같다." % len(rows))
    summary.append((ws.title, "N", last, "3"))

    g = guide
    g.column_dimensions["A"].width = 26
    for col in "BCDEFG":
        g.column_dimensions[col].width = 12
    g["A1"] = "MIND QUEST 3.12.0 교사 검수 목록(쥐라기 마을)"
    g["A1"].font = Font(name=FONT, size=14, bold=True)
    notes = [
        "3.12.0에서 쥐라기 마을 배움터 네 곳에 새로 넣은 주제의 문항만 모았어요. 콘텐츠 JSON에서 자동으로 만들었어요(tools/make_review_list_3120.py).",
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
