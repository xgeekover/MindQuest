#!/usr/bin/env python3
"""초기 정적 콘텐츠(facilities/items/achievements/missions/npcs/minigames) 시드 생성기.

생성 후에는 content/*.json 이 원본이다. 운영 중 수정은 JSON을 직접 고친다.
사용: python3 tools/authoring/build_static_content.py <project_root>
"""
import json, sys, os

def josa_eul(word):
    """받침이 있으면 '을', 없으면 '를'."""
    ch = word[-1]
    code = ord(ch) - 0xAC00
    if 0 <= code < 11172:
        return "을" if code % 28 else "를"
    return "을(를)"



root = sys.argv[1] if len(sys.argv) > 1 else "."
out = os.path.join(root, "content")

def T(tid, band, name, gen=False, goal=""):
    return {"id": tid, "band": band, "name": name, "generator": gen, "goal": goal}

facilities = [
  {"id": "math", "name": "수학 아카데미", "color": "#4F8EF7", "pos": [0, -22], "teacher": "npc_math",
   "desc": "연산, 도형, 논리를 배우는 곳이에요.",
   "topics": [
     T("m1_addsub", 1, "덧셈과 뺄셈", True, "두 자리 수 범위에서 덧셈과 뺄셈을 해요."),
     T("m1_multable", 1, "곱셈구구", True, "2단부터 9단까지 곱셈구구를 익혀요."),
     T("m1_shapes", 1, "여러 가지 모양", False, "삼각형, 사각형, 원을 구별해요."),
     T("m1_pattern", 1, "규칙 찾기", True, "수의 배열에서 규칙을 찾아요."),
     T("m1_clock", 1, "시각 읽기", True, "몇 시 몇 분인지 읽어요."),
     T("m2_bigops", 2, "세 자리 수 계산", True, "받아올림·받아내림이 있는 계산을 해요."),
     T("m2_muldiv", 2, "곱셈과 나눗셈", True, "곱셈과 나머지가 있는 나눗셈을 해요."),
     T("m2_fraction", 2, "분수와 소수", True, "분수의 크기를 비교하고 소수를 알아요."),
     T("m2_angles", 2, "각과 삼각형·사각형", True, "각의 종류와 도형의 각을 알아요."),
     T("m2_logic", 2, "규칙과 대응", True, "두 양 사이의 대응 관계를 찾아요."),
     T("m3_factor", 3, "약수와 배수", True, "최대공약수와 최소공배수를 구해요."),
     T("m3_fracops", 3, "분수의 계산", True, "분수의 덧셈·뺄셈·곱셈을 해요."),
     T("m3_ratio", 3, "비와 비율", True, "비율과 백분율, 비례식을 알아요."),
     T("m3_area", 3, "넓이 구하기", True, "여러 도형의 넓이를 구해요."),
     T("m3_mixed", 3, "혼합 계산", True, "계산 순서를 지켜 계산해요."),
   ]},
  {"id": "digital", "name": "디지털 센터", "color": "#22B8CF", "pos": [19, -11], "teacher": "npc_digital",
   "desc": "컴퓨터, 파일, 검색, 보안, 인공지능, 디지털 예절을 배워요.",
   "topics": [
     T("d1_pc", 1, "컴퓨터와 친해지기"), T("d1_privacy", 1, "나의 정보 지키기"),
     T("d1_habit", 1, "바른 사용 습관"), T("d1_manners", 1, "고운 말 쓰기"),
     T("d2_files", 2, "파일과 폴더"), T("d2_search", 2, "검색하기"),
     T("d2_password", 2, "안전한 비밀번호"), T("d2_cyber", 2, "사이버 폭력 대처"),
     T("d3_ai", 3, "인공지능 이해"), T("d3_infocheck", 3, "정보의 신뢰성"),
     T("d3_copyright", 3, "저작권"), T("d3_security", 3, "피싱과 악성코드"),
     T("d3_algorithm", 3, "알고리즘과 코딩"),
   ]},
  {"id": "science", "name": "과학 연구소", "color": "#2EB872", "pos": [19, 11], "teacher": "npc_science",
   "desc": "생명, 환경, 물질, 에너지를 실험으로 알아봐요.",
   "topics": [
     T("s1_living", 1, "동물과 식물"), T("s1_season", 1, "계절과 날씨"),
     T("s1_materials", 1, "물건의 재료"), T("s1_safety", 1, "안전한 관찰"),
     T("s2_lifecycle", 2, "동물의 한살이"), T("s2_states", 2, "고체·액체·기체"),
     T("s2_magnet", 2, "자석의 이용"), T("s2_earth", 2, "지표와 물의 여행"), T("s2_tools", 2, "실험 도구"),
     T("s3_ecosystem", 3, "생태계와 환경"), T("s3_solution", 3, "용해·산과 염기"),
     T("s3_electric", 3, "전기의 이용"), T("s3_body", 3, "우리 몸의 구조"), T("s3_space", 3, "태양계와 별"),
   ]},
  {"id": "library", "name": "국어 도서관", "color": "#F2A93B", "pos": [0, 22], "teacher": "npc_library",
   "desc": "낱말, 읽기, 글쓰기를 연습해요.",
   "topics": [
     T("l1_words", 1, "낱말과 받침"), T("l1_opposite", 1, "뜻이 반대인 낱말"),
     T("l1_marks", 1, "문장 부호"), T("l1_reading", 1, "짧은 글 읽기"),
     T("l2_mimetic", 2, "흉내 내는 말·높임 표현"), T("l2_mainidea", 2, "중심 생각 찾기"),
     T("l2_spelling", 2, "맞춤법"), T("l2_writing", 2, "문단과 글의 순서"),
     T("l3_proverb", 3, "속담과 관용 표현"), T("l3_factopinion", 3, "사실과 의견"),
     T("l3_spelling", 3, "헷갈리는 맞춤법"), T("l3_argument", 3, "주장하는 글"),
   ]},
  {"id": "museum", "name": "역사 박물관", "color": "#A86ED8", "pos": [-19, 11], "teacher": "npc_museum",
   "desc": "역사, 지리, 사회, 경제를 탐험해요.",
   "topics": [
     T("h1_holiday", 1, "가족과 명절"), T("h1_town", 1, "우리 동네 장소"),
     T("h1_rules", 1, "함께 지키는 약속"), T("h1_money", 1, "물건과 돈"),
     T("h2_map", 2, "지도 읽기"), T("h2_heritage", 2, "문화유산"),
     T("h2_economy", 2, "생산과 소비"), T("h2_community", 2, "주민 참여와 공공 기관"),
     T("h3_ancient", 3, "고조선부터 조선까지"), T("h3_modern", 3, "근현대사"),
     T("h3_land", 3, "국토와 기후"), T("h3_market", 3, "시장과 경제"), T("h3_world", 3, "세계 여러 나라"),
   ]},
  {"id": "workshop", "name": "창작 공방", "color": "#F06292", "pos": [-19, -11], "teacher": "npc_workshop",
   "desc": "그림, 디자인, 음악, 애니메이션을 만들어요.",
   "topics": [
     T("w1_colors", 1, "색 섞기"), T("w1_lines", 1, "점·선·면"),
     T("w1_sound", 1, "소리의 높낮이와 빠르기"), T("w1_instrument", 1, "악기 소리"),
     T("w2_colorwheel", 2, "색상환과 보색"), T("w2_pattern", 2, "무늬와 대칭"),
     T("w2_rhythm", 2, "음표와 박자"), T("w2_anim", 2, "움직임의 원리"),
     T("w3_perspective", 3, "원근과 구도"), T("w3_design", 3, "픽토그램과 디자인"),
     T("w3_music", 3, "박자표와 셈여림"), T("w3_anim", 3, "프레임과 키프레임"),
   ]},
]

minigames = [
  {"id": "mg_calc_rush", "facility": "math", "kind": "minigame", "name": "연산 레이스", "icon": "🏁",
   "desc": "계산을 척척! 몇 문제를 맞힐 수 있을까요?", "script": "res://scripts/ui/minigames/calc_rush.gd", "bands": [1, 2, 3]},
  {"id": "mg_shape_hunt", "facility": "math", "kind": "minigame", "name": "도형 탐정", "icon": "🔍",
   "desc": "숨어 있는 도형을 모두 찾아요.", "script": "res://scripts/ui/minigames/shape_hunt.gd", "bands": [1, 2, 3]},
  {"id": "mg_pattern_train", "facility": "math", "kind": "minigame", "name": "규칙 기차", "icon": "🚂",
   "desc": "기차 칸의 규칙을 찾아 빈칸을 채워요.", "script": "res://scripts/ui/minigames/pattern_train.gd", "bands": [1, 2, 3]},
  {"id": "mg_number_line", "facility": "math", "kind": "minigame", "name": "수직선 점프", "icon": "📏",
   "desc": "수를 수직선의 알맞은 자리에 놓아요.", "script": "res://scripts/ui/minigames/number_line.gd", "bands": [1, 2, 3]},
  {"id": "mg_file_sort", "facility": "digital", "kind": "minigame", "name": "폴더 정리왕", "icon": "📁",
   "desc": "파일을 알맞은 폴더에 정리해요.", "script": "res://scripts/ui/minigames/file_sort.gd", "bands": [1, 2, 3]},
  {"id": "mg_password", "facility": "digital", "kind": "minigame", "name": "비밀번호 성 쌓기", "icon": "🏰",
   "desc": "안전한 비밀번호로 성을 튼튼하게 지켜요.", "script": "res://scripts/ui/minigames/password_castle.gd", "bands": [1, 2, 3]},
  {"id": "mg_search", "facility": "digital", "kind": "minigame", "name": "검색 탐정", "icon": "🕵️",
   "desc": "알맞은 검색어와 믿을 만한 정보를 골라요.", "script": "res://scripts/ui/minigames/search_detective.gd", "bands": [1, 2, 3]},
  {"id": "mg_phishing", "facility": "digital", "kind": "minigame", "name": "수상한 메시지 감별사", "icon": "🛡️",
   "desc": "안전한 메시지와 위험한 메시지를 가려내요.", "script": "res://scripts/ui/minigames/phishing_check.gd", "bands": [1, 2, 3]},
  {"id": "act_lab", "facility": "science", "kind": "minigame", "name": "실험실", "icon": "🧪",
   "desc": "직접 실험하며 과학 원리를 확인해요.", "script": "res://scripts/ui/activities/science_lab.gd", "bands": [1, 2, 3]},
  {"id": "act_timeline", "facility": "museum", "kind": "minigame", "name": "연표 맞추기", "icon": "📜",
   "desc": "일이 일어난 순서대로 카드를 놓아요.", "script": "res://scripts/ui/activities/timeline.gd", "bands": [1, 2, 3]},
  {"id": "act_wordpuzzle", "facility": "library", "kind": "minigame", "name": "낱말 조각 맞추기", "icon": "🧩",
   "desc": "글자 조각을 모아 낱말을 완성해요.", "script": "res://scripts/ui/activities/word_puzzle.gd", "bands": [1, 2, 3]},
  {"id": "act_paint", "facility": "workshop", "kind": "creation", "name": "그림판", "icon": "🎨",
   "desc": "자유롭게 그림을 그리고 저장해요.", "script": "res://scripts/ui/activities/paint_pad.gd", "bands": [1, 2, 3]},
  {"id": "act_music", "facility": "workshop", "kind": "creation", "name": "작곡 패드", "icon": "🎵",
   "desc": "칸을 눌러 나만의 멜로디를 만들어요.", "script": "res://scripts/ui/activities/music_pad.gd", "bands": [1, 2, 3]},
  {"id": "act_flipbook", "facility": "workshop", "kind": "creation", "name": "플립북 만들기", "icon": "🎞️",
   "desc": "4장의 그림으로 움직이는 애니메이션을 만들어요.", "script": "res://scripts/ui/activities/flipbook.gd", "bands": [1, 2, 3]},
  {"id": "act_figure", "facility": "workshop", "kind": "creation", "name": "블록 친구 만들기", "icon": "🧱",
   "desc": "작은 색 블록을 쌓아 같이 다닐 친구를 만들어요.", "script": "res://scripts/ui/activities/figure_builder.gd", "bands": [1, 2, 3]},
]

def I(iid, kind, name, price, params=None, level=1):
    return {"id": iid, "kind": kind, "name": name, "price": price, "params": params or {}, "level": level}

items = [
  I("hat_cap", "hat", "캡 모자", 30, {"model": "cap", "color": "#e85d5d"}),
  I("hat_beanie", "hat", "털모자", 40, {"model": "beanie", "color": "#5d8de8"}),
  I("hat_flower", "hat", "꽃 머리띠", 60, {"model": "flower", "color": "#f48fb1"}),
  I("hat_helmet", "hat", "탐험 헬멧", 90, {"model": "helmet", "color": "#e8c35d"}),
  I("hat_wizard", "hat", "마법사 모자", 150, {"model": "wizard", "color": "#7e57c2"}, 5),
  I("hat_crown", "hat", "왕관", 200, {"model": "crown", "color": "#ffd54f"}, 8),
  I("hat_grad", "hat", "학사모", 300, {"model": "grad", "color": "#263238"}, 12),
  I("outfit_red", "outfit", "빨간 옷", 30, {"color": "#e85d5d"}),
  I("outfit_green", "outfit", "초록 옷", 30, {"color": "#4caf50"}),
  I("outfit_yellow", "outfit", "노란 옷", 30, {"color": "#f5c542"}),
  I("outfit_purple", "outfit", "보라 옷", 40, {"color": "#9c6ade"}),
  I("outfit_navy", "outfit", "남색 옷", 40, {"color": "#2c3e75"}),
  I("outfit_mint", "outfit", "민트 옷", 50, {"color": "#6fd6c0"}),
  I("hair_pink", "hair", "분홍 머리", 40, {"color": "#f48fb1"}),
  I("hair_blue", "hair", "파란 머리", 40, {"color": "#64b5f6"}),
  I("hair_silver", "hair", "은빛 머리", 60, {"color": "#cfd8dc"}),
  I("pet_bird", "pet", "짹짹이", 100, {"model": "bird", "color": "#ffca28"}),
  I("pet_puppy", "pet", "멍멍이", 120, {"model": "puppy", "color": "#c69c6d"}),
  I("pet_kitty", "pet", "야옹이", 120, {"model": "kitty", "color": "#9e9e9e"}),
  I("pet_robot", "pet", "꼬마 로봇", 250, {"model": "robot", "color": "#90caf9"}, 10),
  I("decor_bench", "decor", "벤치", 40, {"model": "bench"}),
  I("decor_flowerbed", "decor", "꽃밭", 50, {"model": "flowerbed"}),
  I("decor_lamp", "decor", "가로등", 60, {"model": "lamp"}),
  I("decor_tree", "decor", "벚나무", 70, {"model": "cherry"}),
  I("decor_snowman", "decor", "눈사람", 80, {"model": "snowman"}),
  I("decor_balloon", "decor", "풍선 아치", 90, {"model": "balloon"}),
  I("decor_swing", "decor", "그네", 120, {"model": "swing"}),
  I("decor_telescope", "decor", "망원경", 150, {"model": "telescope"}),
  I("decor_fountain", "decor", "분수대", 200, {"model": "fountain"}, 5),
  I("decor_statue", "decor", "지식 동상", 300, {"model": "statue"}, 10),
]

def A(aid, name, desc, goal, kind="stat", stat=None, coins=20, **kw):
    d = {"id": aid, "name": name, "desc": desc, "kind": kind, "goal": goal, "coins": coins}
    if stat: d["stat"] = stat
    d.update(kw)
    return d

achievements = [
  A("first_answer", "첫걸음", "처음으로 문제를 풀었어요.", 1, stat="answers", coins=10),
  A("answers_50", "꾸준한 탐험가", "문제를 50개 풀었어요.", 50, stat="answers"),
  A("answers_200", "지식 수집가", "문제를 200개 풀었어요.", 200, stat="answers", coins=50),
  A("answers_500", "지식의 달인", "문제를 500개 풀었어요.", 500, stat="answers", coins=100),
  A("correct_100", "정답 100개", "정답을 100개 맞혔어요.", 100, stat="correct", coins=40),
  A("sessions_10", "학습 습관", "학습을 10번 끝까지 마쳤어요.", 10, stat="sessions", coins=30),
  A("perfect_1", "만점!", "한 번의 학습에서 모두 맞혔어요.", 1, stat="perfect_sessions", coins=20),
  A("perfect_10", "만점 수집가", "만점을 10번 받았어요.", 10, stat="perfect_sessions", coins=60),
  A("hints_10", "도움 받기 달인", "힌트를 10번 활용했어요. 모르면 도움을 받는 것도 실력이에요!", 10, stat="hints", coins=15),
  A("minigames_10", "놀이 탐험가", "미니게임을 10번 했어요.", 10, stat="minigames", coins=30),
  A("minigame_kinds_8", "만능 플레이어", "서로 다른 미니게임·활동 8가지를 해 봤어요.", 8, kind="minigame_kinds", coins=50),
  A("creations_5", "꼬마 예술가", "창작 활동을 5번 완성했어요.", 5, stat="creations", coins=30),
  A("purchases_5", "멋쟁이", "상점에서 물건을 5번 샀어요.", 5, stat="purchases", coins=20),
  A("level_5", "레벨 5", "레벨 5가 되었어요.", 5, kind="level", coins=30),
  A("level_10", "레벨 10", "레벨 10이 되었어요.", 10, kind="level", coins=50),
  A("level_20", "레벨 20", "레벨 20이 되었어요.", 20, kind="level", coins=100),
  A("codex_10", "도감 10장", "지식 도감 카드를 10장 모았어요.", 10, kind="codex", coins=30),
  A("codex_30", "도감 30장", "지식 도감 카드를 30장 모았어요.", 30, kind="codex", coins=80),
  A("stars3_5", "별 부자", "별 3개 주제를 5개 만들었어요.", 5, kind="stars3", coins=60),
]
for f in facilities:
    achievements.append(A("restore_%s" % f["id"], "%s 완전 복구" % f["name"], "%s%s 3단계까지 복구했어요." % (f["name"], josa_eul(f["name"])), 3,
                          kind="facility_stage", facility=f["id"], coins=80))
achievements.append(A("town_shining", "빛나는 마을", "마을 등급이 '빛나는 마을'이 되었어요.", 12, kind="stage_sum", coins=150))

missions = {
  "main": [
    {"id": "main_tutorial", "title": "미미와 인사하기", "desc": "안내 로봇 미미와 이야기하고 튜토리얼을 마쳐요.", "check": {"type": "tutorial"}, "exp": 30, "coins": 30, "target": "npc_mimi"},
    {"id": "main_math", "title": "수학 아카데미 불 켜기", "desc": "수학 아카데미에서 별을 모아 1단계로 복구해요.", "check": {"type": "facility_stage", "facility": "math", "stage": 1}, "exp": 60, "coins": 40, "target": "math"},
    {"id": "main_digital", "title": "디지털 센터 다시 켜기", "desc": "디지털 센터를 1단계로 복구해요.", "check": {"type": "facility_stage", "facility": "digital", "stage": 1}, "exp": 60, "coins": 40, "target": "digital"},
    {"id": "main_science", "title": "과학 연구소 깨우기", "desc": "과학 연구소를 1단계로 복구해요.", "check": {"type": "facility_stage", "facility": "science", "stage": 1}, "exp": 60, "coins": 40, "target": "science"},
    {"id": "main_library", "title": "국어 도서관 문 열기", "desc": "국어 도서관을 1단계로 복구해요.", "check": {"type": "facility_stage", "facility": "library", "stage": 1}, "exp": 60, "coins": 40, "target": "library"},
    {"id": "main_museum", "title": "역사 박물관 불 밝히기", "desc": "역사 박물관을 1단계로 복구해요.", "check": {"type": "facility_stage", "facility": "museum", "stage": 1}, "exp": 60, "coins": 40, "target": "museum"},
    {"id": "main_workshop", "title": "창작 공방 다시 열기", "desc": "창작 공방을 1단계로 복구해요.", "check": {"type": "facility_stage", "facility": "workshop", "stage": 1}, "exp": 60, "coins": 40, "target": "workshop"},
    {"id": "main_all2", "title": "마을에 활기 불어넣기", "desc": "모든 시설을 2단계까지 복구해요.", "check": {"type": "all_stage", "stage": 2}, "exp": 150, "coins": 100},
    {"id": "main_shining", "title": "빛나는 마을 만들기", "desc": "마을 등급을 '빛나는 마을'로 올려요.", "check": {"type": "town_grade", "index": 3}, "exp": 200, "coins": 150},
    {"id": "main_city", "title": "지식의 도시 완성", "desc": "모든 시설을 3단계까지 복구해요.", "check": {"type": "all_stage", "stage": 3}, "exp": 300, "coins": 300},
  ],
  "daily_pool": [
    {"id": "d_answer10", "title": "문제 10개 풀기", "stat": "answers", "goal": 10, "exp": 30, "coins": 20},
    {"id": "d_correct8", "title": "정답 8개 맞히기", "stat": "correct", "goal": 8, "exp": 30, "coins": 20},
    {"id": "d_session2", "title": "학습 2번 끝까지 하기", "stat": "sessions", "goal": 2, "exp": 30, "coins": 20},
    {"id": "d_minigame2", "title": "미니게임 2번 하기", "stat": "minigames", "goal": 2, "exp": 30, "coins": 20},
    {"id": "d_creation1", "title": "창작 활동 1번 하기", "stat": "creations", "goal": 1, "exp": 30, "coins": 20},
    {"id": "d_codex1", "title": "새 도감 카드 1장 모으기", "stat": "codex", "goal": 1, "exp": 40, "coins": 25},
    {"id": "d_perfect1", "title": "만점 1번 받기", "stat": "perfect_sessions", "goal": 1, "exp": 40, "coins": 25},
  ],
}

def L(a, b, c):
    return {"1": a, "2": b, "3": c}

npcs = [
  {"id": "npc_mimi", "name": "미미", "role": "안내 로봇", "kind": "robot", "color": "#90caf9", "pos": [3, 4], "wander": 0,
   "lines": L(["안녕! 나는 안내 로봇 미미야.", "마을의 불이 꺼졌어. 같이 시설을 고쳐 줄래?", "건물 앞에서 E 키를 누르거나 건물을 클릭하면 들어갈 수 있어."],
              ["반가워! 나는 안내 로봇 미미야.", "MIND TOWN의 지식 등불이 꺼져서 여섯 시설이 멈췄어.", "시설에 들어가 문제를 풀고 별을 모으면 시설이 다시 살아나."],
              ["어서 와, 탐험가! 나는 미미야.", "여섯 시설의 지식 등불을 다시 밝히면 마을이 '지식의 도시'가 될 거야.", "별을 모아 시설을 복구하고, 코인으로 마을을 꾸며 봐."])},
  {"id": "npc_math", "name": "셈 선생님", "role": "수학 아카데미 선생님", "kind": "person", "color": "#4F8EF7", "pos": [0, -15], "wander": 0,
   "lines": L(["수는 우리 친구야!", "천천히 세어 보면 다 풀 수 있어."], ["계산은 자리를 맞추는 게 중요해.", "도형은 변과 꼭짓점을 세어 보렴."], ["규칙을 찾으면 어려운 문제도 쉬워진단다.", "분수는 통분과 약분만 기억하면 돼."])},
  {"id": "npc_digital", "name": "픽셀 선생님", "role": "디지털 센터 선생님", "kind": "person", "color": "#22B8CF", "pos": [13, -7.5], "wander": 0,
   "lines": L(["컴퓨터는 바른 자세로 사용해요.", "내 이름과 주소는 아무에게나 알려 주면 안 돼요."], ["비밀번호는 길고 복잡할수록 안전해요.", "검색어는 짧고 정확하게!"], ["인터넷 정보는 출처를 꼭 확인해요.", "인공지능도 틀릴 수 있어요. 사실인지 확인하는 습관!"])},
  {"id": "npc_science", "name": "새싹 박사", "role": "과학 연구소 박사", "kind": "person", "color": "#2EB872", "pos": [13, 7.5], "wander": 0,
   "lines": L(["자연을 자세히 관찰해 볼까?", "실험할 때는 어른과 함께, 안전하게!"], ["물질은 고체, 액체, 기체로 모습을 바꿔.", "자석은 철로 된 물건을 끌어당겨."], ["생태계에서는 모두가 연결되어 있어.", "전기 회로는 끊긴 곳이 없어야 불이 켜져."])},
  {"id": "npc_library", "name": "글벗 사서", "role": "국어 도서관 사서", "kind": "person", "color": "#F2A93B", "pos": [0, 15], "wander": 0,
   "lines": L(["책을 읽으면 마음이 쑥쑥 자라요.", "문장 끝에는 문장 부호를 붙여요."], ["글의 중심 생각을 찾아볼까요?", "맞춤법을 지키면 뜻이 잘 전달돼요."], ["사실과 의견을 구별하며 읽어요.", "주장에는 알맞은 근거가 필요해요."])},
  {"id": "npc_museum", "name": "시간 큐레이터", "role": "역사 박물관 큐레이터", "kind": "person", "color": "#A86ED8", "pos": [-13, 7.5], "wander": 0,
   "lines": L(["설날과 추석은 우리의 큰 명절이란다.", "약속을 지키면 모두가 행복해."], ["지도에서 방위표를 먼저 찾아보렴.", "문화유산은 모두 함께 지켜야 해."], ["역사는 시간의 순서대로 이어져 있지.", "우리 국토는 산이 많고 삼면이 바다란다."])},
  {"id": "npc_workshop", "name": "물감 작가", "role": "창작 공방 작가", "kind": "person", "color": "#F06292", "pos": [-13, -7.5], "wander": 0,
   "lines": L(["색을 섞으면 새로운 색이 생겨!", "소리도 높고 낮은 게 있어."], ["보색을 나란히 두면 서로를 돋보이게 해.", "박자에 맞춰 손뼉을 쳐 볼까?"], ["가까운 것은 크게, 먼 것은 작게 그려.", "애니메이션은 조금씩 다른 그림을 빠르게 보여 주는 거야."])},
  {"id": "npc_bori", "name": "보리", "role": "빵집 주인", "kind": "person", "color": "#c69c6d", "pos": [-6, 2], "wander": 5,
   "lines": L(["빵 냄새 좋지?", "오늘도 힘내!"], ["시설이 고쳐지니 손님이 늘었어.", "열심히 공부하는구나!"], ["마을이 점점 밝아지고 있어. 고마워!", "꾸준함이 최고의 비법이란다."])},
  {"id": "npc_daon", "name": "다온", "role": "우편배달부", "kind": "person", "color": "#e57373", "pos": [6, -3], "wander": 7,
   "lines": L(["편지 배달 왔어요!", "길을 건널 땐 좌우를 살펴요."], ["마을 곳곳을 다니다 보면 재미있는 걸 많이 봐.", "상점에서 마을 장식을 살 수 있대."], ["마을을 꾸미면 모두가 즐거워져.", "오늘의 미션은 확인했니?"])},
  {"id": "npc_haram", "name": "하람", "role": "마을 꼬마", "kind": "person", "color": "#ffb74d", "pos": [-3, -6], "wander": 6,
   "lines": L(["같이 놀자!", "나도 문제 풀 줄 알아!"], ["미니게임 해 봤어? 진짜 재밌어!", "도감 카드 몇 장 모았어?"], ["나도 언젠가 지식의 도시를 만들 거야.", "모르는 건 힌트를 보면 돼!"])},
]

def dump(name, data):
    path = os.path.join(out, name)
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=1)
        f.write("\n")

dump("facilities.json", facilities)
dump("minigames.json", minigames)
dump("items.json", items)
dump("achievements.json", achievements)
dump("missions.json", missions)
dump("npcs.json", npcs)
print("static content written:", len(facilities), "facilities,", sum(len(f["topics"]) for f in facilities), "topics")
