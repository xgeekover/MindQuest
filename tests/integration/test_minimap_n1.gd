extends "res://tests/test_case.gd"
## N1(Joon 2026-12-23 "마을과 탐험에도 미니맵(확대 눌렀을 시 크게 보여지는)").
## 마을·숲·탐험 섬에서 오른쪽 아래 작은 지도, 창이 열리면 숨김, "확대"로 전체 지도, 접기, 목표 별.
## 실제 main.tscn 위에서 돈다.

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_minimap_n1")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_minimap_n1_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = true
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "지도", 2, {})
	Game.complete_tutorial()
	Game.state.adventure.open_world("w1")
	main.enter_town()
	await _frames(3)


func after_all() -> void:
	main.close_all_modals()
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


func _go(region: String) -> void:
	for i in 240:
		if not main.regions.busy:
			break
		await tree.process_frame
	main.close_all_modals()
	await _frames(1)
	main.regions.switch_to(region, "", true)
	await _frames(3)


func _point(info: Dictionary, id: String) -> Dictionary:
	for p in info.get("points", []):
		if String(p.get("id", "")) == id:
			return p
	return {}


func test_01_town_minimap() -> void:
	var mm: MinimapHud = main.minimap
	ok(mm.visible, "마을에서 작은 지도가 보임")
	var info: Dictionary = main.regions.current.minimap_info()
	eq(String(info["title"]), "마을")
	ok(info["tex"] is Texture2D, "바닥 그림")
	for f in Content.town_facilities():
		ok(not _point(info, String(f["id"])).is_empty(), "배움터 %s" % f["id"])
	for id in ["plaza", "region:home", "region:forest", "region:seashore", "adventure", "maker"]:
		ok(not _point(info, id).is_empty(), "표시 %s" % id)
	# 지금 미션의 목표 배움터에 별
	var target := String(Missions.current_main().get("target", ""))
	if target != "" and not _point(info, target).is_empty():
		ok(bool(_point(info, target).get("goal", false)), "목표 %s에 별" % target)
	# 내 자리·카메라 방향을 따라간다
	main.world.rig.yaw_deg = 135.0
	main.world.rig._apply(1.0)
	main.world.player.global_position = Vector3(5, 0, 3)
	await _frames(2)
	var pl: Dictionary = main.regions.current.minimap_player()
	ok((pl["pos"] as Vector2).distance_to(Vector2(5, 3)) < 0.01 and bool(pl["here"]), "내 자리 %s" % str(pl["pos"]))
	ok(absf(mm.canvas.yaw - deg_to_rad(135.0)) < 0.01, "지도가 카메라 방향으로 돎")
	ok((mm.canvas.me as Vector2).distance_to(Vector2(5, 3)) < 0.01, "지도 가운데가 내 자리")
	main.world.rig.yaw_deg = 45.0
	main.world.rig._apply(1.0)


func test_02_hidden_under_windows_and_fold() -> void:
	var mm: MinimapHud = main.minimap
	main.open_menu("bag")
	await _frames(2)
	ok(not mm.visible, "창이 열리면 작은 지도를 그리지 않음")
	main.close_all_modals()
	await _frames(3)
	ok(mm.visible, "창을 닫으면 다시 보임")
	mm.toggle_collapsed()
	ok(not mm.canvas.visible and mm._fold_btn.text == "지도", "접으면 '지도' 단추만")
	mm.toggle_collapsed()
	ok(mm.canvas.visible and mm._fold_btn.text == "접기", "다시 폄")
	eq(mm._expand_btn.focus_mode, Control.FOCUS_NONE, "스페이스 바가 단추를 누르지 않게 초점 없음")


func test_03_expand_opens_full_map() -> void:
	main.minimap.expand_requested.emit()
	await _frames(3)
	var p = main.top_modal()
	ok(p is MapPanel, "마을에서 확대 → 마을 지도")
	if p is RegionMapPanel:
		var v: MapCanvas = (p as RegionMapPanel).view
		eq(v.mode, "full")
		var texts := v.label_texts()
		ok(texts.has("국어 도서관") and texts.has("광장") and texts.has("내 집"), "이름표 %s" % str(texts))
		ok(texts.any(func(t): return String(t).begins_with("모험 문")), "모험 문 이름표")
		var rs := v.label_rects()
		var bad := 0
		for i in rs.size():
			ok(Rect2(Vector2.ZERO, v.size).encloses(rs[i]), "이름표가 지도 안: %s" % texts[i])
			for j in range(i + 1, rs.size()):
				if (rs[i] as Rect2).grow(-1.0).intersects(rs[j]):
					bad += 1
		eq(bad, 0, "마을 지도 이름표가 서로 겹치지 않음")
		ok(p.freeze_world, "지도 창은 뒤 화면을 멈춤(드로우콜)")
	main.close_all_modals()
	await _frames(2)


func test_04_forest_minimap() -> void:
	await _go("forest")
	eq(main.regions.current_id(), "forest")
	await _frames(2)
	ok(main.minimap.visible, "숲에서도 작은 지도")
	var info: Dictionary = main.regions.current.minimap_info()
	ok(not _point(info, "hut").is_empty() and not _point(info, "to_town").is_empty(), "학습소·마을로")
	main.open_region_map()
	await _frames(3)
	var p = main.top_modal()
	ok(p is RegionMapPanel and not (p is MapPanel), "숲 전체 지도")
	if p:
		eq(p.title_text, "초록 숲 지도")
	main.close_all_modals()
	await _frames(2)
	await _go("town")


func test_05_island_minimap() -> void:
	var isl := ""
	for id in main.regions.region_ids():
		if String(id).begins_with("isl_") and not String(id).ends_with("_boss"):
			isl = String(id)
			break
	ok(isl != "", "탐험 섬이 있음")
	if isl == "":
		return
	await _go(isl)
	await _frames(3)
	ok(main.minimap.visible, "섬에서도 작은 지도(마을 HUD는 숨어도)")
	var r = main.regions.current
	var info: Dictionary = r.minimap_info()
	ok(info["tex"] is Texture2D, "섬 바닥 그림")
	var lanterns: Array = info["points"].filter(func(p): return String(p.get("icon", "")) == "lantern")
	eq(lanterns.size(), r.zones().size(), "구역마다 큰 등불")
	ok(info["points"].any(func(p): return String(p.get("icon", "")) == "enemy"), "흐림이 표시")
	ok(info["points"].any(func(p): return bool(p.get("goal", false))), "다음 목표 별")
	var img: Image = (info["tex"] as Texture2D).get_image()
	var start: Vector3 = r.start_point(0)
	var b: Rect2 = info["bounds"]
	var px := Vector2i(int((start.x - b.position.x) * 4), int((start.z - b.position.y) * 4))
	ok(img.get_pixelv(px).a > 0.5, "출발 자리에 땅 그림")
	main.open_region_map()
	await _frames(3)
	var p = main.top_modal()
	ok(p is RegionMapPanel, "섬 전체 지도")
	if p is RegionMapPanel:
		var rp := p as RegionMapPanel
		ok(rp.view.label_texts().has("등불 1"), "등불 이름표")
		ok(absf(rp.view.yaw - r.minimap_yaw()) < 0.01, "처음엔 화면 방향")
		rp.toggle_upright()
		await _frames(1)
		eq(rp.view.yaw, 0.0, "반듯하게 보기")
		eq(rp._turn_btn.text, "화면 방향으로 보기")
		ok(rp.view.label_texts().has("등불 1"), "돌려도 이름표 그대로")
	main.close_all_modals()
	await _frames(2)
	await _go("town")


func test_06_title_hides() -> void:
	main.show_title()
	await _frames(2)
	ok(not main.minimap.visible, "처음 화면에서는 숨김")
	Game.load_profile(1)
	main.enter_town()
	await _frames(3)
	ok(main.minimap.visible)
