extends "res://tests/test_case.gd"
## O1·O2(Joon 2026-12-24 "바닷속 마을은 마인드 타운에서 출발할 수 있게 하고, 기차나 열기구가 아니라 잠수함을 타고 내려가는 것으로").
## 구름 마을 배움터 1단계 → 마인드 타운 항구 잠수함이 색을 띰 → "잠수함 타기" → 잠수함 장면(내려가기) → 바닷속 마을 →
## 잠수함 정류장 → 올라가기 장면 → 마인드 타운 항구 앞. 다른 마을에서는 바로 못 간다. 실제 main.tscn 위에서 돈다.

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_sea_o1")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_sea_o1_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = false
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "바다", 2, {})
	Game.complete_tutorial()
	Game.state.towns.set_seen("sea_town", "arrived")   # 첫날 이야기는 O4 시험에서 본다
	main.enter_town()
	await _frames(3)


func after_all() -> void:
	main.close_all_modals()
	await _settle()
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


func _settle() -> void:
	for i in 300:
		if not main.regions.busy:
			break
		await tree.process_frame
	await _frames(2)


func _find(root: Node, node_name: String) -> Node:
	if root.name == node_name:
		return root
	for ch in root.get_children():
		var r := _find(ch, node_name)
		if r:
			return r
	return null


func _set_town(tid: String, n: int) -> void:
	for f in TownTravel.town_facilities(tid):
		Game.state.learning.set_facility_stage(String(f["id"]), n)


func test_01_harbor_unlock() -> void:
	for f in Content.core_facilities():
		Game.state.learning.set_facility_stage(String(f["id"]), 1)
	_set_town("snow_town", 1)
	_set_town("desert_town", 1)
	main.world.refresh_all()
	var hb: SubmarineDock = main.world.harbor
	ok(hb != null, "마인드 타운에 잠수함 항구")
	var lp := hb.position
	ok(Vector2(lp.x, lp.z).length() < 36.0, "항구는 울타리 안(%.1f)" % Vector2(lp.x, lp.z).length())
	ok(not TownTravel.is_open("sea_town"), "구름 마을 전에는 닫힘")
	hb.refresh()
	ok(not hb.is_active() and hb._closed.visible, "닫혀 있으면 잿빛 잠수함과 닫힘 팻말")
	var ids := []
	for pt in main.regions.current.minimap_info()["points"]:
		ids.append(String(pt["id"]))
	ok(ids.has("harbor"), "작은 지도에 항구")
	_set_town("cloud_town", 1)
	ok(TownTravel.is_open("sea_town"), "구름 마을 네 곳 1단계 → 열림")
	hb.refresh()
	ok(hb.is_active() and not hb._closed.visible, "노란 잠수함이 떠 있음")
	# 기차역 창에도 바닷속 마을 카드(잠수함 타기)가 보인다
	main.world.station.interact()
	await _frames(2)
	var p0: TravelPanel = main.top_modal()
	eq((_find(_find(p0, "Town_sea_town"), "Ride") as Button).text, "잠수함 타기", "기차역에서도 잠수함으로")
	eq((_find(_find(p0, "Town_cloud_town"), "Ride") as Button).text, "열기구 타기")
	main.close_all_modals()
	await _frames(2)
	hb.interact()
	await _frames(2)
	var p: TravelPanel = main.top_modal()
	ok(p is TravelPanel and p.title_text.contains("잠수함 항구"), "항구 창: %s" % p.title_text)
	var ride := _find(_find(p, "Town_sea_town"), "Ride") as Button
	eq(ride.text, "잠수함 타기")
	ok(not ride.disabled, "탈 수 있음")
	ride.pressed.emit()
	await _settle()
	eq(main.regions.current_id(), SubmarineRideRegion.ID, "잠수함 장면")


func test_02_submarine_goes_down() -> void:
	var r: SubmarineRideRegion = main.regions.current
	ok(r.down, "내려가는 길")
	ok(not main.hud.visible and not main.minimap.visible, "장면 동안 HUD·작은 지도 숨김")
	ok(r.camera.current, "장면 카메라")
	eq(r.to_region, SeaTownRegion.ID)
	ok(r.avatar != null, "내 캐릭터가 나옴")
	eq(r.shot_name(), "board", "처음은 타는 장면")
	ok(_find(r, "SkipButton") != null, "건너뛰기 버튼")
	ok(_find(r, "WaterSurface") != null and _find(r, "LightRays") != null, "물 위와 햇살 기둥")
	r.set_process(false)
	var shots := {}
	var boarded_at := -1.0
	var low_y := 999.0
	var under_bg := false
	while r.t < SubmarineRideRegion.T_STOP - 0.1:
		r._tick(0.05)
		shots[r.shot_name()] = true
		low_y = minf(low_y, r.sub.position.y)
		if r.is_boarded() and boarded_at < 0.0:
			boarded_at = r.t
		if r.camera.position.y < -5.0 and r.env.background_color != SubmarineRideRegion.SURFACE_SKY:
			under_bg = true
	ok(boarded_at > 0.0 and boarded_at < SubmarineRideRegion.T_BOARD, "떠나기 전에 탐(%.2f초)" % boarded_at)
	ok(r.avatar.get_parent() == r.sub, "조종석의 아이는 잠수함과 같이 움직임")
	ok(shots.has("dive") and shots.has("deep"), "잠기기·깊은 곳 장면: %s" % str(shots.keys()))
	ok(low_y < SubmarineRideRegion.DEPTH + 1.0, "바닷속 바닥까지 내려감(%.1f)" % low_y)
	ok(under_bg, "물속에서는 바다색 바탕")
	ok(r.lamp.visible, "깊은 곳에서 앞 등불이 켜짐")
	while r.t < SubmarineRideRegion.T_END - 0.3:
		r._tick(0.05)
	ok(r.is_alighted(), "정류장에서 내림")
	ok(r.avatar.get_parent() == r, "내린 아이는 정류장 위에")
	r._tick(0.5)
	await _settle()
	eq(main.regions.current_id(), SeaTownRegion.ID, "바닷속 마을에 도착")


func test_03_sea_town() -> void:
	var r: SeaTownRegion = main.regions.current
	ok(main.hud.visible and main.minimap.visible, "HUD·작은 지도 다시 보임")
	var lp: Vector3 = r.to_local(r.player.global_position)
	ok(lp.distance_to(SeaTownRegion.SPAWN) < 0.6, "정류장 앞에 섬")
	ok(r.station is SubmarineDock and r.station.theme == "sea", "잠수함 정류장")
	ok(r.rig.camera.environment == r.env and r.env.background_color == SeaTownRegion.WATER, "물속 빛(이 마을 카메라만)")
	eq(r.sites.size(), 4, "배움터 넷")
	for fid in r.sites.keys():
		eq((r.sites[fid] as SeaSite).stage, 0, "%s 처음엔 불빛이 꺼짐" % fid)
	eq(r.coral.level, 0, "진주 산호는 꺼짐")
	eq(r.decor_spots.size(), 8, "꾸미기 자리 여덟")
	eq((r.decor_spots[0] as CloudDecorSpot).town_id, "sea_town", "바닷속 꾸미기 자리")
	eq(r.residents.size(), 6, "사람 여섯")
	ok(r.residents.has("se_neuri"), "바다거북 느릿이")
	ok(String(main.hud._grade_label.text).contains("어두운 바다 마을"), "HUD: %s" % main.hud._grade_label.text)
	var ids := []
	for pt in r.minimap_info()["points"]:
		ids.append(String(pt["id"]))
	for fid in r.sites.keys():
		ok(ids.has(fid), "작은 지도 %s" % fid)
	ok(ids.has("station") and ids.has("decor_0"), "작은 지도 정류장·꾸미기 자리")
	eq(Audio.step_sound, "sea_step", "바닷속 발소리")
	eq(Game.state.world.region(), SeaTownRegion.ID, "지금 지역 저장")
	ok(Game.stat("sea_visits") >= 1, "방문을 셈")


func test_04_coral_grade() -> void:
	var r: SeaTownRegion = main.regions.current
	var town_before: Dictionary = Progression.town_grade()
	for fid in ["sea_science", "sea_math"]:
		Game.state.learning.set_facility_stage(fid, 2)
		EventBus.facility_stage_changed.emit(fid, 2)
	await _frames(2)
	eq((r.sites["sea_science"] as SeaSite).stage, 2, "과학관에 불이 켜짐")
	eq(r.coral.level, 2, "합 4 = 둘째 등급")
	eq(r.coral.lit_count(), 5, "산호 등 다섯")
	eq(Progression.town_grade()["index"], town_before["index"], "마인드 타운 등급은 그대로(ADR-008)")
	(r.sites["sea_port"] as SeaSite).interact()
	await _frames(3)
	ok(main.top_modal() is FacilityPanel, "배움터 창")
	main.close_all_modals()
	await _frames(2)
	r.residents["se_neuri"].interact()
	await _frames(3)
	ok(main.top_modal() is ResidentPanel, "느릿이와 이야기")
	main.close_all_modals()
	await _frames(2)


func test_05_only_harbor_from_sea() -> void:
	var r: SeaTownRegion = main.regions.current
	ok(r.station.is_active(), "정류장 잠수함 갈 수 있음")
	r.station.interact()
	await _frames(2)
	var p: TravelPanel = main.top_modal()
	ok(p.title_text.contains("잠수함"), "제목: %s" % p.title_text)
	for tid in ["snow_town", "desert_town", "cloud_town"]:
		var card := _find(p, "Town_" + tid)
		ok((_find(card, "Ride") as Button).disabled, "%s는 바로 못 감" % tid)
		ok(String((_find(card, "Status") as Label).text).contains("항구"), "까닭: %s" % (_find(card, "Status") as Label).text)
	var ride := _find(_find(p, "Town_town"), "Ride") as Button
	eq(ride.text, "잠수함 타기", "마인드 타운으로는 잠수함")
	ok(not ride.disabled)
	ride.pressed.emit()
	await _settle()
	var b: SubmarineRideRegion = main.regions.current
	ok(b is SubmarineRideRegion and not b.down, "올라가는 잠수함")
	b.set_process(false)
	var high := -999.0
	while b.t < SubmarineRideRegion.T_END - 0.3:
		b._tick(0.05)
		high = maxf(high, b.sub.position.y)
	ok(high > -1.0, "물 위까지 올라옴(%.1f)" % high)
	ok(b.is_alighted(), "내림")
	b._tick(0.5)
	await _settle()
	eq(main.regions.current_id(), "town", "마인드 타운으로 돌아옴")
	var pp: Vector3 = main.regions.current.get_player().global_position
	ok(Vector2(pp.x, pp.z).distance_to(Vector2(TownWorld.HARBOR_POS.x, TownWorld.HARBOR_POS.z)) < 7.0, "항구 앞에 섬")
	eq(Audio.step_sound, "step")


func test_06_other_town_and_reduce_motion() -> void:
	# 눈꽃 마을 기차역에서는 바닷속 마을 카드가 닫혀 있다(항구로 먼저)
	main.regions.switch_to("snow_town", TownTravel.ARRIVE_GATE, true)
	await _settle()
	main.regions.current.station.interact()
	await _frames(2)
	var card := _find(main.top_modal(), "Town_sea_town")
	ok((_find(card, "Ride") as Button).disabled, "눈꽃 마을에서는 못 감")
	main.close_all_modals()
	await _frames(2)
	main.regions.switch_to("town", TownTravel.ARRIVE_GATE, true)
	await _settle()
	Settings.reduce_motion = true
	main.world.harbor.interact()
	await _frames(2)
	(_find(_find(main.top_modal(), "Town_sea_town"), "Ride") as Button).pressed.emit()
	await _settle()
	eq(main.regions.current_id(), SeaTownRegion.ID, "움직임 줄이기면 장면 없이 바로 도착")
	main.regions.current.station.interact()
	await _frames(2)
	(_find(_find(main.top_modal(), "Town_town"), "Ride") as Button).pressed.emit()
	await _settle()
	eq(main.regions.current_id(), "town")
	var pp: Vector3 = main.regions.current.get_player().global_position
	ok(Vector2(pp.x, pp.z).distance_to(Vector2(TownWorld.HARBOR_POS.x, TownWorld.HARBOR_POS.z)) < 7.0, "바로 가도 항구 앞에 섬")
	Settings.reduce_motion = false
	main.regions.switch_to(SubmarineRideRegion.ID, TownTravel.route_gate("town", "sea_town"), true)
	await _settle()
	var b: SubmarineRideRegion = main.regions.current
	(_find(b, "SkipButton") as Button).pressed.emit()
	await _settle()
	eq(main.regions.current_id(), SeaTownRegion.ID, "건너뛰기면 바로 도착")
