class_name CloudDecorRules
extends RefCounted
## C3 구름 마을 꾸미기 규칙(PLAN_C §5). 마을 곳곳 꾸미기 자리(SLOTS칸)에 구름 소품을 하나씩 놓는다.
## 자리마다 {item: 소품 id, rot: 0~3(90°씩), color: 0~3(색 번호)}. 소품은 코인으로 한 번 사면(Progression.buy_item)
## 여러 자리에 놓을 수 있다. 확률형 없음, 성별 구분 없음(ADR-005).
## 저장 형식: towns.cloud_town.decor = {"0": {…}, "5": {…}} (빈 자리는 키 없음). 모르는 값은 버린다.

const SLOTS := 8
## 소품 모델 이름(scripts/world/travel/cloud_decor_kit.gd가 그릴 줄 아는 것). tools/validate_content.py와 같다.
const MODELS := ["bench", "star_lamp", "balloons", "cotton_tree", "pinwheel", "moon_swing", "candy_cart", "mini_rainbow"]
const COLOR_NAMES := ["분홍", "하늘", "노랑", "연두"]
const COLORS := ["#f8a5c2", "#7ec8f2", "#ffe082", "#a5d6a7"]


static func color_of(i: int) -> Color:
	return Color(COLORS[clampi(i, 0, COLORS.size() - 1)])


## 소품 id 모양만 본다(cd_ + 영문 소문자·숫자·밑줄). 실제로 있는 소품인지는 CloudDecorCatalog가 본다(Domain은 콘텐츠를 읽지 않음).
static func valid_id(iid: String) -> bool:
	if not iid.begins_with("cd_") or iid.length() > 40 or iid.length() < 4:
		return false
	for ch in iid:
		if not (ch == "_" or (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9")):
			return false
	return true


static func _int_in(v, lo: int, hi: int) -> int:
	if typeof(v) in [TYPE_INT, TYPE_FLOAT] and float(v) == float(int(v)):
		return clampi(int(v), lo, hi)
	return lo


## 한 자리 값 다듬기(모르는 소품이면 {}).
static func sanitize_slot(v) -> Dictionary:
	if typeof(v) != TYPE_DICTIONARY:
		return {}
	var iid := String(v.get("item", "")) if typeof(v.get("item")) == TYPE_STRING else ""
	if not valid_id(iid):
		return {}
	return {"item": iid, "rot": _int_in(v.get("rot", 0), 0, 3), "color": _int_in(v.get("color", 0), 0, COLORS.size() - 1)}


## 꾸미기 전체 다듬기: 키는 "0"~"7" 문자열만.
static func sanitize(v) -> Dictionary:
	var out := {}
	if typeof(v) != TYPE_DICTIONARY:
		return out
	for k in v.keys():
		var ks := str(k)
		if not ks.is_valid_int():
			continue
		var i := int(ks)
		if i < 0 or i >= SLOTS:
			continue
		var s := sanitize_slot(v[k])
		if not s.is_empty():
			out[str(i)] = s
	return out


static func placed_count(decor: Dictionary) -> int:
	return sanitize(decor).size()
