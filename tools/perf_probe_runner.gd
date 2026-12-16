extends Node

var main


func _wait(f: int) -> void:
	for i in f:
		await get_tree().process_frame


func _sample(label: String) -> Dictionary:
	await _wait(30)
	var t0 := Time.get_ticks_usec()
	await _wait(60)
	var ms := (Time.get_ticks_usec() - t0) / 60000.0
	var d := {
		"label": label,
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"draw_calls_3d_visible": get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"draw_calls_shadow": get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"draw_calls_canvas": get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_CANVAS, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"objects": Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"static_mem_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1),
		"video_mem_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
		"frame_ms_sw": snappedf(ms, 0.1),
	}
	print("PERF ", JSON.stringify(d))
	return d


func run() -> void:
	Game.repository = JsonFileRepository.new("user://perf")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://perf_settings.cfg"
	Settings.master_volume = 0.0
	get_tree().root.size = Vector2i(1280, 720)
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _sample("title")
	Game.new_profile(1, "측정", 2, {})
	main.enter_town()
	await _sample("town_start")
	Progression.grant_coins(5000)
	for f in Content.facilities():
		for t in Content.topics_for(String(f["id"]), 1) + Content.topics_for(String(f["id"]), 2) + Content.topics_for(String(f["id"]), 3):
			Game.topic_progress(String(t["id"]))["stars"] = 3
		Progression.refresh_facility(String(f["id"]))
	var i := 0
	for it in Content.items():
		if String(it.get("kind", "")) == "decor" and i < 8:
			Game.add_item(String(it["id"]))
			Game.place_decor(i, String(it["id"]))
			i += 1
	main.world.refresh_all()
	await _sample("town_full")
	main.open_menu("shop")
	await _sample("town_full+shop")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://perf_settings.cfg"))
	Audio.shutdown()
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()
