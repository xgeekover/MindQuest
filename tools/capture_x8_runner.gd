extends Node
## tools/capture_x8.gd가 부른다(X8). 임시 저장소(user://capture_x8)를 쓰고 끝나면 지운다.
## 찍는 것: 창작 공방 활동, 블록 친구 만들기(사람 시작본·동그란 몸 친구), 작품 보관함(같이 다니기), 크게 보기(3D),
## 마을에서 따라다니기, 섬에서 빛 조각 줍기, 친구 힌트, 보스 방패, 설정.

var main
var out_dir := "/tmp/x8shots"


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


## 동그란 몸에 짧은 발(체형 시험). 우리 게임 캐릭터 "동글이": 하늘색 몸, 흰 배, 주황 발, 초록 새싹, 흰 눈.
static func round_friend() -> PackedByteArray:
	var c := FigureData.empty_cells()
	var ctr := Vector3(5.5, 5.5, 3.5)
	for y in range(1, 11):
		for z in FigureData.D:
			for x in FigureData.W:
				var q := (Vector3(x + 0.5, y + 0.5, z + 0.5) - ctr) / Vector3(5.2, 4.9, 3.9)
				if q.length_squared() <= 1.0:
					c[FigureData.idx(x, y, z)] = 9
	# 발: 앞으로 나온 짧은 주황 발
	for x in [3, 4, 7, 8]:
		for z in range(2, 7):
			c[FigureData.idx(x, 0, z)] = 5
	# 새싹
	for p in [Vector3i(5, 11, 3), Vector3i(5, 12, 3), Vector3i(6, 12, 3), Vector3i(4, 13, 3), Vector3i(6, 13, 4), Vector3i(7, 13, 4)]:
		c[FigureData.idx(p.x, p.y, p.z)] = 8
	# 앞면(가장 앞 칸)에 흰 배·눈
	for y in range(1, 11):
		for x in FigureData.W:
			var zf := -1
			for z in range(FigureData.D - 1, -1, -1):
				if c[FigureData.idx(x, y, z)] != 0:
					zf = z
					break
			if zf < 0:
				continue
			if y <= 4 and x >= 3 and x <= 8:
				c[FigureData.idx(x, y, zf)] = 1
			if y >= 6 and y <= 8 and (x == 3 or x == 4 or x == 7 or x == 8):
				c[FigureData.idx(x, y, zf)] = 1 if y == 8 or x == 3 or x == 8 else 3
	return c


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if not String(a).begins_with("--"):
			out_dir = String(a)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_x8")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_x8_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	Settings.camera_mode = "iso"
	Settings.reset_keys()
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(20)
	Game.new_profile(1, "하늘", 3, {"hair_style": "ponytail", "hair": "#6d4c41", "outfit": "#4caf50", "pet": "pet_puppy"})
	Game.complete_tutorial()
	Game.state.adventure.open_world("w1")
	main.enter_town()
	await _wait(20)
	main.close_all_modals()
	await _idle()
	# 1) 창작 공방
	EventBus.open_facility.emit("workshop")
	await _shot("x8_01_workshop")
	main.close_all_modals()
	await _wait(4)
	# 2) 만들기 화면: 사람 시작본 + 가리킨 자리
	var mh := MinigameHost.new()
	mh.minigame_id = "act_figure"
	main.open_modal(mh)
	await _wait(10)
	var g = mh._game
	g.load_template("person")
	g.set_color(6)
	await _wait(4)
	var sp: Vector2 = g._cam.unproject_position(Vector3(6.5, 17.0, 3.5)) * g._view.size / Vector2(g._vp.size)
	g._hover_pos = sp
	g._update_hover()
	await _shot("x8_02_builder_person")
	# 3) 동그란 몸·짧은 발 체형
	g.cells = round_friend()
	g._changed()
	g._hover_pos = null
	g._update_hover()
	g.yaw = 0.35
	g._place_camera()
	await _shot("x8_03_builder_round")
	var round_doc: Dictionary = g.export_data()
	g.load_template("person")
	var person_doc: Dictionary = g.export_data()
	main.close_all_modals()
	await _wait(4)
	Studio.save_creation("figure", person_doc, "")
	var rr := Studio.save_creation("figure", round_doc, "동글이")
	Studio.save_creation("figure", FigureData.to_doc(FigureData.template("robot")), "")
	Studio.set_companion(String(rr["id"]))
	# 4) 작품 보관함
	var cp := CreationsPanel.new()
	cp.host = main
	cp.kind = "figure"
	main.open_modal(cp)
	await _shot("x8_04_storage")
	main.close_all_modals()
	await _wait(4)
	# 5) 크게 보기
	var vp := CreationViewPanel.new()
	vp.creation_id = String(rr["id"])
	main.open_modal(vp)
	await _wait(10)
	var st := vp.find_child("FigureStage", true, false) as FigureStage
	if st:
		st._pivot.rotation.y = 0.5
	await _shot("x8_05_view3d")
	main.close_all_modals()
	await _wait(4)
	# 6) 마을에서 따라다니기
	var pl: PlayerController = main.world.player
	pl.global_position = Vector3(4, 0, 6)
	pl.rotation.y = PI * 0.15
	for i in 150:
		pl._animate(1.0 / 60.0, 0.0)
	await _shot("x8_06_town_follow")
	# 7) 섬: 친구가 빛 조각으로 달려감
	main.regions.switch_to(AdventureMapRegion.ID, "from_town", true)
	await _wait(3)
	await _idle()
	(main.regions.current as AdventureMapRegion).enter_island("isl_w1")
	await _wait(3)
	await _idle()
	await _wait(10)
	main.close_all_modals()
	var r := main.regions.current as IslandRegion
	r.set_physics_process(false)
	var tgt: Dictionary = {}
	for s in r._shard_xf:
		if int(s["zone"]) == 0:
			tgt = s
			break
	var foot: Vector3 = (tgt["pos"] as Vector3) - Vector3(0, 0.6, 0)
	r.player.teleport_local(foot + Vector3(-2.4, 0, 0.4))
	r.player.face_to(Vector2i(1, 0))
	await _phys(4)
	for i in 120:
		r.player._animate(1.0 / 60.0, 0.0)
	r.player.set_physics_process(false)
	r._friend_cool = 0.0
	r._friend_fetch(0.016, r.player.position)
	for i in 8:
		r.player._animate(1.0 / 60.0, 0.0)
	r.view.focus(r.player.position)
	await _shot("x8_07_island_fetch")
	for i in 90:
		r.player._animate(1.0 / 60.0, 0.0)
	r._msg_left = 99.0
	await _shot("x8_07b_island_fetched")
	r.player.set_physics_process(true)
	# 8) 친구 힌트
	var eid := ""
	for id in Adventure.run.enemies:
		if (r.enemies[id] as IslandEnemy).zone == 0:
			eid = String(id)
			break
	var card := r.start_encounter(eid)
	await _wait(8)
	card.use_friend_hint()
	await _shot("x8_08_friend_hint")
	main.close_all_modals()
	r.encounter = null
	await _wait(4)
	# 9) 보스 방패
	main.regions.switch_to(IslandBossRegion.region_for(r.region_id), "from_island", true)
	await _wait(3)
	await _idle()
	await _wait(10)
	main.close_all_modals()
	var b := main.regions.current as IslandBossRegion
	b.manual(true)
	b.start_fight()
	for i in 30:
		b.step_once(Vector3.ZERO)
	b.on_hit()
	for i in 12:
		b.player._animate(1.0 / 60.0, 0.0)
	b._msg_left = 99.0
	await _shot("x8_09_boss_shield")
	b.manual(false)
	# 10) 설정
	main.close_all_modals()
	var sp2 := SettingsPanel.new()
	main.open_modal(sp2)
	await _wait(6)
	var sc := sp2.find_children("*", "ScrollContainer", true, false)
	var cb := _find_text(sp2, "빛 조각 줍기")
	if cb and not sc.is_empty():
		(sc[0] as ScrollContainer).ensure_control_visible(cb)
	await _shot("x8_10_settings")
	main.close_all_modals()
	await _wait(4)
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	get_tree().quit(0)


func _find_text(n: Node, part: String) -> Control:
	if n is Button and (n as Button).text.contains(part):
		return n
	for c in n.get_children():
		var f := _find_text(c, part)
		if f:
			return f
	return null
