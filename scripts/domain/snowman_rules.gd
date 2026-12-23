class_name SnowmanRules
extends RefCounted
## S4 눈사람 꾸미기 규칙(순수). 눈덩이 세 개(아래·가운데·위)의 크기와 소품 세 칸(모자·목도리·단추).
## 크기 비교 배우기: 아래가 가운데보다, 가운데가 위보다 작지 않아야(크거나 같아야) 쓰러지지 않고 선다.
## 소품은 코인으로 산 것만 쓴다(성별 구분 없음). 당근 코·숯 눈·나뭇가지 팔은 늘 무료.

const SIZE_NAMES := ["작게", "보통", "크게"]
const RADIUS := [0.42, 0.6, 0.8]
const PARTS := ["아래", "가운데", "위"]
## 소품 칸 → 그 칸에 들어가는 모델
const SLOTS := {"hat": ["hat_knit", "hat_bucket", "hat_flower"], "scarf": ["scarf"], "buttons": ["buttons"]}
const SLOT_NAMES := {"hat": "모자", "scarf": "목도리", "buttons": "단추"}


static func default_design() -> Dictionary:
	return {"sizes": [2, 1, 0], "hat": "", "scarf": "", "buttons": ""}


## 저장 값을 믿지 않고 고쳐 읽는다(깨진 값은 기본값으로).
static func sanitize(d) -> Dictionary:
	var out := default_design()
	if typeof(d) != TYPE_DICTIONARY:
		return out
	var sz = d.get("sizes")
	if typeof(sz) == TYPE_ARRAY and sz.size() == 3:
		var ok := true
		for v in sz:
			if not typeof(v) in [TYPE_INT, TYPE_FLOAT] or int(v) < 0 or int(v) > 2:
				ok = false
		if ok:
			out["sizes"] = [int(sz[0]), int(sz[1]), int(sz[2])]
	for slot in SLOTS.keys():
		var v = d.get(slot, "")
		out[slot] = String(v) if typeof(v) == TYPE_STRING else ""
	return out


## 아래 ≥ 가운데 ≥ 위면 선다.
static func stands(sizes: Array) -> bool:
	return sizes.size() == 3 and int(sizes[0]) >= int(sizes[1]) and int(sizes[1]) >= int(sizes[2])


## 서지 않을 때 아이에게 보여 줄 까닭. 서면 "".
static func why_not(sizes: Array) -> String:
	if stands(sizes):
		return ""
	if int(sizes[0]) < int(sizes[1]):
		return "아래 눈덩이가 가운데보다 작아서 넘어져요. 큰 눈덩이를 아래에 두어 볼까요?"
	return "위 눈덩이가 가운데보다 커서 굴러떨어져요. 위에는 작은 눈덩이를 올려 볼까요?"


## 이 소품이 어느 칸에 들어가는지("" = 눈사람 소품 아님)
static func slot_of_model(model: String) -> String:
	for slot in SLOTS.keys():
		if model in SLOTS[slot]:
			return slot
	return ""
