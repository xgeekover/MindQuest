class_name AvatarLook
extends RefCounted
## 블록 캐릭터 모습 규칙 (그래픽 개편 V1, ADR-019, docs/visual/02).
## - 저장값(profile.avatar)에는 고른 값만 있다. 빠진 키의 기본값은 저장하지 않고 여기서 읽을 때 정한다.
##   그래서 2.1.0 세이브는 바뀌지 않고 그대로 열리며, 새 키가 있는 세이브를 2.1.0이 열어도 키가 남는다.
## - 꾸미기 부품에는 성별 구분이 없다. 여기 있는 머리 모양·얼굴·옷 모양·피부색은 모두 처음부터 무료다.
## - 모자·장식·신발·펫·상점 색은 지금처럼 아이템이다(Content). 이 파일은 아이템을 읽지 않는다(순수 규칙).

## 피부 8색(밝은 색부터). 앞의 다섯 값은 2.1.0 값을 그대로 포함한다(옛 세이브 호환).
const SKINS := ["#ffe0c4", "#f2c8a0", "#e0ac83", "#c68a62", "#a8714b", "#8d5a3c", "#6b4430", "#4f3222"]
## 머리 기본 10색. 2.1.0 기본 5색을 포함한다.
const HAIRS := ["#4a3020", "#1f1f1f", "#6d4c41", "#a0652c", "#d08a3c", "#e8c35d", "#c0392b", "#8e5a8a",
	"#9e9e9e", "#f2efe9"]
## 윗옷 기본 16색. 2.1.0 기본 5색을 포함한다.
const OUTFITS := ["#4f8ef7", "#e85d5d", "#4caf50", "#f5c542", "#9c6ade", "#ff8fb1", "#26a69a", "#ff9f43",
	"#5c6bc0", "#8d6e63", "#f5f5f5", "#37474f", "#80deea", "#c5e1a5", "#ffcc80", "#b39ddb"]
## 아래옷 색(기본 12색)
const BOTTOMS := ["#3d4a66", "#34405e", "#5c6bc0", "#1e88e5", "#26a69a", "#795548", "#9e9e9e", "#f5f5f5",
	"#ffd54f", "#ef9a9a", "#ce93d8", "#2b2b3a"]
## 눈 색 6가지
const EYE_COLORS := ["#3b2a20", "#5a8ad6", "#4fa36a", "#8a5ac8", "#c47a2c", "#2b2b3a"]

const HAIR_STYLES := ["short", "side", "spiky", "curly", "puff", "long", "bob", "ponytail", "pigtails", "buns",
	"braids", "halfup"]
const EYES := ["round", "big", "gentle", "dot", "smile", "wink"]
const BROWS := ["soft", "thin", "thick", "raised"]
const MOUTHS := ["smile", "open", "small", "grin", "oh", "side"]
const FACE_MARKS := ["blush", "freckles", "lashes"]
const TOP_STYLES := ["tee", "hoodie", "collar", "cardigan"]
const BOTTOM_STYLES := ["pants", "shorts", "skirt", "overalls"]
const ONEPIECES := ["none", "dress", "jumpsuit"]

## 고를 때 보이는 이름(한글)
const NAMES := {
	"short": "짧은 머리", "side": "옆 가르마", "spiky": "삐죽 머리", "curly": "곱슬머리", "puff": "뽀글 머리",
	"long": "긴 생머리", "bob": "단발", "ponytail": "포니테일", "pigtails": "양 갈래", "buns": "양쪽 만두",
	"braids": "땋은 머리", "halfup": "반묶음",
	"round": "동그란 눈", "big": "큰 눈", "gentle": "순한 눈", "dot": "콩 눈", "wink": "윙크",
	"soft": "보통 눈썹", "thin": "가는 눈썹", "thick": "진한 눈썹", "raised": "올라간 눈썹",
	"open": "활짝 웃음", "small": "작은 입", "grin": "이 보이는 웃음", "oh": "오!", "smile": "미소",
	"blush": "볼터치", "freckles": "주근깨", "lashes": "속눈썹",
	"tee": "티셔츠", "hoodie": "후드티", "collar": "깃 셔츠", "cardigan": "가디건",
	"pants": "긴 바지", "shorts": "반바지", "skirt": "치마", "overalls": "멜빵바지",
	"none": "없음", "dress": "원피스", "jumpsuit": "점프슈트",
}

## 새 키의 기본값(지금 2.1.0 모습에 가깝게). skin·hair·outfit 등 옛 키 기본은 SaveSchema.DEFAULT_AVATAR.
const DEFAULTS := {
	"hair_style": "short", "eyes": "round", "brows": "soft", "mouth": "smile", "eye_color": "#3b2a20",
	"face_marks": "blush", "top_style": "tee", "bottom_style": "pants", "bottom": "#3d4a66",
	"onepiece": "none", "acc_head": "none", "acc_face": "none", "acc_body": "none", "pattern": "none",
}
const LEGACY_DEFAULTS := {
	"skin": "#f2c8a0", "hair": "#4a3020", "outfit": "#4f8ef7", "hat": "none", "pet": "none",
	"accessory": "none", "shoes": "none",
}
## 장식 아이템 모양(params.model) → 장식 칸
const ACC_SLOTS := {
	"glasses": "acc_face", "ribbon": "acc_head", "headphones": "acc_head", "scarf": "acc_body",
	"backpack": "acc_body", "badge": "acc_body",
	# V2 상점 새 장식
	"hairpin": "acc_head", "headband": "acc_head", "headscarf": "acc_head", "star_glasses": "acc_face",
	"bowtie": "acc_body",
}
## 옷 무늬 아이템 모양(V2 상점, avatar 키 pattern)
const PATTERNS := ["stripes", "dots", "stars"]
## 고르는 목록이 있는 새 키(값이 목록 밖이면 기본값으로 읽는다)
const CHOICES := {
	"hair_style": HAIR_STYLES, "eyes": EYES, "brows": BROWS, "mouth": MOUTHS, "top_style": TOP_STYLES,
	"bottom_style": BOTTOM_STYLES, "onepiece": ONEPIECES, "eye_color": EYE_COLORS, "bottom": BOTTOMS,
}


static func _is_hex(v: String) -> bool:
	if not v.begins_with("#") or (v.length() != 7 and v.length() != 9):
		return false
	for ch in v.substr(1):
		if not ch in "0123456789abcdefABCDEF":
			return false
	return true


## 저장값 → 완전한 모습 값. 빠졌거나 모르는 값은 기본값으로. 입력은 바꾸지 않는다.
## legacy_acc_slot: 옛 `accessory` 아이템이 들어갈 칸(부르는 쪽이 아이템 모양으로 정해 준다. 없으면 "").
static func resolve(avatar: Dictionary, legacy_acc_slot: String = "") -> Dictionary:
	var out := {}
	for k in LEGACY_DEFAULTS.keys():
		out[k] = str(avatar.get(k, LEGACY_DEFAULTS[k]))
	for k in ["skin", "hair", "outfit"]:
		if not _is_hex(out[k]):
			out[k] = LEGACY_DEFAULTS[k]
	for k in DEFAULTS.keys():
		var v := str(avatar.get(k, DEFAULTS[k]))
		if CHOICES.has(k) and not v in CHOICES[k]:
			v = String(DEFAULTS[k]) if not (k in ["eye_color", "bottom"] and _is_hex(v)) else v
		out[k] = v
	out["face_marks"] = ",".join(PackedStringArray(marks_of(String(out["face_marks"]))))
	# 옛 장식 한 칸 → 새 칸. 새 칸 중 하나라도 장식이 있으면 옛 값은 쓰지 않는다(새 칸을 고르는 화면은
	# 옛 `accessory`를 "none"으로 비운다, V2). 새 칸이 모두 비었으면 옛 장식을 그 모양의 칸에 보여 준다.
	var has_new := false
	for k in ["acc_head", "acc_face", "acc_body"]:
		var v2 := str(avatar.get(k, "none"))
		if v2 != "none" and v2 != "":
			has_new = true
	var legacy := String(out["accessory"])
	if not has_new and legacy != "none" and legacy != "" and legacy_acc_slot in ["acc_head", "acc_face", "acc_body"]:
		out[legacy_acc_slot] = legacy
	if String(out["onepiece"]) != "none":
		out["bottom_style"] = "none"
	return out


## "blush,lashes" → ["blush", "lashes"] (모르는 값·중복은 뺌, 순서는 FACE_MARKS 순)
static func marks_of(s: String) -> Array:
	var have := {}
	for part in s.split(",", false):
		have[part.strip_edges()] = true
	var out: Array = []
	for m in FACE_MARKS:
		if have.has(m):
			out.append(m)
	return out


## 무료 부품 칸에 그 값을 고를 수 있나(아이템 칸은 Character.can_wear가 따로 본다).
static func can_choose(key: String, value: String) -> bool:
	match key:
		"skin":
			return value in SKINS
		"face_marks":
			for part in value.split(",", false):
				if not part in FACE_MARKS:
					return false
			return true
	if CHOICES.has(key):
		return value in CHOICES[key]
	return false


## 장식 모양 → 칸 이름(모르면 몸 칸)
static func slot_for_model(model: String) -> String:
	return String(ACC_SLOTS.get(model, "acc_body"))


## 고를 수 있는 무료 키 목록(옷장·세트에 쓰는 순서)
static func free_keys() -> Array:
	return ["skin", "hair_style", "eyes", "brows", "mouth", "eye_color", "face_marks", "top_style",
		"bottom_style", "bottom", "onepiece"]


static func name_of(id: String) -> String:
	return String(NAMES.get(id, id))
