extends "res://tests/test_case.gd"
## C1·C2(Joon 2026-12-23 "구름 마을도 추가해주세요. 여기는 기차가 아니라 열기구 타고 올라가는 것으로").
## 사막 마을 배움터 1단계 → 마인드 타운 열기구 정류장에 불이 켜짐 → "열기구 타기" → 열기구 장면(올라가기) → 구름 마을 →
## 열기구 정류장 → 내려가기 장면 → 마인드 타운 열기구 정류장 앞. 실제 main.tscn 위에서 돈다.
## 3.12.1(Joon 12-24): 열기구는 구름 마을만 오가고, 기차역 창에는 구름 마을이 없다.

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_cloud_c1")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_cloud_c1_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = false
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "구름", 2, {})
	Game.complete_tutorial()
	Game.state.towns.set_seen("cloud_town", "arrived")   # 첫날 이야기는 C4 시험에서 본다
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


func test_01_unlock_and_balloonport() -> void:
	for f in Content.core_facilities():
		Game.state.learning.set_facility_stage(String(f["id"]), 1)
	_set_town("snow_town", 1)
	main.world.refresh_all()
	var bp: BalloonPad = main.world.balloonport
	ok(bp != null and bp.theme == "meadow", "마인드 타운 열기구 정류장")
	ok(bp.position.distance_to(TownWorld.BALLOONPORT_POS) < 0.01, "수학 회관 뒤 자리")
	ok(not TownTravel.is_open("cloud_town"), "사막 마을 전에는 닫힘")
	bp.refresh()
	ok(not bp.is_active(), "닫혀 있으면 버너 꺼짐")
	ok((bp.get_node("Closed") as Node3D).visible, "닫힌 정류장 팻말")
	_set_town("desert_town", 1)
	ok(TownTravel.is_open("cloud_town"), "사막 마을 네 곳 1단계 → 열림")
	bp.refresh()
	ok(bp.is_active() and not (bp.get_node("Closed") as Node3D).visible, "열리면 버너가 켜지고 팻말이 사라짐")
	# 기차역 창에는 구름 마을이 없다(기차는 눈꽃·사막 마을만)
	main.world.station.interact()
	await _frames(2)
	var sp: TravelPanel = main.top_modal()
	ok(sp is TravelPanel and sp.vehicle == "train", "기차역 창")
	ok(_find(sp, "Town_cloud_town") == null, "기차역 창에는 구름 마을이 없음")
	ok(_find(sp, "Town_desert_town") != null and _find(sp, "Town_snow_town") != null, "기차역 창: 눈꽃·사막 마을")
	main.close_all_modals()
	await _frames(2)
	bp.interact()
	await _frames(2)
	var p: TravelPanel = main.top_modal()
	ok(p is TravelPanel, "어디로 갈까요 창")
	eq(p.vehicle, "balloon", "열기구 창")
	ok(p.title_text.begins_with("열기구 정류장"), "제목: %s" % p.title_text)
	eq(p.shown_towns().size(), 1, "열기구로 가는 마을은 하나")
	var card := _find(p, "Town_cloud_town")
	ok(card != null, "구름 마을 카드")
	ok(_find(p, "Town_desert_town") == null and _find(p, "Town_sea_town") == null, "다른 마을 카드는 없음")
	var ride := _find(card, "Ride") as Button
	eq(ride.text, "열기구 타기", "구름 마을은 열기구")
	ok(not ride.disabled, "탈 수 있음")
	ride.pressed.emit()
	await _settle()
	eq(main.regions.current_id(), BalloonRideRegion.ID, "열기구 장면")


func test_02_balloon_goes_up() -> void:
	var r: BalloonRideRegion = main.regions.current
	ok(r.up, "올라가는 길")
	ok(not main.hud.visible and not main.minimap.visible, "장면 동안 HUD·작은 지도 숨김")
	ok(r.camera.current, "장면 카메라")
	eq(r.to_region, CloudTownRegion.ID)
	ok(r.avatar != null, "내 캐릭터가 나옴")
	eq(r.shot_name(), "board", "처음은 타는 장면")
	ok(_find(r, "SkipButton") != null, "건너뛰기 버튼")
	r.set_process(false)
	var shots := {}
	var boarded_at := -1.0
	var top_y := -1.0
	while r.t < BalloonRideRegion.T_STOP - 0.1:
		r._tick(0.05)
		shots[r.shot_name()] = true
		top_y = maxf(top_y, r.balloon.position.y)
		if r.is_boarded() and boarded_at < 0.0:
			boarded_at = r.t
	ok(boarded_at > 0.0 and boarded_at < BalloonRideRegion.T_BOARD, "뜨기 전에 바구니에 탐(%.2f초)" % boarded_at)
	ok(r.avatar.get_parent() == r.balloon, "바구니에 탄 아이는 열기구와 같이 움직임")
	ok(shots.has("rise") and shots.has("clouds"), "떠오르기·구름층 장면: %s" % str(shots.keys()))
	ok(top_y > BalloonRideRegion.CLOUD_Y, "구름층 위로 올라감(%.1f)" % top_y)
	while r.t < BalloonRideRegion.T_END - 0.3:
		r._tick(0.05)
	ok(r.is_alighted(), "정류장에서 내림")
	ok(r.avatar.get_parent() == r, "내린 아이는 정류장 위에")
	r._tick(0.5)
	await _settle()
	eq(main.regions.current_id(), CloudTownRegion.ID, "구름 마을에 도착")


func test_03_cloud_town() -> void:
	var r: CloudTownRegion = main.regions.current
	ok(main.hud.visible and main.minimap.visible, "HUD·작은 지도 다시 보임")
	var lp: Vector3 = r.to_local(r.player.global_position)
	ok(lp.distance_to(CloudTownRegion.SPAWN) < 0.6, "정류장 앞에 섬")
	ok(r.station is BalloonPad and r.station.theme == "cloud", "열기구 정류장")
	eq(r.sites.size(), 4, "배움터 넷")
	for fid in r.sites.keys():
		eq((r.sites[fid] as CloudSite).stage, 0, "%s 처음엔 색이 빠짐" % fid)
	eq(r.arch.level, 0, "무지개 다리는 잿빛")
	eq(r.arch.lit_count(), 0)
	eq(r.decor_spots.size(), 8, "꾸미기 자리 여덟")
	eq(r.residents.size(), 6, "사람 여섯")
	ok(r.residents.has("cl_mongsil"), "구름 양 몽실이")
	ok(String(main.hud._grade_label.text).contains("빛바랜 구름 마을"), "HUD: %s" % main.hud._grade_label.text)
	var ids := []
	for pt in r.minimap_info()["points"]:
		ids.append(String(pt["id"]))
	for fid in r.sites.keys():
		ok(ids.has(fid), "작은 지도 %s" % fid)
	ok(ids.has("station") and ids.has("decor_0"), "작은 지도 정류장·꾸미기 자리")
	eq(Audio.step_sound, "cloud_step", "구름 발소리")
	eq(Audio.scene_for_region("cloud_town"), "cloud", "구름 마을 곡")
	eq(Game.state.world.region(), CloudTownRegion.ID, "지금 지역 저장")
	ok(Game.stat("cloud_visits") >= 1, "방문을 셈")


func test_04_rainbow_grade() -> void:
	var r: CloudTownRegion = main.regions.current
	var town_before: Dictionary = Progression.town_grade()
	for fid in ["cloud_science", "cloud_math"]:
		Game.state.learning.set_facility_stage(fid, 2)
		EventBus.facility_stage_changed.emit(fid, 2)
	await _frames(2)
	eq((r.sites["cloud_science"] as CloudSite).stage, 2, "과학관에 색이 돌아옴")
	eq(r.arch.level, 2, "합 4 = 무지개 둘째 등급")
	eq(r.arch.lit_count(), 5, "무지개 다섯 줄")
	eq(Progression.town_grade()["index"], town_before["index"], "마인드 타운 등급은 그대로(ADR-008)")
	(r.sites["cloud_post"] as CloudSite).interact()
	await _frames(3)
	ok(main.top_modal() is FacilityPanel, "배움터 창")
	main.close_all_modals()
	await _frames(2)
	r.residents["cl_mongsil"].interact()
	await _frames(3)
	ok(main.top_modal() is ResidentPanel, "몽실이와 이야기")
	main.close_all_modals()
	await _frames(2)


func test_05_balloon_down() -> void:
	var r: CloudTownRegion = main.regions.current
	ok(r.station.is_active(), "정류장 열기구에 불이 켜짐")
	r.station.interact()
	await _frames(2)
	var p: TravelPanel = main.top_modal()
	ok(p is TravelPanel, "정류장 창")
	ok(p.title_text.contains("열기구 정류장"), "제목: %s" % p.title_text)
	var ride := _find(_find(p, "Town_town"), "Ride") as Button
	eq(ride.text, "열기구 타기", "구름 마을에서 내려갈 때도 열기구")
	eq(p.shown_towns().size(), 1, "구름 마을 열기구는 마인드 타운에만 닿음")
	ride.pressed.emit()
	await _settle()
	var b: BalloonRideRegion = main.regions.current
	ok(b is BalloonRideRegion and not b.up, "내려가는 열기구")
	eq(b.ground_theme(), "meadow", "아래는 마인드 타운 풀밭")
	b.set_process(false)
	var low := 999.0
	while b.t < BalloonRideRegion.T_END - 0.3:
		b._tick(0.05)
		low = minf(low, b.balloon.position.y)
	ok(low < 1.0, "땅까지 내려옴")
	ok(b.is_alighted(), "내림")
	b._tick(0.5)
	await _settle()
	eq(main.regions.current_id(), "town", "마인드 타운으로 돌아옴")
	ok(main.world.player.global_position.distance_to(main.world.to_global(TownWorld.BALLOONPORT_POS)) < 6.5, "열기구 정류장 앞에 내림: %s" % str(main.world.player.global_position))
	eq(Audio.step_sound, "step")


func test_06_reduce_motion_direct_and_skip() -> void:
	Settings.reduce_motion = true
	main.world.balloonport.interact()
	await _frames(2)
	(_find(_find(main.top_modal(), "Town_cloud_town"), "Ride") as Button).pressed.emit()
	await _settle()
	eq(main.regions.current_id(), CloudTownRegion.ID, "움직임 줄이기면 장면 없이 바로 도착")
	Settings.reduce_motion = false
	main.regions.switch_to(BalloonRideRegion.ID, TownTravel.route_gate("cloud_town", "town"), true)
	await _settle()
	var b: BalloonRideRegion = main.regions.current
	(_find(b, "SkipButton") as Button).pressed.emit()
	await _settle()
	eq(main.regions.current_id(), "town", "건너뛰기면 바로 도착")
