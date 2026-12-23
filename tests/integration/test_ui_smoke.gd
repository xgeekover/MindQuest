extends "res://tests/test_case.gd"
## 실제 main.tscn을 띄워 화면 흐름·메뉴 창·대화(튜토리얼)·시설·퀴즈(모든 주제, 버튼으로 정답 입력)·
## 미니게임·상점·장식·설정을 사람이 누르는 경로 그대로 돌려 본다. 엔진 오류가 나면 실패한다.

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_ui")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_ui_settings.cfg"
	Missions.day_override = "2026-12-16"
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)


func after_all() -> void:
	main.close_all_modals()
	await _frames(2)
	main.queue_free()
	await _frames(2)
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo
	Settings.config_path = _old_cfg
	Missions.day_override = ""


func _frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


func _buttons(node: Node, out: Array = []) -> Array:
	if node is Button and node.is_visible_in_tree():
		out.append(node)
	for ch in node.get_children():
		_buttons(ch, out)
	return out


func _find_button(root: Node, text: String, exact := true) -> Button:
	for b in _buttons(root):
		var t: String = b.text
		if (exact and t == text) or (not exact and t.begins_with(text)):
			return b
	return null


func _press(root: Node, text: String, exact := true) -> bool:
	var b := _find_button(root, text, exact)
	if b == null or b.disabled:
		fail("버튼 없음 또는 꺼짐: " + text)
		return false
	b.pressed.emit()
	return true


func _find_line_edit(node: Node) -> LineEdit:
	if node is LineEdit:
		return node
	for ch in node.get_children():
		var r := _find_line_edit(ch)
		if r:
			return r
	return null


# ------------------------------------------------------------ 화면 흐름

func test_01_title_slots_create() -> void:
	ok(main.current_screen is TitleScreen, "처음은 타이틀 화면")
	ok(not main.hud.visible, "타이틀에서는 HUD 숨김")
	var clicks := 0
	_press(main.current_screen, "시작하기", false)
	clicks += 1
	await _frames(2)
	# Q4: 저장 칸이 모두 비었으면 칸 고르기를 건너뛰고 바로 만들기
	ok(main.current_screen is CreateScreen, "처음 실행: 시작하기 → 바로 캐릭터 만들기")
	var cs: CreateScreen = main.current_screen
	eq(cs.slot, 1, "1번 칸")
	var le := _find_line_edit(cs)
	ok(le != null, "별명 입력칸")
	ok(le != null and le.text != "" and le.placeholder_text == "", "추천 별명이 미리 채워짐(회색 예시 글 없음)")
	ok(le != null and NicknamePolicy.validate(le.text) == "", "추천 별명은 그대로 써도 됨")
	if le:
		le.text = "나쁜말"
		le.text_changed.emit(le.text)
	le.text = "하늘"
	le.text_changed.emit(le.text)
	await _frames(1)
	_press(cs, "다음", false)
	clicks += 1
	await _frames(2)
	ok(cs.find_child("GradeCards", true, false) != null, "학년 카드")
	ok(_find_button(cs, "6학년", false) != null, "1~6학년")
	_press(cs, "1학년", false)
	clicks += 1
	await _frames(3)
	var done := _find_button(cs, "마을로 출발!")
	ok(done != null, "학년 카드를 누르면 바로 모습 단계")
	if done:
		done.pressed.emit()
		clicks += 1
	await _frames(3)
	ok(clicks <= 4, "제목에서 마을까지 %d번 누름(움직이기 클릭을 더해 5번 이하)" % clicks)
	ok(Game.has_profile(), "프로필 생성")
	eq(Game.nickname(), "하늘")
	eq(Game.grade(), 1)
	eq(Game.band(), 1)
	ok(main.in_town and main.hud.visible, "마을 입장, HUD 보임")


func test_02_world_built() -> void:
	var w: TownWorld = main.world
	eq(w.sites.size(), 7, "시설 7곳(core 6 + 영어 회관)")
	eq(w.plots.size(), 8, "장식 자리 8곳")
	ok(w.npcs.size() >= 7, "주민 7명 이상")
	ok(w.npcs.has("npc_mimi"), "안내 로봇 미미")
	ok(w.player.is_inside_tree(), "플레이어")
	var inter := tree.get_nodes_in_group("interactable")
	ok(inter.size() >= 6 + 8 + 7, "상호작용 대상 %d" % inter.size())
	for n in inter:
		var info: Dictionary = n.interact_info()
		ok(info.has("kind") and info.has("label") and String(info["label"]) != "", "상호작용 정보")


func test_03_player_walks_and_targets() -> void:
	var w: TownWorld = main.world
	var p: PlayerController = w.player
	var mimi: Node3D = w.npcs["npc_mimi"]
	var dest: Vector3 = mimi.interact_point()
	p.global_position = dest + Vector3(0, 0, 0.5)
	for i in 10:
		await tree.physics_frame
	var t := p.current_target()
	ok(t != null, "가까이 가면 상호작용 대상이 잡혀요")
	# 키 입력으로 이동
	var start := p.global_position
	Input.action_press("move_up")
	for i in 20:
		await tree.physics_frame
	var body: Node3D = p.avatar_node().get_node("Body")
	var leg_l: Node3D = body.get_node("LegL")
	var arm_r: Node3D = body.get_node("ArmR")
	ok(absf(leg_l.rotation.x) > 0.01 or absf(arm_r.rotation.x) > 0.01, "걸으면 다리·팔이 흔들려요")
	ok(leg_l.position.y > 0.45, "다리 축은 엉덩이 높이(발이 땅을 파고들지 않게)")
	Input.action_release("move_up")
	ok(p.global_position.distance_to(start) > 0.5, "이동 키로 움직여요")
	ok(p.get_node_or_null("PlayerMarker") != null, "발밑 고리로 내 캐릭터를 찾을 수 있어요")
	# 마을 밖으로는 못 나가요
	p.global_position = Vector3(80, 0, 0)
	for i in 3:
		await tree.physics_frame
	ok(Vector2(p.global_position.x, p.global_position.z).length() <= 38.5, "마을 경계")
	p.global_position = TownWorld.SPAWN


# ------------------------------------------------------------ 튜토리얼·대화

func test_04_tutorial_dialogue() -> void:
	ok(not Game.tutorial_done())
	EventBus.talk_to_npc.emit("npc_mimi")
	await _frames(2)
	var d = main.top_modal()
	ok(d is DialoguePanel, "미미 대화창")
	var guard := 0
	while _find_button(d, "다음") != null and guard < 20:
		_press(d, "다음")
		guard += 1
		await _frames(1)
	eq(guard, 2, "튜토리얼 3쪽(Q4)")
	_press(d, "알겠어!")
	await _frames(3)
	ok(Game.tutorial_done(), "튜토리얼 완료")
	ok(main.top_modal() == null, "대화창 닫힘")
	ok(main.world.player.input_enabled, "창이 닫히면 다시 움직일 수 있어요")
	# 선생님 → 시설로 바로 들어가기
	EventBus.talk_to_npc.emit("npc_math")
	await _frames(2)
	_press(main.top_modal(), "수학 아카데미 들어가기")
	await _frames(4)
	ok(main.top_modal() is FacilityPanel, "선생님 버튼 → 시설 창")
	main.close_all_modals()
	await _frames(2)


# ------------------------------------------------------------ 메뉴 창

func test_05_all_menus_open_and_close() -> void:
	var expect := {"bag": BagPanel, "shop": ShopPanel, "missions": MissionsPanel, "codex": CodexPanel,
		"achievements": AchievementsPanel, "progress": ProgressPanel, "settings": SettingsPanel,
		"town": TownPanel, "quests": QuestPanel, "projects": ProjectPanel}
	for id in expect.keys():
		main.open_menu(id)
		await _frames(2)
		var m = main.top_modal()
		ok(m != null and is_instance_of(m, expect[id]), "메뉴 열기: " + id)
		ok(not main.world.player.input_enabled, "창이 열리면 마을 조작 멈춤: " + id)
		main.open_menu("bag")
		await _frames(1)
		eq(main.modal_holder.get_child_count(), 1, "창은 하나만: " + id)
		_press(main.top_modal(), "닫기")
		await _frames(3)
		ok(main.top_modal() == null, "닫기 버튼으로 닫힘: " + id)


func test_05b_no_shortcuts_and_camera_buttons() -> void:
	# 단축키 동작이 등록되어 있지 않아야 한다(이동만 남김).
	for a in ["interact", "cam_left", "cam_right", "zoom_in", "zoom_out", "menu", "open_bag", "open_progress", "open_codex"]:
		ok(not InputMap.has_action(a), "단축키 없음: " + a)
	for a in ["move_up", "move_down", "move_left", "move_right"]:
		ok(InputMap.has_action(a), "이동 키 유지: " + a)
	# 화면 카메라 버튼이 실제로 카메라를 움직인다. Q4: 카메라 판은 접힌 채 시작하므로 펼친다.
	ok(not main.hud.is_camera_open(), "카메라 판은 처음에 접힘(Q4)")
	main.hud.toggle_camera_panel()
	var rig: CameraRig = main.world.rig
	var yaw0 := rig.yaw_deg
	_press(main.hud, "오른쪽 회전")
	eq(wrapf(rig.yaw_deg - yaw0, -180.0, 180.0), 90.0, "오른쪽 회전 버튼")
	_press(main.hud, "왼쪽 회전")
	eq(rig.yaw_deg, yaw0, "왼쪽 회전 버튼")
	var z0 := rig.zoom
	_press(main.hud, "크게")
	ok(rig.zoom < z0, "크게 버튼")
	_press(main.hud, "작게")
	_press(main.hud, "작게")
	ok(rig.zoom > z0, "작게 버튼")
	rig.zoom = z0
	# 창이 열려 있으면 카메라 버튼이 꺼진다.
	main.open_menu("bag")
	await _frames(2)
	# 2.0.0부터 창이 열리면 HUD 자체를 숨긴다(드로우콜 R-15). 버튼도 꺼져 있어야 한다.
	ok(not main.hud.visible, "창이 열리면 HUD 숨김")
	var hidden_b: Button = null
	for b2 in main.hud.find_children("*", "Button", true, false):
		if (b2 as Button).text == "크게":
			hidden_b = b2
	ok(hidden_b != null and hidden_b.disabled, "창이 열리면 카메라 버튼 꺼짐")
	_press(main.top_modal(), "닫기")
	await _frames(3)
	ok(main.hud.visible, "창을 닫으면 HUD 다시 보임")
	ok(hidden_b != null and not hidden_b.disabled, "창을 닫으면 카메라 버튼 켜짐")


func test_05c_town_board_and_requests() -> void:
	# E2: 마을 게시판 → 마을 정보 창 → 미션 창의 주민 부탁, 대화창의 하트
	var board: RequestBoard = main.world.board
	ok(board != null and board.is_in_group("interactable"), "마을 게시판 있음")
	eq(String(board.interact_info()["kind"]), "board")
	board.interact()
	await _frames(3)
	ok(main.top_modal() is TownPanel, "게시판 → 마을 정보 창")
	ok(_find_button(main.top_modal(), "미션 창 열기") != null, "미션 창으로 가는 버튼")
	ok(_press(main.top_modal(), "미션 창 열기"))
	await _frames(4)
	var mp = main.top_modal()
	ok(mp is MissionsPanel, "미션 창으로 바뀜")
	ok(_label_has(mp, "주민 부탁"), "미션 창에 주민 부탁")
	eq(main.modal_holder.get_child_count(), 1, "창은 하나만")
	_press(mp, "닫기")
	await _frames(3)
	var npc := ""
	for e in TownLife.request_list():
		npc = String(e["npc"])
	EventBus.talk_to_npc.emit(npc)
	await _frames(3)
	var d = main.top_modal()
	ok(d is DialoguePanel, "부탁한 주민과 대화")
	ok(_label_has(d, "친밀도"), "대화창에 친밀도")
	for l in d.find_children("*", "Label", true, false):
		if (l as Label).text.begins_with("친밀도"):
			ok((l as Label).size.x > 200.0, "친밀도 안내가 한 글자씩 줄바꿈되지 않음(폭 %d)" % int((l as Label).size.x))
	ok(_label_has(d, "부탁"), "대화창에 부탁")
	_press(d, "닫기")
	await _frames(3)
	ok(main.top_modal() == null)


func test_05d_quests_offer_story_tracker() -> void:
	# E3: 배움터를 복구하면 선생님이 퀘스트를 주고(대화창 "받기"), 시작 대사가 뜨고, 화면 위 추적 칸에 할 일이 보인다.
	var guard := 0
	while Progression.facility_stage("math") < 1 and guard < 10:
		Learning.start_session("math", _band_topic("math"))
		while not Learning.is_finished():
			Learning.submit(_answer_for(Learning.current_question()), 0, 1000)
		Learning.finish_session()
		guard += 1
	await _frames(2)
	ok(Progression.facility_stage("math") >= 1, "수학 아카데미 1단계")
	ok(Quests.available_ids("npc_math").has("q_math_1"), "선생님이 줄 퀘스트")
	var qb := _find_button(main.hud, "새 퀘스트", false)
	ok(qb != null, "추적 칸: 새 퀘스트 안내")
	ok(main.world.npcs["npc_math"]._mark.visible, "선생님 머리 위 표시")
	EventBus.talk_to_npc.emit("npc_math")
	await _frames(3)
	var d = main.top_modal()
	ok(d is DialoguePanel, "선생님과 대화")
	ok(_label_has(d, "퀘스트:"), "대화창에 퀘스트 제안")
	ok(_press(d, "받기"), "대화창에서 받기")
	await _frames(4)
	ok(Quests.is_active("q_math_1"), "퀘스트 시작")
	var st = main.top_modal()
	ok(st is QuestStoryPanel, "시작 대사 창")
	var pages := 0
	while _find_button(st, "다음") != null and pages < 10:
		_press(st, "다음")
		pages += 1
		await _frames(1)
	ok(_press(st, "알겠어!"), "대사 끝")
	await _frames(3)
	ok(main.top_modal() == null, "대사 창 닫힘")
	var tb := _find_button(main.hud, "퀘스트 ", false)
	ok(tb != null and tb.text.contains("연습 문제"), "추적 칸에 퀘스트 이름: %s" % (tb.text if tb else ""))
	ok(tb != null and not tb.text.contains("·"), "추적 칸에 주아 글꼴에 없는 글자 없음")
	ok(tb != null and tb.size.x <= 780.0, "추적 칸이 화면을 넘지 않음")
	ok(tb != null and tb.size.x >= 300.0, "추적 칸 글자가 보일 만큼 넓음(폭 %d)" % (int(tb.size.x) if tb else 0))
	ok(_press(main.hud, "퀘스트 ", false), "추적 칸 누르기")
	await _frames(3)
	var qp = main.top_modal()
	ok(qp is QuestPanel, "퀘스트 창")
	ok(_label_has(qp, "진행 중인 퀘스트 1개"))
	ok(_label_has(qp, "화면에 보는 중"))
	ok(_label_has(qp, "할 일:"))
	_press(qp, "닫기")
	await _frames(3)
	ok(main.top_modal() == null)


func _study(fid: String, topic: String) -> void:
	Learning.start_session(fid, topic)
	while not Learning.is_finished():
		Learning.submit(_answer_for(Learning.current_question()), 0, 1000)
	Learning.finish_session()


func _close_story_if_any() -> void:
	await _frames(3)
	var st = main.top_modal()
	if st is QuestStoryPanel:
		var pages := 0
		while _find_button(st, "다음") != null and pages < 12:
			_press(st, "다음")
			pages += 1
			await _frames(1)
		_press(st, "알겠어!")
		await _frames(3)


func test_05e_project_board_make_present_rate() -> void:
	# E4: 게시판 → 시작하기 → 준비 대화(계획 카드) → 조사 → 만들기(활동 창) → 발표(대화창 버튼) → 자기 평가 창
	# → 마을에 텃밭 → 도감 "프로젝트 기록" 탭 → 보호자 화면 기록. 사람이 누르는 버튼으로 진행한다.
	ok(main.world.project_board != null, "마을에 프로젝트 게시판")
	for fid in ["science", "math", "workshop"]:
		var guard := 0
		while Progression.facility_stage(fid) < 1 and guard < 12:
			_study(fid, _band_topic(fid))
			guard += 1
	await _frames(2)
	ok(Projects.available_ids().has("p_garden"), "텃밭 프로젝트 시작 가능")
	main.world.refresh_highlights()
	ok(main.world.project_board._mark.visible, "게시판 위 느낌표")
	main.world.project_board.interact()
	await _frames(3)
	var bp = main.top_modal()
	ok(bp is ProjectPanel, "게시판을 누르면 프로젝트 창")
	ok(_label_has(bp, "교사 검수 전"), "검수 상태 표시(매니페스트 drafted)")
	ok(_press(bp, "시작하기"), "시작하기 버튼")
	await _frames(3)
	ok(Projects.is_active("p_garden"), "프로젝트 시작")
	ok(main.top_modal() is QuestStoryPanel, "시작하면 게시판을 닫고 시작 대사")
	await _close_story_if_any()
	main.open_menu("projects")
	await _frames(3)
	bp = main.top_modal()
	ok(bp is ProjectPanel and _label_has(bp, "1 준비: 지금"), "단계 칩")
	_press(bp, "닫기")
	await _frames(3)
	ok(main.world.npcs["npc_science"]._mark.visible, "준비 단계 주민 표시")
	EventBus.talk_to_npc.emit("npc_science")
	await _frames(3)
	var d = main.top_modal()
	ok(d is DialoguePanel and _label_has(d, "텃밭"), "대화창에 계획 카드")
	_press(d, "고마워!")
	await _frames(3)
	eq(Projects.phase("p_garden"), "research")
	for r in Projects.summary("p_garden")["research"]:
		_study(String(r["facility"]), String(r["topic"]))
	eq(Projects.phase("p_garden"), "make", "조사 끝 → 만들기")
	main.open_menu("projects")
	await _frames(3)
	bp = main.top_modal()
	ok(_press(bp, "만들기 시작"), "만들기 시작 버튼")
	await _frames(3)
	var h = main.top_modal()
	ok(h is MinigameHost and h._game != null, "만들기 활동 창")
	if h is MinigameHost and h._game:
		h._game.auto_play_for_test()
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 3000 and _find_button(h, "프로젝트로 돌아가기") == null:
			await _frames(1)
		ok(_label_has(h, "만들기 완성!"), "만들기 결과 화면")
		ok(_label_has(h, "한 번에 맞힌 라운드"), "라운드 기록")
		_press(h, "프로젝트로 돌아가기")
		await _frames(4)
	eq(Projects.phase("p_garden"), "present", "만들기 끝 → 발표")
	var back = main.top_modal()
	ok(back is ProjectPanel, "만들기를 닫으면 게시판으로 돌아옴")
	if back:
		_press(back, "닫기")
		await _frames(3)
	var who := Projects.present_target("p_garden")
	EventBus.talk_to_npc.emit(who)
	await _frames(3)
	d = main.top_modal()
	ok(d is DialoguePanel and _label_has(d, "프로젝트 발표"), "발표 주민 대화창에 발표 카드")
	ok(_press(d, "발표하기"), "발표하기 버튼")
	await _frames(6)
	ok(Projects.is_done("p_garden"), "발표로 완성")
	var pp = main.top_modal()
	ok(pp is ProjectPresentPanel, "발표·자기 평가 창")
	var pages := 0
	while pp and _find_button(pp, "다음") != null and pages < 12:
		_press(pp, "다음")
		pages += 1
		await _frames(1)
	ok(pp != null and _label_has(pp, "달라지지 않아요"), "별이 보상을 바꾸지 않는다는 안내")
	var coins := Game.coins()
	ok(pp and _press(pp, "별 2개", false), "자기 평가 별 2개")
	await _frames(3)
	eq(int(Game.state.projects.record("p_garden")["self"]), 2, "별 기록")
	eq(Game.coins(), coins, "별을 골라도 코인 그대로")
	if main.top_modal():
		main.close_all_modals()
		await _frames(3)
	ok(main.world.project_outputs["b_garden"].visible, "마을에 텃밭이 생김")
	main.open_menu("codex")
	await _frames(3)
	var cx = main.top_modal()
	ok(_press(cx, "프로젝트 기록", false), "도감 프로젝트 기록 탭")
	await _frames(2)
	ok(_find_button(cx, "마을 텃밭 기록") != null, "프로젝트 기록 카드(열림)")
	ok(_find_button(cx, "잠김 · '우리 마을 신문' 프로젝트 끝내기") != null, "다른 학년군 기록은 잠김 안내")
	_press(cx, "닫기")
	await _frames(3)
	var lines := ProgressPanel.project_lines()
	ok(not lines.is_empty() and str(lines).contains("별 2"), "보호자 화면 기록(보기 전용): %s" % str(lines))


func _band_topic(fid: String) -> String:
	for t in Content.facility(fid)["topics"]:
		if int(t["band"]) == Game.band():
			return String(t["id"])
	return ""


func _answer_for(q: Dictionary):
	match String(q["type"]):
		"choice": return int(q["answer"])
		"number": return AnswerChecker.answer_text(q).trim_suffix(String(q.get("unit", "")))
		"match":
			var dd := {}
			for p in q["answer"]:
				dd[p[0]] = p[1]
			return dd
		"text": return q["answer"][0]
		_: return q["answer"]


func _label_has(root: Node, text: String) -> bool:
	for l in root.find_children("*", "Label", true, false):
		if (l as Label).text.contains(text):
			return true
	for r in root.find_children("*", "RichTextLabel", true, false):
		if (r as RichTextLabel).text.contains(text):
			return true
	return false


func test_06_shop_bag_decor() -> void:
	Progression.grant_coins(2000)
	main.open_menu("shop")
	await _frames(2)
	var shop: ShopPanel = main.top_modal()
	var hat := ""
	var decor := ""
	for it in Content.items():
		if it["kind"] == "hat" and hat == "" and int(it.get("level", 1)) <= Game.level():
			hat = String(it["id"])
		if it["kind"] == "decor" and decor == "" and int(it.get("level", 1)) <= Game.level():
			decor = String(it["id"])
	ok(hat != "" and decor != "", "살 수 있는 모자·장식")
	var before := Game.coins()
	shop._buy(hat)
	await _frames(1)
	ok(Game.has_item(hat), "모자 구매")
	eq(Game.coins(), before - int(Content.item(hat)["price"]), "코인 차감")
	ok(Progression.buy_item(hat) != "", "같은 모자 다시 사기 거절")
	shop._set_kind("decor")
	await _frames(1)
	shop._buy(decor)
	shop._buy(decor)
	await _frames(1)
	eq(Game.item_qty(decor), 2, "장식은 여러 개")
	shop.close()
	await _frames(2)
	main.open_menu("bag")
	await _frames(2)
	var bag: BagPanel = main.top_modal()
	bag._equip("hat", hat)
	bag._equip("skin", String(AvatarBuilder.SKINS[2]))
	await _frames(2)
	eq(String(Game.avatar()["hat"]), hat, "모자 착용")
	bag._set_tab("decor")
	await _frames(1)
	bag.close()
	await _frames(2)
	EventBus.request_screen.emit("decor:3")
	await _frames(2)
	var dp = main.top_modal()
	ok(dp is DecorPanel, "장식 자리 창")
	dp._place(decor)
	await _frames(2)
	eq(String(Game.decor().get("3", "")), decor, "장식 놓기")
	ok(main.world.plots[3].get_child_count() > 0, "마을에 장식이 보여요")
	dp._place("")
	await _frames(1)
	eq(String(Game.decor().get("3", "")), "", "장식 치우기")
	dp._place(decor)
	dp.close()
	await _frames(2)


# ------------------------------------------------------------ 시설·퀴즈

func _answer_via_ui(panel: QuizPanel, q: Dictionary, correct: bool) -> void:
	var t := String(q["type"])
	match t:
		"choice":
			var i := int(q["answer"])
			if not correct:
				i = (i + 1) % q["choices"].size()
			panel._choice_buttons[i].pressed.emit()
		"ox":
			var a := String(q["answer"])
			if not correct:
				a = "X" if a == "O" else "O"
			panel._choice_buttons[0 if a == "O" else 1].pressed.emit()
		"number":
			var s := AnswerChecker.answer_text(q).trim_suffix(String(q.get("unit", "")))
			if not correct:
				s = "9999"
			for ch in s:
				if ch in "0123456789./-":
					panel._pad_key(ch)
				else:
					fail("숫자판으로 칠 수 없는 답: " + s)
		"text":
			var le := _find_line_edit(panel)
			le.text = String(q["answer"][0]) if correct else "모름"
			le.text_changed.emit(le.text)
		"order":
			var seq: Array = q["answer"].duplicate()
			if not correct:
				seq.reverse()
			for it in seq:
				var b := _find_button(panel, String(it))
				if b and not b.disabled:
					b.pressed.emit()
		"match":
			var pairs: Array = q["answer"]
			for k in pairs.size():
				var p: Array = pairs[k]
				var right := String(p[1]) if correct else String(pairs[(k + 1) % pairs.size()][1])
				var lb := _find_button(panel, String(p[0]))
				lb.pressed.emit()
				# 오른쪽 열에서 찾기(같은 글자가 왼쪽에 있을 수 있어 뒤쪽 버튼을 쓴다)
				var cand: Button = null
				for b in _buttons(panel):
					if b.text == right and not b.disabled and b != lb:
						cand = b
				cand.pressed.emit()


func _play_quiz(panel: QuizPanel, wrong_first := false) -> Dictionary:
	var guard := 0
	var first := true
	while guard < 20:
		guard += 1
		await _frames(1)
		if panel._phase == "result":
			break
		if panel._phase != "question":
			fail("예상하지 못한 단계 " + panel._phase)
			break
		var q := Learning.current_question()
		_answer_via_ui(panel, q, not (wrong_first and first))
		ok(not panel._submit_btn.disabled, "답을 고르면 정답 확인 버튼이 켜져요 (%s)" % q["type"])
		panel._submit_btn.pressed.emit()
		await _frames(1)
		eq(panel._phase, "feedback")
		eq(bool(panel._last_result.get("correct", false)), not (wrong_first and first), "채점: %s [%s]" % [q.get("prompt", ""), q["type"]])
		first = false
		var nb := _find_button(panel, "다음 문제")
		if nb == null:
			nb = _find_button(panel, "결과 보기")
		if nb == null:
			nb = _find_button(panel, "한 번 더 연습")   # Q2: 틀린 문제가 있으면 결과 전에 한 문제 더
		ok(nb != null, "다음 버튼")
		if nb == null:
			break
		nb.pressed.emit()
	return panel._summary


func test_07_facility_to_quiz_flow() -> void:
	EventBus.open_facility.emit("math")
	await _frames(2)
	var fp = main.top_modal()
	ok(fp is FacilityPanel, "시설 창")
	_press(fp, "공부하기", false)
	await _frames(3)
	var qp = main.top_modal()
	ok(qp is QuizPanel, "공부하기 → 퀴즈")
	var s: Dictionary = await _play_quiz(qp, true)
	eq(int(s.get("total", 0)), 4, "1~2학년 4문제")
	eq(int(s.get("correct", 0)), 3, "하나 틀리고 셋 맞힘")
	# 그만하기 확인
	_press(qp, "한 번 더")
	await _frames(2)
	qp.request_close()
	await _frames(1)
	eq(qp._phase, "confirm_quit", "중간에 닫으면 확인")
	_press(qp, "계속 풀기")
	await _frames(1)
	eq(qp._phase, "question")
	qp.request_close()
	await _frames(1)
	_press(qp, "그만하기")
	await _frames(4)
	ok(not Learning.has_session(), "그만하면 세션 정리")
	ok(main.top_modal() is FacilityPanel, "퀴즈가 닫히면 시설 창으로 돌아와요")
	main.close_all_modals()
	await _frames(2)


func test_08_every_topic_through_ui() -> void:
	# 출제는 무작위라 시드를 고정하지 않으면 order 유형이 한 번도 안 나오는 경우가 있었다
	# (1.1.0에서도 6번 중 1번 실패 확인, 2026-12-17). 같은 시드로 늘 같은 문항이 나오게 한다.
	var saved_seed := Learning.rng.seed
	Learning.rng.seed = 20261217
	var types := {}
	var visuals := {}
	var n := 0
	for f in Content.facilities():
		for b in [1, 2, 3]:
			for t in Content.topics_for(String(f["id"]), b):
				var qp := QuizPanel.new()
				qp.facility_id = String(f["id"])
				qp.topic_id = String(t["id"])
				main.open_modal(qp)
				var guard := 0
				while guard < 20 and qp._phase == "question":
					guard += 1
					await _frames(1)
					var q := Learning.current_question()
					if q.is_empty():
						break
					types[String(q["type"])] = true
					if q.has("visual"):
						visuals[String(q["visual"].get("kind", "")) + ":" + String(q["visual"].get("shape", ""))] = true
					_answer_via_ui(qp, q, true)
					qp._submit_btn.pressed.emit()
					await _frames(1)
					if not bool(qp._last_result.get("correct", false)):
						fail("UI로 정답을 넣었는데 오답 처리: %s %s" % [t["id"], q.get("prompt", "")])
					qp._next()
				eq(int(qp._summary.get("correct", -1)), int(qp._summary.get("total", -2)), "주제 만점: " + String(t["id"]))
				qp.close()
				await _frames(1)
				n += 1
	eq(n, Content.all_topics().size(), "모든 주제(%d개)를 UI로 풀었어요" % n)
	ok(n >= 79, "주제 수 79개 이상")
	# 콘텐츠에 text 유형 문항은 아직 없다(엔진은 지원). 나머지 유형은 실제 출제 경로로 모두 나온다.
	for ty in ["choice", "ox", "number", "order", "match"]:
		ok(types.has(ty), "문항 유형 화면: " + ty)
	ok(visuals.has("clock:"), "시계 그림")
	Learning.rng.seed = saved_seed


func test_09_every_question_renders() -> void:
	# 모든 정적 문항을 화면에 그려 본다(무작위 출제로 빠지는 문항이 없게).
	var qp := QuizPanel.new()
	qp.facility_id = "math"
	qp.topic_id = "m1_addsub"
	main.open_modal(qp)
	await _frames(1)
	var count := 0
	for t in Content.all_topics():
		for raw in Content.questions_for(String(t["id"])):
			Learning.session["questions"] = [Learning.prepare_question(raw)]
			Learning.session["index"] = 0
			qp._phase = "question"
			qp.rebuild()
			count += 1
			if count % 40 == 0:
				await _frames(1)
	ok(count >= 400, "정적 문항 %d개 그리기" % count)
	# 생성기 문항: 주제마다 난이도 1~3을 여러 번 그려 시계·도형(4종) 그림을 모두 거친다.
	var visuals := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for t in Content.all_topics():
		var tid := String(t["id"])
		if not MathGenerator.supports(tid):
			continue
		for d in [1, 2, 3]:
			for k in 6:
				var g := MathGenerator.generate(tid, d, rng)
				if g.has("visual"):
					visuals["%s:%s" % [g["visual"]["kind"], g["visual"].get("shape", "")]] = true
				Learning.session["questions"] = [Learning.prepare_question(g)]
				Learning.session["index"] = 0
				qp._phase = "question"
				qp.rebuild()
		await _frames(1)
	for v in ["clock:", "shape:rect", "shape:triangle", "shape:parallelogram", "shape:trapezoid"]:
		ok(visuals.has(v), "그림 종류: " + v)
	# 콘텐츠에 없는 text 유형도 화면·채점 경로를 확인한다.
	var tq := {"id": "ui_text_probe", "type": "text", "prompt": "우리나라의 수도는?", "answer": ["서울", "서울특별시"],
		"difficulty": 1, "hints": ["대한민국의 수도예요."], "explanation": "서울이에요."}
	Learning.session["questions"] = [Learning.prepare_question(tq)]
	Learning.session["index"] = 0
	qp._phase = "question"
	qp.rebuild()
	await _frames(1)
	_answer_via_ui(qp, tq, true)
	ok(not qp._submit_btn.disabled, "text 답 입력")
	ok(AnswerChecker.check(tq, qp._answer), "text 채점")
	await _frames(1)
	Learning.abort_session()
	qp.close()
	await _frames(2)


func test_10_minigames_through_host() -> void:
	var n := 0
	for mg in Content.minigames():
		var h := MinigameHost.new()
		h.minigame_id = String(mg["id"])
		main.open_modal(h)
		await _frames(2)
		ok(h._game != null, "미니게임 열기: " + String(mg["id"]))
		if h._game:
			h._game.auto_play_for_test()
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 3000:
			await _frames(1)
			if not h._result.is_empty() and _find_button(h, "다시 하기") != null:
				break
		ok(not h._result.is_empty(), "결과 기록: " + String(mg["id"]))
		ok(_find_button(h, "다시 하기") != null, "결과 화면: " + String(mg["id"]))
		h.close()
		await _frames(2)
		n += 1
	eq(n, 16, "미니게임·창작 16개(X8 블록 친구 만들기, S4 눈 결정 만들기 포함)")
	ok(Game.stat("minigames") + Game.stat("creations") >= 15, "미니게임·창작 통계")


func test_11_settings_rebuilds_everything() -> void:
	main.open_menu("missions")
	await _frames(2)
	for i in [0, 2, 1]:
		Settings.font_scale_index = i
		Settings.save_settings()
		await _frames(2)
	Settings.high_contrast = true
	Settings.save_settings()
	await _frames(2)
	Settings.high_contrast = false
	Settings.save_settings()
	await _frames(2)
	ok(main.top_modal() is MissionsPanel, "설정이 바뀌어도 창 유지")
	main.close_all_modals()
	await _frames(2)
	main.open_menu("settings")
	await _frames(2)
	var sp: SettingsPanel = main.top_modal()
	sp._set_band(2)
	await _frames(1)
	eq(Game.band(), 2, "설정에서 학년 단계 바꾸기")
	sp._set_band(1)
	sp._go_title()
	await _frames(4)
	ok(main.current_screen is TitleScreen, "처음 화면으로")
	ok(not Game.has_profile(), "프로필 내려놓음")


func test_12_continue_from_slot() -> void:
	main.show_slots()
	await _frames(2)
	var ss: SlotScreen = main.current_screen
	ok(_find_button(ss, "이어하기", false) != null or _buttons(ss).size() >= 3, "슬롯 카드")
	ss.slot_chosen.emit(1, true)
	await _frames(3)
	ok(Game.has_profile() and main.in_town, "이어하기로 마을")
	eq(Game.nickname(), "하늘")
	ok(Game.tutorial_done(), "튜토리얼 기록 유지")
	ok(Game.has_codex("cx_m1_addsub") or Game.data["codex"].size() > 0, "도감 기록 유지")


# ------------------------------------------------------------ 알림이 창을 가리지 않음(품질 점검 2026-12-16)

func test_13_toasts_avoid_modals() -> void:
	var tl: ToastLayer = main.toasts
	main.open_menu("shop")
	await _frames(2)
	ok(tl.is_modal_mode(), "창이 열리면 알림이 창 아래 띠로 옮겨요")
	EventBus.toast.emit("첫 번째 알림", "achievement")
	EventBus.toast.emit("두 번째 알림", "info")
	await _frames(2)
	var box: Control = tl.get_child(0)
	eq(box.get_child_count(), 1, "창이 열려 있으면 한 번에 하나씩")
	var modal: Control = main.top_modal()
	var frame_rect := Rect2(Vector2(tl.size.x - 1040.0, tl.size.y - 620.0) / 2.0, Vector2(1040, 620))
	var toast_rect := (box.get_child(0) as Control).get_global_rect()
	ok(modal != null and not frame_rect.intersects(toast_rect.grow(-4)), "알림이 창 틀과 겹치지 않아요 %s" % [toast_rect])
	main.close_all_modals()
	await _frames(3)
	ok(not tl.is_modal_mode(), "창을 닫으면 원래 자리(오른쪽 위)로")
	ok(box.get_child_count() == 1 and tl.pending_count() >= 1, "Q4: 한 번에 하나, 기다리던 알림은 차례대로(보임 %d, 기다림 %d)" % [box.get_child_count(), tl.pending_count()])
