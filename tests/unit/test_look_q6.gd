extends "res://tests/test_case.gd"
## Q6(PLAN_Q): 흐림이 외곽선·색, 보스 안개 막대 대비, 바다 판.


func test_enemy_outline_and_colors() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var e := AdvEnemy.new().setup("t1", EncounterRules.NORMAL, Vector2.ZERO)
	tree.root.add_child(e)
	var outlines := e.find_children("Outline*", "", true, false)
	eq(outlines.size(), 3, "몸 세 덩이마다 외곽선")
	var om := (outlines[0] as MeshInstance3D).material_override as StandardMaterial3D
	eq(om.cull_mode, BaseMaterial3D.CULL_FRONT, "뒤집은 껍데기")
	eq(om.albedo_color, AdvEnemy.OUTLINE, "진한 보라 외곽선")
	ok(AdvEnemy.GREY.b > AdvEnemy.GREY.g, "보랏빛 회색(돌과 다르게)")
	e.apply_status(EncounterRules.FRIEND, false)
	eq(om.albedo_color, AdvEnemy.OUTLINE_FRIEND, "반짝이는 금빛 외곽선")
	e.apply_status(EncounterRules.PASSED, false)
	ok(om.albedo_color.a < 0.5, "지나간 흐림이는 외곽선도 흐리게")
	e.free()


func test_boss_gauge_contrast() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var h := BossHud.new()
	tree.root.add_child(h)
	h.set_gauge(2, 5)
	eq(h.total_cells(), 5)
	var marks := 0
	for c in h.cells:
		if (c as Node).get_node_or_null("Cleared") != null:
			marks += 1
	eq(marks, 2, "걷힌 칸 둘에 ✓")
	# 남은 칸 색과 걷힌 칸 색의 밝기 차이가 크다
	ok(absf(BossHud.FOG.get_luminance() - BossHud.CLEARED.get_luminance()) > 0.4, "안개·걷힘 대비")
	h.free()


func test_sea_plane() -> void:
	var s := MeshKit.sea_plane(Vector3(1, -3, 2), 100.0)
	eq(String(s.name), "Sea")
	eq(s.position, Vector3(1, -3, 2))
	eq(s.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "그림자 없음")
	s.free()


func test_synth_sfx() -> void:
	for n in Audio.SYNTH.keys():
		ok(Audio.has_stream(String(n)), "합성 효과음: " + String(n))
		var w := Audio._streams[n] as AudioStreamWAV
		ok(w != null and w.data.size() > 0, "소리 데이터: " + String(n))
	eq(Audio.STEP_PITCH.size(), 2, "걷기 소리 두 가지")
	Audio.play_step()
	Audio.play_step()
	Audio.play_sfx("place")
	Audio.play_sfx("place", 1.2)
	ok(true, "소리 장치 없이도 오류 없음")


func test_ox_matches_choice_cards() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var host := Control.new()
	host.size = Vector2(1280, 720)
	tree.root.add_child(host)
	var c := QuizCard.new()
	host.add_child(c)
	c.setup({"id": "t_ox", "type": "ox", "prompt": "물은 얼면 얼음이 된다.", "answer": "O"}, Color("#3B6FE0"))
	await tree.process_frame
	eq(c.choice_buttons.size(), 2, "O·X 두 단추")
	var old_hc := Settings.high_contrast
	if not old_hc:
		var sb := c.choice_buttons[0].get_theme_stylebox("normal") as StyleBoxFlat
		ok(sb.border_width_bottom >= 5, "O·X도 보기 카드처럼 아래 턱")
	c.choice_buttons[1].pressed.emit()
	eq(c.answer, "X", "X 고름")
	ok(bool(c.choice_buttons[1].get_meta("choice_selected")), "고른 단추 표시")
	ok(c.choice_buttons[1].text.begins_with("✓"), "고른 단추 글 앞 ✓")
	ok(not bool(c.choice_buttons[0].get_meta("choice_selected")), "다른 단추는 풀림")
	var sel := c.choice_buttons[1].get_theme_stylebox("normal") as StyleBoxFlat
	eq(sel.border_color, UiTheme.c("accent"), "고른 단추 노란 테두리")
	host.queue_free()


func test_empty_art_and_lock() -> void:
	var a := EmptyArt.new("island")
	eq(String(a.name), "EmptyArt")
	ok(a.custom_minimum_size.y > 0, "크기")
	a.free()
	var t := EmptyArt.lock_icon()
	ok(t != null and t.get_width() == 28, "자물쇠 그림 28px")
	ok(EmptyArt.lock_icon() == t, "한 번 만들어 둠")

	# Q7: 책 그림은 한 장으로 만들어 둔다(도감 화면 그리기 부담)
	var bk := EmptyArt.book_texture()
	ok(bk != null and bk.get_width() == 200 and bk.get_height() == 120, "책 그림 200×120")
	ok(EmptyArt.book_texture() == bk, "책 그림도 한 번 만들어 둠")
