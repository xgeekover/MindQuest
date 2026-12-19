extends "res://tests/test_case.gd"
## 블록 캐릭터 모습 규칙(AvatarLook, 그래픽 개편 V1, VT-03). 순수 함수만 본다.


func test_old_avatar_resolves_to_close_look() -> void:
	# 2.1.0 세이브의 아바타(새 키 없음)는 지금 모습에 가까운 기본값으로 읽힌다.
	var old := {"skin": "#e0ac83", "hair": "#1f1f1f", "outfit": "#e85d5d", "hat": "hat_cap", "pet": "pet_puppy",
		"accessory": "none", "shoes": "shoes_boot"}
	var look := AvatarLook.resolve(old)
	eq(look["skin"], "#e0ac83", "피부 그대로")
	eq(look["hair"], "#1f1f1f", "머리색 그대로")
	eq(look["outfit"], "#e85d5d", "윗옷 색 그대로")
	eq(look["hat"], "hat_cap", "모자 그대로")
	eq(look["shoes"], "shoes_boot", "신발 그대로")
	eq(look["hair_style"], "short", "짧은 머리")
	eq(look["top_style"], "tee", "티셔츠")
	eq(look["bottom_style"], "pants", "긴 바지")
	eq(look["onepiece"], "none")
	eq(look["face_marks"], "blush", "볼터치만")
	ok(not old.has("hair_style"), "입력은 바꾸지 않음")


func test_empty_and_bad_values_fall_back() -> void:
	var look := AvatarLook.resolve({})
	for k in AvatarLook.DEFAULTS.keys():
		eq(look[k], AvatarLook.DEFAULTS[k], "빈 아바타 기본값 " + k)
	var bad := AvatarLook.resolve({"skin": "pink", "hair_style": "mohawk_x", "eyes": 3, "top_style": "",
		"eye_color": "#12345", "bottom": "#a1b2c3", "face_marks": "blush,glitter,lashes,blush"})
	eq(bad["skin"], "#f2c8a0", "색이 아니면 기본 피부")
	eq(bad["hair_style"], "short", "모르는 머리 모양")
	eq(bad["eyes"], "round", "모르는 눈")
	eq(bad["top_style"], "tee", "빈 윗옷 모양")
	eq(bad["eye_color"], "#3b2a20", "잘못된 눈 색")
	eq(bad["bottom"], "#a1b2c3", "아래옷은 상점 색(목록 밖 hex)도 그대로")
	eq(bad["face_marks"], "blush,lashes", "모르는 표시·중복은 빼고 순서대로")


func test_legacy_accessory_goes_to_its_slot() -> void:
	var av := {"accessory": "acc_glasses"}
	var look := AvatarLook.resolve(av, "acc_face")
	eq(look["acc_face"], "acc_glasses", "옛 장식은 모양의 칸으로")
	eq(look["acc_head"], "none")
	# 새 칸에 하나라도 장식이 있으면 옛 값은 쓰지 않는다
	var look2 := AvatarLook.resolve({"accessory": "acc_glasses", "acc_head": "acc_ribbon"}, "acc_face")
	eq(look2["acc_face"], "none", "새 칸을 쓰면 옛 장식은 숨김")
	eq(look2["acc_head"], "acc_ribbon")
	# 새 칸이 모두 비어 있으면(세트를 입어 "none"이 적혀도) 옛 장식을 보여 준다
	var look3 := AvatarLook.resolve({"accessory": "acc_scarf", "acc_head": "none", "acc_face": "none",
		"acc_body": "none"}, "acc_body")
	eq(look3["acc_body"], "acc_scarf", "빈 새 칸은 옛 장식을 가리지 않음")
	eq(AvatarLook.slot_for_model("glasses"), "acc_face")
	eq(AvatarLook.slot_for_model("ribbon"), "acc_head")
	eq(AvatarLook.slot_for_model("backpack"), "acc_body")
	eq(AvatarLook.slot_for_model("unknown"), "acc_body", "모르는 모양은 몸 칸")


func test_onepiece_replaces_bottom() -> void:
	var look := AvatarLook.resolve({"onepiece": "dress", "bottom_style": "skirt"})
	eq(look["onepiece"], "dress")
	eq(look["bottom_style"], "none", "원피스를 입으면 아래옷 칸은 비움")


func test_lists_keep_old_values_and_have_no_gender_split() -> void:
	for c in AvatarBuilder.SKINS:
		ok(c in AvatarLook.SKINS, "2.1.0 피부색 유지 " + c)
	for c in AvatarBuilder.HAIRS:
		ok(c in AvatarLook.HAIRS, "2.1.0 머리색 유지 " + c)
	for c in AvatarBuilder.OUTFITS:
		ok(c in AvatarLook.OUTFITS, "2.1.0 옷색 유지 " + c)
	eq(AvatarLook.SKINS.size(), 8, "피부 8색")
	eq(AvatarLook.HAIR_STYLES.size(), 12, "머리 모양 12종")
	eq(AvatarLook.EYES.size(), 6)
	eq(AvatarLook.BROWS.size(), 4)
	eq(AvatarLook.MOUTHS.size(), 6)
	eq(AvatarLook.TOP_STYLES.size(), 4)
	eq(AvatarLook.BOTTOM_STYLES.size(), 4)
	eq(AvatarLook.ONEPIECES.size(), 3, "없음·원피스·점프슈트")
	# 이름에 성별 표시가 없다
	for id in AvatarLook.NAMES.keys():
		var n := AvatarLook.name_of(id)
		for w in ["남자", "여자", "남아", "여아", "소년", "소녀"]:
			ok(not n.contains(w), "이름에 성별 표시 없음: " + n)
	# 모든 부품에 한글 이름이 있다
	for list in [AvatarLook.HAIR_STYLES, AvatarLook.EYES, AvatarLook.BROWS, AvatarLook.MOUTHS,
			AvatarLook.FACE_MARKS, AvatarLook.TOP_STYLES, AvatarLook.BOTTOM_STYLES, AvatarLook.ONEPIECES]:
		for id in list:
			ok(AvatarLook.NAMES.has(id), "이름 있음 " + String(id))


func test_can_choose() -> void:
	ok(AvatarLook.can_choose("hair_style", "braids"))
	ok(not AvatarLook.can_choose("hair_style", "mohawk"))
	ok(AvatarLook.can_choose("skin", "#4f3222"), "새 피부색")
	ok(AvatarLook.can_choose("skin", "#ffe0c4"), "2.1.0 피부색")
	ok(not AvatarLook.can_choose("skin", "#000000"))
	ok(AvatarLook.can_choose("face_marks", "blush,lashes"))
	ok(AvatarLook.can_choose("face_marks", ""), "표시 없음도 고를 수 있음")
	ok(not AvatarLook.can_choose("face_marks", "blush,tattoo"))
	ok(AvatarLook.can_choose("onepiece", "none"))
	ok(not AvatarLook.can_choose("hat", "hat_cap"), "아이템 칸은 여기서 보지 않음")
	eq(AvatarLook.free_keys().size(), 11)
