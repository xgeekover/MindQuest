extends "res://tests/test_case.gd"
## Q4(PLAN_Q): 큰 글자(문제·월드 이름표·섬 HUD), 고대비 모양 구분, 이름표 알약 바탕과 비켜 서기.

var tree: SceneTree
var _font := 1
var _hc := false


func before_all() -> void:
	tree = Engine.get_main_loop()
	_font = Settings.font_scale_index
	_hc = Settings.high_contrast


func after_all() -> void:
	Settings.font_scale_index = _font
	Settings.high_contrast = _hc
	UiTheme.build()
	UiTheme.set_keyboard_focus(false)


func _frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


func test_prompt_grows_at_largest_step() -> void:
	ok(float(QuizCard.PROMPT_SIZES[2]) >= 1.4 * float(QuizCard.PROMPT_SIZES[1]), "아주 크게 문제 글자 ≥ 1.4배")
	Settings.font_scale_index = 2
	var c := QuizCard.new()
	c.setup({"id": "a", "type": "ox", "prompt": "물은 젖어요.", "answer": "O"}, Color("#3B6FE0"))
	tree.root.add_child(c)
	await _frames(1)
	var l := c.find_child("QuestionText", true, false) as Label
	eq(l.get_theme_font_size("font_size"), QuizCard.PROMPT_SIZES[2], "문제 글자 크기")
	c.queue_free()
	Settings.font_scale_index = 1


func test_world_labels_follow_setting() -> void:
	Settings.font_scale_index = 1
	var holder := Node3D.new()
	tree.root.add_child(holder)
	var tag := MeshKit.name_tag("미미", 40)
	holder.add_child(tag)
	eq(tag.font_size, 40)
	var pill := tag.get_node_or_null("Pill") as Sprite3D
	ok(pill != null and pill.visible, "알약 바탕")
	var w1 := pill.scale.x
	Settings.font_scale_index = 2
	MeshKit.rescale_labels(tree)
	eq(tag.font_size, 52, "아주 크게 = 1.3배")
	ok(pill.scale.x > w1, "바탕도 함께 커짐")
	Settings.font_scale_index = 1
	MeshKit.rescale_labels(tree)
	eq(tag.font_size, 40)
	holder.queue_free()
	await _frames(1)


func test_high_contrast_shapes_differ() -> void:
	Settings.high_contrast = true
	UiTheme.build()
	UiTheme.set_keyboard_focus(true)
	var ring := UiTheme.focus_ring(UiTheme.palette())
	ok(ring.expand_margin_left >= 10.0 and ring.border_width_left >= 6, "고대비 포커스: 틈을 둔 굵은 바깥 고리")
	ok(not ring.draw_center, "고리는 속이 비어 있음")
	var c := QuizCard.new()
	c.setup({"id": "b", "type": "choice", "prompt": "?", "choices": ["가", "나", "다"], "answer": 0}, Color("#3B6FE0"))
	tree.root.add_child(c)
	await _frames(1)
	c.pick_choice(1)
	ok(c.choice_buttons[1].text.begins_with("✓ "), "고른 보기: ✓ 글자")
	var sel := c.choice_buttons[1].get_theme_stylebox("normal") as StyleBoxFlat
	ok(sel.border_width_left >= 5 and sel.expand_margin_left < 1.0, "고른 보기: 안쪽 굵은 테두리(바깥 고리와 다른 자리)")
	c.queue_free()
	var a := AnswerCompare.make({"id": "c", "type": "choice", "choices": ["가", "나"], "answer": 0}, 1, false, "가")
	tree.root.add_child(a)
	await _frames(1)
	var texts := []
	for l in a.find_children("*", "Label", true, false):
		texts.append((l as Label).text)
	var j := " ".join(PackedStringArray(texts))
	ok(j.contains("✓") and j.contains("✗"), "정답 ✓, 내 오답 ✗ 표시")
	a.queue_free()
	Settings.high_contrast = false
	UiTheme.build()
	UiTheme.set_keyboard_focus(false)
	await _frames(1)


func test_overlapping_tags_spread() -> void:
	var w := TownWorld.new()
	tree.root.add_child(w)
	await _frames(2)
	var cam := tree.root.get_viewport().get_camera_3d()
	if cam == null:
		cam = Camera3D.new()
		w.add_child(cam)
		cam.make_current()
	cam.global_position = Vector3(0, 6, 14)
	cam.look_at(Vector3(0, 2, 0))
	var a := MeshKit.name_tag("하나", 40)
	var b := MeshKit.name_tag("둘둘", 40)
	w.add_child(a)
	w.add_child(b)
	a.global_position = Vector3(0, 2, 0)
	b.global_position = Vector3(0.05, 2, 0)
	await _frames(1)
	w.spread_labels()
	ok(not TownWorld.label_rect(cam, a).intersects(TownWorld.label_rect(cam, b)), "겹친 이름표는 비켜 섬")
	ok(absf(a.position.y - b.position.y) > 0.1, "한쪽이 위로 올라감")
	w.queue_free()
	await _frames(1)
