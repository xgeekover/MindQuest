extends "res://tests/test_case.gd"
## X6(Joon 2026-12-20): 탐험 보이기·길 안내.
## - 캐릭터가 벽에 가리면 그 벽에 둥근 반투명 구멍(셰이더 값)과 캐릭터 흐린 윤곽. 가리지 않으면 아무것도 안 함.
##   유리는 가리지 않음, 1인칭은 끔, 사진 찍을 때는 잠시 끔. 내 땅·섬·보스 마당 모두.
## - 길 안내 화살표: 구역에 들어오면·한동안 서 있으면·목표에서 멀어지면 몇 초 보이고, 쉬는 시간이 있다.
##   목표 순서는 남은 흐림이 → 빛 조각 → 큰 등불 → 다음 구역 → 보스 문. 설정으로 끈다(기본 켬).
## 실제 main.tscn 위에서 차례로 돈다.

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false
var _old_arrow := true
var _old_cam := "iso"


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_explore_x6")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_explore_x6_settings.cfg"
	_old_reduce = Settings.reduce_motion
	_old_arrow = Settings.guide_arrow
	_old_cam = Settings.camera_mode
	Settings.reduce_motion = true
	Settings.guide_arrow = true
	Settings.camera_mode = "iso"
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "보이기", 2, {})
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
	Settings.guide_arrow = _old_arrow
	Settings.camera_mode = _old_cam


func _frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


func _phys(n: int = 1) -> void:
	for i in n:
		await tree.physics_frame


func _wait_idle() -> void:
	for i in 240:
		if not main.regions.busy:
			return
		await tree.process_frame


func _go(region: String, gate: String = "") -> void:
	await _wait_idle()
	main.close_all_modals()
	await _frames(1)
	main.regions.switch_to(region, gate, true)
	await _frames(3)
	await _wait_idle()


func _home() -> HomeRegion:
	return main.regions.current as HomeRegion


func _isl() -> IslandRegion:
	return main.regions.current as IslandRegion


## 캐릭터와 카메라 사이 벽(폭 약 5칸, 높이 4칸). 놓은 칸을 돌려준다.
func _wall(h: HomeRegion, block: String) -> Array:
	var land := h.session.land
	var p := h.player.position
	var back := h.rig.camera.global_transform.basis.z
	var d := Vector3(back.x, 0, back.z).normalized()
	var side := Vector3(-d.z, 0, d.x)
	var num := Content.block_types().num_of(block)
	var cells := {}
	for s in range(-3, 4):
		for k in [0.0, 0.7]:
			for y in 4:
				var q: Vector3 = p + d * (2.2 + float(k)) + side * (s * 0.7)
				cells[Vector3i(floori(q.x), floori(p.y) + y, floori(q.z))] = true
	for c in cells:
		land.set_block(c, num)
	h.view.rebuild_now()
	return cells.keys()


func _clear(h: HomeRegion, cells: Array) -> void:
	for c in cells:
		h.session.land.set_block(c, 0)
	h.view.rebuild_now()


func _param(h, name: String):
	return (h.view.mat_solid as ShaderMaterial).get_shader_parameter(name)


func test_01_home_open_ground_not_hidden() -> void:
	await _go("home", "from_town")
	var h := _home()
	ok(h != null and h.see != null, "내 땅에 SeeThrough")
	var y := h.session.land.top_y(-6, 8)
	h.player.teleport_local(Vector3(-5.5, y, 8.5))
	await _phys(3)
	h.see.update(0.016)
	ok(not h.see.hidden, "트인 땅에서는 가리지 않음")
	eq(h.see.amount, 0.0)
	eq(float(_param(h, "seethru_amount")), 0.0, "셰이더 값 0")
	eq(h.see.ghost_count(), 0, "윤곽 없음")


func test_02_wall_hides_then_see_through() -> void:
	var h := _home()
	var cells := _wall(h, "brick")
	h.see.update(0.016)
	ok(h.see.hidden, "벽 뒤에 가림")
	eq(h.see.amount, 1.0, "움직임 줄이기: 바로 1")
	eq(float(_param(h, "seethru_amount")), 1.0, "벽 셰이더에 구멍 값")
	eq(float((h.view.mat_clear as ShaderMaterial).get_shader_parameter("seethru_amount")), 1.0, "비침 블록 셰이더에도")
	var pos: Vector3 = _param(h, "seethru_pos")
	ok(pos.distance_to(h.player.global_position + Vector3(0, 0.85, 0)) < 0.01, "구멍 가운데 = 캐릭터 가슴 %s" % pos)
	var dir: Vector3 = _param(h, "seethru_dir")
	ok(dir.dot(-h.rig.camera.global_transform.basis.z) > 0.99, "방향 = 카메라가 보는 쪽")
	ok(absf(float(_param(h, "seethru_feet")) - h.player.global_position.y) < 0.01, "발 높이")
	ok(h.see.ghost_count() > 0, "흐린 윤곽 %d" % h.see.ghost_count())
	var av := h.player.avatar_node()
	var inside := true
	for mi in h.see._ghosted:
		if not av.is_ancestor_of(mi) and mi != av:
			inside = false
	ok(inside, "윤곽은 캐릭터 모양에만(펫·발밑 표시 없음)")
	# 벽을 치우면 바로 사라짐
	_clear(h, cells)
	h.see.update(0.016)
	ok(not h.see.hidden)
	eq(float(_param(h, "seethru_amount")), 0.0, "구멍 값 0")
	eq(h.see.ghost_count(), 0, "윤곽 뗌")


func test_03_fade_is_gradual_without_reduce_motion() -> void:
	var h := _home()
	var cells := _wall(h, "brick")
	Settings.reduce_motion = false
	h.see.update(0.05)
	ok(h.see.amount > 0.0 and h.see.amount < 1.0, "서서히 %.2f" % h.see.amount)
	for i in 20:
		h.see.update(0.05)
	eq(h.see.amount, 1.0, "다 비침")
	Settings.reduce_motion = true
	_clear(h, cells)
	h.see.update(0.016)


func test_04_glass_does_not_hide() -> void:
	var h := _home()
	var cells := _wall(h, "glass")
	h.see.update(0.016)
	ok(not h.see.hidden, "유리 벽은 가리지 않음(비쳐 보임)")
	_clear(h, cells)
	cells = _wall(h, "fence_wood")
	h.see.update(0.016)
	ok(not h.see.hidden, "울타리도 가리지 않음(사이로 보임)")
	_clear(h, cells)
	h.see.update(0.016)


func test_05_first_person_off_and_third_person_on() -> void:
	var h := _home()
	var cells := _wall(h, "brick")
	h.rig.set_mode("first")
	await _frames(2)
	h.see.update(0.016)
	ok(not h.see.hidden and h.see.amount == 0.0, "1인칭은 끔")
	h.rig.set_mode("third")
	h.rig.yaw_deg = 45.0
	await _frames(3)
	h.see.update(0.016)
	ok(h.see.hidden, "뒤에서 보기도 벽 뒤면 가림")
	var dir: Vector3 = _param(h, "seethru_dir")
	var want := (h.player.global_position + Vector3(0, 0.85, 0) - h.rig.camera.global_position).normalized()
	ok(dir.dot(want) > 0.99, "원근: 카메라에서 캐릭터 쪽")
	h.rig.set_mode("iso")
	await _frames(2)
	_clear(h, cells)
	h.see.update(0.016)


func test_06_photo_pauses() -> void:
	var h := _home()
	var cells := _wall(h, "brick")
	h.see.update(0.016)
	ok(h.see.amount == 1.0)
	h.see.paused = true
	h.see.update(0.016)
	eq(h.see.amount, 0.0, "사진 찍는 동안 구멍 없음")
	eq(h.see.ghost_count(), 0, "윤곽도 없음")
	h.see.paused = false
	h.see.update(0.016)
	eq(h.see.amount, 1.0, "다시 켜짐")
	_clear(h, cells)
	h.see.update(0.016)


func test_07_occluded_static() -> void:
	var h := _home()
	var land := h.session.land
	var p := Vector3i(-40, 1, -40)
	var num := Content.block_types().num_of("brick")
	var from := Vector3(p.x + 0.5, p.y + 1.0, p.z + 0.5)
	ok(not SeeThrough.occluded(land, from, Vector3(1, 0, 0), 6.0), "빈 곳")
	land.set_block(p + Vector3i(3, 1, 0), num)
	ok(SeeThrough.occluded(land, from, Vector3(1, 0, 0), 6.0), "3칸 앞 벽돌")
	ok(not SeeThrough.occluded(land, from, Vector3(1, 0, 0), 2.0), "거리 밖")
	ok(not SeeThrough.occluded(land, from, Vector3(-1, 0, 0), 6.0), "반대쪽")
	land.set_block(p + Vector3i(3, 1, 0), 0)


func test_08_arrow_timing_standalone() -> void:
	var a := GuideArrow.new()
	main.add_child(a)
	a.set_goal({"kind": "lantern", "pos": Vector3(20, 0, 0)})
	var pos := Vector3.ZERO
	a.tick(0.1, pos)
	ok(not a.showing() and not a.visible, "처음엔 안 보임")
	a.trigger("zone")
	a.tick(0.1, pos)
	ok(a.showing() and a.visible, "구역에 들어오면 보임")
	ok(a.dir.dot(Vector3(1, 0, 0)) > 0.99, "목표 쪽 %s" % a.dir)
	ok(a.position.x > 1.0 and absf(a.position.z) < 0.01, "발 앞 %s" % a.position)
	for i in 45:
		a.tick(0.1, pos)
	ok(not a.showing() and not a.visible, "4초 뒤 숨음")
	# 쉬는 시간 안에는 가만히 서 있어도 다시 안 뜸
	for i in 60:
		a.tick(0.1, pos)
	ok(not a.showing(), "쉬는 시간(8초) 안")
	for i in 40:
		a.tick(0.1, pos)
	ok(a.showing() and a.last_reason == "idle", "쉬는 시간 뒤 서 있으면 뜸(%s)" % a.last_reason)
	# 다 보이고 쉬는 시간 뒤, 목표에서 멀어지는 쪽으로 걸으면
	for i in 130:
		a.tick(0.1, pos)
		pos += Vector3(0, 0, 0.0) if i < 125 else Vector3.ZERO
	a.hide_now()
	a._cool = 0.0
	for i in 30:
		pos += Vector3(-0.1, 0, 0)
		a.tick(0.1, pos)
		if a.showing():
			break
	ok(a.showing() and a.last_reason == "away", "멀어지면 뜸(%s)" % a.last_reason)
	# 목표 가까이면 숨음
	a.tick(0.1, Vector3(19.5, 0, 0))
	ok(not a.showing(), "도착하면 숨음")
	# 설정 끄면 trigger도 안 됨
	Settings.guide_arrow = false
	a.trigger("zone")
	a.tick(0.1, pos)
	ok(not a.showing() and not a.visible, "설정 끄면 안 보임")
	Settings.guide_arrow = true
	# 목표 없음
	a.set_goal({})
	a.trigger("zone")
	ok(not a.showing(), "목표 없으면 안 뜸")
	a.queue_free()


func test_09_arrow_bob_off_with_reduce_motion() -> void:
	var a := GuideArrow.new()
	main.add_child(a)
	a.set_goal({"kind": "lantern", "pos": Vector3(0, 0, 20)})
	a.trigger("zone")
	var xs := {}
	for i in 12:
		a.tick(0.07, Vector3.ZERO)
		xs[snappedf(a.position.z, 0.001)] = true
	eq(xs.size(), 1, "움직임 줄이기: 흔들리지 않음")
	Settings.reduce_motion = false
	xs = {}
	for i in 12:
		a.tick(0.07, Vector3.ZERO)
		xs[snappedf(a.position.z, 0.001)] = true
	ok(xs.size() > 3, "움직임 줄이기 끄면 앞뒤로 흔들림")
	Settings.reduce_motion = true
	a.queue_free()


func test_10_settings_roundtrip_and_old_cfg() -> void:
	Settings.guide_arrow = false
	Settings.save_settings()
	Settings.guide_arrow = true
	Settings.load_settings()
	eq(Settings.guide_arrow, false, "저장 왕복")
	# 3.1.0 이전 설정 파일(줄 없음) → 켬
	var cfg := ConfigFile.new()
	cfg.load(Settings.config_path)
	cfg.erase_section("explore")
	cfg.save(Settings.config_path)
	var fresh = load("res://scripts/autoload/settings.gd").new()   # 게임을 새로 켠 것처럼
	fresh.config_path = Settings.config_path
	fresh.load_settings()
	eq(fresh.guide_arrow, true, "옛 설정 파일은 기본 켬")
	fresh.free()
	Settings.guide_arrow = true
	Settings.save_settings()
	var panel := SettingsPanel.new()
	main.add_child(panel)
	await _frames(2)
	panel.set_tab("explore")   # Y3: 탐험 탭
	await _frames(1)
	var found := false
	for n in panel.find_children("*", "CheckBox", true, false):
		if (n as CheckBox).text.begins_with("길 안내 화살표"):
			found = true
			ok((n as CheckBox).button_pressed, "켜져 있음")
	ok(found, "설정 창에 길 안내 화살표")
	panel.queue_free()
	await _frames(1)


func test_11_island_arrow_on_enter_and_goal_order() -> void:
	await _go(AdventureMapRegion.ID, "from_town")
	ok((main.regions.current as AdventureMapRegion).enter_island("isl_w1"))
	await _frames(3)
	await _wait_idle()
	var r := _isl()
	ok(r != null and r.arrow != null and r.see != null, "섬에 화살표·보이기")
	main.close_all_modals()
	await _phys(3)
	var g := r.guide_goal()
	eq(String(g.get("kind", "")), "enemy", "처음 목표: 흐림이")
	ok(r.arrow.showing() and r.arrow.last_reason == "zone", "들어오면 화살표 %s" % r.arrow.last_reason)
	ok(r.arrow.visible, "보임")
	r.arrow.hide_now()
	r.zone_cur = -1
	r._enter_zone(0)
	ok(not r.arrow.showing(), "같은 구역 경계를 오가도 다시 뜨지 않음")
	# 가장 가까운 흐림이
	var best := INF
	for id in Adventure.run.enemies:
		best = minf(best, r.player.position.distance_to((r.enemies[id] as IslandEnemy).position))
	ok(absf(r.player.position.distance_to(g["pos"]) - best) < 0.01, "가장 가까운 흐림이")
	for id in Adventure.run.enemies.keys():
		Adventure.run.enemies[id]["status"] = EncounterRules.FRIEND
	g = r.guide_goal()
	eq(String(g.get("kind", "")), "shard", "흐림이 다음: 빛 조각")
	for s in r._shard_xf:
		if int(s["zone"]) == 0:
			r.take_shard(int(s["index"]))
	g = r.guide_goal()
	eq(String(g.get("kind", "")), "lantern", "빛 조각 다음: 큰 등불")
	ok((g["pos"] as Vector3).distance_to(r._c(r.zones()[0]["lantern"])) < 0.01)
	var d := r.arrow.aim(r.player.position)
	ok(absf(d.length() - 1.0) < 0.01 and absf(d.y) < 0.001, "방향은 바닥에 눕힌 단위 벡터 %s" % d)


func test_12_arrow_hides_during_encounter() -> void:
	var r := _isl()
	r.arrow.trigger("zone")
	await _phys(2)
	ok(r.arrow.visible)
	r.set_input_enabled(false)
	await _phys(2)
	ok(not r.arrow.visible and not r.arrow.showing(), "문제 카드·창이 뜨면 숨음")
	r.set_input_enabled(true)
	await _phys(2)


func test_13_lit_zone_points_next_zone_then_boss_door() -> void:
	var r := _isl()
	r.player.teleport_local(r._c(r.zones()[0]["lantern"]) + Vector3(-0.6, 0, 0))
	await _phys(3)
	ok(r.result_panel != null, "큰 등불 → 결과 창")
	if r.result_panel:
		r.result_panel.chose.emit("town")
		r.result_panel.close()
	await _frames(2)
	await _phys(2)
	var g := r.guide_goal()
	eq(String(g.get("kind", "")), "zone", "켠 구역: 다음 구역")
	eq(int(g.get("zone", -1)), 1)
	# 모든 구역을 켠 기록 → 마지막 구역에서는 보스 문
	for zi in r.zones().size():
		Game.state.adventure.record_clear(r.stage_id(zi), {"goal": true})
	r.zone_cur = r.zones().size() - 1
	ok(r.lit_zones().size() == r.zones().size(), "모두 켬")
	eq(String(r.guide_goal().get("kind", "")), "boss_door", "다 켜면 보스 문")
	r.zone_cur = -1
	r._enter_zone(0)

func test_14_boss_yard_has_see_through() -> void:
	var r := _isl()
	var host := main.regions as RegionHost
	host.switch_to(IslandBossRegion.region_for(r.region_id), "from_island", true)
	await _frames(3)
	await _wait_idle()
	var b := main.regions.current as IslandBossRegion
	ok(b != null and b.see != null and b.see.view == b.view, "보스 마당에도 보이기")
	b.see.update(0.016)
	ok(not b.see.hidden, "트인 마당에서는 가리지 않음")
