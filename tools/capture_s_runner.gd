extends Node
## tools/capture_s.gd가 부른다. 임시 저장소(user://capture_s)를 쓰고 끝나면 지운다. 드로우콜을 <출력폴더>/s_stats.json에 남긴다.
## 인자 "--only=ride"처럼 주면 그 부분만 찍는다(ride·snow·play·fest·a11y·return).

const Review := preload("res://tools/capture_review_runner.gd")

var rv
var main
var out_dir := "/tmp/sshots"
var only := ""


func _wait(f: int = 6) -> void:
	for i in f:
		await get_tree().process_frame


func _settle() -> void:
	for i in 300:
		if not main.regions.busy:
			break
		await get_tree().process_frame
	await _wait(6)


func _ride_to(time: float) -> void:
	var r: TrainRideRegion = main.regions.current
	r.set_process(false)
	while r.t < time:
		r._tick(minf(0.05, time - r.t + 0.0001))
		if int(r.t * 20.0) % 4 == 0:
			await get_tree().process_frame


func _ride_shots(prefix: String, start: int) -> void:
	var tags := [["board", 1.6], ["board2", 2.9], ["side", 5.4], ["front", 8.6], ["arrive", TrainRideRegion.T_STOP + 0.2], ["out", TrainRideRegion.T_END - 0.4]]
	var i := start
	for tg in tags:
		await _ride_to(float(tg[1]))
		await rv._shot("s%02d_%s_%s" % [i, prefix, tg[0]], 10)
		i += 1
	var r: TrainRideRegion = main.regions.current
	r.set_process(true)
	r.finish()
	await _settle()


func run() -> void:
	for a in OS.get_cmdline_user_args():
		var s := String(a)
		if s.begins_with("--only="):
			only = s.substr(7)
		elif not s.begins_with("--"):
			out_dir = s
	DirAccess.make_dir_recursive_absolute(out_dir)
	rv = Review.new()
	rv.out_dir = out_dir
	add_child(rv)
	Game.repository = JsonFileRepository.new("user://capture_s")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_s_settings.cfg"
	Settings.reduce_motion = false
	Settings.master_volume = 0.0
	Settings.camera_mode = "iso"
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	rv.main = main
	await _wait(30)
	main.show_slots()
	await _wait(6)
	main._on_slot_chosen(1, false)
	await _wait(6)
	var cs: CreateScreen = main.current_screen as CreateScreen
	if cs:
		cs._name_edit.text = "별빛"
		cs._next_from_name()
		await _wait(4)
		cs._pick_grade(2)
		await _wait(4)
		cs._finish()
	await _wait(20)
	Game.complete_tutorial()
	await _wait(10)
	# ---------------------------------------- 마인드 타운 기차역(닫힘 → 열림)
	var p: Vector3 = main.town_region.spawn_point(TownTravel.ARRIVE_GATE)
	main.world.player.global_position = p
	main.world.rig.yaw_deg = 135.0
	await _wait(40)
	if only == "":
		await rv._shot("s01_station_locked", 20)
	for f in Content.core_facilities():
		Game.state.learning.set_facility_stage(String(f["id"]), 1)
	main.world.refresh_all()
	await _wait(30)
	if only == "":
		await rv._shot("s02_station_open", 20)
	main.world.station.interact()
	await _wait(10)
	if only == "":
		await rv._shot("s03_travel_panel", 10)
	var tp: TravelPanel = main.top_modal()
	tp._go("snow_town")
	await _settle()
	if only == "" or only == "ride":
		await _ride_shots("go", 4)
	else:
		main.regions.current.finish()
		await _settle()
	# ---------------------------------------- 눈꽃 마을
	await _wait(30)
	if only == "" or only == "snow":
		await rv._shot("s10_snow_arrive", 20)   # S5: 처음 온 날 포근이 이야기가 떠 있다
		main.close_all_modals()
		await _wait(6)
		var sr: SnowTownRegion = main.regions.current
		sr.player.global_position = sr.to_global(Vector3(3.5, 0, 9.0))
		await _wait(40)
		await rv._shot("s10b_snow_plaza", 20)
		sr.player.global_position = sr.to_global(Vector3(-4.0, 0, 4.0))
		main.world.rig.yaw_deg = 45.0
		sr.rig.yaw_deg = 225.0
		await _wait(40)
		await rv._shot("s10c_snow_plaza_back", 20)
		sr.rig.yaw_deg = 45.0
		sr.residents["sn_pogeun"].interact()
		await _wait(40)
		await rv._shot("s10d_snow_talk", 10)
		main.close_all_modals()
		await _wait(6)
		main.open_region_map()
		await _wait(8)
		await rv._shot("s11_snow_map")
		main.close_all_modals()
		await _wait(6)
	# ---------------------------------------- S4 놀이
	if only == "" or only == "play":
		var pr: SnowTownRegion = main.regions.current
		var host := MinigameHost.new()
		host.minigame_id = "act_snowflake"
		main.open_modal(host)
		await _wait(10)
		var pad = host._game
		var c: Vector2 = pad.canvas.center()
		pad.canvas.color = Color("#1e63d6")
		pad.canvas.add_stroke(PackedVector2Array([c + Vector2(10, 0), c + Vector2(80, 0), c + Vector2(150, 0)]))
		pad.canvas.add_stroke(PackedVector2Array([c + Vector2(80, 0), c + Vector2(110, 22)]))
		pad.canvas.color = Color("#7e57c2")
		pad.canvas.add_stroke(PackedVector2Array([c + Vector2(120, 0), c + Vector2(140, 16), c + Vector2(160, 0)]))
		pad.canvas.color = Color("#4fc3f7")
		pad.canvas.add_stroke(PackedVector2Array([c + Vector2(40, 0), c + Vector2(55, 12)]))
		pad._refresh()
		await _wait(6)
		await rv._shot("s20_snowflake_pad", 10)
		main.close_all_modals()
		await _wait(6)
		Progression.grant_coins(200)
		pr.plays["snowman"].interact()
		await _wait(10)
		var sp = main.top_modal()
		sp._buy("sm_hat_knit")
		sp._buy("sm_scarf_blue")
		sp._pick_size(0, 1)
		sp._pick_size(1, 2)
		await _wait(6)
		await rv._shot("s21_snowman_panel_wobbly", 10)
		sp._pick_size(0, 2)
		sp._pick_size(1, 1)
		sp._buy("sm_buttons_color")
		await _wait(6)
		await rv._shot("s22_snowman_panel", 10)
		sp._place()
		await _wait(10)
		pr.player.global_position = pr.to_global(SnowTownRegion.SNOWMAN_POS + Vector3(-1.5, 0, 3.0))
		await _wait(40)
		await rv._shot("s23_snowman_plaza", 20)
		pr.plays["icicle"].interact()
		await _wait(10)
		var ip = main.top_modal()
		ip.strike(0)
		ip.strike(4)
		# 찍는 동안 화면 갱신이 느려 빛이 금방 사그라들므로, 친 직후 모습에서 잠깐 멈춰 찍는다
		await _wait(3)
		ip.rig.lit[0] = 1.0
		ip.rig.lit[4] = 1.0
		ip.rig._process(0.0)
		ip.rig.set_process(false)
		await rv._shot("s24_icicle_panel", 1)
		ip.rig.set_process(true)
		main.close_all_modals()
		await _wait(6)
		pr.player.global_position = pr.to_global(SnowTownRegion.ICICLE_POS + Vector3(1.5, 0, 4.0))
		await _wait(40)
		await rv._shot("s25_icicle_frame", 20)
	# ---------------------------------------- S5 눈꽃 축제
	if only == "" or only == "fest":
		var fr: SnowTownRegion = main.regions.current
		main.close_all_modals()
		for fid in ["snow_science", "snow_math", "snow_customs", "snow_story"]:
			Game.state.learning.set_facility_stage(fid, 2)
			EventBus.facility_stage_changed.emit(fid, 2)
		await _wait(30)
		await rv._shot("s26_festival_story", 10)
		main.close_all_modals()
		fr.player.global_position = fr.to_global(Vector3(1.5, 0, 6.5))
		fr.rig.yaw_deg = 45.0
		await _wait(40)
		await rv._shot("s27_festival_plaza", 20)
		fr.player.global_position = fr.to_global(Vector3(-2.0, 0, -4.0))
		fr.rig.yaw_deg = 225.0
		await _wait(40)
		await rv._shot("s28_festival_plaza_back", 20)
		fr.rig.yaw_deg = 45.0
	# ---------------------------------------- S6 고대비·큰 글자(1~2학년 단추 크기 점검)
	if only == "" or only == "a11y":
		var ar: SnowTownRegion = main.regions.current
		main.close_all_modals()
		Settings.high_contrast = true
		Settings.font_scale_index = 2
		EventBus.settings_changed.emit()
		await _wait(20)
		await rv._shot("s30_snow_hc_big", 20)
		ar.plays["snowman"].interact()
		await _wait(20)
		await rv._shot("s31_snowman_hc_big", 10)
		main.close_all_modals()
		await _wait(4)
		ar.plays["icicle"].interact()
		await _wait(10)
		await rv._shot("s32_icicle_hc_big", 10)
		main.close_all_modals()
		await _wait(4)
		ar.station.interact()
		await _wait(10)
		await rv._shot("s33_travel_hc_big", 10)
		main.close_all_modals()
		await _wait(4)
		ar.residents["sn_t_math"].interact()
		await _wait(30)
		await rv._shot("s34_teacher_hc_big", 10)
		main.close_all_modals()
		await _wait(4)
		var h2 := MinigameHost.new()
		h2.minigame_id = "act_snowflake"
		main.open_modal(h2)
		await _wait(10)
		await rv._shot("s35_snowflake_hc_big", 10)
		main.close_all_modals()
		Settings.high_contrast = false
		Settings.font_scale_index = 1
		EventBus.settings_changed.emit()
		await _wait(6)
	# ---------------------------------------- 돌아오는 기차
	main.regions.current.station.interact()
	await _wait(10)
	if only == "" or only == "return":
		await rv._shot("s12_travel_panel_snow", 10)
	tp = main.top_modal()
	tp._go("town")
	await _settle()
	if only == "" or only == "return":
		await _ride_shots("back", 13)
	else:
		main.regions.current.finish()
		await _settle()
	await _wait(30)
	await rv._shot("s19_back_in_town", 20)
	var f2 := FileAccess.open(out_dir + "/s_stats.json", FileAccess.WRITE)
	f2.store_string(JSON.stringify(rv.stats, "  ", true))
	f2.close()
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.config_path))
	get_tree().quit(0)
