extends "res://tests/test_case.gd"
## J1·J2(Joon 2026-12-24 "쥬라기 마을(공룡 마을)도 추가해주세요. 여기는 기차가 아니라 타임머신 타고 이동하는 것으로 해주세요…
## 여러 가지 공룡들도 적절하게 배치해줘"). 바닷속 마을 배움터 1단계 → 마인드 타운 타임머신 정류장이 열림 → "타임머신 타기" →
## 시간 여행 장면(타기·빛 차오름·시간 터널·도착) → 쥐라기 마을(공룡·관찰대) → 타임머신으로 돌아옴 → 정류장 앞.
## 다른 마을에서는 바로 못 간다. 실제 main.tscn 위에서 돈다.

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_dino_j1")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_dino_j1_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = false
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "공룡", 2, {})
	Game.complete_tutorial()
	Game.state.towns.set_seen("dino_town", "arrived")   # 첫날 이야기는 J4 시험에서 본다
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


func test_01_timeport_unlock() -> void:
	for f in Content.core_facilities():
		Game.state.learning.set_facility_stage(String(f["id"]), 1)
	for tid in ["snow_town", "desert_town", "cloud_town"]:
		_set_town(tid, 1)
	main.world.refresh_all()
	var tp: TimeMachineDock = main.world.timeport
	ok(tp != null, "마인드 타운에 타임머신 정류장")
	var lp := tp.position
	ok(Vector2(lp.x, lp.z).length() < 36.0, "정류장은 울타리 안(%.1f)" % Vector2(lp.x, lp.z).length())
	ok(absf(angle_difference(deg_to_rad(TownLayout.angle_of(lp)), deg_to_rad(TownLayout.hall_angle("museum")))) < deg_to_rad(25.0) and Vector2(lp.x, lp.z).length() > TownLayout.HALL_R, "역사 박물관 뒤(바깥쪽)")
	ok(not TownTravel.is_open("dino_town"), "바닷속 마을 전에는 닫힘")
	tp.refresh()
	ok(not tp.is_active() and tp._closed.visible, "닫혀 있으면 잿빛 타임머신과 닫힘 팻말")
	var ids := []
	for pt in main.regions.current.minimap_info()["points"]:
		ids.append(String(pt["id"]))
	ok(ids.has("timeport") and ids.has("harbor"), "작은 지도에 타임머신 정류장과 항구")
	_set_town("sea_town", 1)
	ok(TownTravel.is_open("dino_town"), "바닷속 마을 네 곳 1단계 → 열림")
	tp.refresh()
	ok(tp.is_active() and not tp._closed.visible, "타임머신이 반짝임")
	# 3.12.1(Joon 12-24): 기차역 창에는 기차 마을(눈꽃·사막)만 보인다. 쥐라기 마을은 타임머신 정류장에서만.
	main.world.station.interact()
	await _frames(2)
	var p0: TravelPanel = main.top_modal()
	eq(p0.vehicle, "train", "기차역 창")
	for tid in ["dino_town", "sea_town", "cloud_town", "town"]:
		ok(_find(p0, "Town_" + tid) == null, "기차역 창에 %s 없음" % tid)
	eq((_find(_find(p0, "Town_snow_town"), "Ride") as Button).text, "기차 타기", "눈꽃 마을은 기차")
	ok(_find(p0, "Town_desert_town") != null, "사막 마을도 기차")
	ok(String((_find(p0, "Tip") as Label).text).contains("타임머신 정류장(쥐라기 마을)"), "안내 글: %s" % (_find(p0, "Tip") as Label).text)
	ok(p0.panel_size.x <= 1260.0, "창이 기본 화면 너비(1280) 안(%.0f)" % p0.panel_size.x)
	main.close_all_modals()
	await _frames(2)
	tp.interact()
	await _frames(2)
	var p: TravelPanel = main.top_modal()
	ok(p is TravelPanel and p.title_text.contains("타임머신 정류장"), "정류장 창: %s" % p.title_text)
	eq(p.shown_towns().size(), 1, "타임머신은 쥐라기 마을만")
	for tid in ["snow_town", "desert_town", "cloud_town", "sea_town"]:
		ok(_find(p, "Town_" + tid) == null, "타임머신 창에 %s 없음" % tid)
	var ride := _find(_find(p, "Town_dino_town"), "Ride") as Button
	eq(ride.text, "타임머신 타기")
	ok(not ride.disabled, "탈 수 있음")
	ride.pressed.emit()
	await _settle()
	eq(main.regions.current_id(), TimeMachineRideRegion.ID, "시간 여행 장면")


func test_02_time_travel_scene() -> void:
	var r: TimeMachineRideRegion = main.regions.current
	ok(r.back_in_time, "과거로 가는 길")
	ok(not main.hud.visible and not main.minimap.visible, "장면 동안 HUD·작은 지도 숨김")
	ok(r.camera.current, "장면 카메라")
	eq(r.to_region, DinoTownRegion.ID)
	ok(r.avatar != null, "내 캐릭터가 나옴")
	eq(r.shot_name(), "board", "처음은 타는 장면")
	ok(_find(r, "SkipButton") != null and _find(r, "YearLabel") != null, "건너뛰기 버튼·연도 글")
	r.set_process(false)
	var shots := {}
	var years := {}
	var boarded_at := -1.0
	var flashed := false
	while r.t < TimeMachineRideRegion.T_END - 0.3:
		r._tick(0.05)
		shots[r.shot_name()] = true
		years[String((_find(r, "YearLabel") as Label).text)] = true
		if r.is_boarded() and boarded_at < 0.0:
			boarded_at = r.t
		if (_find(r, "Flash") as ColorRect).color.a > 0.3:
			flashed = true
	ok(boarded_at > 0.0 and boarded_at < TimeMachineRideRegion.T_BOARD, "떠나기 전에 탐(%.2f초)" % boarded_at)
	ok(shots.has("charge") and shots.has("warp") and shots.has("arrive"), "빛 차오름·시간 터널·도착: %s" % str(shots.keys()))
	ok(years.size() >= 6, "시간 터널에서 연도가 바뀜: %s" % str(years.keys()))
	ok(years.keys().any(func(y): return String(y).contains("쥐라기")), "쥐라기에 닿음")
	ok(flashed, "터널에 들고 날 때 번쩍임")
	ok(r.is_alighted(), "도착해서 내림")
	r._tick(0.5)
	await _settle()
	eq(main.regions.current_id(), DinoTownRegion.ID, "쥐라기 마을에 도착")


func test_03_dino_town() -> void:
	var r: DinoTownRegion = main.regions.current
	ok(main.hud.visible and main.minimap.visible, "HUD·작은 지도 다시 보임")
	var lp: Vector3 = r.to_local(r.player.global_position)
	ok(lp.distance_to(DinoTownRegion.SPAWN) < 0.6, "정류장 앞에 섬")
	ok(r.station is TimeMachineDock and r.station.theme == "dino", "쥐라기 타임머신 정류장")
	ok(r.rig.camera.environment == r.env and r.env.fog_enabled, "쥐라기 하늘(이 마을 카메라만)")
	eq(r.sites.size(), 4, "배움터 넷")
	for fid in r.sites.keys():
		eq((r.sites[fid] as DinoSite).stage, 0, "%s 처음엔 화산재에 덮임" % fid)
	eq(r.nest.level, 0, "알 둥지의 알은 잠듦")
	eq(r.decor_spots.size(), 8, "꾸미기 자리 여덟")
	eq((r.decor_spots[0] as CloudDecorSpot).town_id, "dino_town", "쥐라기 꾸미기 자리")
	eq(r.residents.size(), 6, "사람 여섯")
	ok(r.residents.has("jr_kongi"), "아기 공룡 콩이")
	var sp := r.dino_species()
	for s in ["stego", "compy", "archae", "ptero", "brachio", "diplo", "allo"]:
		ok(sp.has(s), "공룡 %s가 삶" % s)
	ok(r.dinos.size() >= 10, "공룡 %d마리" % r.dinos.size())
	ok(r.volcano != null and r.volcano.find_child("Smoke", true, false) != null, "먼 화산에서 연기")
	eq(r.lookouts.size(), 5, "관찰대 다섯(3.12.1 트리케라톱스, 3.12.2 티라노사우루스)")
	ok(r.time_gate != null and r.time_gate.get_node_or_null("Ring") != null, "시간의 문과 도는 고리")
	for csp in DinoKit.CRETACEOUS:
		ok(sp.has(csp), "백악기 공룡 %s가 나옴" % csp)
	var flora := r.get_node("Flora")
	ok(flora != null, "숲")
	# 3.12.3: 숲은 칸마다 구워 화면 밖 칸은 그리지 않고, 마을 바깥 바닥에도 양치식물 덮개가 있다
	ok(flora.get_child_count() >= 30, "숲 칸 %d개" % flora.get_child_count())
	# 3.12.4: 바깥 공룡 길·자리 둘레에 키 큰 나무가 없다(Windows 시험 3-1 알로사우루스 머리를 가린 은행나무)
	ok(r.tall_spots.size() >= 150, "키 큰 나무 %d그루" % r.tall_spots.size())
	var near_allo := 0
	var blocked := 0
	for t in r.tall_spots:
		var tp: Vector3 = t[0]
		if DinoTownRegion.tall_blocked(tp):
			blocked += 1
		for k in 21:
			var aa := lerpf(1.85, 2.25, float(k) / 20.0)
			if Vector2(tp.x, tp.z).distance_to(Vector2(cos(aa), sin(aa)) * 62.0) < 8.0:
				near_allo += 1
				break
	eq(blocked, 0, "공룡 길·자리 둘레 키 큰 나무 없음")
	eq(near_allo, 0, "알로사우루스 길 8m 안 키 큰 나무 없음")
	# 3.12.4: 겹치는 땅 판끼리 같은 높이가 없다(Windows 시험 3-3 빗살무늬)
	var gp: Array = r.ground_patches
	var clash := 0
	var lows := {}
	for i in gp.size():
		lows[snappedf(float(gp[i][2]), 0.001)] = true
		for j in range(i + 1, gp.size()):
			if (gp[i][0] as Vector2).distance_to(gp[j][0]) < float(gp[i][1]) + float(gp[j][1]) and absf(float(gp[i][2]) - float(gp[j][2])) < DinoTownRegion.PATCH_GAP:
				clash += 1
	ok(gp.size() >= 380, "땅 판 %d개" % gp.size())
	eq(clash, 0, "같은 높이로 겹친 땅 판 없음")
	ok(lows.size() >= 3, "땅 판 높이 층 %d개" % lows.size())
	var ofc := r.get_node("OuterFernCover")
	ok(ofc != null and int(ofc.get_meta("patches")) >= 650 and ofc.get_child_count() >= 20, "바깥 양치식물 덮개 %d무리·%d칸" % [int(ofc.get_meta("patches")), ofc.get_child_count()])
	# 3.12.2: 숲 바닥 덤불이 빽빽하고, 큰 공룡 곁에서는 카메라가 몸 전체를 담는다
	var fc := r.get_node("FernCover") as MultiMeshInstance3D
	ok(fc.multimesh.instance_count > 1200, "양치식물 덤불 잎 %d장" % fc.multimesh.instance_count)
	for c in r.dinos:
		var d := c as DinoCreature
		ok(d.local_box.size.y > 0.2, "%s 감싸는 상자" % d.species)
	var stego: DinoCreature = null
	for c2 in r.dinos:
		if (c2 as DinoCreature).species == "stego":
			stego = c2
	ok(stego != null and stego.box_height() >= DinoTownRegion.BIG_DINO_H, "스테고사우루스는 큰 공룡(%.1f)" % stego.box_height())
	var old_pos: Vector3 = r.player.global_position
	r.player.global_position = stego.global_position + Vector3(4, 0, 0)
	r._frame_camera(0.016)
	eq(r.framed, stego, "가까이 가면 스테고사우루스를 담음")
	ok(r.rig.auto_zoom_min > 1.0 and r.rig.focus_offset.length() > 1.0, "공룡과 아이를 함께 담게 바라보는 곳을 옮김(%.1f, 확대 %.1f)" % [r.rig.focus_offset.length(), r.rig.auto_zoom_min])
	r.player.global_position = r.to_global(Vector3(0, 0, -12))
	r._frame_camera(0.016)
	ok(r.framed == null or r.framed.global_position.distance_to(r.player.global_position) < DinoTownRegion.FRAME_FAR, "멀어지면 놓음")
	(r.lookouts[3] as DinoLookout).interact()
	ok(r.watching() and r._watch.species == "trice", "관찰대: 트리케라톱스 망원경 보기")
	r._frame_camera(0.016)
	ok(r.rig.focus_offset.length() > 3.0, "카메라가 공룡 쪽으로 감(%.1f)" % r.rig.focus_offset.length())
	r.player.velocity = Vector3(3.0, 0, 0)
	r._frame_camera(0.016)
	r.player.velocity = Vector3.ZERO
	ok(not r.watching(), "걸으면 망원경 보기를 멈춤")
	r.player.global_position = (r.lookouts[4] as DinoLookout).global_position
	(r.lookouts[4] as DinoLookout).interact()
	r._frame_camera(0.016)
	ok(r.watching() and r._watch.species == "trex" and r.rig.focus_offset.length() > 15.0, "관찰대: 멀리 걷는 티라노사우루스를 망원경으로(%.1f)" % r.rig.focus_offset.length())
	r.player.global_position += Vector3(3.0, 0, 0)
	r._frame_camera(0.016)
	ok(not r.watching(), "멀리 떠나도 멈춤")
	# 3.12.4: 다섯 관찰대 모두 비추는 공룡이 시간의 문·키 큰 나무에 가리지 않는다(Windows 시험 3-1·3-2)
	var trice_near: DinoCreature = null
	for c3 in r.dinos:
		if (c3 as DinoCreature).species == "trice" and (c3 as Node3D).global_position.distance_to(r.to_global(Vector3(23.0, 0, 32.0))) < 1.0:
			trice_near = c3
	var lk3 := r.lookouts[3] as DinoLookout
	var out_yaw := rad_to_deg(atan2(lk3.position.x, lk3.position.z)) + 180.0
	ok(trice_near != null and r.view_occlusion(trice_near.frame_points(), out_yaw) > 0.2, "가림 계산이 시간의 문 뒤 트리케라톱스를 알아챔(%.2f)" % r.view_occlusion(trice_near.frame_points(), out_yaw))
	for i in r.lookouts.size():
		var lk := r.lookouts[i] as DinoLookout
		for yaw0 in [rad_to_deg(atan2(lk.position.x, lk.position.z)) + 180.0, 45.0]:
			r.rig.yaw_deg = wrapf(yaw0, -180.0, 180.0)
			r.player.global_position = lk.global_position
			r.watch(lk.species, lk.global_position)   # interact와 같은 길(업적 셈은 다음 시험이 본다)
			ok(r.watching(), "%s 관찰대 망원경" % lk.species)
			var occ: float = r.view_occlusion(r._watch.frame_points(), r.rig.yaw_deg)
			ok(occ <= DinoTownRegion.WATCH_OCCLUSION_OK, "%s 관찰대(카메라 %.0f°): 가림 %.2f" % [lk.species, yaw0, occ])
			var turned := not is_nan(r.watch_yaw_saved)
			r._watch_left = 0.0
			r._frame_camera(0.016)
			ok(not r.watching() and absf(wrapf(r.rig.yaw_deg - wrapf(yaw0, -180.0, 180.0), -180.0, 180.0)) < 0.5, "%s 관찰대: 끝나면 카메라 각도가 돌아옴(돌렸음 %s)" % [lk.species, turned])
	r.rig.yaw_deg = 45.0
	# 3.12.4: 시간의 문 앞 트리케라톱스 무리 곁에서 보이는 이름표끼리 화면에서 겹치지 않는다(Windows 시험 3-4)
	for spot in [Vector3(22.0, 0, 29.5), Vector3(20.0, 0, 27.0), Vector3(25.0, 0, 33.0)]:
		for yaw1 in [45.0, -140.0, 160.0]:
			r.player.global_position = r.to_global(spot)
			r.rig.yaw_deg = yaw1
			r.rig._apply(1.0)
			var shown: Array = r.declutter_tags()
			var rects: Array = []
			for grp in shown:
				for t in grp:
					var rr: Rect2 = DinoTownRegion._tag_rect(r.rig.camera, t)
					if rr.size != Vector2.ZERO:
						rects.append(rr)
			var overl := 0
			for i in rects.size():
				for j in range(i + 1, rects.size()):
					if (rects[i] as Rect2).intersects(rects[j]):
						overl += 1
			ok(shown.size() >= 2, "이름표 %d묶음 보임(%s, %.0f°)" % [shown.size(), str(spot), yaw1])
			eq(overl, 0, "겹친 이름표 없음(%s, %.0f°)" % [str(spot), yaw1])
	r.rig.yaw_deg = 45.0
	r.player.global_position = old_pos
	r._frame_camera(0.016)
	ok((r.find_child("FernCover", true, false) as Node).get_meta("spots").size() > 200, "바닥 양치식물 잎")
	ok(String(main.hud._grade_label.text).contains("잿빛 화산재 마을"), "HUD: %s" % main.hud._grade_label.text)
	var ids := []
	for pt in r.minimap_info()["points"]:
		ids.append(String(pt["id"]))
	for fid in r.sites.keys():
		ok(ids.has(fid), "작은 지도 %s" % fid)
	ok(ids.has("station") and ids.has("decor_0") and ids.has("lookout_0"), "작은 지도 정류장·꾸미기 자리·관찰대")
	eq(Audio.step_sound, "dino_step", "쥐라기 발소리")
	eq(Game.state.world.region(), DinoTownRegion.ID, "지금 지역 저장")
	ok(Game.stat("dino_visits") >= 1, "방문을 셈")
	# 공룡은 마을 땅 안에서 사람·배움터·꾸미기 자리와 겹치지 않는다
	for c in r.dinos:
		var d := c as DinoCreature
		if d.mode in ["fly"]:
			continue
		var q := Vector3(d.position.x, 0, d.position.z)
		if q.length() > DinoTownRegion.RADIUS:
			continue
		for fid in DinoTownRegion.SPOTS.keys():
			ok(q.distance_to(DinoTownRegion.SPOTS[fid]) > 4.0, "%s가 %s와 떨어짐" % [d.name, fid])
		for ds in DinoTownRegion.DECOR_SLOTS:
			ok(q.distance_to(ds) > 2.2, "%s가 꾸미기 자리와 떨어짐" % d.name)


func test_04_dinos_move_and_tell() -> void:
	var r: DinoTownRegion = main.regions.current
	var stego: DinoCreature = null
	var compy: DinoCreature = null
	for c in r.dinos:
		if (c as DinoCreature).species == "stego":
			stego = c
		if (c as DinoCreature).species == "compy" and compy == null:
			compy = c
	var p0 := stego.position
	var c0 := compy.position
	await _frames(40)
	ok(stego.position.distance_to(p0) > 0.05, "스테고사우루스가 걸음(%.2f)" % stego.position.distance_to(p0))
	ok(compy.position.distance_to(c0) > 0.2, "콤프소그나투스가 뛰어다님")
	ok(absf(Vector2(stego.position.x, stego.position.z).length() - DinoTownRegion.STEGO_R) < 0.3, "둘레길 위")
	var before := Game.stat("dino_watch")
	stego.interact()
	await _frames(2)
	eq(Game.stat("dino_watch"), before + 1, "처음 본 공룡을 셈")
	stego.interact()
	await _frames(1)
	eq(Game.stat("dino_watch"), before + 1, "같은 공룡은 다시 세지 않음")
	(r.lookouts[0] as DinoLookout).interact()
	await _frames(1)
	eq(Game.stat("dino_watch"), before + 2, "관찰대에서 본 브라키오사우루스도 셈")
	ok((r.lookouts[0] as DinoLookout).fact().begins_with("브라키오사우루스"), "관찰대 설명")
	Settings.reduce_motion = true
	var p1 := stego.position
	await _frames(20)
	ok(stego.position.distance_to(p1) < 0.001, "움직임 줄이기면 공룡이 멈춤")
	Settings.reduce_motion = false


func test_05_nest_grade() -> void:
	var r: DinoTownRegion = main.regions.current
	var town_before: Dictionary = Progression.town_grade()
	for fid in ["jr_science", "jr_math"]:
		Game.state.learning.set_facility_stage(fid, 2)
		EventBus.facility_stage_changed.emit(fid, 2)
	await _frames(2)
	eq((r.sites["jr_science"] as DinoSite).stage, 2, "연구소에 덩굴 등불")
	eq(r.nest.level, 2, "합 4 = 둘째 등급")
	eq(r.nest.lit_count(), 5, "알 다섯이 깨어남")
	eq(Progression.town_grade()["index"], town_before["index"], "마인드 타운 등급은 그대로(ADR-008)")
	(r.sites["jr_history"] as DinoSite).interact()
	await _frames(3)
	ok(main.top_modal() is FacilityPanel, "배움터 창")
	main.close_all_modals()
	await _frames(2)
	r.residents["jr_kongi"].interact()
	await _frames(3)
	ok(main.top_modal() is ResidentPanel, "콩이와 이야기")
	main.close_all_modals()
	await _frames(2)


func test_06_only_town_from_dino() -> void:
	var r: DinoTownRegion = main.regions.current
	ok(r.station.is_active(), "정류장 타임머신 갈 수 있음")
	r.station.interact()
	await _frames(2)
	var p: TravelPanel = main.top_modal()
	ok(p.title_text.contains("타임머신"), "제목: %s" % p.title_text)
	for tid in ["snow_town", "cloud_town", "sea_town"]:
		ok(_find(p, "Town_" + tid) == null, "%s 카드는 없음(타임머신은 마인드 타운에만 닿음)" % tid)
	eq(p.shown_towns().size(), 1, "카드는 마인드 타운 하나")
	ok(String((_find(p, "Tip") as Label).text).contains("마인드 타운 타임머신 정류장에만"), "안내 글: %s" % (_find(p, "Tip") as Label).text)
	var ride := _find(_find(p, "Town_town"), "Ride") as Button
	eq(ride.text, "타임머신 타기", "마인드 타운으로는 타임머신")
	ok(not ride.disabled)
	ride.pressed.emit()
	await _settle()
	var b: TimeMachineRideRegion = main.regions.current
	ok(b is TimeMachineRideRegion and not b.back_in_time, "오늘로 돌아오는 타임머신")
	b.set_process(false)
	while b.t < TimeMachineRideRegion.T_END - 0.3:
		b._tick(0.05)
	eq(String((_find(b, "YearLabel") as Label).text), "오늘", "끝은 오늘")
	ok(b.is_alighted(), "내림")
	b._tick(0.5)
	await _settle()
	eq(main.regions.current_id(), "town", "마인드 타운으로 돌아옴")
	var pp: Vector3 = main.regions.current.get_player().global_position
	ok(Vector2(pp.x, pp.z).distance_to(Vector2(TownWorld.TIMEPORT_POS.x, TownWorld.TIMEPORT_POS.z)) < 7.0, "타임머신 정류장 앞에 섬")
	eq(Audio.step_sound, "step")


func test_07_other_town_and_reduce_motion() -> void:
	main.regions.switch_to("snow_town", TownTravel.ARRIVE_GATE, true)
	await _settle()
	main.regions.current.station.interact()
	await _frames(2)
	ok(_find(main.top_modal(), "Town_dino_town") == null, "눈꽃 마을 기차역 창에는 쥐라기 마을이 없음")
	ok(_find(main.top_modal(), "Town_town") != null and _find(main.top_modal(), "Town_desert_town") != null, "기차로는 마인드 타운·사막 마을")
	ok(TownTravel.route_reason("snow_town", "dino_town").contains("타임머신"), "까닭: %s" % TownTravel.route_reason("snow_town", "dino_town"))
	main.close_all_modals()
	await _frames(2)
	main.regions.switch_to("town", TownTravel.ARRIVE_GATE, true)
	await _settle()
	Settings.reduce_motion = true
	main.world.timeport.interact()
	await _frames(2)
	(_find(_find(main.top_modal(), "Town_dino_town"), "Ride") as Button).pressed.emit()
	await _settle()
	eq(main.regions.current_id(), DinoTownRegion.ID, "움직임 줄이기면 장면 없이 바로 도착")
	var r: DinoTownRegion = main.regions.current
	ok(r.volcano.find_child("Smoke", true, false) == null, "움직임 줄이기면 화산 연기 없음")
	r.station.interact()
	await _frames(2)
	(_find(_find(main.top_modal(), "Town_town"), "Ride") as Button).pressed.emit()
	await _settle()
	eq(main.regions.current_id(), "town")
	var pp: Vector3 = main.regions.current.get_player().global_position
	ok(Vector2(pp.x, pp.z).distance_to(Vector2(TownWorld.TIMEPORT_POS.x, TownWorld.TIMEPORT_POS.z)) < 7.0, "바로 가도 정류장 앞에 섬")
	Settings.reduce_motion = false
	main.regions.switch_to(TimeMachineRideRegion.ID, TownTravel.route_gate("town", "dino_town"), true)
	await _settle()
	var b: TimeMachineRideRegion = main.regions.current
	(_find(b, "SkipButton") as Button).pressed.emit()
	await _settle()
	eq(main.regions.current_id(), DinoTownRegion.ID, "건너뛰기면 바로 도착")
