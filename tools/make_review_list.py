#!/usr/bin/env python3
"""교사 검수 목록(2.0.0) 만들기.

content/ 의 JSON을 읽어 교사가 검수할 항목을 한 엑셀 파일로 모은다.
    python3 tools/make_review_list.py [출력 경로]
기본 출력: docs/review/교사_검수_목록_2.0.0.xlsx

- 콘텐츠 파일은 읽기만 한다.
- 검수 결과 칸(통과/고침/빼기)과 의견 칸만 비워 두고, 안내 시트의 요약은 COUNTIF 수식으로 센다.
- 학년 배치 확인 목록(GRADE_CHECKS)은 02_CURRICULUM, 07_OPEN_DECISIONS OD-09, PHASE_E4·E7 보고서에 적힌 확인 대상이다.
"""
import json
import os
import sys

from openpyxl import Workbook
from openpyxl.styles import Alignment, Border, Font, PatternFill, Side
from openpyxl.utils import get_column_letter
from openpyxl.worksheet.datavalidation import DataValidation

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
C = os.path.join(ROOT, "content")
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "docs", "review", "교사_검수_목록_2.0.0.xlsx")

FONT = "맑은 고딕"   # 한글 글꼴(Arial에는 한글이 없다)
BAND = {1: "1~2학년", 2: "3~4학년", 3: "5~6학년"}
TYPE = {"choice": "고르기", "ox": "O/X", "order": "순서", "match": "잇기", "number": "숫자 답", "text": "글자 답"}
RESULTS = ["통과", "고침", "빼기"]

GRADE_CHECKS = [
    ("s3_space", "core 과학(과학 연구소)", "태양계와 별. 2.0.0 AI 미리 검수 뒤 5~6 → 3~4학년으로 옮김([4과13-02]·[4과13-03]). 옛 16·19번(북극성 움직임, 6학년 내용)은 4학년 별자리·북극성 문항으로 다시 씀. 교사 확인 필요."),
    ("s3_ecosystem", "core 과학(과학 연구소)", "생태계. 2.0.0 AI 미리 검수 뒤 5~6 → 3~4학년으로 옮김([4과14-01]~[4과14-03]). '생태계 평형'·'포식자' 같은 낱말이 3~4학년에 어려운지 교사 확인 필요."),
    ("p_festival", "E4 프로젝트 '별빛 축제'", "5~6학년 프로젝트. 조사 주제를 태양계에서 전기 회로로 바꾸고 '등불에 불 켜기' 라운드를 넣음. 행성 순서 라운드는 복습으로 남김. 교사 확인 필요."),
]


def load(rel):
    with open(os.path.join(C, rel), encoding="utf-8") as f:
        return json.load(f)


def pack_files(pack, kind):
    man = load("packs/%s/manifest.json" % pack)
    return ["packs/%s/%s" % (pack, r) for r in man.get("files", {}).get(kind, [])]


def has_hangul(s):
    return any("\uac00" <= ch <= "\ud7a3" for ch in s)


# ---------------------------------------------------------------- 데이터 모으기

def topic_index():
    out = {}
    for f in load("facilities.json") + load("packs/knowledge_world/facilities.json"):
        for t in f.get("topics", []):
            out[t["id"]] = dict(t, facility=f["name"], facility_id=f["id"])
    return out


def q_choices(q):
    if q["type"] == "choice":
        return " / ".join("%d) %s" % (i + 1, c) for i, c in enumerate(q.get("choices", [])))
    if q["type"] == "match":
        return "왼쪽: %s · 오른쪽: %s" % (", ".join(p[0] for p in q["answer"]), ", ".join(p[1] for p in q["answer"]))
    if q["type"] == "order":
        return ", ".join(q.get("items", q["answer"]))
    return ""


def q_answer(q):
    a = q["answer"]
    t = q["type"]
    if t == "choice":
        return "%d) %s" % (a + 1, q["choices"][a])
    if t == "order":
        return " → ".join(a)
    if t == "match":
        return ", ".join("%s-%s" % (p[0], p[1]) for p in a)
    if isinstance(a, list):
        return " 또는 ".join(str(x) for x in a)
    return str(a) + (q.get("unit", "") or "")


def question_rows(files, topics, sources):
    rows = []
    for rel in files:
        for q in load(rel)["questions"]:
            t = topics.get(q["topic"], {})
            src = sources.get(q.get("source", t.get("source", "")), {})
            rows.append([
                q["id"], t.get("facility", ""), t.get("name", q["topic"]), BAND.get(t.get("band"), ""),
                q.get("difficulty", ""), TYPE.get(q["type"], q["type"]), q["prompt"], q_choices(q), q_answer(q),
                q.get("explanation", ""), " / ".join(q.get("hints", [])),
                q.get("basis", "") or src.get("curriculum", ""), "", "",
            ])
    return rows


def walk_texts(obj, path=""):
    if isinstance(obj, dict):
        for k, v in obj.items():
            if k.startswith("_") or k in ("cond", "requires", "rewards", "cond_by_band", "params", "id"):
                continue
            yield from walk_texts(v, "%s.%s" % (path, k) if path else k)
    elif isinstance(obj, list):
        for i, v in enumerate(obj):
            yield from walk_texts(v, "%s[%d]" % (path, i))
    elif isinstance(obj, str) and has_hangul(obj):
        yield path, obj


# ---------------------------------------------------------------- 엑셀 쓰기

thin = Side(style="thin", color="BFBFBF")
BORDER = Border(left=thin, right=thin, top=thin, bottom=thin)
HEAD_FILL = PatternFill("solid", start_color="DDEBF7")
INPUT_FILL = PatternFill("solid", start_color="FFF2CC")


def write_table(ws, headers, rows, widths, input_cols, note):
    ws.append([note])
    ws["A1"].font = Font(name=FONT, size=10, italic=True, color="595959")
    ws.append(headers)
    for c in range(1, len(headers) + 1):
        cell = ws.cell(row=2, column=c)
        cell.font = Font(name=FONT, size=10, bold=True)
        cell.fill = HEAD_FILL
        cell.alignment = Alignment(horizontal="center", vertical="center", wrap_text=True)
        cell.border = BORDER
    for r in rows:
        ws.append(r)
    last = ws.max_row
    for row in ws.iter_rows(min_row=3, max_row=last, max_col=len(headers)):
        for cell in row:
            cell.font = Font(name=FONT, size=10)
            cell.alignment = Alignment(vertical="top", wrap_text=True)
            cell.border = BORDER
            if cell.column in input_cols:
                cell.fill = INPUT_FILL
    for i, w in enumerate(widths, start=1):
        ws.column_dimensions[get_column_letter(i)].width = w
    ws.freeze_panes = "B3"
    if last >= 3:
        ws.auto_filter.ref = "A2:%s%d" % (get_column_letter(len(headers)), last)
    if last >= 3 and input_cols:
        ws.auto_filter.ref = "A2:%s%d" % (get_column_letter(len(headers)), last)
        dv = DataValidation(type="list", formula1='"%s"' % ",".join(RESULTS), allow_blank=True)
        dv.error = "통과, 고침, 빼기 중에서 골라 주세요."
        dv.errorTitle = "검수 결과"
        ws.add_data_validation(dv)
        col = get_column_letter(input_cols[0])
        dv.add("%s3:%s%d" % (col, col, last))
    return last


def main():
    topics = topic_index()
    sources = {s["id"]: s for s in load("packs/knowledge_world/sources.json")}
    wb = Workbook()
    guide = wb.active
    guide.title = "안내"
    summary_rows = []   # (시트 이름, 결과 열, 마지막 행, 우선순위)

    Q_HEAD = ["문항 id", "배움터", "주제", "학년군", "난이도", "유형", "문제", "보기", "정답", "해설", "힌트", "교육과정 근거", "검수 결과", "의견"]
    Q_W = [18, 14, 18, 9, 7, 8, 40, 36, 22, 40, 34, 30, 10, 30]

    # 1. 지역 문항(E7)
    ws = wb.create_sheet("지역 문항(E7)")
    rows = question_rows(pack_files("knowledge_world", "questions"), topics, sources)
    last = write_table(ws, Q_HEAD, rows, Q_W, [13, 14],
                       "E7 초록 숲·바닷가 학습소 문항 %d개. OD-09 기본안 A: 이 문항은 교사 검수 뒤에 배포한다." % len(rows))
    summary_rows.append((ws.title, "M", last, "1 (배포 전 필수)"))

    # 2. 학년 배치 확인
    ws = wb.create_sheet("학년 배치 확인")
    rows = []
    projects = {p["id"]: p for p in load("packs/projects/projects.json")}
    for tid, where, why in GRADE_CHECKS:
        if tid in topics:
            t = topics[tid]
            rows.append([tid, where, t["name"], BAND.get(t.get("band"), ""), t.get("goal", ""), why, "", ""])
        elif tid in projects:
            p = projects[tid]
            rows.append([tid, where, p["title"], " · ".join(BAND[b] for b in p.get("band", [])), p.get("desc", ""), why, "", ""])
    for f in load("packs/knowledge_world/facilities.json"):
        for t in f["topics"]:
            src = sources.get(t.get("source", ""), {})
            why = "%s · %s" % (src.get("curriculum", ""), src.get("unit", ""))
            if src.get("note"):
                why += " · " + src["note"]
            rows.append([t["id"], "E7 " + f["name"], t["name"], BAND.get(t.get("band"), ""), t.get("goal", ""), why, "", ""])
    last = write_table(ws, ["id", "어디", "이름", "지금 학년군", "학습 목표·설명", "확인할 점과 근거", "검수 결과", "의견"],
                       rows, [16, 22, 20, 10, 40, 60, 10, 30], [7, 8],
                       "학년군 배치가 맞는지 확인할 항목. '고침'이면 의견에 맞는 학년군을 적어 주세요.")
    summary_rows.append((ws.title, "G", last, "1 (배포 전 필수)"))

    # 3. 지역 카드(E7)
    ws = wb.create_sheet("지역 카드(E7)")
    rows = []
    for c in load("packs/knowledge_world/codex.json"):
        rows.append([c["id"], "도감 카드", topics.get(c.get("topic"), {}).get("name", ""), c["title"], c["body"], "", ""])
    for r in load("packs/knowledge_world/regions.json"):
        rows.append([r["id"], "지역 소개", r["name"], r["name"], r.get("desc", ""), "", ""])
        for m in r["markers"]:
            rows.append([m["id"], "탐험 카드", r["name"], m["title"], m["body"], "", ""])
    for f in load("packs/knowledge_world/facilities.json"):
        g = f.get("guide", {})
        for b, lines in g.get("lines", {}).items():
            rows.append(["%s.guide.%s" % (f["id"], b), "안내 인물 대사", "%s · %s" % (f["name"], g.get("name", "")),
                         BAND.get(int(b), b), "\n".join(lines), "", ""])
    last = write_table(ws, ["id", "종류", "지역·주제", "제목", "내용", "검수 결과", "의견"], rows,
                       [22, 14, 22, 22, 70, 10, 30], [6, 7], "E7 도감 카드, 지역 소개, 돋보기 탐험 카드(보상 없음), 학습소 안내 인물 대사.")
    summary_rows.append((ws.title, "F", last, "1 (배포 전 필수)"))

    # 4. 프로젝트 활동(E4)
    ws = wb.create_sheet("프로젝트 활동(E4)")
    rows = []
    for p in load("packs/projects/projects.json"):
        for i, r in enumerate(p["activity"]["rounds"], start=1):
            if r["kind"] == "order":
                show, ans = ", ".join(r["cards"]), " → ".join(r["cards"])
            else:
                show = " / ".join("%d) %s" % (k + 1, o) for k, o in enumerate(r["options"]))
                ans = "%d) %s" % (r["answer"] + 1, r["options"][r["answer"]])
            rows.append(["%s #%d" % (p["id"], i), p["title"], " · ".join(BAND[b] for b in p["band"]), r.get("title", ""),
                         r.get("prompt", ""), show, ans, r.get("note", ""), "", ""])
    last = write_table(ws, ["라운드", "프로젝트", "학년군", "제목", "문제", "보기·카드", "정답", "설명", "검수 결과", "의견"], rows,
                       [16, 18, 10, 18, 40, 40, 24, 40, 10, 30], [9, 10],
                       "E4 통합 프로젝트의 만들기 라운드. 순서 문제는 카드를 정답 순서대로 적었다(게임에서는 섞여 나온다).")
    summary_rows.append((ws.title, "I", last, "2"))

    # 5. 대사·설명(E2~E6, 2.0.0)
    ws = wb.create_sheet("대사·설명")
    rows = []
    stage = {"town_life": "E2 살아있는 마을", "quest_world": "E3 퀘스트 세계", "projects": "E4 통합 프로젝트",
             "studio": "E5 창작 스튜디오", "character": "E6 캐릭터 생활"}
    for pack, label in stage.items():
        man = load("packs/%s/manifest.json" % pack)
        for kind, rels in man.get("files", {}).items():
            for rel in rels:
                doc = load("packs/%s/%s" % (pack, rel))
                items = doc if isinstance(doc, list) else [doc]
                for it in items:
                    iid = it.get("id", rel) if isinstance(it, dict) else rel
                    for path, text in walk_texts(it):
                        if pack == "projects" and kind == "projects" and path.startswith("activity.rounds"):
                            continue   # 프로젝트 활동 시트에 따로 있다
                        rows.append([label, kind, iid, path, text, "", ""])
    for n in load("npcs.json"):
        for b, lines in n.get("lines_restored", {}).items():
            for i, l in enumerate(lines):
                rows.append(["2.0.0 정리", "npcs", n["id"], "lines_restored.%s[%d]" % (b, i), l, "", ""])
    last = write_table(ws, ["단계", "종류", "항목 id", "자리", "글", "검수 결과", "의견"], rows, [16, 12, 20, 30, 70, 10, 30], [6, 7],
                       "E2~E6과 2.0.0 정리에서 새로 쓴 주민 대사, 부탁, 퀘스트, 프로젝트 안내, 물건 이름·설명, 업적. OD-09 기본안 B: '검수 전'으로 표시하고 배포 중.")
    summary_rows.append((ws.title, "F", last, "2"))

    # 6. 기존 문항(1.x)
    ws = wb.create_sheet("기존 문항(1.x)")
    core = load("manifest.json")["packs"]["core"]["files"]["questions"]
    rows = question_rows(core, topics, sources)
    last = write_table(ws, Q_HEAD, rows, Q_W, [13, 14],
                       "1.x부터 있던 문항 %d개. 이미 공개되어 있고 교사 검수는 아직 없다(Q-01). 수학 생성 문제는 문항 파일이 없어 빠졌다." % len(rows))
    summary_rows.append((ws.title, "M", last, "3"))

    # 7. 출처
    ws = wb.create_sheet("출처")
    rows = []
    for s in load("packs/knowledge_world/sources.json"):
        rows.append([s["id"], s.get("curriculum", ""), s.get("unit", ""), s.get("checked", ""), s.get("note", "")])
    write_table(ws, ["출처 id", "교육과정·자료", "단원", "확인한 날", "메모"], rows, [20, 50, 50, 12, 60], [],
                "E7 문항의 출처. 실제 자료 주소는 docs/02_CURRICULUM.md §2.7에 있다.")

    # 안내 시트
    g = guide
    g.column_dimensions["A"].width = 24
    for col in "BCDEF":
        g.column_dimensions[col].width = 14
    title = Font(name=FONT, size=14, bold=True)
    body = Font(name=FONT, size=10)
    bold = Font(name=FONT, size=10, bold=True)
    g["A1"] = "MIND QUEST 2.0.0 교사 검수 목록"
    g["A1"].font = title
    notes = [
        "이 파일은 게임 속 교육 콘텐츠를 선생님이 확인할 수 있게 모은 목록이에요. 콘텐츠 JSON에서 자동으로 만들었어요(tools/make_review_list.py).",
        "입력하는 곳: 각 시트의 노란 칸 두 개('검수 결과', '의견')만 채워 주세요. 다른 칸은 게임에 들어 있는 내용이라 바꾸지 않아요.",
        "검수 결과: 통과(그대로 써도 됨) / 고침(의견에 고칠 내용) / 빼기(게임에서 뺌) 중 하나를 골라요. 목록에서 고를 수 있어요.",
        "예시: 검수 결과 '고침', 의견 '정답은 맞지만 1~2학년에게 \"헛뿌리\"는 어려워요. \"작은 털 같은 뿌리\"로 바꿔 주세요.'",
        "우선순위 1은 2.0.0을 내보내기 전에 꼭 필요한 검수예요(지역 문항은 OD-09 기본안 A에 따라 검수 뒤 배포).",
    ]
    for i, t in enumerate(notes, start=3):
        g.cell(row=i, column=1, value=t).font = body
        g.merge_cells(start_row=i, start_column=1, end_row=i, end_column=6)
        g.cell(row=i, column=1).alignment = Alignment(wrap_text=True, vertical="top")
        g.row_dimensions[i].height = 30
    hr = 3 + len(notes) + 1
    heads = ["시트", "우선순위", "전체", "통과", "고침", "빼기", "남음"]
    g.column_dimensions["G"].width = 10
    for c, h in enumerate(heads, start=1):
        cell = g.cell(row=hr, column=c, value=h)
        cell.font = bold
        cell.fill = HEAD_FILL
        cell.border = BORDER
        cell.alignment = Alignment(horizontal="center")
    for k, (name, col, last, pri) in enumerate(summary_rows, start=1):
        r = hr + k
        rng = "'%s'!$%s$3:$%s$%d" % (name, col, col, last)
        vals = [name, pri, "=ROWS(%s)" % rng,
                '=COUNTIF(%s,"통과")' % rng, '=COUNTIF(%s,"고침")' % rng, '=COUNTIF(%s,"빼기")' % rng,
                "=C{r}-D{r}-E{r}-F{r}".format(r=r)]
        for c, v in enumerate(vals, start=1):
            cell = g.cell(row=r, column=c, value=v)
            cell.font = body
            cell.border = BORDER
            if c >= 3:
                cell.number_format = "#,##0"
    tr = hr + len(summary_rows) + 1
    g.cell(row=tr, column=1, value="합계").font = bold
    for c in range(3, 8):
        L = get_column_letter(c)
        cell = g.cell(row=tr, column=c, value="=SUM(%s%d:%s%d)" % (L, hr + 1, L, tr - 1))
        cell.font = bold
        cell.number_format = "#,##0"
        cell.border = BORDER
    g.cell(row=tr, column=1).border = BORDER
    g.cell(row=tr, column=2).border = BORDER

    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    wb.save(OUT)
    print(OUT)
    for name, col, last, pri in summary_rows:
        print("%s: %d행 (우선순위 %s)" % (name, last - 2, pri))


if __name__ == "__main__":
    main()
