#!/usr/bin/env python3
"""교사 검수 목록(3.10.0 구름 마을) 만들기.

    python3 tools/make_review_list_3100.py [출력 경로]
기본 출력: docs/review/교사_검수_목록_3.10.0.xlsx

3.10.0(PLAN_C)에서 구름 마을 배움터 네 곳(과학·수학·사회·국어)에 새로 넣은 주제 12개의 문항 240개만 모은다.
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

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(base.ROOT, "docs", "review", "교사_검수_목록_3.10.0.xlsx")
FONT = base.FONT

NEW_TOPICS = [
    "cl_s1_wind", "cl_s2_air", "cl_s3_gas",
    "cl_m1_sort", "cl_m2_graph", "cl_m3_solid",
    "cl_c1_ride", "cl_c2_comm", "cl_c3_peace",
    "cl_l1_diary", "cl_l2_letter", "cl_l3_debate",
]
# 독립 AI 검토(docs/review/ai_review_cloud/검토_기록.md)가 고치지 않고 사람 판단으로 남긴 것
CHECKS = [
    ("cl_s2_air_18 · cl_s2_air_15", "축구공에 공기를 넣으면 5 g 늘어난다는 예가 교실 실험(페트병, 1 g 안팎)과 견주어 혼란을 주지 않는지."),
    ("cl_s3_gas_20", "이산화탄소 발생 재료(진한 식초+탄산수소 나트륨)가 쓰는 교과서 실험과 같은지."),
    ("cl_s1_wind_16", "'비행기를 만들 때 새를 본떴다'는 단순화가 1~2학년군 수준에서 받아들일 만한지."),
    ("cl_c1_ride_20", "'손을 들고 건너요'가 지금 교통안전 교육 지침(서다–보다–걷다, 운전자와 눈 맞추기)과 맞는지."),
    ("cl_c1_ride_09", "어린이 뒷자리·안전띠·어린이 의자 설명에 나이·키 기준을 함께 지도할 필요가 있는지."),
    ("cl_c1_ride_13", "난이도 3인데 매우 쉬워요(열기구는 하늘로). 난이도 표시를 바꿀지."),
    ("cl_c2_comm_17 · 18", "'말'을 옛날 교통수단으로만 세는 것, 라디오를 통신 수단으로 세는 분류가 교과서와 맞는지."),
    ("cl_c3_peace_17", "국제기구·비정부 기구 나누기가 단체 이름 외우기 문항이 되지 않는지."),
    ("cl_m3_solid_19 · 20", "부피에서 한 모서리를 거꾸로 찾는 문항이 5~6학년군 성취 수준을 넘지 않는지."),
    ("cl_l2_letter_03 · 16", "편지 끝 부분 차례(끝인사→쓴 날짜→쓴 사람)가 사용 교과서 예시와 같은지."),
]


def topic_index():
    out = base.topic_index()
    for f in base.load("packs/cloud_town/facilities.json"):
        for t in f.get("topics", []):
            out[t["id"]] = dict(t, facility=f["name"], facility_id=f["id"])
    return out


def new_questions():
    out = []
    for rel in base.pack_files("cloud_town", "questions"):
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

    ws = wb.create_sheet("새 문항(3.10.0)")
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
                            "3.10.0에서 새로 넣은 문항 %d개. 보기별 이유의 번호는 보기 칸 번호와 같다." % len(rows))
    summary.append((ws.title, "N", last, "3"))

    g = guide
    g.column_dimensions["A"].width = 26
    for col in "BCDEFG":
        g.column_dimensions[col].width = 12
    g["A1"] = "MIND QUEST 3.10.0 교사 검수 목록(구름 마을)"
    g["A1"].font = Font(name=FONT, size=14, bold=True)
    notes = [
        "3.10.0에서 구름 마을 배움터 네 곳에 새로 넣은 주제의 문항만 모았어요. 콘텐츠 JSON에서 자동으로 만들었어요(tools/make_review_list_3100.py).",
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
