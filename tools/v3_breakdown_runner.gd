extends Node
## tools/v3_breakdown.gd가 부른다. 임시 저장소(user://v3bd)를 쓴다.

var main


func _wait(f: int) -> void:
	for i in f:
		await get_tree().process_frame


func _dc() -> int:
	await _wait(4)
	var best := 0
	for i in 4:
		await RenderingServer.frame_post_draw
		best = maxi(best, int(get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)))
	return best


func _group(n: Node) -> String:
	var nm := String(n.name)
	if n is FacilitySite: return "facility"
	if n is TownNpc: return "npc"
	if n is DecorPlot: return "decor_plot"
	if n is PlayerController: return "player"
	if n is RegionGate: return "gate"
	if nm.begins_with("TownProps_"): return "town_props"
	if n is MultiMeshInstance3D: return "nature_mm"
	if n is Label3D: return "label_misc"
	return n.get_class() + ":" + nm.left(18)


func run() -> void:
	Game.repository = JsonFileRepository.new("user://v3bd")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://v3bd_settings.cfg"
	Settings.master_volume = 0.0
	get_tree().root.size = Vector2i(1280, 720)
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(20)
	Game.new_profile(1, "측정", 2, {})
	main.enter_town()
	var zoom := 30.0
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--zoom="):
			zoom = float(String(a).substr(7))
	Progression.grant_coins(5000)
	for f in Content.town_facilities():
		for t in Content.topics_for(String(f["id"]), 1) + Content.topics_for(String(f["id"]), 2) + Content.topics_for(String(f["id"]), 3):
			Game.topic_progress(String(t["id"]))["stars"] = 3
		Progression.refresh_facility(String(f["id"]))
	var i := 0
	for it in Content.items():
		if String(it.get("kind", "")) == "decor" and i < 8:
			Game.add_item(String(it["id"]))
			Game.place_decor(i, String(it["id"]))
			i += 1
	TownLife.add_td_points(TownDevRules.LEVEL_POINTS[9] - TownLife.td_points())
	TownLife.check_upgrades()
	for b in ["b_garden", "b_newspaper", "b_festival"]:
		Quests.apply_action({"type": "unlock_building", "id": b})
	for iid in ["hat_wizard", "acc_backpack", "shoes_star", "pet_robot"]:
		Game.add_item(iid)
	Game.set_avatar_value("hat", "hat_wizard" if not Content.item("hat_wizard").is_empty() else "hat_cap")
	Game.set_avatar_value("accessory", "acc_backpack")
	Game.set_avatar_value("shoes", "shoes_star")
	Game.set_avatar_value("pet", "pet_robot")
	Game.state.pets.set_growth("pet_robot", {"pts": 90, "stage": 2, "affinity": 0, "places": {}})
	main.world.refresh_all()
	await _wait(5)
	main.close_all_modals()
	await _wait(5)
	main.close_all_modals()
	main.world.player.global_position = Vector3(0, 0, 4)
	main.world.rig.zoom = zoom
	main.world.rig.zoom_by(0.0)
	main.hud.visible = false
	var total := await _dc()
	var w: Node3D = main.world
	var groups := {}
	for ch in w.get_children():
		var g := _group(ch)
		if not groups.has(g):
			groups[g] = []
		groups[g].append(ch)
	var res := {}
	for g in groups.keys():
		var was := []
		for n in groups[g]:
			if n is Node3D:
				was.append(n.visible)
				n.visible = false
		var d := await _dc()
		res[g] = total - d
		var k := 0
		for n in groups[g]:
			if n is Node3D:
				n.visible = was[k]
				k += 1
	# 라벨만 따로(마을 전체 Label3D 숨김)
	var labels := w.find_children("*", "Label3D", true, false)
	var lv := []
	for l in labels:
		lv.append(l.visible)
		l.visible = false
	var dl := await _dc()
	for k in labels.size():
		labels[k].visible = lv[k]
	# 점광원(시설 6 + 등불 1)을 끄면: Compatibility 렌더러는 빛 하나가 닿는 물체마다 한 번 더 그린다
	var lights := w.find_children("*", "OmniLight3D", true, false)
	for l in lights:
		l.visible = false
	var dlight := await _dc()
	for l in lights:
		l.visible = true
	print("BD lights_off saves %d (omni %d)" % [total - dlight, lights.size()])
	# NPC 하나의 그리는 조각
	var npc: Node = null
	for ch in w.get_children():
		if ch is TownNpc and (ch as Node3D).visible:
			npc = ch
			break
	if npc:
		for g in npc.find_children("*", "GeometryInstance3D", true, false):
			var surf := -1
			if g is MeshInstance3D and (g as MeshInstance3D).mesh:
				surf = (g as MeshInstance3D).mesh.get_surface_count()
			print("BD npc part %s %s surf=%d vis=%s" % [g.get_class(), g.name, surf, (g as Node3D).is_visible_in_tree()])
	var keys := res.keys()
	keys.sort_custom(func(a, b): return res[a] > res[b])
	print("BD zoom=%s total3d=%d labels_all=%d (count %d)" % [zoom, total, total - dl, labels.size()])
	for g in keys:
		print("BD  %-32s %4d  (n=%d)" % [g, res[g], groups[g].size()])
	get_tree().quit()
