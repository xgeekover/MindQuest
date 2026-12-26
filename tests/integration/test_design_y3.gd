extends "res://tests/test_case.gd"
## Y3 설정 화면(PLAN_Y): 왼쪽 탭 6개(소리·화면·조작·탐험·짓기·학습), 탭마다 묶음 제목,
## 스위치 이름 + 아래 설명, 키 표는 조작 탭, 저장·처음 화면은 탭 밖 아래 줄.
## 글자 크기 3단계·1~2학년 큰 버튼·고대비에서 창이 화면을 넘지 않는다.

var tree: SceneTree
var _old_hc := false
var _old_rm := false
var _old_font := 1
var _old_tab := "sound"
var _old_cfg := ""
var _old_repo


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_hc = Settings.high_contrast
	_old_rm = Settings.reduce_motion
	_old_font = Settings.font_scale_index
	_old_tab = SettingsPanel.last_tab
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_design_y3_settings.cfg"
	Settings.high_contrast = false
	Settings.reduce_motion = true
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_design_y3")
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)


func after_all() -> void:
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.config_path))
	Settings.config_path = _old_cfg
	Settings.high_contrast = _old_hc
	Settings.reduce_motion = _old_rm
	Settings.font_scale_index = _old_font
	SettingsPanel.last_tab = _old_tab
	UiTheme.build()


func _frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


func _open(in_game := false) -> SettingsPanel:
	var holder := Control.new()
	holder.size = Vector2(1280, 720)
	holder.theme = UiTheme.build()
	tree.root.add_child(holder)
	var sp := SettingsPanel.new()
	sp.in_game = in_game
	holder.add_child(sp)
	await _frames(2)
	return sp


func _close(sp: SettingsPanel) -> void:
	sp.get_parent().queue_free()
	await _frames(1)


func _tab_buttons(sp: SettingsPanel) -> Array:
	var out: Array = []
	for t in SettingsPanel.TABS:
		out.append(sp.find_child("Tab_" + String(t[0]), true, false))
	return out


func _texts(root: Node, cls: String) -> Array:
	var out: Array = []
	for n in root.find_children("*", cls, true, false):
		if (n as Control).is_visible_in_tree():
			out.append(String(n.get("text")))
	return out


func test_01_tabs_and_switching() -> void:
	SettingsPanel.last_tab = "sound"
	var sp := await _open()
	var tbs := _tab_buttons(sp)
	eq(tbs.size(), 6, "탭 6개")
	var names: Array = []
	for b in tbs:
		ok(b != null and (b as Button).icon != null, "탭 그림")
		names.append((b as Button).text)
	eq(names, ["소리", "화면", "조작", "탐험", "짓기", "학습"], "탭 이름")
	eq(sp.current_tab(), "sound", "처음은 소리 탭")
	ok(sp.find_children("*", "HSlider", true, false).size() == 3, "소리 탭: 슬라이더 3개")
	var expect := {
		"screen": ["고대비 화면", "움직임 줄이기", "전체 화면", "새 버전 알려 주기"],
		"control": ["마우스로 바로 둘러보기"],
		"explore": ["길 안내 화살표", "빛 조각 줍기", "문제 힌트", "보스 방패"],
		"build": ["멀리 짓기"],
		"learn": ["시간 제한 없애기", "쉬는 시간 알려 주기"],
	}
	for id in expect:
		(_tab_buttons(sp)[["sound", "screen", "control", "explore", "build", "learn"].find(id)] as Button).pressed.emit()
		await _frames(2)
		eq(sp.current_tab(), id, "탭 누르면 바뀜: " + id)
		var pressed := 0
		for b in _tab_buttons(sp):
			if (b as Button).button_pressed:
				pressed += 1
				eq(String((b as Button).name), "Tab_" + id, "고른 탭만 눌린 모양")
		eq(pressed, 1, "눌린 탭 하나: " + id)
		var cbs := _texts(sp, "CheckBox")
		eq(cbs, expect[id], "탭 %s의 스위치" % id)
		ok(sp.find_child("Section", true, false) != null, "묶음 제목: " + id)
	ok(sp.find_child("KeyGrid", true, false) == null, "학습 탭에는 키 표 없음")
	await _frames(1)
	var fo := sp.get_viewport().gui_get_focus_owner()
	ok(fo != null and String(fo.name) == "Tab_learn", "키보드 초점은 고른 탭(%s)" % [fo.name if fo else "없음"])
	sp.set_tab("없는탭")
	eq(sp.current_tab(), "learn", "모르는 탭 이름은 무시")
	await _close(sp)
	# 다시 열면 마지막 탭
	var sp2 := await _open()
	eq(sp2.current_tab(), "learn", "다시 열면 마지막으로 본 탭")
	await _close(sp2)


func test_02_toggle_desc_and_save() -> void:
	SettingsPanel.last_tab = "explore"
	var sp := await _open()
	var cb := sp.find_child("Toggle_guide_arrow", true, false) as CheckBox
	ok(cb != null, "길 안내 스위치")
	var desc_found := false
	for l in cb.get_parent().find_children("*", "Label", true, false):
		if (l as Label).text.begins_with("탐험 섬에서"):
			desc_found = true
	ok(desc_found, "스위치 아래 설명 글")
	var before := Settings.guide_arrow
	cb.button_pressed = not before
	await _frames(1)
	eq(Settings.guide_arrow, not before, "스위치를 누르면 설정이 바뀜")
	var cfg := ConfigFile.new()
	eq(cfg.load(Settings.config_path), OK, "설정 파일 저장됨")
	Settings.guide_arrow = before
	Settings.save_settings()
	await _close(sp)


func test_03_keys_in_control_tab() -> void:
	SettingsPanel.last_tab = "sound"
	var sp := await _open()
	ok(sp.find_child("KeyGrid", true, false) == null, "소리 탭에는 키 표 없음")
	sp.start_key_wait("key_place")
	await _frames(2)
	eq(sp.current_tab(), "control", "키 기다리기는 조작 탭으로")
	ok(sp.find_child("KeyGrid", true, false) != null, "조작 탭에 키 표")
	ok(_texts(sp, "Button").has("누를 키를 기다려요…"), "기다림 버튼 보임")
	sp.set_tab("sound")
	eq(sp.waiting_action, "", "다른 탭으로 가면 기다리기 그만")
	await _close(sp)


func test_04_fits_all_sizes() -> void:
	Game.new_profile(1, "하늘", 1, {"hair_style": "short", "hair": "#6d4c41", "outfit": "#4caf50", "pet": "pet_puppy"})
	ok(UiTheme.min_button_height() == 64, "1~2학년은 큰 버튼(64)")
	for hc in [false, true]:
		Settings.high_contrast = hc
		for fi in [0, 1, 2]:
			Settings.font_scale_index = fi
			UiTheme.build()
			for t in SettingsPanel.TABS:
				SettingsPanel.last_tab = String(t[0])
				var sp := await _open(true)
				await _frames(1)
				var where := "%s 글자%d 고대비%s" % [String(t[0]), fi, str(hc)]
				var fr := sp.frame.get_global_rect()
				ok(fr.position.x >= 0 and fr.position.y >= 0 and fr.end.x <= 1280 and fr.end.y <= 720, "창이 화면 안: %s %s" % [where, fr])
				# 탭 6개가 스크롤 없이 다 보인다
				var tabs := sp.find_child("Tabs", true, false) as Control
				var sc := tabs.get_parent() as ScrollContainer
				ok(tabs.size.y <= sc.size.y + 1.0, "탭이 다 보임: %s (%.0f/%.0f)" % [where, tabs.size.y, sc.size.y])
				# 아래 줄(저장·처음 화면)은 창 안
				var foot := sp.find_child("Footer", true, false) as Control
				ok(foot != null and fr.encloses(foot.get_global_rect()), "아래 줄 창 안: " + where)
				# 내용 폭은 창을 넘지 않는다(가로 스크롤 없음)
				var tc := sp.find_child("TabContent", true, false) as Control
				var tsc := tc.get_parent() as ScrollContainer
				ok(tc.size.x <= tsc.size.x + 1.0, "내용 가로 넘침 없음: %s (%.0f/%.0f)" % [where, tc.size.x, tsc.size.x])
				var squeezed: Array = []
				for n in tc.find_children("*", "Label", true, false):
					var l := n as Label
					if l.is_visible_in_tree() and l.text.strip_edges().length() >= 4 and l.size.x < 40.0:
						squeezed.append(l.text.left(10))
				eq(squeezed.size(), 0, "눌린 글자 없음: %s %s" % [where, str(squeezed)])
				await _close(sp)
	Settings.high_contrast = false
	Settings.font_scale_index = _old_font
	UiTheme.build()


func test_05_footer_and_band() -> void:
	SettingsPanel.last_tab = "sound"
	var sp := await _open(true)
	var foot := sp.find_child("Footer", true, false) as Control
	ok(foot != null, "게임 안: 아래 줄")
	var bt := _texts(foot, "Button")
	eq(bt, ["지금 저장하기", "처음 화면으로"], "아래 줄 버튼")
	for b in foot.find_children("*", "Button", true, false):
		ok((b as Button).icon != null, "아래 줄 버튼 그림: " + (b as Button).text)
	sp.set_tab("learn")
	await _frames(2)
	ok(_texts(sp, "Button").has("3학년"), "학습 탭: 학년 버튼")
	ok(sp.find_child("Footer", true, false) != null, "탭을 바꿔도 아래 줄 그대로")
	await _close(sp)
	var sp2 := await _open(false)
	ok(sp2.find_child("Footer", true, false) == null, "처음 화면 설정에는 저장 줄 없음")
	sp2.set_tab("learn")
	await _frames(1)
	ok(not _texts(sp2, "Button").has("3학년"), "처음 화면 설정에는 학년 없음")
	await _close(sp2)
