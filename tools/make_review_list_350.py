#!/usr/bin/env python3
"""교사 검수 목록(3.5.0 회관 확장) 만들기.

    python3 tools/make_review_list_350.py [출력 경로]
기본 출력: docs/review/교사_검수_목록_3.5.0.xlsx

3.5.0(PLAN_R)에서 새로 넣은 주제 19개(영어 회관 8, 국어 3, 과학 4, 역사·사회 4)의 문항 380개만 모은다.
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

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(base.ROOT, "docs", "review", "교사_검수_목록_3.5.0.xlsx")
FONT = base.FONT

NEW_TOPICS = [
    "e1_alphabet", "e1_firstwords", "e2_phonics", "e2_words", "e2_greeting", "e3_daily", "e3_reading", "e3_sentence",
    "l1_sentence", "l2_dictionary", "l3_figurative",
    "s1_daynight", "s2_sound", "s3_motion", "s3_light",
    "h1_korea", "h2_oldlife", "h3_figures", "h3_democracy",
]
CHECKS = [
    ("e1_alphabet · e1_firstwords", "영어는 3학년부터 배우는 교과예요. 1~2학년 주제는 '교과 밖 맛보기'로 넣었어요. 1~2학년에게 보여 줄지 정해 주세요."),
    ("e2_phonics_10", "듣기 없이 영어 소리를 한글 [브]/[프]로 적어 물어요. 괜찮은지 봐 주세요."),
    ("e3_reading_08", "보기 '수영을 못 한다'의 띄어쓰기(못 하다/못하다)."),
    ("e2_greeting_06", "\"'Good night.'이라고\"에서 조사 '이라고/라고'."),
    ("l1_sentence", "'무엇이+어떠하다'와 '꾸며 주는 말'이 1~2학년군에 맞는지."),
    ("l2_dictionary_06 · 13 · 14", "합성어·접두사 '맨-' 문항은 '국어사전'보다 '낱말 만들기'에 가까워요. 주제에 남길지."),
    ("s3_motion_14", "어린이 보호구역 제한 속도를 '보통 30 km/h 이하'로 물어요. 일부 구역은 밤에 더 높게 운영해요. 남길지, '속도를 줄이는 까닭'으로 바꿀지."),
    ("s1_daynight_10", "'눈썹처럼 가는 달 = 초승달'(그믐달도 가늘다는 점은 다루지 않음)."),
    ("s3_light_16 · 19", "16은 교육과정보다 조금 깊고, 19(무지개)는 물방울 안 반사를 빼고 설명해요."),
    ("h1_korea_15 · 19", "괘의 뜻·애국가 절 순서는 1~2학년에게 어려워요(어려움 3단계)."),
    ("h2_oldlife_15", "초가지붕을 '해마다' 새로 덮었다고 적었어요(교과서 표현. 1~2년마다 바꾸기도 했어요)."),
    ("h3_democracy (선거권)", "선거권 나이를 만 18세(2020년부터)로 물어요."),
    ("h3_figures", "측우기는 장영실 단독으로 보기 어려워 자격루로 물었고, 신사임당 초충도는 넣지 않았어요."),
]


def topic_index():
    out = base.topic_index()
    for f in base.load("packs/english/facilities.json"):
        for t in f.get("topics", []):
            out[t["id"]] = dict(t, facility=f["name"], facility_id=f["id"])
    return out


def new_questions():
    files = r340.all_files() + base.pack_files("english", "questions")
    out = []
    for rel in files:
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

    ws = wb.create_sheet("새 문항(3.5.0)")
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
                            "3.5.0에서 새로 넣은 문항 %d개. 보기별 이유의 번호는 보기 칸 번호와 같다." % len(rows))
    summary.append((ws.title, "N", last, "3"))

    g = guide
    g.column_dimensions["A"].width = 26
    for col in "BCDEFG":
        g.column_dimensions[col].width = 12
    g["A1"] = "MIND QUEST 3.5.0 교사 검수 목록(회관 확장)"
    g["A1"].font = Font(name=FONT, size=14, bold=True)
    notes = [
        "3.5.0에서 새로 넣은 영어 회관과 국어·과학·역사 주제의 문항만 모았어요. 콘텐츠 JSON에서 자동으로 만들었어요(tools/make_review_list_350.py).",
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
