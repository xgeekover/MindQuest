extends Node
## tools/capture_dino.gd가 부른다. 임시 저장소(user://capture_dino)를 쓰고 끝나면 지운다. 드로우콜을 <출력폴더>/s_stats.json에 남긴다.
## 인자 "--only=ride"처럼 주면 그 부분만 찍는다(ride·town·dino·decor·fest·a11y·up).

const Review := preload("res://tools/capture_review_runner.gd")
const DINO := ["jr_science", "jr_math", "jr_history", "jr_story"]

var rv
var main
var out_dir := "/tmp/jshots"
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
	var r: TimeMachineRideRegion = main.regions.current
	r.set_process(false)
	while r.t < time:
		r._tick(minf(0.05, time - r.t + 0.0001))
		if int(r.t * 20.0) % 4 == 0:
			await get_tree().process_frame


func _want(part: String) -> bool:
	return only == "" or only == part


func _stage_all(fids: Array, s: int) -> void:
	for fid in fids:
		Game.state.learning.set_facility_stage(String(fid), s)
		EventBus.facility_stage_changed.emit(String(fid), s)


func _look(pos: Vector3, yaw: float, dist := -1.0) -> void:
	var r = main.regions.current
	r.player.global_position = r.to_global(pos)
	r.rig.yaw_deg = yaw
	if dist > 0.0 and "distance" in r.rig:
		r.rig.distance = dist
	await _wait(30)


func _place(slot: int, iid: String, rot: int, col: int) -> void:
	Game.add_item(iid, 1)
	Game.state.towns.set_decor_slot("dino_town", slot, {"item": iid, "rot": rot, "color": col})
	EventBus.town_play_changed.emit("dino_town", "decor")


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
	Game.repository = JsonFileRepository.new("user://capture_dino")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_dino_settings.cfg"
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
		cs._name_edit.text = "공룡"
		cs._next_from_name()
		await _wait(4)
		cs._pick_grade(2)
		await _wait(4)
		cs._finish()
	await _wait(20)
	Game.complete_tutorial()
	for t in ["snow_town", "desert_town", "cloud_town", "sea_town", "dino_town"]:
		Game.state.towns.set_seen(t, "arrived")
	await _wait(10)
	for f in Content.core_facilities():
		Game.state.learning.set_facility_stage(String(f["id"]), 1)
	for t in ["snow_town", "desert_town", "cloud_town", "sea_town"]:
		for f in TownTravel.town_facilities(t):
			Game.state.learning.set_facility_stage(String(f["id"]), 1)
	main.world.refresh_all()
	main.world.station.refresh()
	main.world.timeport.refresh()
	await _wait(10)
	if _want("ride"):
		var tpd: Node3D = main.world.timeport
		main.world.player.global_position = tpd.to_global(Vector3(0, 0, 5.5))
		main.world.rig.yaw_deg = rad_to_deg(tpd.rotation.y) + 180.0
		await _wait(40)
		await rv._shot("j00_town_timeport", 20)
		main.world.player.global_position = tpd.to_global(Vector3(-5.0, 0, 4.0))
		main.world.rig.yaw_deg = rad_to_deg(tpd.rotation.y) + 140.0
		await _wait(40)
		await rv._shot("j01_town_timeport2", 20)
	main.world.timeport.interact()
	await _wait(12)
	if _want("ride"):
		await rv._shot("j02_timeport_panel", 10)
	var tp: TravelPanel = main.top_modal()
	tp._go("dino_town")
	await _settle()
	if _want("ride"):
		var T := TimeMachineRideRegion
		var tags := [["board", 1.6], ["seat", T.T_BOARD - 0.2], ["charge", T.T_BOARD + 1.2], ["warp1", T.T_GO + 1.5],
			["warp2", T.T_GO + 3.4], ["warp3", T.T_GO + 5.4], ["arrive", T.T_OUT + 1.0], ["alight", T.T_END - 0.4]]
		var i := 3
		for tg in tags:
			await _ride_to(float(tg[1]))
			await rv._shot("j%02d_ride_%s" % [i, tg[0]], 10)
			i += 1
		main.regions.current.set_process(true)
	main.regions.current.finish()
	await _settle()
	await _wait(30)
	var r: DinoTownRegion = main.regions.current
	if _want("town"):
		await rv._shot("j20_dino_arrive", 20)
		await _look(Vector3(0, 0, -9.0), 180.0)
		await rv._shot("j21_dino_plaza_ash", 20)
		await _look(Vector3(9.0, 0, 2.0), 120.0)
		await rv._shot("j22_dino_sites_ash", 20)
		_stage_all(["jr_science", "jr_math"], 2)
		await _wait(20)
		await _look(Vector3(0.0, 0, -8.0), 180.0)
		await rv._shot("j23_dino_nest_lv2", 20)
		_stage_all(["jr_history", "jr_story"], 2)
		await _wait(20)
		await _look(Vector3(-9.0, 0, 3.0), 230.0)
		await rv._shot("j24_dino_history_story", 20)
		await _look(Vector3(8.0, 0, 9.0), 160.0)
		await rv._shot("j25_dino_math_science", 20)
		main.close_all_modals()   # 합 8이면 축제 이야기 창이 먼저 뜬다
		await _wait(6)
		r.residents["jr_kongi"].interact()
		await _wait(14)
		await rv._shot("j26_kongi_talk", 10)
		main.close_all_modals()
		await _wait(6)
		r.residents["jr_t_science"].interact()
		await _wait(14)
		await rv._shot("j27_teacher_talk", 10)
		main.close_all_modals()
		await _wait(6)
	if _want("dino"):
		await _look(Vector3(14.0, 0, 15.0), 140.0)
		await rv._shot("j30_stego_walk", 20)
		await _look(Vector3(-16.0, 0, 4.0), 270.0)
		await rv._shot("j31_compy_pack", 20)
		await _look(Vector3(25.0, 0, 6.0), 90.0)
		await rv._shot("j32_brachio_lake", 20)
		await _look(Vector3(-25.0, 0, 9.0), 270.0)
		await rv._shot("j33_diplo_field", 20)
		await _look(Vector3(-3.0, 0, -5.0), 230.0)
		await rv._shot("j34_archae_tree", 20)
		await _look(Vector3(8.0, 0, 20.0), 0.0)
		await rv._shot("j35_volcano_view", 20)
		await _look(Vector3(-11.0, 0, 23.0), 330.0)
		await rv._shot("j36_lookout_allo", 20)
		(r.lookouts[0] as DinoLookout).interact()
		await _look(Vector3(26.0, 0, 6.0), 90.0)
		await rv._shot("j37_lookout_toast", 6)
	if _want("decor"):
		Progression.grant_coins(400)
		await _look(Vector3(5.0, 0, -6.0), 160.0)
		await rv._shot("j40_decor_spots_empty", 20)
		r.decor_spots[3].interact()
		await _wait(20)
		await rv._shot("j41_decor_panel_buy", 10)
		var dp = main.top_modal()
		dp._buy("jd_dino_slide")
		await _wait(20)
		dp._color(1)
		await _wait(4)
		dp._turn()
		await _wait(30)
		await rv._shot("j42_decor_panel_slide", 10)
		dp._place()
		await _wait(10)
		_place(6, "jd_fossil_bench", 0, 2)
		_place(7, "jd_egg_lamp", 0, 0)
		_place(0, "jd_volcano_fountain", 0, 3)
		_place(1, "jd_bone_swing", 1, 0)
		_place(2, "jd_amber_lantern", 1, 0)
		_place(4, "jd_fern_arch", 0, 1)
		_place(5, "jd_footprint_path", 0, 2)
		await _wait(10)
		await _look(Vector3(6.0, 0, -6.5), 150.0)
		await rv._shot("j43_decor_placed_east", 20)
		await _look(Vector3(-5.0, 0, 3.0), 220.0)
		await rv._shot("j44_decor_placed_west", 20)
		r.decor_spots[0].interact()
		await _wait(20)
		await rv._shot("j45_decor_panel_fountain", 10)
		main.close_all_modals()
		await _wait(6)
		r.decor_spots[1].interact()
		await _wait(20)
		await rv._shot("j46_decor_panel_swing", 10)
		main.close_all_modals()
		await _wait(6)
	if _want("fest"):
		_stage_all(DINO, 3)
		await _wait(20)
		main.close_all_modals()
		await _wait(6)
		await _look(Vector3(0.5, 0, -9.0), 180.0)
		await rv._shot("j50_festival", 20)
		await _look(Vector3(1.5, 0, 9.0), 200.0)
		await rv._shot("j51_festival_hatchlings", 20)
	if _want("a11y"):
		Settings.high_contrast = true
		Settings.font_scale_index = 2
		EventBus.settings_changed.emit()
		await _wait(10)
		r.decor_spots[3].interact()
		await _wait(20)
		await rv._shot("j52_decor_hc_big", 10)
		main.close_all_modals()
		await _wait(6)
		r.station.interact()
		await _wait(12)
		await rv._shot("j53_travel_hc_big", 10)
		main.close_all_modals()
		Settings.high_contrast = false
		Settings.font_scale_index = 1
		EventBus.settings_changed.emit()
		await _wait(6)
	if _want("up"):
		r.station.interact()
		await _wait(12)
		var tp2: TravelPanel = main.top_modal()
		tp2._go("town")
		await _settle()
		var T2 := TimeMachineRideRegion
		var tags2 := [["board", 1.8], ["warp", T2.T_GO + 3.0], ["arrive", T2.T_OUT + 1.2]]
		var j := 60
		for tg in tags2:
			await _ride_to(float(tg[1]))
			await rv._shot("j%02d_up_%s" % [j, tg[0]], 10)
			j += 1
		main.regions.current.finish()
		await _settle()
		await _wait(30)
		await rv._shot("j63_town_back_timeport", 20)
	_finish()


func _finish() -> void:
	var f := FileAccess.open(out_dir + "/s_stats.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(rv.stats, "  ", true))
	f.close()
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.config_path))
	get_tree().quit(0)
