#!/usr/bin/env python3
"""교사 검수 목록(3.15.0 땅속 마을) 만들기.

    python3 tools/make_review_list_3150.py [출력 경로]
기본 출력: docs/review/교사_검수_목록_3.15.0.xlsx

3.15.0(PLAN_U)에서 땅속 마을 배움터 네 곳(과학·수학·사회·국어)에 새로 넣은 주제 12개의 문항 240개만 모은다.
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

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(base.ROOT, "docs", "review", "교사_검수_목록_3.15.0.xlsx")
FONT = base.FONT

NEW_TOPICS = [
    "cv_s1_soil", "cv_s2_separate", "cv_s3_energy",
    "cv_m1_thousand", "cv_m2_parallel", "cv_m3_prism",
    "cv_h1_home", "cv_h2_region", "cv_h3_disaster",
    "cv_l1_listen", "cv_l2_predict", "cv_l3_words",
]
# 독립 AI 검토(docs/review/ai_review_cave/검토_기록.md)가 고치지 않고 사람 판단으로 남긴 것
CHECKS = [
    ("cv_s1_soil_05", "두더지 앞발 발톱 수(5개)는 1~2학년이 외울 내용은 아니에요. 수 입력 문항으로 둘지."),
    ("cv_s1_soil_17", "땅콩 꼬투리가 땅속에서 맺히는 차례가 1~2학년에게 어렵지 않은지(난이도 3)."),
    ("cv_s2_separate 전체", "사용 교과서가 체의 구멍을 '눈의 크기'라고 쓰는지, '거름'·'증발'이라는 말을 함께 쓰는지."),
    ("cv_s2_separate_13", "유리 막대를 쓰는 거름 방법과 깔때기 끝을 비커 벽에 대는 방법이 학교 실험 안내와 같은지."),
    ("cv_s3_energy 전체", "'빛에너지·열에너지'(붙여 씀)와 '전기 에너지·운동 에너지'(띄어 씀) 표기가 사용 교과서와 같은지."),
    ("cv_s3_energy_05", "검토 때 새로 쓴 문항이에요. 지열이 날씨 영향을 적게 받는다는 설명이 5~6학년 난이도 1에 맞는지."),
    ("cv_s3_energy_20", "효율을 백분율로 견주는 내용이라 비와 비율을 배운 뒤에 알맞아요. 해설의 %를 5학년이 이해할지."),
    ("cv_m2_parallel_11 · 18", "시곗바늘 각도와 평행사변형 이웃한 각은 '각도'를 먼저 배워야 풀 수 있어요. 학습 차례가 맞는지."),
    ("cv_m3_prism_12", "'각뿔의 꼭짓점'을 답이 새지 않게 '꼭대기'로 썼어요. 교과서 용어로 되돌릴지."),
    ("cv_h3_disaster_06", "한 사람 하루 물 2 L는 계산을 위한 가정이에요. 아이가 권장량으로 받아들이지 않을지."),
    ("cv_h2_region_17", "'귀촌'의 사전 뜻은 '돌아감'이지만 처음 촌락에 가는 사람에게도 써요. 사용 교과서가 귀농·귀촌을 어떻게 나누는지."),
    ("cv_l3_words 전체", "'다의어·동형이의어' 용어와 여러 올림말('쓰다' 4개 등)이 학년과 맞는지, 뜻풀이를 표준국어대사전에서 한 번 더."),
    ("cv_h1_home_06 · 13, cv_h2_region_14, cv_h3_disaster_06 · 14", "계산이 중심이라 사회 내용은 적어요. 학년군에 알맞은지."),
    ("cv_h2_region_10 · 12 · 19, cv_h1_home_20", "오답이 뚜렷이 틀린 행동이라 쉬워요(19와 20은 난이도 3). 더 그럴듯한 오답이 필요한지."),
    ("cv_l1_listen_01", "'말하는 사람의 얼굴 보기'를 바른 태도로 다뤄요. 눈 맞춤이 어려운 아이에게 덧붙일 말이 필요한지."),
    ("cv_h1_home_17", "\"모르는 사람이 문을 두드리면\"에서 배달·관리 사무소 방문처럼 집집마다 약속이 다른 때를 어떻게 다룰지."),
    ("광물·샘 설명(마을 안 관찰 자리)", "scripts/world/travel/cave_discovery.gd FACTS 열한 문장(수정·자수정·황철석·암염·자철석·형석·방해석·활석, 맑은 샘·따뜻한 샘·땅속 호수)이 사실과 맞는지."),
    ("지하터널 열차 장면 땅 층", "겉흙·찰흙·모래·자갈·화석·수정 바위 차례와 깊이 수치는 이야기를 위한 상상이에요. 아이가 실제 땅의 차례로 받아들이지 않을지."),
]


def topic_index():
    out = base.topic_index()
    for f in base.load("packs/cave_town/facilities.json"):
        for t in f.get("topics", []):
            out[t["id"]] = dict(t, facility=f["name"], facility_id=f["id"])
    return out


def new_questions():
    out = []
    for rel in base.pack_files("cave_town", "questions"):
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

    ws = wb.create_sheet("새 문항(3.15.0)")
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
                            "3.15.0에서 새로 넣은 문항 %d개. 보기별 이유의 번호는 보기 칸 번호와 같다." % len(rows))
    summary.append((ws.title, "N", last, "3"))

    g = guide
    g.column_dimensions["A"].width = 26
    for col in "BCDEFG":
        g.column_dimensions[col].width = 12
    g["A1"] = "MIND QUEST 3.15.0 교사 검수 목록(땅속 마을)"
    g["A1"].font = Font(name=FONT, size=14, bold=True)
    notes = [
        "3.15.0에서 땅속 마을 배움터 네 곳에 새로 넣은 주제의 문항만 모았어요. 콘텐츠 JSON에서 자동으로 만들었어요(tools/make_review_list_3150.py).",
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
