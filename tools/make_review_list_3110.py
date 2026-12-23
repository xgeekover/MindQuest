#!/usr/bin/env python3
"""교사 검수 목록(3.11.0 바닷속 마을) 만들기.

    python3 tools/make_review_list_3110.py [출력 경로]
기본 출력: docs/review/교사_검수_목록_3.11.0.xlsx

3.11.0(PLAN_O)에서 바닷속 마을 배움터 네 곳(과학·수학·사회·국어)에 새로 넣은 주제 12개의 문항 240개만 모은다.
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

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(base.ROOT, "docs", "review", "교사_검수_목록_3.11.0.xlsx")
FONT = base.FONT

NEW_TOPICS = [
    "oc_s1_life", "oc_s2_sound", "oc_s3_light",
    "oc_m1_numbers", "oc_m2_circle", "oc_m3_area",
    "oc_c1_jobs", "oc_c2_coast", "oc_c3_clean",
    "oc_l1_ask", "oc_l2_summary", "oc_l3_media",
]
# 독립 AI 검토(docs/review/ai_review_sea/검토_기록.md)와 문항을 쓴 AI가 고치지 않고 사람 판단으로 남긴 것
CHECKS = [
    ("oc_s2_sound_05 · 17 · 18", "소리 빠르기 수치(공기 약 340 m/s, 물 약 1500 m/s)가 3~4학년군 '소리의 성질' 범위를 넘지 않는지."),
    ("oc_s3_light_06 · 09 · 19", "'왜 아닐까요'에 오목 렌즈가 나와요. 볼록 렌즈만 다루는 교과서라면 빼야 할지."),
    ("oc_s3_light_13", "망원경을 '볼록 렌즈를 이용한 기구'로 묶은 단순화(반사 망원경도 있음)가 괜찮은지."),
    ("oc_s3_light_17", "돋보기로 먼 물체를 보면 '거꾸로 작게 보일 수 있다'는 설명이 교과서 실험 결과 표현과 맞는지."),
    ("oc_m1_numbers_10 · 17 · 19", "짝수·홀수를 1~2학년군 '100까지의 수'에서 다루는 시기가 사용 교과서와 맞는지, 17번 해설이 1학년에게 어렵지 않은지."),
    ("oc_m2_circle_20", "'같은 반지름 위에서 잰 두 원 사이의 거리'라는 말을 그림 없이 3~4학년이 이해할 수 있는지."),
    ("oc_c1_jobs_15", "어부께 드리는 말의 정답 '덕분에 맛있게 먹어요'(해요체) 대신 '고맙습니다'가 든 표현을 기대하는 교과서인지."),
    ("oc_c1_jobs_02 · 06 · 07 · 11 · 13 · 16 · 17", "해녀의 물질 방법(숨 참기·도구)을 쉽게 줄여 쓴 설명이 사실과 어긋나지 않는지."),
    ("oc_c2_coast_10", "해설의 '자연의 콩팥'(갯벌) 비유가 사용 교과서 표현과 맞는지."),
    ("oc_c3_clean_02 · 04 · 06 · 08 · 15", "미세 플라스틱 크기(5 mm보다 작은 조각), 바다거북이 비닐을 해파리로 알고 먹는다는 설명의 표현이 알맞은지."),
    ("oc_l1_ask_08 · 18", "주제 목표는 누가·언제·어디서·무엇을인데 '왜' 문항이 2개 있어요. 1~2학년군에서 함께 다뤄도 되는지."),
    ("oc_s1_life_04 · 19", "'백상아리', '흰동가리', '말미잘' 같은 낱말이 1~2학년에게 낯설지 않은지(그림·도감과 함께 보여 줄지)."),
    ("난이도 표시", "oc_c2_coast_07, oc_c3_clean_07, oc_c1_jobs_04는 학년군에 비해 매우 쉬워요. 난이도 표시를 바꿀지."),
    ("잠수함 선장 대사(마을 사람)", "'물탱크에 물을 채우면 가라앉고 빼면 떠오른다'는 잠수함 설명 단순화가 괜찮은지."),
]


def topic_index():
    out = base.topic_index()
    for f in base.load("packs/sea_town/facilities.json"):
        for t in f.get("topics", []):
            out[t["id"]] = dict(t, facility=f["name"], facility_id=f["id"])
    return out


def new_questions():
    out = []
    for rel in base.pack_files("sea_town", "questions"):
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

    ws = wb.create_sheet("새 문항(3.11.0)")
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
                            "3.11.0에서 새로 넣은 문항 %d개. 보기별 이유의 번호는 보기 칸 번호와 같다." % len(rows))
    summary.append((ws.title, "N", last, "3"))

    g = guide
    g.column_dimensions["A"].width = 26
    for col in "BCDEFG":
        g.column_dimensions[col].width = 12
    g["A1"] = "MIND QUEST 3.11.0 교사 검수 목록(바닷속 마을)"
    g["A1"].font = Font(name=FONT, size=14, bold=True)
    notes = [
        "3.11.0에서 바닷속 마을 배움터 네 곳에 새로 넣은 주제의 문항만 모았어요. 콘텐츠 JSON에서 자동으로 만들었어요(tools/make_review_list_3110.py).",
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
