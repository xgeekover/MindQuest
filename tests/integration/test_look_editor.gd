extends "res://tests/test_case.gd"
## 그래픽 개편 V2 꾸미기(LookEditor·가방·캐릭터 만들기·상점 새 품목·블록 펫). VT-04·05·09.

const DIR := "user://test_look_editor"
var _old_repo
var _old_hc := false
var _old_font := 1


func before_all() -> void:
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new(DIR)
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_hc = Settings.high_contrast
	_old_font = Settings.font_scale_index


func after_all() -> void:
	if Game.has_profile():
		Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo
	Settings.high_contrast = _old_hc
	Settings.font_scale_index = _old_font


func _buttons(n: Node) -> Array:
	return n.find_children("*", "Button", true, false)


func _local_editor(av: Dictionary) -> LookEditor:
	var ed := LookEditor.new()
	ed.include_owned_colors = false
	ed.get_look = func() -> Dictionary: return av
	ed.set_value = func(k: String, v: String): av[k] = v
	ed.on_changed = func(): pass
	(Engine.get_main_loop() as SceneTree).root.add_child(ed)
	return ed


func test_all_pages_build_with_big_buttons() -> void:
	var av := {}
	var ed := _local_editor(av)
	for pg in LookEditor.PAGES:
		ed.page = String(pg[0])
		ed.rebuild()
		var bs := _buttons(ed)
		ok(bs.size() >= 6, "칸 %s 버튼 %d개" % [pg[1], bs.size()])
		for b in bs:
			var bb := b as Button
			if bb.name.begins_with("Page_"):
				continue
			ok(bb.custom_minimum_size.y >= UiTheme.min_button_height(), "%s 버튼 높이 %s" % [bb.name, bb.custom_minimum_size])
			if bb.name.begins_with("Hair_") or bb.name.begins_with("Face_") or bb.name.begins_with("Preset_"):
				ok(bb.custom_minimum_size.x >= 72 and bb.custom_minimum_size.y >= 72, "그림 버튼 72px 이상 " + bb.name)
	ed.page = "hair"
	ed.rebuild()
	eq(ed.find_children("Hair_*", "Button", true, false).size(), 12, "머리 모양 버튼 12개")
	ed.page = "face"
	ed.rebuild()
	eq(ed.find_children("Face_eyes_*", "Button", true, false).size(), 6, "눈 6")
	eq(ed.find_children("Face_mouth_*", "Button", true, false).size(), 6, "입 6")
	for b in ed.find_children("Face_*", "Button", true, false):
		ok((b as Button).icon != null, "얼굴 버튼 그림 " + b.name)
	ed.queue_free()


func test_presets_random_and_toggles() -> void:
	var av := {"skin": "#4f3222"}
	var ed := _local_editor(av)
	for i in LookEditor.PRESETS.size():
		var p: Dictionary = LookEditor.PRESETS[i]
		ed.apply_preset(i)
		eq(av["hair_style"], p["hair_style"], "추천 %d 머리" % i)
		eq(av["skin"], "#4f3222", "추천 모양은 피부를 바꾸지 않음")
		for k in p.keys():
			if k == "name":
				continue
			ok(AvatarLook.can_choose(k, String(p[k])) or String(p[k]) in (AvatarLook.HAIRS + AvatarLook.OUTFITS),
				"추천 %d %s 값이 무료 목록에 있음" % [i, k])
		for w in ["남자", "여자", "소년", "소녀"]:
			ok(not String(p["name"]).contains(w), "추천 이름 성별 표시 없음")
	var styles := {}
	for n in 40:
		ed.randomize_look()
		styles[av["hair_style"]] = true
		for k in AvatarLook.free_keys():
			if k == "skin" or not av.has(k):
				continue
			ok(AvatarLook.can_choose(k, String(av[k])), "무작위 %s=%s" % [k, av[k]])
		ok(String(av["hair"]) in AvatarLook.HAIRS and String(av["outfit"]) in AvatarLook.OUTFITS, "무작위 색은 무료 색")
		eq(av["skin"], "#4f3222", "무작위도 피부는 그대로")
	ok(styles.size() >= 8, "무작위 머리 모양이 고르게 %d종" % styles.size())
	# 얼굴 표시 켜고 끄기
	av["face_marks"] = "blush"
	ed._toggle_mark("lashes")
	eq(av["face_marks"], "blush,lashes")
	ed._toggle_mark("blush")
	eq(av["face_marks"], "lashes")
	# 윗옷을 고르면 원피스를 벗는다
	av["onepiece"] = "dress"
	ed._wear_top("hoodie")
	eq(av["onepiece"], "none")
	eq(av["top_style"], "hoodie")
	ed.queue_free()


func test_accessibility_sizes() -> void:
	Settings.high_contrast = true
	Settings.font_scale_index = 2
	var av := {}
	var ed := _local_editor(av)
	for pg in LookEditor.PAGES:
		ed.page = String(pg[0])
		ed.rebuild()
		ok(_buttons(ed).size() > 0, "고대비·아주 큰 글자에서도 칸 %s" % pg[1])
	ed.queue_free()
	Settings.high_contrast = _old_hc
	Settings.font_scale_index = _old_font


func test_bag_look_and_accessory_slots() -> void:
	ok(Game.new_profile(1, "꾸미기", 1, {}), "새 프로필")
	for iid in ["acc_glasses", "acc_headband", "acc_bowtie", "pattern_dots"]:
		Game.add_item(iid)
	Game.set_avatar_value("accessory", "acc_glasses")   # 2.1.0식 장식 한 칸
	var bag := BagPanel.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(bag)
	bag._set_tab("look")
	ok(bag.editor != null and bag.editor.is_inside_tree(), "꾸미기 칸에 꾸미기 화면")
	eq(UiTheme.min_button_height(), 64, "1~2학년 글 버튼 높이")
	for pg in LookEditor.PAGES:
		bag.editor.page = String(pg[0])
		bag.editor.rebuild()
		for b in _buttons(bag.editor):
			var bb := b as Button
			if bb.name.begins_with("Page_"):
				ok(bb.size.y >= 64 or bb.custom_minimum_size.y >= 64 or bb.get_combined_minimum_size().y >= 64, "1~2학년 칸 버튼 " + bb.name)
				continue
			ok(bb.custom_minimum_size.y >= 64, "1~2학년 %s 높이 %s" % [bb.name, bb.custom_minimum_size.y])
	bag._set_look_value("hair_style", "braids")
	eq(String(Game.avatar()["hair_style"]), "braids", "가방에서 머리 모양")
	bag._set_look_value("hair_style", "nope")
	eq(String(Game.avatar()["hair_style"]), "braids", "모르는 값은 무시")
	bag._set_look_value("hair", "#9e9e9e")
	eq(String(Game.avatar()["hair"]), "#9e9e9e", "V2 무료 머리색(회색)")
	# 장식 칸 옮기기: 옛 안경이 얼굴 칸으로 가고 옛 칸은 비운다
	bag._equip("acc_head", "acc_headband")
	eq(String(Game.avatar()["accessory"]), "none", "옛 장식 칸 비움")
	eq(String(Game.avatar()["acc_face"]), "acc_glasses", "옛 안경은 얼굴 칸으로")
	eq(String(Game.avatar()["acc_head"]), "acc_headband")
	ok(Character.can_wear("pattern", "pattern_dots"), "가진 무늬")
	ok(not Character.can_wear("pattern", "pattern_stars"), "안 가진 무늬")
	bag._equip("pattern", "pattern_dots")
	bag._set_tab("wear")
	for n in ["Pick_hat", "Pick_acc_head", "Pick_acc_face", "Pick_acc_body", "Pick_pattern"]:
		ok(bag.find_child(n, true, false) is HFlowContainer or n == "Pick_hat", "입기 칸 " + n)
	var face_pick := bag.find_child("Pick_acc_face", true, false) as HFlowContainer
	ok(face_pick != null and face_pick.get_child_count() == 2, "얼굴 칸에는 얼굴 장식만(없음·안경)")
	bag._set_tab("sets")
	ok(Character.save_set(0))
	ok(bag._set_summary(Character.get_set(0)).contains("땋은 머리"), "세트 요약에 머리 모양")
	bag.queue_free()
	Game.unload()


func test_new_items_and_pets_build() -> void:
	for iid in ["acc_hairpin", "acc_headband", "acc_headscarf", "acc_star_glasses", "acc_bowtie"]:
		var it := Content.item(iid)
		ok(not it.is_empty(), "새 장식 " + iid)
		ok(int(it.get("price", 0)) > 0, "코인 가격 " + iid)
	for pid in ["pattern_stripes", "pattern_dots", "pattern_stars"]:
		var it2 := Content.item(pid)
		eq(String(it2.get("kind", "")), "pattern", "무늬 " + pid)
		for op in ["none", "dress"]:
			var a := AvatarBuilder.build({"pattern": pid, "onepiece": op})
			ok(a.has_node("Body/Trunk"), "무늬 입은 캐릭터 " + pid)
			a.free()
	for pet in ["pet_bird", "pet_puppy", "pet_kitty", "pet_robot"]:
		for st in [0, 1, 2]:
			var p := AvatarBuilder.pet_model(pet, st)
			ok(p != null and p.name == "Pet", "%s 단계 %d" % [pet, st])
			if p:
				eq(int(p.get_meta("stage")), st)
				var gi := p.find_children("*", "GeometryInstance3D", true, false).size()
				ok(gi <= 5, "%s 단계 %d 그리기 %d개(굽기, 5 이하)" % [pet, st, gi])
				p.free()
	var r := AvatarBuilder.robot_npc(Color("#64b5f6"))
	ok(r.find_children("*", "GeometryInstance3D", true, false).size() <= 4, "안내 로봇 블록 모양 굽기")
	r.free()


func test_create_screen_look_step() -> void:
	var cs := CreateScreen.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(cs)
	cs.nickname = "블록"
	cs.step = 2
	cs.rebuild()
	ok(cs.editor != null, "만들기 꾸미기 칸")
	cs.editor.apply_preset(2)
	eq(String(cs.avatar["hair_style"]), "pigtails", "추천 모양이 만들 아바타에 들어감")
	eq(String(cs.avatar["onepiece"]), "dress")
	cs.editor.set_value.call("hair_style", "mohawk")
	eq(String(cs.avatar["hair_style"]), "pigtails", "모르는 값은 무시")
	cs.look_page = "face"
	cs.rebuild()
	ok(cs.editor.find_children("Face_eyes_*", "Button", true, false).size() == 6, "만들기에서도 얼굴 칸")
	# 움직임 줄이기: 미리보기가 저절로 돌지 않는다
	var old_rm := Settings.reduce_motion
	Settings.reduce_motion = true
	if cs._preview_avatar:
		var y0: float = cs._preview_avatar.rotation.y
		cs._process(0.5)
		eq(cs._preview_avatar.rotation.y, y0, "움직임 줄이기면 미리보기 그대로")
		Settings.reduce_motion = false
		cs._process(0.5)
		ok(cs._preview_avatar.rotation.y != y0, "보통은 천천히 돎")
	else:
		ok(false, "만들기 미리보기 아바타")
	Settings.reduce_motion = old_rm
	cs.queue_free()
