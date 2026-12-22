extends Node
## tools/capture_x6.gd가 부른다(X6). 임시 저장소(user://capture_x6)를 쓰고 끝나면 지운다.
## 찍는 것: 내 땅에서 캐릭터 앞(카메라 쪽)에 높은 벽을 세워 가린 모습(끔/켬), 뒤에서 보기로 가린 모습,
## 탐험 섬 첫 구역에 들어왔을 때 길 안내 화살표, 흐림이를 다 만난 뒤 빛 조각 쪽 화살표.

var main
var out_dir := "/tmp/x6shots"
var h: HomeRegion
var p: LandPlayer


func _wait(f: int = 6) -> void:
	for i in f:
		await get_tree().process_frame


func _phys(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _idle() -> void:
	for i in 300:
		if not main.regions.busy:
			return
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _wait(24)
	for i in 3:
		await RenderingServer.frame_post_draw
	get_tree().root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("saved ", name)


## 캐릭터와 카메라 사이에 벽(폭 5, 높이 4)
func _wall(land: LandData, at: Vector3, toward_cam: Vector3, num: int) -> void:
	var d := Vector3(toward_cam.x, 0, toward_cam.z).normalized()
	var side := Vector3(-d.z, 0, d.x)
	var base := at + d * 2.2
	for s in range(-3, 4):
		for k in [0.0, 0.7]:
			for y in 4:
				var q: Vector3 = base + side * (s * 0.7) + d * float(k)
				land.set_block(Vector3i(floori(q.x), floori(at.y) + y, floori(q.z)), num)


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if not String(a).begins_with("--"):
			out_dir = String(a)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_x6")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_x6_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	Settings.camera_mode = "iso"
	Settings.guide_arrow = true
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(20)
	Game.new_profile(1, "하늘", 3, {"hair_style": "ponytail", "hair": "#6d4c41", "outfit": "#4caf50"})
	Game.complete_tutorial()
	Game.state.adventure.open_world("w1")
	main.enter_town()
	await _wait(20)
	main.close_all_modals()
	await _idle()
	main.regions.switch_to("home", "from_town", true)
	await _wait(3)
	await _idle()
	await _wait(10)
	main.close_all_modals()
	h = main.regions.current as HomeRegion
	p = h.get_player()
	var land := h.session.land
	var y := land.top_y(-6, 8)
	p.teleport_local(Vector3(-5.5, y, 8.5))
	h.rig.zoom = 12.0
	await _phys(10)
	await _wait(10)
	var back := h.rig.camera.global_transform.basis.z
	_wall(land, p.position, back, Content.block_types().num_of("brick"))
	h.view.rebuild_now()
	await _phys(5)
	# 1) 끔: 예전처럼 벽에 가려 안 보임
	h.see.paused = true
	await _shot("x6_01_hidden_before")
	# 2) 켬: 벽에 둥근 반투명 구멍 + 흐린 윤곽
	h.see.paused = false
	await _phys(5)
	await _shot("x6_02_hidden_see_through")
	print("hidden ", h.see.hidden, " amount ", h.see.amount, " ghost ", h.see.ghost_count())
	# 3) 뒤에서 보기
	Settings.camera_mode = "third"
	h.rig.set_mode("third")
	h.rig.third_dist = 7.0
	await _phys(5)
	await _wait(10)
	await _shot("x6_03_third_person")
	print("third hidden ", h.see.hidden)
	Settings.camera_mode = "iso"
	h.rig.set_mode("iso")
	# 4) 섬: 들어오면 화살표
	main.regions.switch_to(AdventureMapRegion.ID, "from_town", true)
	await _wait(3)
	await _idle()
	(main.regions.current as AdventureMapRegion).enter_island("isl_w1")
	await _wait(3)
	await _idle()
	await _wait(10)
	main.close_all_modals()
	var isl := main.regions.current as IslandRegion
	isl.rig.zoom = 12.0
	isl.arrow.trigger("zone")
	await _phys(30)
	await _shot("x6_04_island_arrow_zone")
	print("goal ", isl.guide_goal().get("kind", ""), " arrow ", isl.arrow.visible, " dir ", isl.arrow.dir)
	# 5) 흐림이를 다 만난 셈 치고(친구) → 빛 조각 쪽
	for id in Adventure.run.enemies.keys():
		Adventure.run.enemies[id]["status"] = EncounterRules.FRIEND
	isl.arrow.trigger("idle")
	await _phys(40)
	await _shot("x6_05_island_arrow_shard")
	print("goal2 ", isl.guide_goal().get("kind", ""), " arrow ", isl.arrow.visible)
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	get_tree().quit(0)
