extends Node
## tools/capture_trip_k1.gd가 부른다. 임시 저장소(user://capture_trip_k1)를 쓰고 끝나면 지운다. 드로우콜을 <출력폴더>/s_stats.json에 남긴다.

const Review := preload("res://tools/capture_review_runner.gd")

var rv
var main
var out_dir := "/tmp/k1"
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


func _look(pos: Vector3, yaw: float, dist := -1.0) -> void:
	var r = main.regions.current
	var pl: Node3D = r.get_player()
	pl.global_position = r.to_global(pos) if r.has_method("to_global") else pos
	var rig = r.get_rig()
	rig.yaw_deg = yaw
	if dist > 0.0 and "distance" in rig:
		rig.distance = dist
	await _wait(30)


func _panel(node: Node, shot: String) -> void:
	node.interact()
	await _wait(14)
	await rv._shot(shot, 10)
	main.close_all_modals()
	await _wait(6)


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
	Game.repository = JsonFileRepository.new("user://capture_trip_k1")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_trip_k1_settings.cfg"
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
		cs._name_edit.text = "여행"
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
	await _wait(10)
	if only == "k2":   # 3.12.2 울창한 숲·큰 공룡 카메라
		main.regions.switch_to("dino_town", TownTravel.ARRIVE_GATE, true)
		await _settle()
		await _wait(30)
		await _k2_shots()
		_finish()
		return
	if only == "dino":
		main.regions.switch_to("dino_town", TownTravel.ARRIVE_GATE, true)
		await _settle()
		await _wait(30)
		await _dino_shots()
		_finish()
		return
	# 마인드 타운 열기구 정류장(수학 회관 뒤)
	var bp: Node3D = main.world.balloonport
	main.world.player.global_position = bp.to_global(Vector3(0, 0, 6.0))
	main.world.rig.yaw_deg = rad_to_deg(bp.rotation.y) + 180.0
	await _wait(40)
	await rv._shot("k00_town_balloonport", 20)
	main.world.player.global_position = bp.to_global(Vector3(5.0, 0, 9.0))
	main.world.rig.yaw_deg = rad_to_deg(bp.rotation.y) + 210.0
	await _wait(40)
	await rv._shot("k01_town_balloonport_hall", 20)
	# 탈것별 창
	await _panel(main.world.station, "k02_panel_train")
	await _panel(bp, "k03_panel_balloon")
	await _panel(main.world.harbor, "k04_panel_submarine")
	await _panel(main.world.timeport, "k05_panel_timemachine")
	# 쥐라기 마을
	main.regions.switch_to("dino_town", TownTravel.ARRIVE_GATE, true)
	await _settle()
	await _wait(30)
	await _dino_shots()
	var r: DinoTownRegion = main.regions.current
	r.player.bounds_radius = DinoTownRegion.WALK_RADIUS
	await _look(Vector3(0.6, 0, -17.5), 180.0)
	await _panel(r.station, "k18_panel_dino_back")
	main.regions.switch_to("cloud_town", TownTravel.ARRIVE_GATE, true)
	await _settle()
	await _wait(30)
	await _panel(main.regions.current.station, "k19_panel_cloud_back")
	main.regions.switch_to("snow_town", TownTravel.ARRIVE_GATE, true)
	await _settle()
	await _wait(30)
	await _panel(main.regions.current.station, "k20_panel_snow_train")
	_finish()


func _dino_shots() -> void:
	var r: DinoTownRegion = main.regions.current
	r.player.bounds_radius = 80.0
	await _look(Vector3(14.0, 0, 18.5), 220.0)
	await rv._shot("k10_time_gate", 20)
	await _look(Vector3(17.57, 0, 24.56), 215.0)
	await rv._shot("k11_cretaceous_field", 20)
	(r.lookouts[3] as DinoLookout).interact()
	await _wait(4)
	await rv._shot("k12_lookout_trice_toast", 6)
	await _look(Vector3(21.0, 0, 28.0), 215.0)
	await rv._shot("k13_trice_herd", 20)
	await _look(Vector3(14.5, 0, 34.5), 200.0)
	await rv._shot("k14_anky_magnolia", 20)
	await _look(Vector3(32.0, 0, 22.0), 235.0)
	await rv._shot("k15_parasaur", 20)
	await _look(Vector3(19.0, 0, 26.0), 215.0, 26.0)
	await rv._shot("k17_field_wide", 20)
	for d in r.dinos:
		if (d as DinoCreature).species == "trex":
			var tp: Vector3 = r.to_local((d as DinoCreature).global_position)
			r.set_process(false)
			(d as DinoCreature).set_process(false)
			await _look(tp - tp.normalized() * 5.0, rad_to_deg(atan2(tp.x, tp.z)) + 180.0)
			await rv._shot("k21_trex_close", 20)
			(d as DinoCreature).set_process(true)
			r.set_process(true)
			break


## 3.12.2: 아이가 실제로 걸을 수 있는 자리(걷는 반지름 안)에서 찍는다. 카메라는 지역이 정한 대로 둔다.
func _k2_shots() -> void:
	var r: DinoTownRegion = main.regions.current
	await _look(Vector3(0, 0, -12.0), 180.0)
	await rv._shot("m01_forest_station", 20)
	await _look(Vector3(-14.0, 0, 8.0), 120.0)
	await rv._shot("m02_forest_west", 20)
	await _look(Vector3(10.0, 0, 18.0), 200.0)
	await rv._shot("m03_forest_south", 20)
	for c in r.dinos:
		var d := c as DinoCreature
		if d.species == "stego":
			var sp: Vector3 = r.to_local(d.global_position)
			await _look(sp + Vector3(3.5, 0, 2.0), 160.0)
			await _wait(60)
			await rv._shot("m04_stego_near", 10)
			break
	await _look(Vector3(28.5, 0, 22.0), 215.0)
	await _wait(60)
	await rv._shot("m05_parasaur_edge", 10)
	await _look(Vector3(17.0, 0, 26.0), 210.0)
	await _wait(60)
	await rv._shot("m06_anky_trice_edge", 10)
	for i in [4, 3, 0, 2]:
		var lk := r.lookouts[i] as DinoLookout
		await _look(r.to_local(lk.global_position) - r.to_local(lk.global_position).normalized() * 1.5, rad_to_deg(atan2(lk.position.x, lk.position.z)) + 180.0)
		lk.interact()
		r._watch_left = 60.0   # 찍는 동안만 길게(느린 화면에서는 6초가 몇십 장면 만에 지난다)
		await _wait(40)
		await rv._shot("m%02d_lookout_%s" % [7 + [4, 3, 0, 2].find(i), lk.species], 6)


func _finish() -> void:
	var f := FileAccess.open(out_dir + "/s_stats.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(rv.stats, "  ", true))
	f.close()
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.config_path))
	get_tree().quit(0)
