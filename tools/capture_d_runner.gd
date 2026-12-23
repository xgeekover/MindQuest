extends Node
## tools/capture_d.gd가 부른다. 임시 저장소(user://capture_d)를 쓰고 끝나면 지운다. 드로우콜을 <출력폴더>/s_stats.json에 남긴다.
## 인자 "--only=ride"처럼 주면 그 부분만 찍는다(ride·town·play·fest·a11y).

const Review := preload("res://tools/capture_review_runner.gd")

var rv
var main
var out_dir := "/tmp/dshots"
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
	Game.repository = JsonFileRepository.new("user://capture_d")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_d_settings.cfg"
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
	for t in ["snow_town", "desert_town"]:
		Game.state.towns.set_seen(t, "arrived")
	await _wait(10)
	for f in Content.core_facilities():
		Game.state.learning.set_facility_stage(String(f["id"]), 1)
	for f in TownTravel.town_facilities("snow_town"):
		Game.state.learning.set_facility_stage(String(f["id"]), 1)
	main.world.refresh_all()
	# 눈꽃 마을로 바로 간 뒤 역에서 사막 마을 기차를 탄다
	main.regions.switch_to(SnowTownRegion.ID, TownTravel.ARRIVE_GATE, true)
	await _settle()
	await _wait(20)
	var sr: SnowTownRegion = main.regions.current
	sr.station.interact()
	await _wait(12)
	if _want("ride"):
		await rv._shot("d01_travel_panel", 10)
	var tp: TravelPanel = main.top_modal()
	tp._go("desert_town")
	await _settle()
	if _want("ride"):
		var tags := [["board", 2.9], ["side", 5.4], ["front", 8.6], ["arrive", TrainRideRegion.T_STOP + 0.2]]
		var i := 2
		for tg in tags:
			await _ride_to(float(tg[1]))
			await rv._shot("d%02d_ride_%s" % [i, tg[0]], 10)
			i += 1
		main.regions.current.set_process(true)
	main.regions.current.finish()
	await _settle()
	await _wait(30)
	var r: DesertTownRegion = main.regions.current
	if _want("town"):
		await rv._shot("d10_desert_arrive", 20)
		await _look(Vector3(0, 0, -9.5), 180.0)
		await rv._shot("d11_desert_plaza_dry", 20)
		await _look(Vector3(8.0, 0, 0.0), 120.0)
		await rv._shot("d12_desert_sites", 20)
		_stage_all(["desert_science", "desert_math"], 2)
		await _wait(20)
		await _look(Vector3(5.0, 0, -6.0), 160.0)
		await rv._shot("d13_desert_oasis_lv2", 20)
		_stage_all(["desert_trade", "desert_story"], 3)
		_stage_all(["desert_science", "desert_math"], 3)
		await _wait(20)
		await _look(Vector3(-6.0, 0, 4.0), 200.0)
		await rv._shot("d14_desert_full", 20)
		r.residents["ds_dodam"].interact()
		await _wait(14)
		await rv._shot("d15_dodam_talk", 10)
		main.close_all_modals()
		await _wait(6)
	if _want("play"):
		await _look(Vector3(0.5, 0, -11.5), 180.0)
		await rv._shot("d20_play_spots", 20)
		r.plays["bottle"].interact()
		await _wait(20)
		var bp = main.top_modal()
		for c in [4, 4, 5, 1]:
			bp.pour(c)
			await _wait(4)
		await _wait(30)
		await rv._shot("d21_bottle_half", 10)
		for c in [2, 2, 0, 6]:
			bp.pour(c)
		await _wait(40)
		await rv._shot("d22_bottle_full", 10)
		bp.place()
		await _wait(10)
		r.plays["waterway"].interact()
		await _wait(20)
		await rv._shot("d23_waterway_start", 10)
		var wp = main.top_modal()
		var lv := WaterwayRules.level(0)
		var ans := WaterwayRules.answer_rots(lv)
		for y in int(lv["h"]):
			for x in int(lv["w"]):
				var c := Vector2i(x, y)
				var k := WaterwayRules.kind_at(lv, c)
				if not WaterwayRules.can_rotate(k):
					continue
				var g := 0
				while WaterwayRules.openings(k, int(wp.board.rots[y][x])) != WaterwayRules.openings(k, int(ans[y][x])) and g < 4 and not wp._done:
					wp.turn(c)
					g += 1
		await _wait(40)
		await rv._shot("d24_waterway_solved", 10)
		wp.pick(2)
		await _wait(20)
		await rv._shot("d25_waterway_lv3", 10)
		main.close_all_modals()
		await _wait(6)
		r.plays["jars"].interact()
		await _wait(20)
		var jp = main.top_modal()
		jp.strike(0)
		jp.strike(4)
		await _wait(5)
		await rv._shot("d26_jars", 4)
		main.close_all_modals()
		await _wait(6)
		await _look(Vector3(-2.0, 0, -9.0), 150.0)
		await rv._shot("d27_shelf_after", 20)
	if _want("fest"):
		_stage_all(["desert_science", "desert_math", "desert_trade", "desert_story"], 3)
		await _wait(20)
		main.close_all_modals()
		await _wait(6)
		await _look(Vector3(1.5, 0, 7.5), 200.0)
		await rv._shot("d30_festival", 20)
	if _want("a11y"):
		Settings.high_contrast = true
		Settings.font_scale_index = 2
		EventBus.settings_changed.emit()
		await _wait(10)
		r.plays["bottle"].interact()
		await _wait(20)
		await rv._shot("d31_bottle_hc_big", 10)
		main.close_all_modals()
		await _wait(6)
		r.plays["waterway"].interact()
		await _wait(20)
		await rv._shot("d32_waterway_hc_big", 10)
		main.close_all_modals()
		await _wait(6)
		r.station.interact()
		await _wait(12)
		await rv._shot("d33_travel_hc_big", 10)
		main.close_all_modals()
		Settings.high_contrast = false
		Settings.font_scale_index = 1
		EventBus.settings_changed.emit()
		await _wait(6)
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
