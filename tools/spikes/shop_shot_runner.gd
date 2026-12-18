extends Node

var main


func _wait(f: int) -> void:
	for i in f:
		await get_tree().process_frame


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", path, " canvas_dc=", get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_CANVAS, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))


func run() -> void:
	Game.repository = JsonFileRepository.new("user://shopshot")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://shopshot_settings.cfg"
	Settings.master_volume = 0.0
	Settings.reduce_motion = true
	get_tree().root.size = Vector2i(1280, 720)
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(10)
	Game.new_profile(1, "확인", 2, {})
	main.enter_town()
	Progression.grant_coins(5000)
	await _wait(20)
	main.open_menu("shop")
	await _wait(90)
	await _shot("/tmp/shop_hat.png")
	var shop: ShopPanel = main.top_modal()
	shop._set_kind("decor")
	await _wait(120)
	await _shot("/tmp/shop_decor.png")
	var sc: ScrollContainer = shop.find_children("*", "ScrollContainer", true, false)[0]
	sc.scroll_vertical = 140
	EventBus.toast.emit("알림이 글씨 위에 보이는지 확인", "info")
	await _wait(20)
	await _shot("/tmp/shop_decor_scrolled.png")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Audio.shutdown()
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()
