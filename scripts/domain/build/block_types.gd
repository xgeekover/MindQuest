class_name BlockTypes
extends RefCounted
## 블록 종류 표(W2, ADR-020, docs/world3d/02 §5). 콘텐츠 build_blocks에서 만든다.
## 번호(num) 0은 빈 칸. 번호로 성질을 빨리 찾도록 256칸 배열을 둔다.
## 덩어리 메시·땅 규칙·모터가 함께 쓴다. 자동 로드(Content)에 기대지 않아 단위 시험에서 바로 만들 수 있다.

const AIR := 0
const SHAPE_CUBE := 0
const SHAPE_CROSS := 1
## 모양 블록(W5): 기둥·울타리·창문·격자. 작은 상자들로 그리지만 십자 모양과 달리 단단할 수 있다(부딪힘은 칸 하나 그대로).
const SHAPE_DECO := 2
## 작은 장식 블록(십자 모양)의 생김새(W3): 묘목은 줄기+잎, 모닥불은 장작+불꽃. 정해진 크기의 작은 상자들로 그린다.
const LOOK_PLANT := 0
const LOOK_FIRE := 1
## W5: 꽃·버섯(십자), 기둥·울타리·창문·격자(모양 블록).
const LOOK_FLOWER := 2
const LOOK_MUSHROOM := 3
const LOOK_PILLAR := 4
const LOOK_FENCE := 5
const LOOK_WINDOW := 6
const LOOK_LATTICE := 7
const LOOKS := {"plant": LOOK_PLANT, "fire": LOOK_FIRE, "flower": LOOK_FLOWER, "mushroom": LOOK_MUSHROOM,
	"pillar": LOOK_PILLAR, "fence": LOOK_FENCE, "window": LOOK_WINDOW, "lattice": LOOK_LATTICE}

var by_id := {}            # id -> 정의(Dictionary)
var defs: Array = []       # num -> 정의 또는 {}
var ids := PackedStringArray()   # num -> id ("" = 없음)
## 번호별 성질(메시·모터 안쪽 반복에서 빨리 읽으려고 바이트 배열로)
var solid := PackedByteArray()       # 1 = 캐릭터가 지나갈 수 없음
var opaque := PackedByteArray()      # 1 = 뒤를 가리는 불투명 정육면체(옆면 숨김·그늘 판단)
var transparent := PackedByteArray() # 1 = 비침 겉면(유리·물)
var liquid := PackedByteArray()
var shape := PackedByteArray()       # SHAPE_*
var breakable := PackedByteArray()
var placeable := PackedByteArray()
var needs_support := PackedByteArray()
var look := PackedByteArray()        # LOOK_* (십자 모양·모양 블록)
var glow := PackedFloat32Array()
var color: Array = []      # num -> Color
var top_color: Array = []  # num -> Color(윗면)
var drops := PackedInt32Array()  # num -> 부수면 돌려받는 블록 번호
## 순간이동 문 블록 번호(없으면 0, W3)
var portal_num := 0


static func from_list(list: Array) -> BlockTypes:
	var t := BlockTypes.new()
	t._setup(list)
	return t


func _setup(list: Array) -> void:
	defs.resize(256)
	ids.resize(256)
	for arr in [solid, opaque, transparent, liquid, shape, breakable, placeable, needs_support, look]:
		arr.resize(256)
		arr.fill(0)
	glow.resize(256)
	glow.fill(0.0)
	drops.resize(256)
	drops.fill(0)
	color.resize(256)
	top_color.resize(256)
	# 모르는 번호(새 버전이 쓴 블록 등): 회색 단단한 블록으로 보이고 부술 수 없다(데이터는 그대로 둠).
	for i in 256:
		defs[i] = {}
		ids[i] = ""
		color[i] = Color(0.62, 0.62, 0.64)
		top_color[i] = Color(0.62, 0.62, 0.64)
		if i > 0:
			solid[i] = 1
			opaque[i] = 1
	for d in list:
		var n := int(d.get("num", 0))
		if n < 1 or n > 255:
			continue
		var id := String(d.get("id", ""))
		defs[n] = d
		ids[n] = id
		by_id[id] = d
		var is_solid := bool(d.get("solid", true))
		var is_tr := bool(d.get("transparent", false))
		var shn := String(d.get("shape", "cube"))
		var sh := SHAPE_CROSS if shn == "cross" else (SHAPE_DECO if shn == "deco" else SHAPE_CUBE)
		solid[n] = 1 if is_solid else 0
		transparent[n] = 1 if is_tr else 0
		liquid[n] = 1 if bool(d.get("liquid", false)) else 0
		shape[n] = sh
		opaque[n] = 1 if (sh == SHAPE_CUBE and not is_tr and not bool(d.get("liquid", false))) else 0
		breakable[n] = 1 if bool(d.get("breakable", true)) else 0
		placeable[n] = 1 if bool(d.get("placeable", true)) else 0
		needs_support[n] = 1 if bool(d.get("needs_support", false)) else 0
		look[n] = int(LOOKS.get(String(d.get("look", "plant")), LOOK_PLANT))
		glow[n] = float(d.get("glow", 0.0))
		color[n] = Color(String(d.get("color", "#ff00ff")))
		top_color[n] = Color(String(d.get("top_color", d.get("color", "#ff00ff"))))
		if bool(d.get("portal", false)):
			portal_num = n
	for n in 256:
		if ids[n] != "":
			drops[n] = num_of(String(defs[n].get("drops", ids[n])))


func num_of(id: String) -> int:
	var d = by_id.get(id)
	return int(d.get("num", 0)) if d != null else 0


func id_of(num: int) -> String:
	return ids[num] if num >= 0 and num < 256 else ""


func has(num: int) -> bool:
	return num > 0 and num < 256 and ids[num] != ""


func def(id: String) -> Dictionary:
	return by_id.get(id, {})


## 새 땅의 처음 가방 {id: 개수}
func starter_bag() -> Dictionary:
	var bag := {}
	for id in by_id.keys():
		var n := int(by_id[id].get("starter", 0))
		if n > 0:
			bag[id] = n
	return bag
