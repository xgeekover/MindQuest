extends Node
## FHD 캡처: 마을(멀리·가까이), 가방 미리보기, 모험 스테이지, 보스 방, 아바타 확대.
## 임시 저장소(user://capture_hd)에 프로필을 만들고 끝나면 지운다.

var out_dir := "user://screens_hd"
var main
var n := 0


func _wait(f: int = 6) -> void:
	for i in f:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _wait(8)
	await RenderingServer.frame_post_draw
	var img := get_tree().root.get_texture().get_image()
	n += 1
	var path := "%s/%02d_%s.png" % [out_dir, n, name]
	img.save_png(path)
	print("saved ", path, " ", img.get_size())


func _clear() -> void:
	main.close_all_modals()
	await _wait(4)
	while Quests.has_story():
		Quests.take_story()
	main.close_all_modals()
	await _wait(4)


func _idle() -> void:
	for i in 300:
		if not main.regions.busy:
			return
		await _wait()


func _go(region: String, gate: String = "") -> void:
	await _idle()
	main.close_all_modals()
	await _wait()
	main.regions.switch_to(region, gate, true)
	await _wait(2)
	await _idle()
	await _wait(20)


func run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_hd")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_hd_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	get_tree().root.size = Vector2i(1920, 1080)
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(20)
	Game.new_profile(1, "하늘", 2, {})
	Game.complete_tutorial()
	main.enter_town()
	await _wait(10)
	await _clear()
	for iid in ["hat_flower", "acc_glasses", "shoes_sneaker_red", "pet_puppy"]:
		Game.add_item(iid)
	Game.set_avatar_value("hat", "hat_flower")
	Game.set_avatar_value("accessory", "acc_glasses")
	Game.set_avatar_value("shoes", "shoes_sneaker_red")
	Game.set_avatar_value("pet", "pet_puppy")
	await _wait(10)
	await _shot("town_default")
	main.world.rig.zoom = 7.0
	main.world.player.global_position = Vector3(2, 0, 6)
	await _wait(30)
	await _shot("town_avatar_close")
	main.world.rig.zoom = 15.0
	await _wait(10)
	main.open_menu("bag")
	await _wait(20)
	await _shot("bag_preview")
	await _clear()
	for w in ["w1", "w2", "w3"]:
		Game.state.adventure.open_world(w)
	await _go(AdventureMapRegion.ID)
	await _shot("adventure_map")
	await _go("w1_s1", "from_map")
	await _shot("adventure_stage_w1")
	await _go(AdventureMapRegion.ID)
	await _go("w3_s1", "from_map")
	await _shot("adventure_stage_w3")
	await _go(AdventureMapRegion.ID)
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	print("CAPTURE_HD DONE")
	get_tree().quit()
