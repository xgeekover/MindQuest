#!/usr/bin/env python3
"""교사 검수 목록(3.4.0) 만들기.

    python3 tools/make_review_list_340.py [출력 경로]
기본 출력: docs/review/교사_검수_목록_3.4.0.xlsx

2.0.0 목록(tools/make_review_list.py)의 표 모양을 그대로 쓰고, 3.4.0(PLAN_Q)에서 생긴 것을 모은다.
- 사람이 정할 것: docs/quality/CONTENT_REVIEW_Q3.md의 표(AI 검토가 고치지 않고 남긴 것)
- 학년 배치·영역 확인: 재검토에서 다시 짚은 주제
- 전체 문항: 보기별 "왜 아닐까요"(why_wrong)까지
- 보기 길이 단서: 정답이 혼자 가장 긴 고르기 문항(오답 보기를 다시 쓸 후보)
콘텐츠 파일은 읽기만 한다. 입력 칸은 노란 '검수 결과'(통과/고침/빼기)와 '의견'뿐이다.
"""
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_review_list as base  # noqa: E402

from openpyxl import Workbook  # noqa: E402
from openpyxl.styles import Alignment, Font  # noqa: E402
from openpyxl.utils import get_column_letter  # noqa: E402

ROOT = base.ROOT
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "docs", "review", "교사_검수_목록_3.4.0.xlsx")
FONT = base.FONT

GRADE_CHECKS = [
    ("s3_ecosystem", "3~4학년군에 있음. 2015 개정에서는 5학년 '생물과 환경'. 2022 개정 학년 배치 확인"),
    ("s3_space", "3~4학년군에 있음. 2015 개정에서는 5학년 '태양계와 별'. 2022 개정 학년 배치 확인"),
    ("fo2_diverse", "basis에 4학년으로 표기. 2015 개정에서는 5학년. 확인"),
    ("se3_strata", "basis에 5학년으로 표기. 2015 개정에서는 4학년 '지층과 화석'. 확인"),
    ("m1_shapes", "1~2학년 주제지만 꼭짓점·변·오각형·육각형 이름은 2학년 내용. 1학년에게도 나감. 하위 기능별로 거를지"),
    ("m1_clock", "'몇 시 몇 분'은 2학년 내용. 1학년에게도 나감"),
    ("m1_addsub", "받아올림이 있는 두 자리 수 덧셈(어려움 2단계)은 2학년 내용. 1학년에게도 나감"),
    ("l1_words", "높임말 다섯 문항(07·08·16·17·20)이 3~4학년 l2_mimetic의 높임 표현과 겹침"),
]
DOMAIN_GAPS = [
    ("수학 · 자료와 가능성", "분류하기, 표·그래프, 평균, 가능성 주제가 없음. 새 주제를 만들지"),
    ("수학 · 측정", "길이·들이·무게·시간 계산 주제가 거의 없음(시각 읽기·각·넓이만)"),
]


def decide_rows():
    """CONTENT_REVIEW_Q3.md의 '사람이 정할 것' 표들."""
    path = os.path.join(ROOT, "docs", "quality", "CONTENT_REVIEW_Q3.md")
    rows, on, part = [], False, ""
    for line in open(path, encoding="utf-8"):
        if line.startswith("## "):
            part = line[3:].strip()
        if "사람이 정할 것" in line:
            on = True
            continue
        if on and line.startswith("|"):
            cells = [c.strip() for c in line.strip().strip("|").split("|")]
            if len(cells) >= 2 and not set(cells[0]) <= set("-: ") and cells[0] not in ("문항", "문항·주제"):
                rows.append([cells[0], cells[1], part, "", ""])
        elif on and line.strip() and not line.startswith("|"):
            on = line.startswith("사람이 정할 것")
    return rows


def all_files():
    core = base.load("manifest.json")["packs"]["core"]["files"]["questions"]
    return core + base.pack_files("knowledge_world", "questions")


def why_text(q):
    ww = q.get("why_wrong") or {}
    if q["type"] != "choice" or not ww:
        return ""
    return "\n".join("%d) %s" % (int(k) + 1, v) for k, v in sorted(ww.items(), key=lambda kv: int(kv[0])))


def long_cue_rows(files, topics):
    rows = []
    for rel in files:
        for q in base.load(rel)["questions"]:
            if q["type"] != "choice":
                continue
            ch = q["choices"]
            lens = [len(c) for c in ch]
            a = q["answer"]
            if lens[a] == max(lens) and lens.count(max(lens)) == 1 and lens[a] - sorted(lens)[-2] >= 3:
                t = topics.get(q["topic"], {})
                rows.append([q["id"], t.get("facility", ""), t.get("name", ""), q["prompt"], base.q_choices(q),
                             base.q_answer(q), lens[a] - sorted(lens)[-2], "", ""])
    return rows


def main():
    topics = base.topic_index()
    sources = {s["id"]: s for s in base.load("packs/knowledge_world/sources.json")}
    wb = Workbook()
    guide = wb.active
    guide.title = "안내"
    summary = []

    ws = wb.create_sheet("사람이 정할 것")
    rows = decide_rows()
    last = base.write_table(ws, ["문항·주제", "메모", "나온 곳", "검수 결과", "의견"], rows, [26, 80, 24, 10, 34], [4, 5],
                            "AI 작성·검토자가 고치지 않고 사람 판단으로 남긴 것(docs/quality/CONTENT_REVIEW_Q3.md).")
    summary.append((ws.title, "D", last, "1"))

    ws = wb.create_sheet("학년 배치·영역")
    rows = []
    for tid, why in GRADE_CHECKS:
        t = topics.get(tid, {})
        rows.append([tid, t.get("facility", ""), t.get("name", tid), base.BAND.get(t.get("band"), ""), t.get("goal", ""), why, "", ""])
    for name, why in DOMAIN_GAPS:
        rows.append(["(없음)", "수학 아카데미", name, "", "", why, "", ""])
    last = base.write_table(ws, ["id", "배움터", "이름", "지금 학년군", "학습 목표", "확인할 점", "검수 결과", "의견"], rows,
                            [16, 14, 20, 10, 40, 60, 10, 34], [7, 8],
                            "학년 배치와 빠진 영역. 성취기준 번호는 AI가 지어내지 않았다. '고침'이면 의견에 맞는 학년군이나 성취기준을 적어 주세요.")
    summary.append((ws.title, "G", last, "1"))

    ws = wb.create_sheet("보기 길이 단서")
    rows = long_cue_rows(all_files(), topics)
    last = base.write_table(ws, ["문항 id", "배움터", "주제", "문제", "보기", "정답", "둘째로 긴 보기와 글자 차", "검수 결과", "의견"], rows,
                            [18, 14, 18, 40, 50, 24, 10, 10, 34], [8, 9],
                            "정답이 혼자 가장 길고 둘째보다 3자 이상 긴 고르기 문항 %d개. 아이가 길이로 답을 맞힐 수 있어 오답 보기를 다시 쓸 후보." % len(rows))
    summary.append((ws.title, "H", last, "2"))

    ws = wb.create_sheet("전체 문항(3.4.0)")
    rows = []
    for r, q in zip(base.question_rows(all_files(), topics, sources),
                    [q for rel in all_files() for q in base.load(rel)["questions"]]):
        rows.append(r[:12] + [why_text(q)] + r[12:])
    last = base.write_table(ws, ["문항 id", "배움터", "주제", "학년군", "난이도", "유형", "문제", "보기", "정답", "해설", "힌트",
                                 "교육과정 근거", "보기별 왜 아닐까요", "검수 결과", "의견"], rows,
                            [18, 14, 18, 9, 7, 8, 40, 36, 22, 40, 34, 30, 50, 10, 30], [14, 15],
                            "문항 파일의 문항 %d개(수학 생성 문항은 파일이 없어 빠짐). 보기별 이유의 번호는 보기 칸 번호와 같다." % len(rows))
    summary.append((ws.title, "N", last, "3"))

    g = guide
    g.column_dimensions["A"].width = 26
    for col in "BCDEFG":
        g.column_dimensions[col].width = 12
    g["A1"] = "MIND QUEST 3.4.0 교사 검수 목록"
    g["A1"].font = Font(name=FONT, size=14, bold=True)
    notes = [
        "게임 속 교육 콘텐츠를 선생님이 확인할 수 있게 모은 목록이에요. 콘텐츠 JSON에서 자동으로 만들었어요(tools/make_review_list_340.py).",
        "입력하는 곳: 각 시트의 노란 칸 두 개('검수 결과', '의견')만 채워 주세요.",
        "검수 결과: 통과 / 고침(의견에 고칠 내용) / 빼기 중 하나를 목록에서 골라요.",
        "예시: 검수 결과 '고침', 의견 's3_space는 2022 개정에서 ○학년 내용이에요. 5~6학년군으로 옮겨 주세요.'",
        "지금까지 문항 확인은 AI 작성·검토뿐이에요. 실제 교사 검수는 이 목록이 처음이에요.",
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
