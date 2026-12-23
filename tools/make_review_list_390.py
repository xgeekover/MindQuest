#!/usr/bin/env python3
"""교사 검수 목록(3.9.0 사막 마을) 만들기.

    python3 tools/make_review_list_390.py [출력 경로]
기본 출력: docs/review/교사_검수_목록_3.9.0.xlsx

3.9.0(PLAN_D)에서 사막 마을 배움터 네 곳(과학·수학·사회·국어)에 새로 넣은 주제 12개의 문항 240개만 모은다.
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

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(base.ROOT, "docs", "review", "교사_검수_목록_3.9.0.xlsx")
FONT = base.FONT

NEW_TOPICS = [
    "ds_s1_animals", "ds_s2_adapt", "ds_s3_heat",
    "ds_m1_length", "ds_m2_volume", "ds_m3_average",
    "ds_c1_water", "ds_c2_env", "ds_c3_earth",
    "ds_l1_modifier", "ds_l2_feeling", "ds_l3_explain",
]
# 독립 AI 검토(docs/review/ai_review_desert/검토_기록.md)가 고치지 않고 사람 판단으로 남긴 것
CHECKS = [
    ("ds_s1_animals_18 · ds_s2_adapt_01 · 07 · ds_s3_heat", "곤충 다리 6개, 낙타 혹·발가락, 대류·전도 낱말이 그 학년 교과서 순서와 맞는지."),
    ("ds_s3_heat_02", "새 오답 '지온(땅의 온도)'이 5~6학년에게 낯선 말인지, 다른 보기로 바꿀지."),
    ("ds_s3_heat_07", "기온을 재는 높이 '어른 가슴 높이'를 교과서 표현과 맞출지."),
    ("ds_m2_volume_01", "단위 바꾸기 해설을 '2 L는 2000 mL'처럼 예로 바꾼 표현이 교과서 흐름과 맞는지."),
    ("ds_c2_env_07 · 18 · ds_c3_earth_14 · ds_c1_water_06 · 16", "계산 문항을 '목록에서 알맞은 것 세기'로 바꿨어요. 글이 길어(100자 안팎) 읽기 부담이 없는지."),
    ("ds_c2_env (오아시스 마을)", "대추야자·흙벽돌·낙타를 사막의 일반적인 생활 예로 썼어요. 특정 나라·민족의 고정관념으로 읽히지 않는지."),
    ("ds_l1_modifier_09 · 17 · 19", "'모래 언덕'처럼 이름씨가 꾸미는 경우를 문장 안에서 판단하게 고쳤어요. 다루는 방식이 맞는지."),
    ("ds_l2_feeling", "감정 낱말(놀라워요·다짐하는 마음·후련해요 등)이 3~4학년 교과서 감정 낱말과 맞는지. 인물 이름 '하랑'."),
    ("ds_l3_explain", "짜임 이름(나열·시간 순서·비교와 대조·원인과 결과)과 정리 틀 이름(벤 다이어그램·순서도)이 지금 교과서와 같은지."),
    ("ds_m3_average", "평균과 가능성(5~6학년)의 '확실하다·반반이다·불가능하다' 표현과 가능성을 수 0·1/2·1로 나타내는 방식이 교과서와 같은지."),
]


def topic_index():
    out = base.topic_index()
    for f in base.load("packs/desert_town/facilities.json"):
        for t in f.get("topics", []):
            out[t["id"]] = dict(t, facility=f["name"], facility_id=f["id"])
    return out


def new_questions():
    out = []
    for rel in base.pack_files("desert_town", "questions"):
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

    ws = wb.create_sheet("새 문항(3.9.0)")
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
                            "3.9.0에서 새로 넣은 문항 %d개. 보기별 이유의 번호는 보기 칸 번호와 같다." % len(rows))
    summary.append((ws.title, "N", last, "3"))

    g = guide
    g.column_dimensions["A"].width = 26
    for col in "BCDEFG":
        g.column_dimensions[col].width = 12
    g["A1"] = "MIND QUEST 3.9.0 교사 검수 목록(사막 마을)"
    g["A1"].font = Font(name=FONT, size=14, bold=True)
    notes = [
        "3.9.0에서 사막 마을 배움터 네 곳에 새로 넣은 주제의 문항만 모았어요. 콘텐츠 JSON에서 자동으로 만들었어요(tools/make_review_list_390.py).",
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
