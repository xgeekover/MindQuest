extends Node
## tools/capture_cave.gd가 부른다. 임시 저장소(user://capture_cave_<only>)를 쓰고 끝나면 지운다.

const Review := preload("res://tools/capture_review_runner.gd")

var rv
var main
var out_dir := "/tmp/cave_shots"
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


func _look(pos: Vector3, yaw: float, zoom := -1.0) -> void:
	var r = main.regions.current
	var pl: Node3D = r.get_player()
	pl.global_position = r.to_global(pos)
	var rig = r.get_rig()
	rig.yaw_deg = yaw
	if zoom > 0.0:
		rig.zoom = zoom
	await _wait(24)


func _stage(tid: String, n: int) -> void:
	for f in TownTravel.town_facilities(tid):
		Game.state.learning.set_facility_stage(String(f["id"]), n)


func _want(k: String) -> bool:
	return only == "" or only == k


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
	var repo := "user://capture_cave_" + only
	Game.repository = JsonFileRepository.new(repo)
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = repo + "_settings.cfg"
	Settings.reduce_motion = false
	Settings.master_volume = 0.0
	Settings.camera_mode = "iso"
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	rv.main = main
	await _wait(20)
	Game.new_profile(1, "두리", 2, {"pet": "pet_puppy"})
	Game.complete_tutorial()
	for t in Content.towns():
		Game.state.towns.set_seen(String(t["id"]), "arrived")
	for f in Content.core_facilities():
		Game.state.learning.set_facility_stage(String(f["id"]), 1)
	for t in ["snow_town", "desert_town", "cloud_town", "sea_town", "dino_town"]:
		_stage(t, 1)
	main.enter_town()
	main.world.refresh_all()
	await _wait(20)
	if _want("station"):
		await _look(TownWorld.TUNNELPORT_POS * 0.84, 45.0, 14.0)
		await rv._shot("u01_station", 6)
		await _look(TownWorld.TUNNELPORT_POS * 0.84, 10.0, 11.0)
		await rv._shot("u02_station_near", 6)
		main.world.tunnelport.interact()
		await _wait(14)
		await rv._shot("u03_panel", 6)
		main.close_all_modals()
		await _wait(6)
	for dir in [["ride", "town>cave_town"], ["up", "cave_town>town"]]:
		if not _want(dir[0]):
			continue
		main.regions.switch_to("tunnel_ride", dir[1], true)
		await _settle()
		var r = main.regions.current
		r.set_process(false)
		for tt in [1.4, 11.4, 12.4, 16.8]:
			while r.t < tt:
				r._tick(0.04)
			await _wait(2)
			await rv._shot("u1_%s_%04.1f" % [dir[0], tt], 3)
		r.finish()
		await _settle()
	if _want("town") or _want("fest") or _want("folk") or _want("ui"):
		main.regions.switch_to("cave_town", TownTravel.ARRIVE_GATE, true)
		await _settle()
		await _wait(20)
	if _want("town"):
		await rv._shot("u20_arrive_lv0", 6)
		_stage("cave_town", 1)
		main.regions.current.refresh_progress(false)
		await _look(Vector3(0, 0, -7.5), 45.0, 22.0)
		await rv._shot("u21_plaza_lv2", 6)
		await _look(Vector3(20.0, 0, 7.5), 45.0, 14.0)
		await rv._shot("u22_springs", 6)
		await _look(Vector3(3.5, 0, 23.0), 200.0, 15.0)
		await rv._shot("u23_lake", 6)
		await _look(Vector3(19.5, 0, -9.0), -45.0, 12.0)
		await rv._shot("u24_minerals_e", 6)
		await _look(Vector3(-20.0, 0, 4.0), 60.0, 13.0)
		await rv._shot("u25_minerals_w", 6)
		await _look(Vector3(-11.0, 0, -15.0), 135.0, 13.0)
		await rv._shot("u26_minerals_n", 6)
	if _want("fest"):
		var i := 0
		for f in TownTravel.town_facilities("cave_town"):
			Game.state.learning.set_facility_stage(String(f["id"]), 3)
		var ids := ["ud_crystal_bench", "ud_mushroom_lamp", "ud_root_arch", "ud_gem_path", "ud_glow_jar", "ud_mine_cart", "ud_spring_fountain", "ud_mole_slide"]
		for iid in ids:
			Game.state.towns.set_decor_slot("cave_town", i, {"item": iid, "rot": 0, "color": i % 4})
			i += 1
		main.regions.current.refresh_progress(false)
		for sp in main.regions.current.decor_spots:
			sp.refresh()
		await _wait(10)
		main.close_all_modals()
		await _wait(120)
		await _look(Vector3(0, 0, -9.0), 45.0, 26.0)
		await rv._shot("u30_festival", 6)
		await _look(Vector3(0, 0, -7.4), 0.0, 14.0)
		await rv._shot("u31_festival_near", 6)
		await _look(Vector3(11.0, 0, 6.0), 45.0, 13.0)
		await rv._shot("u32_halls_e", 6)
		await _look(Vector3(-11.0, 0, 5.0), 45.0, 14.0)
		await rv._shot("u33_halls_w", 6)
	if _want("folk"):
		var st := SnowStage.new(false, true, "cave")
		var holder := CanvasLayer.new()
		holder.layer = 50
		get_tree().root.add_child(holder)
		holder.add_child(st)
		st.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		st.spin_mode = "none"
		for row in 2:
			for k in 4:
				var kd: String = CaveFolk.KINDS[row * 4 + k]
				var m := CaveFolk.build(kd, Color(["#8d6e63", "#5c7fb8", "#ffb74d", "#e57373", "#7986cb", "#9575cd", "#4db6ac", "#f48fb1"][row * 4 + k]))
				m.position = Vector3(-2.7 + 1.8 * float(k), 0, 0.9 - 2.0 * float(row))
				st.pivot.add_child(m)
		st.set_view(Vector3(0, 0.9, 0), 6.4, 2.6)
		await _wait(10)
		await rv._shot("u40_folk", 6)
		for c in st.pivot.get_children():
			c.queue_free()
		for row in 2:
			for k in 4:
				var md: String = CloudDecorRules.CAVE_MODELS[row * 4 + k]
				var m2 := CaveDecorKit.build(md, CloudDecorRules.color_of((row * 4 + k) % 4, "cave_town"))
				m2.position = Vector3(-3.9 + 2.6 * float(k), 0, 1.0 - 2.8 * float(row))
				st.pivot.add_child(m2)
		st.set_view(Vector3(0, 1.0, 0), 8.6, 3.6)
		await _wait(10)
		await rv._shot("u41_decor", 6)
		for c in st.pivot.get_children():
			c.queue_free()
		for k in 8:
			var n := Node3D.new()
			CaveDiscovery.specimen(n, CaveDiscovery.MINERALS[k], Vector3.ZERO)
			var b := MeshKit.bake(n)
			b.position = Vector3(-3.6 + 2.4 * float(k % 4), 0, 1.0 - 2.4 * float(k / 4))
			st.pivot.add_child(b)
		st.set_view(Vector3(0, 0.6, 0), 7.4, 3.2)
		await _wait(10)
		await rv._shot("u42_minerals", 6)
		holder.queue_free()
		await _wait(4)
	if _want("ui"):
		Game.add_coins(500) if Game.has_method("add_coins") else null
		EventBus.open_town_play.emit("cave_town", "decor:0")
		await _wait(40)
		await rv._shot("u50_decor_panel", 6)
		main.close_all_modals()
		await _wait(6)
		EventBus.talk_to_resident.emit("cave_town", "cv_dudi")
		await _wait(30)
		await rv._shot("u51_talk", 6)
		main.close_all_modals()
		await _wait(6)
		EventBus.open_facility.emit("cv_math")
		await _wait(30)
		await rv._shot("u52_hall", 6)
		main.close_all_modals()
	main.queue_free()
	await _wait(3)
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.config_path))
	get_tree().quit()
