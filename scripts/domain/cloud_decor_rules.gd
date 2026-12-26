class_name CloudDecorRules
extends RefCounted
## C3 구름 마을 꾸미기 규칙(PLAN_C §5). 마을 곳곳 꾸미기 자리(SLOTS칸)에 구름 소품을 하나씩 놓는다.
## 자리마다 {item: 소품 id, rot: 0~3(90°씩), color: 0~3(색 번호)}. 소품은 코인으로 한 번 사면(Progression.buy_item)
## 여러 자리에 놓을 수 있다. 확률형 없음, 성별 구분 없음(ADR-005).
## 저장 형식: towns.cloud_town.decor = {"0": {…}, "5": {…}} (빈 자리는 키 없음). 모르는 값은 버린다.
## O3: 바닷속 마을(sea_town)도 같은 규칙을 쓴다. 소품 id 앞말(sd_)·모델·색만 다르다(마을 id로 고른다, 기본은 구름 마을).
## J3: 쥐라기 마을(dino_town)도 같은 규칙. 앞말 jd_, 공룡 소품 모델·흙빛 색.
## U3: 땅속 마을(cave_town)도 같은 규칙. 앞말 ud_, 수정·버섯 소품 모델·보석 빛 색.

const SLOTS := 8
## 소품 모델 이름(scripts/world/travel/cloud_decor_kit.gd가 그릴 줄 아는 것). tools/validate_content.py와 같다.
const MODELS := ["bench", "star_lamp", "balloons", "cotton_tree", "pinwheel", "moon_swing", "candy_cart", "mini_rainbow"]
const COLOR_NAMES := ["분홍", "하늘", "노랑", "연두"]
const COLORS := ["#f8a5c2", "#7ec8f2", "#ffe082", "#a5d6a7"]
## O3 바닷속 마을 소품 모델(scripts/world/travel/sea_decor_kit.gd). tools/validate_content.py SEA_DECOR_MODELS와 같다.
const SEA_MODELS := ["shell_chair", "starfish_lamp", "bubble_pillar", "coral_tree", "kelp", "treasure", "turtle_slide", "whale_fountain"]
const SEA_COLOR_NAMES := ["산호", "바다", "노랑", "보라"]
const SEA_COLORS := ["#ff8a80", "#4fc3f7", "#ffe082", "#b39ddb"]
const SEA_TOWN := "sea_town"
## J3 쥐라기 마을 소품 모델(scripts/world/travel/dino_decor_kit.gd). tools/validate_content.py DINO_DECOR_MODELS와 같다.
const DINO_MODELS := ["fossil_bench", "egg_lamp", "fern_arch", "volcano_fountain", "footprint_path", "bone_swing", "amber_lantern", "dino_slide"]
const DINO_COLOR_NAMES := ["주황", "초록", "모래", "하늘"]
const DINO_COLORS := ["#ffab66", "#8bc97a", "#e8cf9a", "#7fc4e8"]
const DINO_TOWN := "dino_town"
## U3 땅속 마을 소품 모델(scripts/world/travel/cave_decor_kit.gd). tools/validate_content.py CAVE_DECOR_MODELS와 같다.
const CAVE_MODELS := ["crystal_bench", "mushroom_lamp", "root_arch", "gem_path", "glow_jar", "mine_cart", "spring_fountain", "mole_slide"]
const CAVE_COLOR_NAMES := ["보라", "청록", "호박", "분홍"]
const CAVE_COLORS := ["#b388eb", "#4dd0c1", "#ffb74d", "#f48fb1"]
const CAVE_TOWN := "cave_town"


## 그 마을 꾸미기의 소품 id 앞말
static func prefix(town: String = "cloud_town") -> String:
	match town:
		SEA_TOWN:
			return "sd_"
		DINO_TOWN:
			return "jd_"
		CAVE_TOWN:
			return "ud_"
	return "cd_"


static func models(town: String = "cloud_town") -> Array:
	match town:
		SEA_TOWN:
			return SEA_MODELS
		DINO_TOWN:
			return DINO_MODELS
		CAVE_TOWN:
			return CAVE_MODELS
	return MODELS


static func colors(town: String = "cloud_town") -> Array:
	match town:
		SEA_TOWN:
			return SEA_COLORS
		DINO_TOWN:
			return DINO_COLORS
		CAVE_TOWN:
			return CAVE_COLORS
	return COLORS


static func color_names(town: String = "cloud_town") -> Array:
	match town:
		SEA_TOWN:
			return SEA_COLOR_NAMES
		DINO_TOWN:
			return DINO_COLOR_NAMES
		CAVE_TOWN:
			return CAVE_COLOR_NAMES
	return COLOR_NAMES


static func color_of(i: int, town: String = "cloud_town") -> Color:
	var cs := colors(town)
	return Color(cs[clampi(i, 0, cs.size() - 1)])


## 소품 id 모양만 본다(cd_·sd_·jd_·ud_ + 영문 소문자·숫자·밑줄). 실제로 있는 소품인지는 CloudDecorCatalog가 본다(Domain은 콘텐츠를 읽지 않음).
static func valid_id(iid: String, town: String = "cloud_town") -> bool:
	if not iid.begins_with(prefix(town)) or iid.length() > 40 or iid.length() < 4:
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
static func sanitize_slot(v, town: String = "cloud_town") -> Dictionary:
	if typeof(v) != TYPE_DICTIONARY:
		return {}
	var iid := String(v.get("item", "")) if typeof(v.get("item")) == TYPE_STRING else ""
	if not valid_id(iid, town):
		return {}
	return {"item": iid, "rot": _int_in(v.get("rot", 0), 0, 3), "color": _int_in(v.get("color", 0), 0, colors(town).size() - 1)}


## 꾸미기 전체 다듬기: 키는 "0"~"7" 문자열만.
static func sanitize(v, town: String = "cloud_town") -> Dictionary:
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
		var s := sanitize_slot(v[k], town)
		if not s.is_empty():
			out[str(i)] = s
	return out


static func placed_count(decor: Dictionary, town: String = "cloud_town") -> int:
	return sanitize(decor, town).size()
