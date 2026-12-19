extends "res://tests/test_case.gd"
## E6 캐릭터 생활 통합: 옷장(액세서리·신발 착용, 세트 3개 담기·입기, 가지지 않은 물건은 건너뜀),
## 펫 성장(데리고 다니는 펫만, 실제 공부 세션·놀이·창작·처음 가 본 곳, 단계 오를 때 알림·신호·업적),
## 30일 쉬어도 그대로, 돌보기는 친밀도만, 도구 퀘스트 3개, 1.x 세이브 불러오기·망가진 기록,
## 그리고 실제 main.tscn 위에서 가방 5개 칸·지도·상점 새 칸을 열어 본다.

const FIX := "res://tests/fixtures/saves"
const DIR := "user://test_character"
var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false
var _toasts: Array = []
var _grew: Array = []


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new(DIR)
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_character_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = true
	Missions.day_override = "2026-12-17"
	EventBus.toast.connect(_on_toast)
	EventBus.pet_grew.connect(_on_grew)


func after_all() -> void:
	EventBus.toast.disconnect(_on_toast)
	EventBus.pet_grew.disconnect(_on_grew)
	if main:
		main.close_all_modals()
		await _frames(2)
		main.queue_free()
		await _frames(2)
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo
	Settings.config_path = _old_cfg
	Settings.reduce_motion = _old_reduce
	Missions.day_override = ""


func _on_toast(text: String, kind: String) -> void:
	_toasts.append([text, kind])


func _on_grew(id: String, stage: int) -> void:
	_grew.append([id, stage])


func _frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


func _answer_for(q: Dictionary):
	match String(q["type"]):
		"choice": return int(q["answer"])
		"number": return AnswerChecker.answer_text(q).trim_suffix(String(q.get("unit", "")))
		"match":
			var d := {}
			for p in q["answer"]:
				d[p[0]] = p[1]
			return d
		"text": return q["answer"][0]
		_: return q["answer"]


func _play_session(fid: String, topic: String) -> Dictionary:
	Learning.start_session(fid, topic)
	while not Learning.is_finished():
		Learning.submit(_answer_for(Learning.current_question()), 0, 1000)
	return Learning.finish_session()


func _find_text(node: Node, text: String) -> bool:
	if node is Label and (node as Label).text == text:
		return true
	for ch in node.get_children():
		if _find_text(ch, text):
			return true
	return false


func _pts(id: String) -> int:
	return int(Character.pet_record(id)["pts"])


# ---------------------------------------------------------------- 옷장

func test_01_wardrobe_items_and_sets() -> void:
	ok(Game.new_profile(1, "옷장", 1, {}), "새 프로필")
	var av := Game.avatar()
	eq(String(av.get("accessory", "")), "none", "새 프로필 액세서리 없음")
	eq(String(av.get("shoes", "")), "none", "새 프로필 신발 없음")
	ok(not Character.can_wear("accessory", "acc_glasses"), "안 가진 액세서리는 못 씀")
	ok(Character.can_wear("accessory", "none"))
	ok(not Character.can_wear("accessory", "shoes_boot"), "다른 칸 물건은 못 씀")
	Progression.grant_coins(1000)
	eq(Progression.buy_item("acc_glasses"), "", "안경 사기")
	eq(Progression.buy_item("shoes_boot"), "", "장화 사기")
	ok(Progression.buy_item("acc_glasses") != "", "같은 액세서리 다시 사기 거절")
	ok(Progression.buy_item("tool_map") != "", "도구는 살 수 없음")
	ok(not Game.has_item("tool_map"))
	Game.set_avatar_value("accessory", "acc_glasses")
	Game.set_avatar_value("shoes", "shoes_boot")
	var look := Character.look_now()
	eq(look["accessory"], "acc_glasses")
	eq(look["shoes"], "shoes_boot")
	ok(not look.has("pet"), "세트에 펫은 넣지 않음")
	eq(Character.get_set(0), {}, "빈 세트")
	ok(Character.save_set(0), "세트 1 담기")
	eq(Character.get_set(0), look)
	ok(not Character.save_set(3), "세트는 3개까지")
	ok(not Character.save_set(-1))
	# 다른 모습으로 바꾸고 세트 2에 담기
	Game.set_avatar_value("accessory", "none")
	Game.set_avatar_value("shoes", "none")
	Game.set_avatar_value("hair", String(AvatarBuilder.HAIRS[1]))
	ok(Character.save_set(1), "세트 2 담기")
	ok(Character.wear_set(0), "세트 1 입기")
	eq(String(Game.avatar()["accessory"]), "acc_glasses")
	eq(String(Game.avatar()["shoes"]), "shoes_boot")
	ok(not Character.wear_set(0), "이미 입은 세트는 바뀌는 것 없음")
	ok(not Character.wear_set(2), "빈 세트는 입지 않음")
	# 저장 후 다시 열기
	ok(Game.save_now())
	Game.unload()
	ok(Game.load_profile(1))
	eq(Character.get_set(0), look, "세트 저장됨")
	eq(String(Game.avatar()["shoes"]), "shoes_boot", "신발 저장됨")
	# 가지지 않은 물건이 든 세트: 그 칸만 건너뜀
	Game.state.wardrobe.put_set(2, {"hat": "hat_never_owned", "accessory": "acc_scarf", "hair": String(AvatarBuilder.HAIRS[2])})
	var hat_before := String(Game.avatar()["hat"])
	ok(Character.wear_set(2), "쓸 수 있는 칸(머리색)만 바뀜")
	eq(String(Game.avatar()["hat"]), hat_before, "없는 모자는 건너뜀")
	eq(String(Game.avatar()["accessory"]), "acc_glasses", "안 가진 목도리는 건너뜀")
	eq(String(Game.avatar()["hair"]), String(AvatarBuilder.HAIRS[2]))


# ---------------------------------------------------------------- 펫 성장

func test_02_pet_grows_only_with_activity() -> void:
	Game.unload()
	ok(Game.new_profile(2, "펫", 1, {}), "새 프로필")
	Game.complete_tutorial()
	Game.add_item("pet_bird")
	Game.add_item("pet_puppy")
	eq(Character.current_pet(), "", "펫을 안 데리고 다니면 없음")
	_play_session("math", "m1_addsub")
	eq(_pts("pet_bird"), 0, "데리고 다니지 않으면 자라지 않음")
	eq(Game.state.pets.ids(), [], "기록도 만들지 않음")
	Game.set_avatar_value("pet", "pet_bird")
	eq(Character.current_pet(), "pet_bird")
	var s := _play_session("math", "m1_addsub")
	ok(int(s.get("total", 0)) > 0, "실제 공부 세션")
	eq(_pts("pet_bird"), 3, "공부 3점")
	eq(_pts("pet_puppy"), 0, "다른 펫은 그대로")
	Learning.record_minigame("act_lab", 3, 5)
	eq(_pts("pet_bird"), 4, "놀이 1점")
	EventBus.facility_entered.emit("library")
	eq(_pts("pet_bird"), 6, "처음 들어간 배움터 2점")
	EventBus.facility_entered.emit("library")
	eq(_pts("pet_bird"), 6, "같은 곳은 한 번만")
	EventBus.region_changed.emit("town")
	eq(_pts("pet_bird"), 6, "마을로 돌아오는 것은 점수 없음")
	EventBus.region_changed.emit("home")
	eq(_pts("pet_bird"), 8, "새 지역 2점")
	eq(Character.pet_stage("pet_bird"), 0)
	# 어린이까지: 30점
	_toasts.clear()
	_grew.clear()
	while _pts("pet_bird") < 30:
		_play_session("math", "m1_addsub")
	eq(Character.pet_stage("pet_bird"), 1, "30점에서 어린이")
	eq(_grew, [["pet_bird", 1]], "pet_grew 신호 한 번")
	var pet_toasts := _toasts.filter(func(t): return t[1] == "pet")
	eq(pet_toasts.size(), 1, "알림 한 번")
	if pet_toasts.size() > 0:
		ok(String(pet_toasts[0][0]).ends_with("어린이가 되었어요!"), "알림 문장: " + String(pet_toasts[0][0]))
	ok(Game.has_achievement("pet_child"), "업적 '쑥쑥 자라요'")
	ok(not Game.has_achievement("pet_adult"))
	var pr := Character.pet_progress("pet_bird")
	eq(int(pr["from"]), 30)
	eq(int(pr["to"]), 90)
	eq(int(pr["places"]), 2)


func test_03_no_decay_and_care_is_free() -> void:
	var rec := Character.pet_record("pet_bird")
	var coins := Game.coins()
	var msg := Character.care("pat")
	ok(msg.contains("기분 좋아해요"), "돌보기 한마디: " + msg)
	Character.care("play")
	Character.care("treat")
	eq(Character.care("cake"), "", "모르는 돌보기")
	var after := Character.pet_record("pet_bird")
	eq(int(after["affinity"]), int(rec["affinity"]) + 3, "친밀도만 오름")
	eq(int(after["pts"]), int(rec["pts"]), "성장 점수 그대로")
	eq(Game.coins(), coins, "돌보기는 공짜")
	# 30일 뒤에 다시 열어도 그대로(시간으로 줄지 않음)
	ok(Game.save_now())
	var saved := Character.pet_record("pet_bird")
	Game.unload()
	Missions.day_override = "2027-01-16"
	ok(Game.load_profile(2), "30일 뒤 다시 열기")
	eq(Character.pet_record("pet_bird"), saved, "펫 기록 그대로")
	eq(Character.pet_stage("pet_bird"), 1)
	Missions.day_override = "2026-12-17"
	# 어른까지
	_grew.clear()
	while _pts("pet_bird") < 90:
		_play_session("math", "m1_addsub")
	eq(Character.pet_stage("pet_bird"), 2, "90점에서 어른")
	eq(_grew, [["pet_bird", 2]])
	ok(Game.has_achievement("pet_adult"), "업적 '든든한 친구'")
	eq(int(Character.pet_progress("pet_bird")["to"]), -1, "다 자람")
	# 펫을 바꾸면 새 펫은 아기부터, 원래 펫은 그대로
	Game.set_avatar_value("pet", "pet_puppy")
	eq(Character.pet_stage("pet_puppy"), 0)
	_play_session("math", "m1_addsub")
	eq(_pts("pet_puppy"), 3)
	eq(Character.pet_stage("pet_bird"), 2, "쉬는 펫도 그대로")
	eq(Character.max_pet_stage(), 2)


func test_04_read_only_does_not_grow() -> void:
	ok(Game.save_now())
	var before := _pts("pet_puppy")
	Game.read_only = true
	Character._gain("study")
	Character.care("pat")
	eq(_pts("pet_puppy"), before, "읽기 전용이면 자라지 않음")
	Game.read_only = false


# ---------------------------------------------------------------- 도구

func test_05_tools_from_quests() -> void:
	for t in Character.TOOL_IDS:
		var it := Content.item(String(t))
		eq(String(it.get("kind", "")), "tool", "도구 정의: " + String(t))
		eq(int(it.get("price", -1)), 0, "도구는 팔지 않음")
	ok(not Character.has_tool("tool_jar"))
	eq(Character.owned_tools(), [])
	ok(Quests.apply_action({"type": "give_item", "id": "tool_jar"}), "퀘스트 보상으로 받기")
	ok(Character.has_tool("tool_jar"))
	eq(Character.owned_tools().size(), 1)
	var jar := Character.jar_summary()
	eq(jar.size(), 6, "core 배움터 6곳")
	var total := 0
	for row in jar:
		ok(int(row["have"]) <= int(row["total"]))
		total += int(row["total"])
	ok(total >= 6, "주제 카드 합 %d" % total)
	var giver := {}
	for q in Content.quests():
		for a in q.get("rewards", []):
			if String(a.get("type", "")) == "give_item" and String(a.get("id", "")).begins_with("tool_"):
				giver[String(a["id"])] = String(q["id"])
	eq(giver.keys().size(), 3, "도구마다 주는 퀘스트")


# ---------------------------------------------------------------- 옛 세이브

func test_06_old_and_broken_saves() -> void:
	Game.unload()
	Game.repository.delete_slot(3)
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(Game.repository.v1_path_for(3), FileAccess.WRITE)
	f.store_string(FileAccess.get_file_as_string(FIX + "/v1_mid.json"))
	f.close()
	ok(Game.load_profile(3), "1.x 세이브 불러오기")
	eq(String(Game.avatar().get("accessory", "")), "none", "옛 세이브: 액세서리 없음")
	eq(String(Game.avatar().get("shoes", "")), "none", "옛 세이브: 신발 없음")
	eq(Character.get_set(0), {}, "옛 세이브: 세트 비어 있음")
	var pid := Character.current_pet()
	if pid != "":
		eq(Character.pet_stage(pid), 0, "옛 세이브의 펫은 아기부터")
	# 망가진 펫·옷장 기록
	Game.state.pets.set_growth("pet_bird", {"pts": "많이", "stage": -3})
	Game.state.section("wardrobe")["sets"] = "망가짐"
	eq(Character.pet_stage("pet_bird"), 0, "망가진 펫 기록은 아기로 읽음")
	eq(Character.get_set(1), {}, "망가진 세트는 빈 세트")
	ok(Character.save_set(1), "그래도 새로 담을 수 있음")
	ok(Game.save_now())
	Game.unload()
	ok(Game.load_profile(3), "고친 뒤 다시 열기")
	ok(not Character.get_set(1).is_empty())


# ---------------------------------------------------------------- 화면

func test_07_bag_map_shop_ui() -> void:
	Game.unload()
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	ok(Game.load_profile(2), "펫 프로필")
	main.enter_town()
	await _frames(3)
	Quests.apply_action({"type": "give_item", "id": "tool_map"})
	main.open_menu("bag")
	await _frames(2)
	var bag: BagPanel = main.top_modal()
	ok(bag is BagPanel, "가방 열림")
	ok(bag.host == main, "가방이 지도를 열 수 있음")
	# 큰 창은 뒤 3D 화면을 멈춘다(실제 멈춤은 그리는 장치가 있을 때만, 이 시험은 headless라 대상 여부만 본다)
	ok(bag.freeze_world and main._wants_frozen_world(), "가방은 뒤 마을을 멈추는 창")
	for cls in [DecorPanel, SettingsPanel, FacilityPanel, DialoguePanel]:
		var other: ModalPanel = cls.new()
		ok(not other.freeze_world, "멈추지 않는 창: %s" % other.get_script().get_global_name())
		other.free()
	for t in BagPanel.TABS:
		bag._set_tab(String(t[0]))
		await _frames(2)
		ok(bag.get_child_count() > 0, "가방 칸: " + String(t[1]))
		if String(t[0]) in BagPanel.PREVIEW_TABS:
			ok(bag.preview != null and bag.preview.is_inside_tree(), "미리보기: " + String(t[1]))
	# 입기 칸(X3): 칸마다 그림 타일 줄. 첫 타일은 없음, 누르면 바로 착용
	bag._set_tab("wear")
	await _frames(1)
	var pick: Control = bag.find_child("Pick_pet", true, false)
	ok(pick != null, "펫 타일 줄")
	if pick:
		var tiles := pick.get_children()
		eq(String(tiles[0].name), "Wear_pet_none", "첫 타일은 없음")
		ok(tiles.size() >= 2, "가진 펫이 타일로 있음")
		ok(tiles[1].find_children("*", "ItemIcon", true, false).size() == 1, "타일에 물건 그림")
		(tiles[tiles.size() - 1] as Button).pressed.emit()
		await _frames(1)
		ok(Game.avatar().get("pet", "none") != "none", "누르면 바로 착용")
	ok(bag.find_child("Pick_shoes", true, false) == null or bag.find_child("Pick_shoes", true, false) is HFlowContainer, "신발 칸")
	bag._set_tab("sets")
	await _frames(1)
	bag._save_set(0)
	await _frames(1)
	ok(bag._msg.contains("세트 1"), "세트 담기 안내")
	bag._set_tab("pet")
	await _frames(1)
	bag._care("pat")
	await _frames(1)
	ok(bag._msg != "", "돌보기 한마디")
	bag._set_tab("look")
	await _frames(1)
	bag.preview.turn(45)
	await _frames(1)
	bag._set_tab("tools")
	await _frames(1)
	bag._open_map()
	await _frames(3)
	var mp = main.top_modal()
	ok(mp is MapPanel, "지도 창")
	ok(not bag.visible, "지도를 펴는 동안 가방은 숨김(겹쳐 그리지 않음)")
	mp.close()
	await _frames(2)
	ok(bag.visible, "지도를 닫으면 가방이 다시 보임")
	ok(main._wants_frozen_world(), "지도를 닫아도 가방이 열려 있으면 계속 멈춤")
	bag._toggle_jar()
	await _frames(1)
	bag.close()
	await _frames(2)
	main.open_menu("shop")
	await _frames(2)
	var shop: ShopPanel = main.top_modal()
	shop._set_kind("gear")
	await _frames(2)
	var gear_cards := 0
	for it in Content.items():
		if String(it["kind"]) in ShopPanel.GROUPS["gear"]:
			gear_cards += 1
	eq(gear_cards, 16, "소품·신발 칸 상품 16개(V2 장식 5개 더함)")
	ok(_find_text(shop, "갈색 부츠"), "신발이 소품·신발 칸에 보임")
	ok(main._wants_frozen_world(), "상점도 뒤 마을을 멈추는 창")
	shop.close()
	await _frames(2)
	ok(not main._wants_frozen_world() and not main.world_frozen, "창을 모두 닫으면 멈춤 풀림")
	ok(not main.get_viewport().disable_3d and not main.backdrop.visible, "3D 다시 그림, 정지 화면 숨김")
	# 펫 단계가 마을 펫 모습에 반영(어른 펫은 메달 표시)
	var player = tree.get_first_node_in_group("player")
	ok(player != null, "플레이어")
	if player:
		var pet_node = player.get("_pet")
		if pet_node:
			eq(int(pet_node.get_meta("stage", -1)), Character.pet_stage(Character.current_pet()), "마을 펫 모습 = 지금 단계")
