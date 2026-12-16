extends Node
## 진입점. 3D 마을(배경으로 항상 존재)과 UI 계층, 화면 흐름(타이틀 → 슬롯 → 캐릭터 만들기 → 마을)을 관리한다.
## 게임 규칙은 autoload 서비스, 화면은 scripts/ui 아래 클래스가 맡는다(Presentation 계층).

var world: TownWorld
var ui: CanvasLayer
var ui_root: Control
var screen_holder: Control
var modal_holder: Control
var hud: Hud
var toasts: ToastLayer
var current_screen: Control
var in_town := false
var _title_spin := true


func _ready() -> void:
	Settings.apply_display()
	world = TownWorld.new()
	add_child(world)
	ui = CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	ui_root = Control.new()
	ui_root.name = "UiRoot"
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.theme = UiTheme.build()
	ui.add_child(ui_root)
	screen_holder = _layer("Screens")
	var hud_holder := _layer("HudLayer")
	modal_holder = _layer("Modals")
	var toast_holder := _layer("Toasts")
	hud = Hud.new()
	hud.visible = false
	hud_holder.add_child(hud)
	hud.menu_requested.connect(open_menu)
	toasts = ToastLayer.new()
	toast_holder.add_child(toasts)
	EventBus.open_facility.connect(_on_open_facility)
	EventBus.talk_to_npc.connect(_on_talk)
	EventBus.request_screen.connect(_on_request_screen)
	EventBus.settings_changed.connect(_on_settings_changed)
	EventBus.save_recovered.connect(func(s): EventBus.toast.emit("슬롯 %d 저장 파일에 문제가 있어 백업에서 되살렸어요." % s, "info"))
	EventBus.leveled_up.connect(func(l): EventBus.toast.emit("레벨 업! 레벨 %d 달성!" % l, "level"))
	EventBus.facility_stage_changed.connect(_on_stage_changed)
	EventBus.town_grade_changed.connect(func(g): EventBus.toast.emit("마을 등급이 올랐어요: %s" % g["name"], "level"))
	EventBus.codex_unlocked.connect(func(id): EventBus.toast.emit("새 도감 카드: %s" % Content.codex_entry(id).get("title", ""), "codex"))
	show_title()
	if "--smoke-test" in OS.get_cmdline_user_args():
		_smoke_test.call_deferred()


## 배포 빌드 점검용(`MindQuest.exe -- --smoke-test`). 저장 파일은 만들지 않고 읽기만 한다.
func _smoke_test() -> void:
	for i in 30:
		await get_tree().process_frame
	var problems: Array = []
	if not Content.load_errors.is_empty():
		problems.append("content: %s" % [Content.load_errors])
	if Content.facilities().size() != 6:
		problems.append("facilities %d" % Content.facilities().size())
	if Content.question_count() < 500:
		problems.append("questions %d" % Content.question_count())
	for n in Audio.SFX + Audio.MUSIC:
		if not Audio.has_stream(n):
			problems.append("audio missing " + n)
	var sites := world.find_children("*", "FacilitySite", true, false).size()
	if sites != 6:
		problems.append("facility sites %d" % sites)
	if not (current_screen is TitleScreen):
		problems.append("title screen not shown")
	print("SMOKE facilities=%d topics=%d questions=%d renderer=%s" % [Content.facilities().size(), Content.all_topics().size(), Content.question_count(), RenderingServer.get_current_rendering_method()])
	print("SMOKE " + ("PASS" if problems.is_empty() else "FAIL " + str(problems)))
	Audio.shutdown()
	await get_tree().create_timer(0.15).timeout
	get_tree().quit(0 if problems.is_empty() else 1)


func _layer(n: String) -> Control:
	var c := Control.new()
	c.name = n
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(c)
	return c


func _process(delta: float) -> void:
	if not in_town and _title_spin and world and world.rig and not Settings.reduce_motion:
		world.rig.yaw_deg = wrapf(world.rig.yaw_deg + delta * 4.0, -180.0, 180.0)


# ------------------------------------------------------------ screens

func _set_screen(s: Control) -> void:
	close_all_modals()
	if current_screen:
		current_screen.queue_free()
	current_screen = s
	if s:
		screen_holder.add_child(s)


func show_title() -> void:
	if Game.has_profile():
		Game.unload()
	in_town = false
	hud.visible = false
	world.refresh_all()
	world.set_input_enabled(false)
	world.player.global_position = TownWorld.SPAWN
	world.rig.zoom = 30.0
	Audio.play_music("town")
	var t := TitleScreen.new()
	t.start_pressed.connect(show_slots)
	t.settings_pressed.connect(func(): open_modal(SettingsPanel.new()))
	t.quit_pressed.connect(Game.request_quit)
	_set_screen(t)


func show_slots() -> void:
	var s := SlotScreen.new()
	s.slot_chosen.connect(_on_slot_chosen)
	s.back_pressed.connect(show_title)
	_set_screen(s)


func _on_slot_chosen(slot: int, exists: bool) -> void:
	if exists:
		if Game.load_profile(slot):
			enter_town()
		else:
			EventBus.toast.emit("저장 파일을 열 수 없어요. 다른 칸을 골라 주세요.", "warn")
	else:
		var c := CreateScreen.new()
		c.slot = slot
		c.created.connect(func(): enter_town())
		c.back_pressed.connect(show_slots)
		_set_screen(c)


func enter_town() -> void:
	_set_screen(null)
	in_town = true
	world.refresh_all()
	world.player.global_position = TownWorld.SPAWN
	world.rig.zoom = 20.0
	world.rig.yaw_deg = 45.0
	world.set_input_enabled(true)
	hud.visible = true
	hud.refresh()
	Audio.play_music("town")
	if not Game.tutorial_done():
		EventBus.toast.emit("안내 로봇 미미가 기다려요! 느낌표(!)가 있는 미미에게 다가가 E 키를 눌러 보세요.", "info")
	else:
		EventBus.toast.emit("다시 만나서 반가워요, %s!" % Game.nickname(), "info")


# ------------------------------------------------------------ modals

func open_modal(panel: ModalPanel) -> ModalPanel:
	modal_holder.add_child(panel)
	panel.closed.connect(_on_modal_closed.bind(panel))
	_update_modal_state()
	return panel


func _on_modal_closed(_panel: ModalPanel) -> void:
	_update_modal_state.call_deferred()


func top_modal() -> ModalPanel:
	for i in range(modal_holder.get_child_count() - 1, -1, -1):
		var ch := modal_holder.get_child(i)
		if ch is ModalPanel and not ch.is_queued_for_deletion():
			return ch
	return null


func close_all_modals() -> void:
	for ch in modal_holder.get_children():
		if ch is ModalPanel:
			(ch as ModalPanel).close()


func _update_modal_state() -> void:
	var open := top_modal() != null
	EventBus.ui_modal_changed.emit(open)
	if in_town:
		world.set_input_enabled(not open)
	hud.set_menu_enabled(not open)


func open_menu(id: String) -> void:
	if not in_town or not Game.has_profile():
		return
	if top_modal():
		return
	match id:
		"bag":
			open_modal(BagPanel.new())
		"shop":
			open_modal(ShopPanel.new())
		"missions":
			open_modal(MissionsPanel.new())
		"codex":
			open_modal(CodexPanel.new())
		"achievements":
			open_modal(AchievementsPanel.new())
		"progress":
			open_modal(ProgressPanel.new())
		"settings":
			var sp := SettingsPanel.new()
			sp.in_game = true
			sp.to_title.connect(show_title)
			open_modal(sp)


func _input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	var focus := get_viewport().gui_get_focus_owner()
	var typing := focus is LineEdit or focus is TextEdit
	if event.is_action_pressed("menu"):
		var m := top_modal()
		if m:
			if m.closable:
				m.request_close()
			get_viewport().set_input_as_handled()
		elif in_town:
			open_menu("settings")
			get_viewport().set_input_as_handled()
		return
	if typing or not in_town or top_modal():
		return
	if event.is_action_pressed("open_bag"):
		open_menu("bag")
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("open_progress"):
		open_menu("progress")
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("open_codex"):
		open_menu("codex")
		get_viewport().set_input_as_handled()


func _on_open_facility(facility_id: String) -> void:
	if not in_town or top_modal():
		return
	var p := FacilityPanel.new()
	p.facility_id = facility_id
	p.host = self
	open_modal(p)


func _on_talk(npc_id: String) -> void:
	if not in_town or top_modal():
		return
	var d := DialoguePanel.new()
	d.npc_id = npc_id
	open_modal(d)


func _on_request_screen(screen: String) -> void:
	if not in_town or top_modal():
		return
	if screen.begins_with("decor:"):
		var p := DecorPanel.new()
		p.plot = int(screen.get_slice(":", 1))
		open_modal(p)
	elif screen.begins_with("facility:"):
		_on_open_facility(screen.get_slice(":", 1))
	else:
		open_menu(screen)


func _on_stage_changed(facility_id: String, stage: int) -> void:
	var f := Content.facility(facility_id)
	var msg: String = ["", "%s에 불이 켜졌어요!", "%s에 꽃과 깃발이 생겼어요!", "%s 완전 복구! 지붕 장식이 반짝여요!"][clampi(stage, 0, 3)]
	if msg != "":
		EventBus.toast.emit(msg % f.get("name", ""), "level")


## 글자 크기·고대비가 바뀌면 테마를 다시 만들고 화면을 새로 그린다.
func _on_settings_changed() -> void:
	ui_root.theme = UiTheme.build()
	hud.rebuild()
	if current_screen and current_screen.has_method("rebuild"):
		current_screen.rebuild()
	for ch in modal_holder.get_children():
		if ch is ModalPanel and ch.has_method("on_settings_changed"):
			ch.on_settings_changed()
