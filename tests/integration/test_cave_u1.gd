extends "res://tests/test_case.gd"
## U1~U4: 쥐라기 마을 배움터 1단계 → 마인드 타운 지하철역이 열림 → "지하터널 열차 타기" → 땅 층을 지나는 장면 → 땅속 마을
## (친구들·광물·샘·꾸미기·축제) → 열차로 돌아옴 → 지하철역 앞. 실제 main.tscn 위에서 돈다.

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_cave_u1")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_cave_u1_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = false
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "땅속", 2, {"pet": "pet_puppy"})
	Game.complete_tutorial()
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


func _set_stage(fid: String, n: int) -> void:
	Game.state.learning.set_facility_stage(fid, n)
	EventBus.facility_stage_changed.emit(fid, n)


func _set_town(tid: String, n: int) -> void:
	for f in TownTravel.town_facilities(tid):
		_set_stage(String(f["id"]), n)


func test_01_station_unlock() -> void:
	for f in Content.core_facilities():
		_set_stage(String(f["id"]), 1)
	for tid in ["snow_town", "desert_town", "cloud_town", "sea_town"]:
		_set_town(tid, 1)
	await _frames(1)
	var tp: TunnelDock = main.world.tunnelport
	ok(tp != null, "마인드 타운에 지하철역")
	ok(not TownTravel.is_open("cave_town") and not tp.is_active() and tp._closed.visible, "쥐라기 마을 전에는 닫힘")
	ok(not Quests.available_ids("npc_daon").has("q_daon_cave1"), "열리기 전에는 퀘스트 없음")
	var ids := []
	for pt in main.regions.current.minimap_info()["points"]:
		ids.append(String(pt["id"]))
	ok(ids.has("tunnelport"), "작은 지도에 지하철역")
	_set_town("dino_town", 1)
	await _frames(1)
	ok(TownTravel.is_open("cave_town") and tp.is_active() and not tp._closed.visible, "쥐라기 마을 네 곳 1단계 → 열림")
	ok(Quests.available_ids("npc_daon").has("q_daon_cave1") and Quests.accept("q_daon_cave1"), "다온이 땅속 마을 퀘스트를 줌")
	tp.interact()
	await _frames(2)
	var p: TravelPanel = main.top_modal()
	ok(p is TravelPanel and p.title_text.contains("지하철역"), "역 창: %s" % p.title_text)
	eq(p.shown_towns().size(), 1, "지하터널 열차는 땅속 마을만")
	var ride := _find(_find(p, "Town_cave_town"), "Ride") as Button
	eq(ride.text, "지하터널 열차 타기")
	ok(not ride.disabled)
	ride.pressed.emit()
	await _settle()
	eq(main.regions.current_id(), TunnelRideRegion.ID, "열차 장면")


func test_02_ride_down() -> void:
	var r: TunnelRideRegion = main.regions.current
	ok(r.down and not main.hud.visible and not main.minimap.visible, "내려가는 길, HUD·작은 지도 숨김")
	ok(r.camera.current and r.avatar != null and r.pet != null, "장면 카메라, 내 캐릭터와 강아지")
	eq(r.shot_name(), "board")
	eq(r.depth_text(0.0), "땅 위")
	r.set_process(false)
	var shots := {}
	var texts := {}
	var boarded_at := -1.0
	var last_x := -1.0
	while r.t < TunnelRideRegion.T_END - 0.2:
		r._tick(0.05)
		shots[r.shot_name()] = true
		texts[String((_find(r, "DepthLabel") as Label).text)] = true
		var x: float = r.train_x_at(r.t)
		ok(x >= last_x - 0.0001, "열차는 뒤로 가지 않음")
		last_x = x
		if r.is_boarded() and boarded_at < 0.0:
			boarded_at = r.t
	ok(boarded_at > 0.8 and boarded_at < TunnelRideRegion.T_BOARD, "떠나기 전에 탐(%.2f초)" % boarded_at)
	for s in ["leave", "tunnel", "cavern", "arrive"]:
		ok(shots.has(s), "%s 장면" % s)
	for w in ["겉흙", "찰흙", "모래", "자갈", "화석", "수정 바위", "땅속 마을"]:
		ok(texts.keys().any(func(y): return String(y).contains(w)), "%s 층을 지남" % w)
	ok(r.is_alighted() and r.avatar.get_parent() == r, "내려서 승강장에 섬")
	ok(absf((r.units[0] as Node3D).position.x - r.end_pos.x) < 0.01, "역에 멈춤")
	main.close_all_modals()   # 퀘스트를 받을 때 나온 다온 이야기
	await _frames(2)
	r._tick(0.5)
	await _settle()
	eq(main.regions.current_id(), CaveTownRegion.ID, "땅속 마을에 도착")


func test_03_arrive_story_and_town() -> void:
	await _frames(30)
	var p = main.top_modal()
	ok(p is ResidentPanel and p.story_key == "arrive" and String(p.current_line()).contains("두디"), "두디가 처음 온 날 이야기를 들려줌")
	main.close_all_modals()
	await _frames(2)
	ok(Game.state.quests.flag("cave_town_arrived") and Game.stat("cave_visits") >= 1, "도착 깃발·방문 수")
	ok(Game.has_achievement("ach_cave_trip"), "업적: 땅속 마을 손님")
	var r: CaveTownRegion = main.regions.current
	ok(main.hud.visible and main.minimap.visible, "HUD·작은 지도 다시 보임")
	ok(r.to_local(r.player.global_position).distance_to(CaveTownRegion.SPAWN) < 0.6, "역 앞에 섬")
	ok(r.station is TunnelDock and r.station.theme == "cave" and r.station.is_active(), "땅속 역")
	ok(r.rig.camera.environment == r.env, "동굴 빛(이 마을 카메라만)")
	eq(r.sites.size(), 4, "배움터 넷")
	eq(r.spring.level, 0, "빛샘은 말라 있음")
	eq(r.residents.size(), 10, "친구 열")
	eq(r.discoveries.size(), 11, "광물 여덟·샘 셋")
	eq(r.decor_spots.size(), 8, "꾸미기 자리 여덟")
	eq((r.decor_spots[0] as CloudDecorSpot).town_id, "cave_town")
	eq(Audio.step_sound, "cave_step")
	eq(Audio.scene_for_region("cave_town"), "cave")
	ok(r.big_spots.size() >= 14, "큰 버섯·수정 %d무리" % r.big_spots.size())
	for q in r.big_spots:
		ok(CaveTownRegion.clear_spot(q, 1.2), "큰 버섯은 길·자리를 막지 않음 %s" % str(q))
	var ids := []
	for pt in r.minimap_info()["points"]:
		ids.append(String(pt["id"]))
	for k in ["plaza", "station", "decor_0", "find_quartz", "find_hot", "cv_story"]:
		ok(ids.has(k), "작은 지도 %s" % k)


## 카메라 쪽 벽은 감추고 건너편 벽은 보인다. 돌리면 바뀐다.
func test_04_walls_make_way_for_camera() -> void:
	var r: CaveTownRegion = main.regions.current
	for yaw in [45.0, -135.0, 0.0]:
		r.rig.yaw_deg = yaw
		r.rig._yaw_current = yaw
		r._update_walls()
		var y := deg_to_rad(yaw)
		var near := Vector3(sin(y), 0, cos(y))
		ok(not (r.walls[CaveTownRegion.sector_of(near)] as Node3D).visible, "%.0f°: 앞쪽 벽 감춤" % yaw)
		ok((r.walls[CaveTownRegion.sector_of(-near)] as Node3D).visible, "%.0f°: 건너편 벽 보임" % yaw)
	r.rig.yaw_deg = 45.0


func test_05_minerals_and_springs() -> void:
	var r: CaveTownRegion = main.regions.current
	(r.discoveries["quartz"] as CaveDiscovery).interact()
	eq(Game.stat("cave_minerals"), 1, "처음 본 광물을 셈")
	(r.discoveries["quartz"] as CaveDiscovery).interact()
	eq(Game.stat("cave_minerals"), 1, "같은 광물은 다시 세지 않음")
	ok(not Game.has_achievement("ach_cave_minerals"))
	for id in ["amethyst", "pyrite", "halite", "talc"]:
		(r.discoveries[id] as CaveDiscovery).interact()
	await _frames(1)
	ok(Game.has_achievement("ach_cave_minerals"), "업적: 꼬마 광물 박사(다섯 가지)")
	for id in CaveDiscovery.SPRINGS:
		(r.discoveries[id] as CaveDiscovery).interact()
	await _frames(1)
	eq(Game.stat("cave_springs"), 3)
	ok(Game.has_achievement("ach_cave_springs"), "업적: 샘물 탐험가")
	# 땅속 호수 물 위로는 걸어 들어가지 못한다(바위 줄). 마루 앞은 열려 있다
	for x in [-1.0, 0.8, 1.5, 2.1, 5.1, 5.6, 6.4, 8.0, 10.0]:
		var w0 := r.to_global(Vector3(x, 0.8, 22.0))
		var hit := r.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(w0, r.to_global(Vector3(x, 0.8, 30.0))))
		ok(not hit.is_empty(), "x=%.1f 물가는 막힘" % x)
	# 관찰 자리마다 걸어가 닿을 수 있다(막힌 물체 밖, 걷는 범위 안)
	for id in r.discoveries.keys():
		var d: CaveDiscovery = r.discoveries[id]
		var at := d.interact_point()
		ok(r.to_local(at).length() < CaveTownRegion.WALK_RADIUS, "%s 앞은 걷는 범위" % id)
		var free = r.player.free_spot_near(at)
		ok(free != null and (free as Vector3).distance_to(at) < d.interact_radius(), "%s 앞에 설 수 있음" % id)


func test_06_talk_hall_and_decor() -> void:
	var r: CaveTownRegion = main.regions.current
	for pid in ["cv_saemi", "cv_t_math"]:
		r.residents[pid].interact()
		await _frames(3)
		ok(main.top_modal() is ResidentPanel, "%s와 이야기" % pid)
		main.close_all_modals()
		await _frames(2)
	(r.sites["cv_science"] as CaveSite).interact()
	await _frames(3)
	ok(main.top_modal() is FacilityPanel, "배움터 창")
	main.close_all_modals()
	await _frames(2)
	var spot: CloudDecorSpot = r.decor_spots[2]
	spot.interact()
	await _frames(3)
	var p = main.top_modal()
	ok(p is CloudDecorPanel and p.town_id == "cave_town" and p.stage.stage_theme == "cave", "땅속 꾸미기 창")
	ok(_find(p, "Item_ud_glow_jar") != null and _find(p, "Item_jd_egg_lamp") == null, "땅속 소품만 보임")
	Game.state.profile.set_coins(100)
	p._buy("ud_glow_jar")
	await _frames(2)
	eq(Game.coins(), 75, "코인 25 씀")
	(_find(p, "Place") as Button).pressed.emit()
	await _frames(3)
	eq(spot.model_name(), "glow_jar", "자리에 반딧불 병")
	for k in 3:   # 같은 자리에 치웠다 놓기를 되풀이해도 한 자리
		spot.interact()
		await _frames(3)
		main.top_modal()._remove()
		await _frames(2)
		main.close_all_modals()
		await _frames(2)
		spot.interact()
		await _frames(3)
		main.top_modal().choice["item"] = "ud_glow_jar"
		main.top_modal()._place()
		await _frames(2)
	eq(Game.stat("cave_decor"), 1, "되풀이해도 꾸민 자리는 하나")
	eq(spot.model_name(), "glow_jar")
	ok(Game.state.quests.flag("cave_town_decor"), "퀘스트 깃발")
	for i in [0, 1]:
		r.decor_spots[i].interact()
		await _frames(3)
		main.top_modal()._place()
		await _frames(2)
	eq(Game.stat("cave_decor"), 3, "꾸민 자리 셋")
	ok(Game.has_achievement("ach_cave_decor"), "업적: 땅속 꾸미기 달인")
	eq(Game.coins(), 75 + 15, "한 번 산 소품은 다시 사지 않음(업적 코인 15)")


func test_07_grade_and_festival() -> void:
	var r: CaveTownRegion = main.regions.current
	var before: Dictionary = Progression.town_grade()
	_set_stage("cv_science", 1)
	await _frames(2)
	eq((r.sites["cv_science"] as CaveSite).stage, 1)
	eq(r.spring.level, 1, "빛샘에 물이 참")
	ok(r.festival == null, "축제 전")
	for f in ["cv_science", "cv_math", "cv_society", "cv_story"]:
		_set_stage(f, 2)
	await _frames(4)
	eq(TownTravel.warmth("cave_town")["name"], "수정 빛 축제 마을")
	eq(r.spring.level, 3)
	eq(r.spring.lit_count(), 6, "수정 여섯 모두 빛남")
	ok(r.festival != null and r.festival.find_child("Parade", true, false).get_child_count() == 6, "축제 장식과 춤추는 꼬마 여섯")
	eq(Game.stat("cave_festivals"), 1)
	ok(Game.has_achievement("ach_cave_festival"), "업적: 수정 빛 축제의 주인공")
	eq(Audio.scene_for_region("cave_town"), "cave_festival")
	var p = main.top_modal()
	ok(p is ResidentPanel and p.story_key == "festival", "두디가 축제 이야기를 들려줌")
	main.close_all_modals()
	await _frames(2)
	eq(Progression.town_grade()["index"], before["index"], "마인드 타운 등급은 그대로(ADR-008)")


func test_08_ride_up() -> void:
	var r: CaveTownRegion = main.regions.current
	r.station.interact()
	await _frames(2)
	var p: TravelPanel = main.top_modal()
	eq(p.shown_towns().size(), 1, "카드는 마인드 타운 하나")
	ok(String((_find(p, "Tip") as Label).text).contains("마인드 타운 지하철역에만"), "안내 글: %s" % (_find(p, "Tip") as Label).text)
	(_find(_find(p, "Town_town"), "Ride") as Button).pressed.emit()
	await _settle()
	var b: TunnelRideRegion = main.regions.current
	ok(not b.down and b.start_pos.y < -20.0 and absf(b.end_pos.y) < 0.01, "올라오는 길")
	b.set_process(false)
	while b.t < TunnelRideRegion.T_END - 0.2:
		b._tick(0.05)
	eq(String((_find(b, "DepthLabel") as Label).text), "땅 위")
	ok(b.is_alighted())
	b._tick(0.5)
	await _settle()
	eq(main.regions.current_id(), "town")
	var pp: Vector3 = main.regions.current.get_player().global_position
	ok(Vector2(pp.x, pp.z).distance_to(Vector2(TownWorld.TUNNELPORT_POS.x, TownWorld.TUNNELPORT_POS.z)) < 7.5, "지하철역 앞에 섬")
	eq(Audio.step_sound, "step")


func test_09_reduce_motion_and_skip() -> void:
	Settings.reduce_motion = true
	main.world.tunnelport.interact()
	await _frames(2)
	(_find(_find(main.top_modal(), "Town_cave_town"), "Ride") as Button).pressed.emit()
	await _settle()
	eq(main.regions.current_id(), CaveTownRegion.ID, "움직임 줄이기면 장면 없이 바로 도착")
	var r: CaveTownRegion = main.regions.current
	ok(r.find_child("Motes", true, false) == null and r.find_child("Steam", true, false) == null and r.find_child("Fountain", true, false) == null, "움직임 줄이기면 반딧불·김·물보라 없음")
	var par: Node3D = r.festival.find_child("Parade", true, false)
	var a0 := par.rotation.y
	await _frames(10)
	eq(par.rotation.y, a0, "춤도 멈춤")
	eq((r.decor_spots[2] as CloudDecorSpot).model_name(), "glow_jar", "다시 와도 꾸민 모습 그대로")
	Settings.reduce_motion = false
	main.regions.switch_to("town", "", true)
	await _settle()
	main.regions.switch_to(TunnelRideRegion.ID, TownTravel.route_gate("town", "cave_town"), true)
	await _settle()
	(_find(main.regions.current, "SkipButton") as Button).pressed.emit()
	await _settle()
	eq(main.regions.current_id(), CaveTownRegion.ID, "건너뛰기면 바로 도착")
	main.regions.switch_to(TunnelRideRegion.ID, "잘못된 글", true)
	await _settle()
	await _frames(20)
	await _settle()
	eq(main.regions.current_id(), "town", "길 글이 틀리면 마인드 타운으로")


## 장면이 끝날 때 가방이 열려 있어도 갇히지 않는다: 닫으면 도착한다(다른 탈것도 같은 길을 쓴다).
func test_10_modal_open_at_the_end() -> void:
	for rid in [[TunnelRideRegion.ID, "town>cave_town", "cave_town"], [TrainRideRegion.ID, "town>snow_town", "snow_town"]]:
		main.close_all_modals()
		main.regions.switch_to("town", "", true)
		await _settle()
		main.regions.switch_to(rid[0], rid[1], true)
		await _settle()
		main.open_menu("bag")
		await _frames(2)
		ok(main.top_modal() != null, "장면 중에 가방")
		main.regions.current.finish()
		await _frames(5)
		eq(main.regions.current_id(), rid[0], "창이 열린 동안에는 그대로")
		main.close_all_modals()
		await _frames(3)
		await _settle()
		eq(main.regions.current_id(), rid[2], "닫으면 도착")
		await _frames(2)
		main.close_all_modals()
