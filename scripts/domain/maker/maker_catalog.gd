class_name MakerCatalog
extends RefCounted
## 모험 섬 공방(M1, docs/maker/PLAN_MAKER.md, ADR-023)의 고정 표: 섬 크기·시작 땅·과목·제목 낱말·놓을 거리 종류·한도.
## 파일(.mqisle)에는 이 표의 **번호**만 적힌다. 그래서 순서를 바꾸거나 중간을 지우면 안 된다(끝에 더하기만).
## 자동 로드에 기대지 않아 단위 시험에서 바로 쓴다.

## 섬 크기(가로·세로 칸). 파일에는 칸 수 그대로 적는다.
const SIZES := [32, 48, 64]
const SIZE_NAMES := ["작은 섬", "보통 섬", "큰 섬"]
## 섬 높이(칸). 0층 흙·1층 잔디 위 2층부터 걷는다(탐험 섬과 같음).
const HEIGHT := 24
const WALK_Y := 2
## 안개 바다 높이(탐험 섬과 같음)
const FOG_Y := 0.6

## 시작 땅(번호 = 파일 값)
const GROUND_SEA := 0
const GROUND_FLAT := 1
const GROUND_HILLS := 2
const GROUND_LAND := 3
const GROUND_NAMES := ["빈 바다", "평평한 풀밭", "언덕 섬", "내 땅에서 떠 오기"]

## 과목(번호 = 파일 값). 흐림이 문제는 노는 아이의 학년군으로 나오고, 만든 아이는 과목만 고른다(A7).
const SUBJECTS := ["math", "digital", "science", "mix"]
const SUBJECT_NAMES := ["수학", "디지털", "과학", "섞기"]

## 내 섬 개수(ADR-012의 종류별 12개와 같음). 가득 차면 아이가 지울 섬을 고른다(자동 삭제 없음).
const MAX_MAPS := 12
## M5 나누기: 받은 섬 한도, 친구 섬 처음 깨기 보상(코인)·하루 횟수(§7, OD-M08 A)
const MAX_RECEIVED := 30
const FRIEND_COINS := 10
const FRIEND_DAILY := 3
## 채우기 상자 한 번에 바꿀 수 있는 칸
const MAX_FILL := 4096
## 되돌리기 횟수(내 집 배치와 같음)
const UNDO_MAX := 20

## 공방에서 쓰지 않는 블록: 단단한 바닥(놓을 수 없음), 묘목(자람), 순간이동 문 블록(내 땅 기능).
const NO_BLOCKS := ["bedrock", "sapling", "portal"]

## 제목 낱말(§6.3). 자유 입력이 없어 이름·번호·연락처가 들어갈 수 없다. 끝에 더하기만 한다.
const WORDS_A := [
	"반짝이는", "신나는", "조용한", "커다란", "작은", "무지개", "구름 위", "비밀의", "용감한", "졸린",
	"노래하는", "춤추는", "따뜻한", "시원한", "푸른", "빨간", "노란", "초록", "보라", "하얀",
	"별빛", "달빛", "햇살", "바람 부는", "눈 내리는", "꽃피는", "숨겨진", "둥근", "높은", "깊은",
	"즐거운", "수수께끼", "꼬불꼬불", "흔들흔들", "반가운", "포근한", "씩씩한", "행운의", "마법", "새싹",
]
const WORDS_B := [
	"섬", "동굴", "숲", "언덕", "바다", "다리", "탑", "성", "정원", "마을",
	"계곡", "폭포", "사막", "들판", "호수", "길", "미로", "놀이터", "공원", "산",
	"구름", "하늘", "기차역", "항구", "등대", "도서관", "실험실", "공장", "우주", "별나라",
	"얼음 나라", "버섯 마을", "꽃밭", "과자 나라", "블록 성", "나무 집", "강", "바위산", "연못", "섬마을",
]
const WORDS_C := ["대모험", "탐험", "여행", "놀이", "수수께끼", "길 찾기", "산책", "보물찾기", "도전", "이야기"]

## 놓을 거리 종류(번호 = 파일 값, 0은 없음). M2 이후 단계에서 규칙과 놀이가 붙는다.
const P_START := 1
const P_GOAL := 2
const P_LAMP := 3
const P_ENEMY := 4
const P_GATE := 5
const P_CHEST := 6
const P_SIGN := 7
const P_THORN := 8
const P_FOG_BALL := 9
const P_CLOUD := 10
const P_BOSS_DOOR := 11
const P_PORTAL := 12
const PIECE_KINDS := 12


static func size_index(size: int) -> int:
	return SIZES.find(size)


static func valid_title(t) -> bool:
	if typeof(t) != TYPE_ARRAY or t.size() != 3:
		return false
	for i in 3:
		if not (typeof(t[i]) in [TYPE_INT, TYPE_FLOAT]):
			return false
	return int(t[0]) >= 0 and int(t[0]) < WORDS_A.size() and int(t[1]) >= 0 and int(t[1]) < WORDS_B.size() \
		and int(t[2]) >= 0 and int(t[2]) < WORDS_C.size()


## 낱말 번호 세 개 → "반짝이는 동굴 대모험". 틀린 번호면 "이름 없는 섬".
static func title_text(t) -> String:
	if not valid_title(t):
		return "이름 없는 섬"
	return "%s %s %s" % [WORDS_A[int(t[0])], WORDS_B[int(t[1])], WORDS_C[int(t[2])]]


## 공방에서 처음부터 쓰는 블록인가(처음 땅·기본 블록). 그 밖의 블록은 내 땅에서 연 것만.
static func starter_block(def: Dictionary) -> bool:
	return String(def.get("unlock", "")) in ["start", "dig"]


## 공방 블록 판: 놓을 수 있고 공방에서 빼지 않은 블록 가운데 처음부터 쓰는 것과 연 것. 번호 순서.
static func palette(types: BlockTypes, unlocked: Array) -> Array:
	var out: Array = []
	for num in types.ids.size():
		var id := types.ids[num]
		if id == "" or NO_BLOCKS.has(id) or types.placeable[num] != 1:
			continue
		if starter_block(types.def(id)) or unlocked.has(id):
			out.append(id)
	return out


## 파일에 적힌 블록 번호를 받아들일 수 있는가(받은 섬 검사): 알고, 놓을 수 있고, 공방에서 빼지 않은 블록.
## 연 블록인지는 보지 않는다(받은 섬은 내가 아직 열지 않은 블록이 있어도 놀 수 있음, §6.2).
static func block_ok(types: BlockTypes, num: int) -> bool:
	if num == 0:
		return true
	if not types.has(num) or types.placeable[num] != 1:
		return false
	return not NO_BLOCKS.has(types.id_of(num))


## 거리 이름(화면용, 번호 = 종류)
const PIECE_NAMES := ["", "시작 자리", "도착 깃발", "등불", "흐림이", "큰 흐림이", "상자", "표지판",
	"가시 덤불", "안개 공 길", "사라지는 구름 발판", "보스 문", "순간이동 문"]
## 거리 판 단추에 쓰는 짧은 이름(긴 이름만)
const PIECE_SHORT := {10: "구름 발판", 12: "순간이동문"}
## 종류별 한 섬 최대(§4). 함정(가시·안개 공·구름)은 셋을 합쳐 TRAP_MAX. 순간이동 문은 거리 하나가 한 쌍(a·b)이라 3.
const PIECE_MAX := {1: 1, 2: 1, 3: 4, 4: 24, 5: 4, 6: 6, 7: 8, 8: 40, 9: 40, 10: 40, 11: 1, 12: 3}
const TRAP_MAX := 40
const TRAPS := [8, 9, 10]
## 흐림이 모습(번호 = n의 아래 두 비트): 섬 1·2·3. 큰 흐림이는 같은 모습의 문지기.
const ENEMY_KINDS := ["hurimi", "hurimi_dots", "hurimi_leaf"]
const GATE_KINDS := ["hurimi_big", "hurimi_dots_big", "hurimi_leaf_big"]
const ENEMY_LOOK_NAMES := ["숫자 흐림이", "깜빡 흐림이", "잎새 흐림이"]
## 보스 문(n = 섬 번호 0·1·2): 그 섬 보스 모습(AdvBoss look)과 이름
const BOSS_LOOKS := ["mungesem", "eolkimi", "owl"]
const BOSS_NAMES := ["뭉게셈", "얽힘이", "졸음 안개 부엉이"]
## 보스 문에서 풀 특별 문제 수(M4: 보스 친구가 내는 문제, 모험 기록은 남지 않음)
const BOSS_QUESTIONS := 3
## 두 점을 눌러 놓는 거리(흐림이 길·안개 공 길·순간이동 문 한 쌍)
const TWO_POINT := [4, 9, 12]
## 길을 따라 움직이는 거리(흐림이·안개 공): a에서 b까지 한 줄
const PATHS := [4, 9]
## 흐림이 길 최대 길이(칸)
const PATH_MAX := 11
## 시작 자리 둘레 이 칸 안에는 흐림이·함정을 놓지 않는다(들어오자마자 맞지 않게)
const START_CLEAR := 3

## 표지판 문장(번호 = n). 끝에 더하기만 한다.
const SIGNS := [
	"이쪽으로 가요!", "점프해서 건너요!", "조심조심 걸어요.", "흐림이 문제를 풀어 봐요.", "등불을 켜요!",
	"보물 상자가 있어요.", "거의 다 왔어요!", "길이 두 갈래예요.", "위로 올라가요.", "아래로 내려가요.",
	"물을 건너요.", "다리를 건너요.", "천천히 가도 괜찮아요.", "잘하고 있어요!", "숨은 길을 찾아봐요.",
	"여기서 쉬어 가요.", "도착 깃발이 보여요!", "뒤를 돌아봐요.", "구름 위를 걸어요.", "가시를 피해요!",
	"친구와 함께 가요.", "높이 높이!", "미로를 빠져나가요.", "다시 해 봐도 돼요.", "멋진 경치예요!",
	"블록 성에 온 것을 환영해요.", "오른쪽을 봐요.", "왼쪽을 봐요.", "문제를 맞히면 길이 열려요.", "끝까지 가 봐요!",
]

## 땅 모양 틀(§3.3). 누른 칸을 바닥 가운데로 짓는다.
const STAMPS := ["hill", "pond", "stairs", "bridge"]
const STAMP_NAMES := ["언덕", "연못", "계단", "다리"]


static func is_trap(k: int) -> bool:
	return TRAPS.has(k)


static func enemy_look(n: int) -> int:
	return clampi(n & 3, 0, ENEMY_KINDS.size() - 1)


## 큰 흐림이 방향: 0 = 남북으로 두 칸(z, z+1), 1 = 동서로 두 칸(x, x+1)
static func gate_axis(n: int) -> int:
	return (n >> 2) & 1


## 이 거리를 쓸 수 있나(A6: 탐험에서 얻은 것만). cleared = 깬 스테이지 id, bosses = 친구가 된 보스의 세계 id.
## 받은 섬을 놀 때는 보지 않는다(내가 아직 못 얻은 거리도 놀 수 있음).
static func piece_open(k: int, n: int, cleared: Array, bosses: Array, has_portal: bool) -> bool:
	var w := enemy_look(n) + 1
	match k:
		P_START, P_GOAL, P_LAMP, P_CHEST, P_SIGN:
			return true
		P_ENEMY:
			return cleared.has("w%d_s1" % w)
		P_GATE:
			return cleared.has("w%d_s3" % w)
		P_THORN:
			return bosses.has("w1")
		P_FOG_BALL:
			return bosses.has("w2")
		P_CLOUD:
			return cleared.has("w2_s1")
		P_BOSS_DOOR:
			return bosses.has("w%d" % clampi(n + 1, 1, 3))
		P_PORTAL:
			return has_portal
	return false


## 닫힌 거리의 여는 방법(화면 안내)
static func piece_hint(k: int, n: int) -> String:
	var isl: String = ["셈셈 들판", "반짝 회로 동굴", "새싹 탐구 숲"][enemy_look(n)]
	match k:
		P_ENEMY:
			return "%s 섬에서 첫 등불을 켜면 쓸 수 있어요." % isl
		P_GATE:
			return "%s 섬에서 세 번째 등불을 켜면 쓸 수 있어요." % isl
		P_THORN:
			return "셈셈 들판 보스와 친구가 되면 쓸 수 있어요."
		P_FOG_BALL:
			return "반짝 회로 동굴 보스와 친구가 되면 쓸 수 있어요."
		P_CLOUD:
			return "반짝 회로 동굴 섬에서 첫 등불을 켜면 쓸 수 있어요."
		P_BOSS_DOOR:
			return "그 섬 보스와 친구가 되면 쓸 수 있어요."
		P_PORTAL:
			return "내 땅에서 순간이동 문을 얻으면 쓸 수 있어요."
	return ""
