extends Node
## gif_capture.gd가 띄우는 녹화 시나리오. 임시 저장소(user://gifcap)를 쓰고 끝나면 지운다.
## 버튼은 실제 버튼의 pressed 신호로 누르고, 화면에는 그림 커서를 그려 어디를 눌렀는지 보여 준다.

var out_dir := "user://gifs"
var main
var _rec := ""
var _frame := 0
var _cursor: Polygon2D
var _layer: CanvasLayer


func _wait(f: int = 1) -> void:
	for i in f:
		await get_tree().process_frame


func _on_post_draw() -> void:
	if _rec == "":
		return
	var img := get_tree().root.get_texture().get_image()
	img.save_png("%s/%s/%04d.png" % [out_dir, _rec, _frame])
	_frame += 1
	if _frame > 900:  # 안전장치: 시나리오가 멈추면 무한 녹화를 막는다.
		push_error("녹화가 너무 길어 중단: " + _rec)
		get_tree().quit(3)


func _start(name: String) -> void:
	DirAccess.make_dir_recursive_absolute("%s/%s" % [out_dir, name])
	_rec = name
	_frame = 0


func _stop() -> void:
	print("recorded ", _rec, " frames=", _frame)
	_rec = ""


func _make_cursor() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 128
	get_tree().root.add_child(_layer)
	_cursor = Polygon2D.new()
	var pts := PackedVector2Array([Vector2(0, 0), Vector2(0, 26), Vector2(7, 20), Vector2(12, 31), Vector2(17, 29), Vector2(12, 18), Vector2(21, 18)])
	_cursor.polygon = pts
	_cursor.color = Color.WHITE
	var outline := Line2D.new()
	outline.points = pts + PackedVector2Array([pts[0]])
	outline.width = 2.0
	outline.default_color = Color("#1b1b2a")
	_cursor.add_child(outline)
	_cursor.scale = Vector2(1.2, 1.2)
	_cursor.position = Vector2(900, 560)
	_layer.add_child(_cursor)


func _move_cursor(to: Vector2, frames: int = 8) -> void:
	var from := _cursor.position
	for i in frames:
		var t := float(i + 1) / float(frames)
		t = t * t * (3.0 - 2.0 * t)
		_cursor.position = from.lerp(to, t)
		await _wait()


func _click(b: Control) -> void:
	if b == null:
		push_warning("버튼 없음")
		return
	var r := b.get_global_rect()
	await _move_cursor(r.get_center() + Vector2(8, 6))
	_cursor.scale = Vector2(1.0, 1.0)
	await _wait(2)
	_cursor.scale = Vector2(1.2, 1.2)
	if b is BaseButton:
		(b as BaseButton).pressed.emit()
	await _wait(2)


func _find_button(node: Node, text: String) -> Button:
	if node is Button and node.is_visible_in_tree() and (node as Button).text.begins_with(text):
		return node
	for ch in node.get_children():
		var f := _find_button(ch, text)
		if f:
			return f
	return null


func run() -> void:
	RenderingServer.frame_post_draw.connect(_on_post_draw)
	Game.repository = JsonFileRepository.new("user://gifcap")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://gifcap_settings.cfg"
	Settings.master_volume = 0.0
	Settings.reduce_motion = false
	get_tree().root.size = Vector2i(1280, 720)
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	_make_cursor()
	await _wait(20)

	# 1) 시작: 타이틀 → 캐릭터 만들기 → 마을 도착
	_start("01_start")
	await _wait(10)
	await _click(_find_button(main, "시작하기"))
	await _wait(8)
	await _click(_find_button(main, "새로 시작"))
	await _wait(6)
	var cs = main.current_screen
	if cs and "_name_edit" in cs:
		for t in ["ㅎ", "하", "하느", "하늘"]:
			cs._name_edit.text = t
			cs._name_edit.text_changed.emit(t)
			await _wait(3)
		await _wait(6)
		await _click(_find_button(main, "다음"))
		await _wait(8)
		await _click(_find_button(main, "3~4학년"))
		await _wait(6)
		await _click(_find_button(main, "다음"))
		await _wait(10)
		cs = main.current_screen
		cs.avatar["outfit"] = String(AvatarBuilder.OUTFITS[2])
		cs.rebuild()
		await _wait(10)
		await _click(_find_button(main, "마을로 출발"))
	else:
		main._on_slot_chosen(1, false)
	await _wait(30)
	_stop()

	# 진행된 마을로 만든다(별·장식·모자)
	Game.complete_tutorial()
	main.close_all_modals()
	Progression.grant_coins(3000)
	for f in Content.facilities():
		var fid := String(f["id"])
		if fid == "math":
			continue
		for t in Content.topics_for(fid, 2):
			var p := Game.topic_progress(String(t["id"]))
			p["stars"] = 3
		Progression.refresh_facility(fid)
	var i := 0
	for d in ["decor_fountain", "decor_bench", "decor_lamp", "decor_flowerbed", "decor_balloon", "decor_snowman"]:
		if Content.item(d).is_empty():
			continue
		Game.add_item(d)
		Game.place_decor(i, d)
		i += 1
	Game.add_item("hat_wizard")
	Game.add_item("pet_puppy")
	Game.set_avatar_value("hat", "hat_wizard")
	Game.set_avatar_value("pet", "pet_puppy")
	main.world.refresh_all()
	main.world.player.rebuild_avatar()
	main.world.player.global_position = TownWorld.SPAWN
	await _wait(20)

	# 2) 마을 탐험: 키보드 이동, 카메라 회전
	_start("02_town")
	await _wait(6)
	for step in [["move_up", 18], ["move_right", 14], ["move_up", 12]]:
		Input.action_press(step[0])
		await _wait(step[1])
		Input.action_release(step[0])
	await _wait(4)
	Input.action_press("cam_right")
	await _wait(1)
	Input.action_release("cam_right")
	await _wait(14)
	Input.action_press("move_left")
	await _wait(14)
	Input.action_release("move_left")
	Input.action_press("cam_left")
	await _wait(1)
	Input.action_release("cam_left")
	await _wait(16)
	_stop()

	# 3) 공부하기: 시설 → 주제 → 문제 풀기(맞힘, 틀림)
	main.world.player.global_position = TownWorld.SPAWN
	await _wait(4)
	_start("03_study")
	EventBus.open_facility.emit("science")
	await _wait(18)
	var go := _find_button(main.top_modal(), "공부하기")
	await _move_cursor(go.get_global_rect().get_center() + Vector2(8, 6))
	await _wait(2)
	_cursor.scale = Vector2(1.2, 1.2)
	go.pressed.emit()
	# 녹화용: 객관식·OX 문항이 먼저 오도록 순서만 바꾼다(같은 프레임 안에서, 화면 튐 없음).
	var qp = main.top_modal()
	if qp is QuizPanel and Learning.has_session():
		var qs: Array = Learning.session["questions"]
		var easy := qs.filter(func(x): return String(x.get("type")) in ["choice", "ox"])
		var rest := qs.filter(func(x): return String(x.get("type")) not in ["choice", "ox"])
		Learning.session["questions"] = easy + rest
		qp.rebuild()
	await _wait(12)
	for round_i in 2:
		if not (qp is QuizPanel):
			break
		var q: Dictionary = qp._q
		var pick := -1
		if String(q.get("type")) not in ["choice", "ox"]:
			break
		for k in qp._choice_buttons.size():
			var good := AnswerChecker.check(q, k) if String(q.get("type")) == "choice" else AnswerChecker.check(q, ["O", "X"][k])
			if (round_i == 0 and good) or (round_i == 1 and not good):
				pick = k
				break
		if pick < 0 or String(q.get("type")) not in ["choice", "ox"]:
			break
		await _wait(10)
		await _click(qp._choice_buttons[pick])
		await _wait(6)
		await _click(qp._submit_btn)
		await _wait(34)
		if round_i == 0:
			await _click(_find_button(qp, "다음 문제"))
			await _wait(10)
	_stop()
	# 퀴즈를 닫으면 시설 화면이 다시 열릴 수 있어, 남은 창이 없을 때까지 닫는다.
	for _i in 4:
		main.close_all_modals()
		await _wait(8)
		if main.top_modal() == null:
			break

	# 4) 시설 복구: 수학 아카데미에 불이 켜지는 모습
	var site: Node3D = main.world.sites["math"]
	# 카메라(yaw 45°)가 바라보는 쪽 앞에 아바타를 세우고, 카메라는 건물에 맞춘다.
	main.world.player.global_position = site.global_position + Vector3(4.5, 0, 4.5)
	var focus := Node3D.new()
	main.world.add_child(focus)
	focus.global_position = site.global_position + Vector3(1.5, 1.5, 1.5)
	var old_target = main.world.rig.target
	main.world.rig.target = focus
	main.world.rig.zoom = 15.0
	await _wait(20)
	_start("04_restore")
	await _wait(10)
	var stage_need := [2, 6, 10]
	var topics := Content.topics_for("math", 2)
	var given := 0
	for st in 3:
		while given < stage_need[st] and given < topics.size() * 3:
			var p := Game.topic_progress(String(topics[given / 3]["id"]))
			p["stars"] = int(p.get("stars", 0)) + 1
			given += 1
		Progression.refresh_facility("math")
		await _wait(26)
	await _wait(12)
	_stop()
	main.world.rig.target = old_target
	focus.queue_free()

	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://gifcap_settings.cfg"))
	Audio.shutdown()
	await get_tree().create_timer(0.3).timeout
	get_tree().quit(0)
