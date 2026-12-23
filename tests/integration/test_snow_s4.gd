extends "res://tests/test_case.gd"
## S4: 눈꽃 마을 놀이 3가지. 눈 결정(그림으로 저장 왕복), 눈사람 꾸미기(크기·소품 사기·세우기·저장),
## 고드름 실로폰(누르기·곡 연주).

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_snow_s4")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_snow_s4_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = true
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "눈송이", 2, {})
	Game.complete_tutorial()
	Game.state.towns.set_seen("snow_town", "arrived")   # S5 첫날 안내 이야기는 test_snow_s5에서 본다
	main.enter_town()
	await _frames(3)
	main.regions.switch_to(SnowTownRegion.ID, TownTravel.ARRIVE_GATE, true)
	await _frames(4)


func after_all() -> void:
	main.close_all_modals()
	await _frames(2)
	if main.regions.current_id() != "town":
		main.regions.switch_to("town", "", true)
	main.queue_free()
	await _frames(2)
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.config_path))
	Settings.config_path = _old_cfg
	Settings.reduce_motion = _old_reduce


func _frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


func _buttons(root: Node, contains: String) -> Array:
	var out: Array = []
	for b in root.find_children("*", "Button", true, false):
		if String((b as Button).text).contains(contains):
			out.append(b)
	return out


func test_01_snowflake_saves_as_paint() -> void:
	var info := Content.minigame("act_snowflake")
	eq(String(info.get("facility", "")), "snow_math", "얼음 수학 공방 활동")
	ok(Content.minigames_for("snow_math", 1).size() >= 1, "1~2학년도 보임")
	var host := MinigameHost.new()
	host.minigame_id = "act_snowflake"
	main.open_modal(host)
	await _frames(3)
	var pad = host._game
	ok(pad != null, "눈 결정 판")
	ok(pad.stage is SnowStage, "3D 무대")
	var seed_only: Node3D = pad.stage.model()
	ok(seed_only != null and seed_only.get_node_or_null("Seed") != null and seed_only.get_node_or_null("Ice") == null, "그리기 전엔 육각 씨앗만")
	pad.auto_play_for_test()
	await _frames(2)
	var flake: Node3D = pad.stage.model()
	var ice: MeshInstance3D = flake.get_node_or_null("Ice")
	ok(ice != null and ice.mesh.get_surface_count() == 1, "그린 선이 얼음 결정 3D로")
	ok((ice.mesh as ArrayMesh).surface_get_array_len(0) > 24 * 6, "열두 방향 가지")
	var doc: Dictionary = pad.export_data()
	eq(CreationCodec.validate(doc), [], "그림 형식에 맞음")
	eq((doc["strokes"] as Array).size(), 2 * 12, "선 2개가 열두 벌로")
	var res := Studio.save_creation("paint", doc, "")
	ok(res["ok"], "보관함에 저장")
	var back := Studio.load_creation(String(res["id"]))
	ok(back["ok"] and (back["data"]["strokes"] as Array).size() == 24, "다시 열기")
	main.close_all_modals()
	await _frames(2)


func test_02_snowman() -> void:
	var r: SnowTownRegion = main.regions.current
	var spot: SnowPlaySpot = r.plays["snowman"]
	ok(not spot.has_snowman(), "처음엔 눈 더미")
	spot.interact()
	await _frames(2)
	var p = main.top_modal()
	ok(p is SnowmanPanel, "눈사람 창")
	ok(p.stage is SnowStage and p.stage.is_inside_tree(), "3D 미리 보기 무대")
	var holder: Node3D = p.stage.model()
	ok(holder != null and holder.get_node_or_null("Snowman") != null, "3D 눈사람 모형")
	var stage_before: SnowStage = p.stage
	# 아래를 작게 → 세우기 막힘
	p._pick_size(0, 0)
	await _frames(1)
	var place: Button = p.find_child("Place", true, false)
	ok(place.disabled, "아래가 작으면 세울 수 없음")
	ok(p.stage == stage_before and p.stage.is_inside_tree(), "다시 그려도 같은 무대")
	await _frames(2)
	ok(absf(p.stage.model().rotation.z) > 0.1, "서지 못하는 눈사람은 기울어짐")
	p._pick_size(0, 2)
	await _frames(1)
	place = p.find_child("Place", true, false)
	ok(not place.disabled, "다시 크게 하면 세울 수 있음")
	# 소품 사기
	Progression.grant_coins(100)
	var before := Game.coins()
	p._buy("sm_hat_knit")
	await _frames(1)
	ok(Game.has_item("sm_hat_knit"), "털모자 샀음")
	eq(Game.coins(), before - 20, "코인 20")
	eq(String(p.design["hat"]), "sm_hat_knit", "산 모자를 바로 씀")
	p._wear("scarf", "sm_scarf_red")
	eq(String(p.design["scarf"]), "", "사지 않은 목도리는 못 씀")
	p._place()
	await _frames(2)
	ok(main.top_modal() == null, "세우면 창이 닫힘")
	ok(spot.has_snowman(), "광장에 눈사람")
	eq(Game.state.towns.snowman("snow_town")["hat"], "sm_hat_knit", "저장 칸")
	eq(String(spot.get_node("Model").name), "Model")
	ok(spot.get_node("Model").get_child_count() > 6, "눈사람 모양")
	# 저장 파일 왕복
	Game.save_now()
	var res: Dictionary = Game.repository.load_slot(Game.slot)
	ok(res["ok"], "저장 파일 읽기")
	var again := GameState.new(res["data"])
	eq(again.towns.snowman("snow_town")["sizes"], [2, 1, 0], "다시 불러와도 그대로")
	eq(again.towns.snowman("snow_town")["hat"], "sm_hat_knit")


func test_03_icicle() -> void:
	var r: SnowTownRegion = main.regions.current
	r.plays["icicle"].interact()
	await _frames(2)
	var p = main.top_modal()
	ok(p is IciclePanel, "고드름 실로폰 창")
	p.strike(0)
	ok(p.rig.lit[0] > 0.9, "누른 고드름이 빛남")
	ok(IcicleRig.length_of(0) > IcicleRig.length_of(7), "도 고드름이 높은 도보다 긺")
	ok(p.stage is SnowStage and p.stage.is_inside_tree(), "3D 무대")
	var ice: MeshInstance3D = p.rig.get_node("Icicle_0/Ice")
	ok(ice != null and (ice.mesh as ArrayMesh).surface_get_array_len(0) > 300, "얼음 마디로 만든 고드름")
	# 화면에서 고드름을 눌러도 울린다(3D 자리 → 화면 자리)
	await _frames(2)
	p.rig.lit.fill(0.0)
	var top: Vector2 = p.stage.screen_of(p.rig.top_of(3))
	var tip: Vector2 = p.stage.screen_of(p.rig.tip_of(3))
	p._on_stage_click((top + tip) * 0.5)
	ok(p.rig.lit[3] > 0.9, "가운데를 누른 고드름(파)이 빛남")
	p.rebuild()
	await _frames(1)
	ok(p.stage.is_inside_tree(), "다시 그려도 무대 유지")
	p.play_example("twinkle")
	await _frames(1)
	ok(p.player.playing, "곡 연주")
	eq(p.playing_name, "반짝반짝 작은 별")
	var s0: int = p.player.step
	p.rig.lit.fill(0.0)
	p.player.tick(0.4)
	ok(p.player.step > s0, "박이 나아감")
	ok(p.rig.lit.max() > 0.9, "그 박의 고드름이 빛남")
	p.close()
	await _frames(2)
	ok(not p.player.playing if is_instance_valid(p) else true, "닫으면 멈춤")
