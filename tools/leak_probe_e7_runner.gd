extends Node

var main


func _wait(f: int) -> void:
	for i in f:
		await get_tree().process_frame


func _cycle() -> void:
	for rid in ["forest", "seashore"]:
		main.regions.switch_to(rid, "from_town", true)
		await _wait(4)
		main.close_all_modals()
		main.regions.switch_to("town", rid, true)
		await _wait(4)
		main.close_all_modals()


func _report(label: String) -> void:
	await _wait(20)
	print("LEAK ", JSON.stringify({
		"label": label,
		"static_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.01),
		"objects": Performance.get_monitor(Performance.OBJECT_COUNT),
		"resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		"video_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.01),
	}))


func run() -> void:
	Game.repository = JsonFileRepository.new("user://leak_e7")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://leak_e7_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	get_tree().root.size = Vector2i(1280, 720)
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(10)
	Game.new_profile(1, "측정", 2, {})
	Game.complete_tutorial()
	main.enter_town()
	Game.add_item("tool_magnifier")
	TownLife.add_td_points(TownDevRules.LEVEL_POINTS[4] - TownLife.td_points())
	await _wait(10)
	main.close_all_modals()
	while Quests.has_story():
		Quests.take_story()
	main.close_all_modals()
	await _report("town_before")
	await _cycle()
	await _report("after_1")
	for i in 10:
		await _cycle()
	await _report("after_11")
	for i in 20:
		await _cycle()
	await _report("after_31")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Audio.shutdown()
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()
