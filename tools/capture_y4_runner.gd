extends Node
## tools/capture_y4.gd가 부른다(Y4 대화창·퀴즈). 아래 띠 대화(선생님·안내·이야기), 알림과 함께,
## 퀴즈 문제(보기 4개·고름), 결과 별, 큰 글자·고대비를 찍는다. 임시 저장소(user://capture_y4)를 쓰고 끝나면 지운다.

var main
var out_dir := "/tmp/y4shots"


func _wait(f: int = 6) -> void:
	for i in f:
		await get_tree().process_frame


func _idle() -> void:
	for i in 300:
		if not main.regions.busy:
			return
		await get_tree().process_frame


func _shot(name: String, settle: int = 30) -> void:
	await _wait(settle)
	for i in 3:
		await RenderingServer.frame_post_draw
	get_tree().root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("saved ", name)


func _restyle() -> void:
	EventBus.settings_changed.emit()
	await _wait(10)


func _clear() -> void:
	main.close_all_modals()
	await _wait(6)


func _dialogue(npc: String) -> DialoguePanel:
	await _clear()
	var d := DialoguePanel.new()
	d.npc_id = npc
	main.open_modal(d)
	return d


func _quiz() -> QuizPanel:
	await _clear()
	var qp := QuizPanel.new()
	qp.facility_id = "math"
	qp.topic_id = "m1_addsub"
	main.open_modal(qp)
	await _wait(6)
	return qp


const Q4 := {"id": "cap_y4", "type": "choice", "prompt": "사과 3개와 사과 4개를 더하면 모두 몇 개일까요?", "choices": ["6개", "7개", "8개", "9개"], "answer": 1, "hints": ["하나씩 세어 봐요."], "difficulty": 1}


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if not String(a).begins_with("--"):
			out_dir = String(a)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_y4")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_y4_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	Settings.camera_mode = "iso"
	Settings.high_contrast = false
	Settings.font_scale_index = 1
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(20)
	Game.new_profile(1, "하늘", 3, {"hair_style": "ponytail", "hair": "#6d4c41", "outfit": "#4caf50", "pet": "pet_puppy"})
	Game.complete_tutorial()
	main.enter_town()
	await _wait(20)
	await _clear()
	await _idle()
	await _dialogue("npc_math")
	await _shot("y4_01_dialogue_teacher")
	var bond := ""
	for n in Content.npcs():
		if TownLife.has_bond(String(n["id"])):
			bond = String(n["id"])
			break
	if bond != "":
		await _dialogue(bond)
		await _shot("y4_02_dialogue_bond")
	var m := await _dialogue("npc_mimi")
	m._tutorial = true
	m._page = 2
	m.rebuild()
	await _shot("y4_03_dialogue_tutorial")
	EventBus.toast.emit("업적: 친구와 처음 이야기했어요", "achievement")
	await _shot("y4_04_dialogue_with_toast", 12)
	# 글이 나오는 중(움직임 줄이기 끔)
	Settings.reduce_motion = false
	var t := await _dialogue("npc_math")
	await _wait(12)
	t.finish_typing.call_deferred()   # 다음 장면을 위해
	Settings.reduce_motion = true
	await _clear()
	var qp := await _quiz()
	if qp._card:
		# 보기 4개 문제로 바꿔 끼운다(찍기용, 세션 기록은 건드리지 않음)
		var c := QuizCard.new()
		c.setup(Q4, qp._color)
		var old: Control = qp._card
		var parent := old.get_parent()
		var at := old.get_index()
		parent.remove_child(old)
		old.queue_free()
		parent.add_child(c)
		parent.move_child(c, at)
		qp._card = c
	await _shot("y4_05_quiz_question")
	if qp._card:
		qp._card.pick_choice(1)
	await _shot("y4_06_quiz_picked", 12)
	qp._summary = {"total": 6, "correct": 5, "stars": 2, "bonus_exp": 30, "bonus_coins": 12, "perfect": false, "new_star": true, "new_codex": false, "level": 2}
	qp._phase = "result"
	qp.rebuild()
	await _shot("y4_07_quiz_result")
	await _clear()
	Settings.font_scale_index = 2
	Game.set_band(1)
	await _restyle()
	await _dialogue("npc_math")
	await _shot("y4_08_dialogue_band1_big_font")
	Settings.font_scale_index = 1
	Settings.high_contrast = true
	await _restyle()
	await _dialogue("npc_math")
	await _shot("y4_09_dialogue_high_contrast")
	var qp2 := await _quiz()
	if qp2._card:
		qp2._card.pick_choice(0)
	await _shot("y4_10_quiz_high_contrast", 12)
	await _clear()
	Settings.high_contrast = false
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.config_path))
	get_tree().quit(0)
