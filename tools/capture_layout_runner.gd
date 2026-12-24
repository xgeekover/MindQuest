extends Node
## tools/capture_layout.gd가 부른다. 임시 저장소(user://capture_layout)를 쓰고 끝나면 지운다.
## 드로우콜을 <출력폴더>/s_stats.json에 남긴다. 인자 "--only=town"처럼 주면 그 부분만 찍는다(town·sea).

const Review := preload("res://tools/capture_review_runner.gd")

var rv
var main
var out_dir := "/tmp/lshots"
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


func _want(part: String) -> bool:
	return only == "" or only == part


## 위에서 내려다본 직교 카메라로 한 장 찍는다(배치 확인용).
func _top(world: Node3D, center: Vector3, size: float, name: String, tilt := 90.0) -> void:
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = size
	cam.far = 400.0
	world.add_child(cam)
	cam.global_position = center + Vector3(0, 120, 0)
	cam.rotation_degrees = Vector3(-tilt, 0, 0)
	if tilt < 90.0:
		cam.global_position = center + Vector3(0, sin(deg_to_rad(tilt)) * 120.0, cos(deg_to_rad(tilt)) * 120.0)
	cam.make_current()
	await rv._shot(name, 30)
	cam.queue_free()
	await _wait(4)


## p에서 광장 쪽으로 d만큼 나온 자리.
func _front(p: Vector3, d: float) -> Vector3:
	var flat := Vector3(p.x, 0, p.z)
	return flat - flat.normalized() * d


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
	Game.repository = JsonFileRepository.new("user://capture_layout")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_layout_settings.cfg"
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
		cs._name_edit.text = "물결"
		cs._next_from_name()
		await _wait(4)
		cs._pick_grade(2)
		await _wait(4)
		cs._finish()
	await _wait(20)
	Game.complete_tutorial()
	for t in ["snow_town", "desert_town", "cloud_town", "sea_town"]:
		Game.state.towns.set_seen(t, "arrived")
	for f in Content.core_facilities():
		Game.state.learning.set_facility_stage(String(f["id"]), 1)
	for t in ["snow_town", "desert_town", "cloud_town"]:
		for f in TownTravel.town_facilities(t):
			Game.state.learning.set_facility_stage(String(f["id"]), 1)
	main.world.refresh_all()
	if main.world.station:
		main.world.station.refresh()
	if main.world.harbor:
		main.world.harbor.refresh()
	await _wait(20)
	var w: TownWorld = main.world
	if _want("town"):
		await _top(w, Vector3(0, 0, 0), 84.0, "l00_town_top")
		await _top(w, Vector3(0, 0, 0), 84.0, "l01_town_tilt", 58.0)
		w.rig.camera.make_current()
		# 장소 앞(광장 쪽)에서 본 모습. 장소 자리는 마을 코드에서 읽어 배치가 바뀌어도 같은 장소를 찍는다.
		var spots := [[Vector3(0, 0, 6), 0.0, "l10_spawn"]]
		for k in [["math", "l11_math"], ["digital", "l12_digital"], ["science", "l13_science"], ["museum", "l14_museum"],
				["workshop", "l15_workshop"], ["english", "l19_english"]]:
			spots.append([_front(w.sites[k[0]].position, 8.0), 0.0, k[1]])
		spots.append([_front(TownWorld.STATION_POS, 9.0), 0.0, "l16_station"])
		spots.append([_front(TownWorld.HARBOR_POS, 8.0), 0.0, "l17_harbor"])
		spots.append([_front(TownWorld.HOME_GATE_POS, 5.0), 0.0, "l18_home"])
		spots.append([TownLayout.at(25.714, TownLayout.RING_R), 0.0, "l20_ring_ne"])
		for sp in spots:
			w.player.global_position = sp[0]
			w.rig.yaw_deg = float(sp[1])
			await _wait(40)
			await rv._shot(String(sp[2]), 20)
	if _want("sea"):
		w.harbor.interact()
		await _wait(12)
		var tp: TravelPanel = main.top_modal()
		tp._go("sea_town")
		await _settle()
		main.regions.current.finish()
		await _settle()
		await _wait(30)
		var r: SeaTownRegion = main.regions.current
		await _top(r, r.global_position, 70.0, "l50_sea_top")
		r.rig.camera.make_current()
		var ss := [[Vector3(0, 0, 8), 0.0, "l60_sea_spawn"], [Vector3(0, 0, -9), 180.0, "l61_sea_plaza"],
			[Vector3(9, 0, -4), 120.0, "l62_sea_east"], [Vector3(-9, 0, 4), -60.0, "l63_sea_west"]]
		for sp in ss:
			r.player.global_position = r.to_global(sp[0])
			r.rig.yaw_deg = float(sp[1])
			await _wait(40)
			await rv._shot(String(sp[2]), 20)
	var f := FileAccess.open(out_dir + "/s_stats.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(rv.stats, "\t"))
	f.close()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	get_tree().quit()
