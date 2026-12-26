extends Node
## 진입점. 3D 마을(배경으로 항상 존재)과 UI 계층, 화면 흐름(타이틀 → 슬롯 → 캐릭터 만들기 → 마을)을 관리한다.
## 게임 규칙은 autoload 서비스, 화면은 scripts/ui 아래 클래스가 맡는다(Presentation 계층).

var world: TownWorld          # 마을(1.x 동작 그대로). TownRegion이 감싼다.
var regions: RegionHost       # 지역 전환 (ADR-011)
var town_region: TownRegion
var resume: ResumeSpot        # 3.13.0: 마지막 마을과 자리에서 이어 하기
var updates: UpdateService    # 3.14.0: 새 버전 묻고 받기
var ui: CanvasLayer
var ui_root: Control
var screen_holder: Control
var modal_holder: Control
var hud: Hud
var minimap: MinimapHud   # N1: 오른쪽 아래 작은 지도
var toasts: ToastLayer
var current_screen: Control
## 큰 창이 열려 있는 동안 뒤의 3D 화면을 대신 보여 주는 정지 화면(드로우콜 R-15).
var backdrop: TextureRect
var world_frozen := false
var _freezing := false
const MIGRATION_FAILED_TEXT := "이 기록은 새 버전으로 옮기지 못했어요. 예전 기록은 안전하게 남아 있어요."
var in_town := false
## 모험 모드 손맛 확인용: 디버그 실행에서 `-- --adv-test`로 켜면 마을에 들어오자마자 시험 스테이지로 간다(한 번만).
var adv_test_on_enter := OS.is_debug_build() and "--adv-test" in OS.get_cmdline_user_args()
## A2 흐림이 시험 스테이지: 디버그 실행에서 `-- --adv-a2`로 켜면 마을에 들어오자마자 간다(한 번만).
var adv_a2_on_enter := OS.is_debug_build() and "--adv-a2" in OS.get_cmdline_user_args()
## A3 보스 시험 방: 디버그 실행에서 `-- --adv-boss`로 켜면 마을에 들어오자마자 간다(한 번만).
var adv_boss_on_enter := OS.is_debug_build() and "--adv-boss" in OS.get_cmdline_user_args()
var _title_spin := true
var _resume_t := 1.0
var _update_quiet := false


func _ready() -> void:
	var apply := UpdateApply.target_from(OS.get_cmdline_user_args())
	if apply != "":   # 3.14.0: 업데이트로 받은 새 실행 파일이 바꿔 끼우는 중(마을은 짓지 않는다)
		set_process(false)
		set_process_input(false)
		add_child(UpdateApply.new(apply))
		return
	Settings.apply_display()
	world = TownWorld.new()
	regions = RegionHost.new()
	add_child(regions)
	town_region = TownRegion.new(world)
	regions.add_resident(town_region)
	# 시험용 빈 지역: 디버그 빌드에서만 등록된다(배포 빌드에는 없음).
	regions.register("test_empty", func(): return TestRegion.new(), true)
	# 모험 모드 A1: 옆에서 보는 시험 스테이지(디버그 빌드에서만, 마을 입구 없음)
	regions.register(AdvTestStage.ID, func(): return StageRegion.new(AdvTestStage.data(), true), true)
	regions.register(AdvA2Stage.ID, func(): return StageRegion.new(AdvA2Stage.data(), true), true)
	regions.register(AdvA3Boss.ID, func(): return BossRegion.new(AdvA3Boss.data(), true), true)
	regions.register("home", func(): return HomeRegion.new(), false)
	# E7 지식 세계: regions.json의 지역마다 하나씩(들어갈 때 짓는다)
	for r in Content.regions():
		regions.register(String(r["id"]), func(): return KnowledgeRegion.new(r), false)
	# 모험 모드 A4: 모험 지도와 콘텐츠 스테이지(adventure 팩). Adventure.enabled()일 때 등록한다(2.1.0부터 배포 빌드에도).
	if Adventure.enabled():
		regions.register(AdventureMapRegion.ID, func(): return AdventureMapRegion.new(), false)
		# W4: 3D 탐험 섬(섬이 있는 세계는 모험 지도에서 섬으로 간다. 옆 시점 스테이지 지역은 기록·시험을 위해 그대로 둔다)
		for isl in Content.adv_islands():
			var iid := String(isl["id"])
			regions.register(iid, func(): return IslandRegion.new(Content.adv_island(iid)), false)
			# W5: 섬마다 3D 보스 마당
			regions.register(IslandBossRegion.region_for(iid), func(): return IslandBossRegion.new(Content.adv_island(iid)), false)
		for st in Content.adv_stages():
			var sid := String(st["id"])
			if String(st.get("kind", "stage")) == "boss":
				regions.register(sid, func(): return BossRegion.new(Adventure.region_data(sid), false), false)
			else:
				regions.register(sid, func(): return StageRegion.new(Adventure.region_data(sid), false), false)
		regions.register(MakerRegion.ID, func(): return MakerRegion.new(), false)   # M1 모험 섬 공방(맨 뒤에 더함)
	# S1: 마을 사이 기차(마을 목록이 두 곳 이상일 때). 기차 타기 장면과 눈꽃 마을은 들어갈 때 짓는다.
	if TownTravel.enabled():
		regions.register(TrainRideRegion.ID, func(): return TrainRideRegion.new(), false)
		if not Content.town(SnowTownRegion.ID).is_empty():
			regions.register(SnowTownRegion.ID, func(): return SnowTownRegion.new(), false)
		if not Content.town(DesertTownRegion.ID).is_empty():
			regions.register(DesertTownRegion.ID, func(): return DesertTownRegion.new(), false)
		if not Content.town(CloudTownRegion.ID).is_empty():   # C1: 열기구로 가는 구름 마을
			regions.register(BalloonRideRegion.ID, func(): return BalloonRideRegion.new(), false)
			regions.register(CloudTownRegion.ID, func(): return CloudTownRegion.new(), false)
		if not Content.town(SeaTownRegion.ID).is_empty():   # O1: 마인드 타운 항구에서 잠수함으로 가는 바닷속 마을
			regions.register(SubmarineRideRegion.ID, func(): return SubmarineRideRegion.new(), false)
			regions.register(SeaTownRegion.ID, func(): return SeaTownRegion.new(), false)
		if not Content.town(DinoTownRegion.ID).is_empty():   # J1: 마인드 타운 타임머신 정류장에서 타임머신으로 가는 쥐라기 마을
			regions.register(TimeMachineRideRegion.ID, func(): return TimeMachineRideRegion.new(), false)
			regions.register(DinoTownRegion.ID, func(): return DinoTownRegion.new(), false)
		if not Content.town(CaveTownRegion.ID).is_empty():   # U1: 마인드 타운 지하철역에서 지하터널 열차로 가는 땅속 마을
			regions.register(TunnelRideRegion.ID, func(): return TunnelRideRegion.new(), false)
			regions.register(CaveTownRegion.ID, func(): return CaveTownRegion.new(), false)
	EventBus.region_changed.connect(_on_region_changed)
	resume = ResumeSpot.new(regions)
	add_child(resume)
	updates = UpdateService.new()
	add_child(updates)
	updates.found.connect(_on_update_found)
	updates.restarting.connect(Game.request_quit)
	ui = CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	ui_root = Control.new()
	ui_root.name = "UiRoot"
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.theme = UiTheme.build()
	ui.add_child(ui_root)
	backdrop = TextureRect.new()
	backdrop.name = "FrozenWorld"
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_SCALE
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.visible = false
	ui_root.add_child(backdrop)
	screen_holder = _layer("Screens")
	var hud_holder := _layer("HudLayer")
	modal_holder = _layer("Modals")
	var toast_holder := _layer("Toasts")
	toast_holder.z_index = 10   # 창 안에서 z를 올린 글씨(상점 카드)보다 알림이 위에 오게
	hud = Hud.new()
	hud.visible = false
	hud_holder.add_child(hud)
	hud.menu_requested.connect(open_menu)
	hud.camera_requested.connect(_on_camera_requested)
	minimap = MinimapHud.new()
	minimap.visible = false
	minimap.source = func(): return regions.current if regions else null
	minimap.expand_requested.connect(open_region_map)
	hud_holder.add_child(minimap)
	toasts = ToastLayer.new()
	toast_holder.add_child(toasts)
	EventBus.open_facility.connect(_on_open_facility)
	EventBus.talk_to_npc.connect(_on_talk)
	EventBus.request_screen.connect(_on_request_screen)
	EventBus.region_travel_requested.connect(_on_travel)
	EventBus.open_marker.connect(_on_open_marker)
	EventBus.open_station.connect(_on_open_station)
	EventBus.open_harbor.connect(_on_open_harbor)
	EventBus.open_timeport.connect(_on_open_timeport)
	EventBus.open_balloonport.connect(_on_open_balloonport)
	EventBus.open_tunnelport.connect(_on_open_tunnelport)
	EventBus.open_town_play.connect(_on_open_town_play)
	EventBus.town_story.connect(_on_town_story)
	EventBus.region_changed.connect(_on_region_for_towns)
	EventBus.talk_to_resident.connect(_on_talk_resident)
	EventBus.settings_changed.connect(_on_settings_changed)
	EventBus.save_recovered.connect(func(s): EventBus.toast.emit("슬롯 %d 저장 파일에 문제가 있어 백업에서 되살렸어요." % s, "info"))
	EventBus.leveled_up.connect(func(l): EventBus.toast.emit("레벨 업! 레벨 %d 달성!" % l, "level"))
	EventBus.facility_stage_changed.connect(_on_stage_changed)
	EventBus.town_grade_changed.connect(func(g): EventBus.toast.emit("마을 등급이 올랐어요: %s" % g["name"], "level"))
	EventBus.quest_story_ready.connect(func(): _show_story.call_deferred())
	EventBus.project_result_ready.connect(func(): _show_story.call_deferred())
	EventBus.codex_unlocked.connect(func(id): EventBus.toast.emit("새 도감 카드: %s" % Content.codex_entry(id).get("title", ""), "codex"))
	show_title()
	_after_title(OS.get_cmdline_user_args())


## 처음 화면이 뜬 뒤 한 번: 점검 실행이면 점검만, 아니면 지난 업데이트 뒤처리와 새 버전 묻기(3.14.0).
func _after_title(args: PackedStringArray) -> void:
	if "--smoke-test" in args:
		_smoke_test.call_deferred()
		return
	if UpdateApply.DONE_ARG in args:
		EventBus.toast.emit("새 버전으로 바꿨어요(%s). 기록은 그대로예요!" % Game.app_version(), "info")
	elif UpdateApply.FAILED_ARG in args:
		_update_quiet = true   # 방금 안 된 것을 창으로 또 권하지 않는다(단추는 보인다)
		EventBus.toast.emit("새 버전으로 바꾸지 못했어요. 게임 창이 하나인지, 저장 공간이 넉넉한지 보고 다시 해 보세요.", "warn")
	updates.clean_leftovers()
	updates.check_once()


## 배포 빌드 점검용(`MindQuest.exe -- --smoke-test`). 저장 파일은 만들지 않고 읽기만 한다.
func _smoke_test() -> void:
	for i in 30:
		await get_tree().process_frame
	var problems: Array = []
	if not Content.load_errors.is_empty():
		problems.append("content: %s" % [Content.load_errors])
	if Content.core_facilities().size() != 6:
		problems.append("core facilities %d" % Content.core_facilities().size())
	# 검수 전 지역 팩을 뺀 빌드(2.0.0)는 지역이 없어도 정상이다. 팩이 있으면 두 지역이 다 서야 한다.
	if Content.has_pack("knowledge_world"):
		for rid in ["forest", "seashore"]:
			if not regions.has_region(rid) or Content.region(rid).get("markers", []).size() < 10:
				problems.append("region %s" % rid)
	elif not Content.regions().is_empty():
		problems.append("regions without knowledge_world pack")
	if Content.question_count() < 1300:
		problems.append("questions %d" % Content.question_count())
	for n in Audio.SFX + Audio.MUSIC:
		if not Audio.has_stream(n):
			problems.append("audio missing " + n)
	# R1(3.5.0): 마을 건물은 core 6곳 + 영어 회관처럼 마을에 서는 시설 수와 같아야 한다.
	var sites := world.find_children("*", "FacilitySite", true, false).size()
	if sites != Content.town_facilities().size() or sites < 6:
		problems.append("facility sites %d" % sites)
	if not (current_screen is TitleScreen):
		problems.append("title screen not shown")
	if regions.current_id() != "town":
		problems.append("region %s" % regions.current_id())
	if not OS.is_debug_build() and regions.has_region("test_empty"):
		problems.append("test region in release build")
	# A6(2.1.0): 모험 모드. 세 세계 12스테이지(보스 3)가 읽히고, 지도·스테이지 지역이 서고, 마을 모험 문이 있어야 한다.
	# 숨은 시험 방(adv_test·adv_a2·adv_a3_boss)은 배포 빌드에 없어야 한다.
	var adv_stages := 0
	var adv_bosses := 0
	if not Adventure.enabled():
		problems.append("adventure disabled")
	else:
		if Content.adv_worlds().size() != 3:
			problems.append("adventure worlds %d" % Content.adv_worlds().size())
		if not regions.has_region(AdventureMapRegion.ID):
			problems.append("adventure map region")
		for st in Content.adv_stages():
			var sid := String(st["id"])
			adv_stages += 1
			if String(st.get("kind", "stage")) == "boss":
				adv_bosses += 1
			if not regions.has_region(sid):
				problems.append("adventure region %s" % sid)
			var g := StageGrid.parse(st.get("rows", []))
			if g.width < 10 or not g.errors.is_empty():
				problems.append("adventure map %s %s" % [sid, g.errors])
		for isl in Content.adv_islands():
			if not regions.has_region(String(isl["id"])):
				problems.append("island region %s" % isl["id"])
			if not regions.has_region(IslandBossRegion.region_for(String(isl["id"]))):
				problems.append("island boss region %s" % isl["id"])
		if Content.adv_islands().size() != 3:
			problems.append("adventure islands %d" % Content.adv_islands().size())
		if adv_stages != 12 or adv_bosses != 3:
			problems.append("adventure stages %d bosses %d" % [adv_stages, adv_bosses])
		if world.adv_gate == null or not is_instance_valid(world.adv_gate):
			problems.append("adventure gate")
	if not OS.is_debug_build():
		for rid in [AdvTestStage.ID, AdvA2Stage.ID, AdvA3Boss.ID]:
			if regions.has_region(rid):
				problems.append("adventure test region %s in release build" % rid)
	print("SMOKE facilities=%d topics=%d questions=%d renderer=%s regions=%s packs=%s debug=%s" % [Content.facilities().size(), Content.all_topics().size(), Content.question_count(), RenderingServer.get_current_rendering_method(), regions.region_ids(true), Content.pack_ids(), OS.is_debug_build()])
	print("SMOKE adventure version=%s worlds=%d stages=%d bosses=%d islands=%d" % [Game.app_version(), Content.adv_worlds().size(), adv_stages, adv_bosses, Content.adv_islands().size()])
	print("SMOKE " + ("PASS" if problems.is_empty() else "FAIL " + str(problems)))
	Audio.shutdown()
	await get_tree().create_timer(0.15).timeout
	get_tree().quit(0 if problems.is_empty() else 1)


## Q1: 키보드로 고르기 시작하면 포커스 고리를 보이고, 마우스를 누르면 숨긴다(UiTheme.keyboard_focus).
## 방향 키와 Space는 걷기·점프에도 쓰므로 창이 열려 있을 때만 센다.
const FOCUS_KEYS := [KEY_TAB, KEY_ENTER, KEY_KP_ENTER]
const FOCUS_KEYS_IN_PANEL := [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_SPACE]


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if k in FOCUS_KEYS or (k in FOCUS_KEYS_IN_PANEL and top_modal() != null):
			UiTheme.set_keyboard_focus(true)
	elif event is InputEventMouseButton and event.pressed:
		UiTheme.set_keyboard_focus(false)
	elif event is InputEventJoypadButton and event.pressed:
		UiTheme.set_keyboard_focus(true)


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
	_resume_t -= delta
	if _resume_t <= 0.0:
		_resume_t = 1.0
		resume.check_moved()


# ------------------------------------------------------------ screens

func _set_screen(s: Control) -> void:
	close_all_modals()
	if current_screen:
		current_screen.queue_free()
	current_screen = s
	if s:
		screen_holder.add_child(s)


func show_title() -> void:
	if in_town:
		resume.capture()   # 마을로 돌아가기 전에 지금 자리를 적는다(아래 Game.unload가 저장)
	resume.active = false
	_late_travel = []
	_back_to_town()
	if Game.has_profile():
		Game.unload()
	in_town = false
	hud.visible = false
	_update_minimap()
	world.refresh_all()
	world.set_input_enabled(false)
	world.player.global_position = TownWorld.SPAWN
	world.rig.zoom = 30.0
	Audio.play_scene("title")
	var t := TitleScreen.new()
	t.start_pressed.connect(show_slots)
	t.settings_pressed.connect(func(): open_modal(SettingsPanel.new()))
	t.quit_pressed.connect(Game.request_quit)
	t.update_pressed.connect(open_update)
	t.update_version = String(updates.info.get("version", ""))
	_set_screen(t)


## 3.14.0: 새 버전이 있으면 처음 화면에 단추를 두고 창을 연다. 이미 놀이를 시작했거나 다른 창을 보고 있으면 끼어들지 않는다.
func _on_update_found() -> void:
	var t := current_screen as TitleScreen
	if t == null:
		return
	t.update_version = String(updates.info["version"])
	t.rebuild()
	if top_modal() == null and not _update_quiet:
		open_update()


func open_update() -> void:
	if not current_screen is TitleScreen or updates.info.is_empty():
		return
	var p := UpdatePanel.new()
	p.updates = updates
	open_modal(p)


func show_slots() -> void:
	# Q4: 저장 칸이 모두 비었으면(처음 실행) 칸 고르기를 건너뛰고 1번 칸 만들기로 간다.
	if all_slots_empty():
		_show_create(1, show_title)
		return
	var s := SlotScreen.new()
	s.slot_chosen.connect(_on_slot_chosen)
	s.back_pressed.connect(show_title)
	_set_screen(s)


func _on_slot_chosen(slot: int, exists: bool) -> void:
	if exists:
		if Game.load_profile(slot):
			enter_town()
		elif Game.last_load_error.begins_with("migration"):
			EventBus.toast.emit(MIGRATION_FAILED_TEXT, "warn")
		else:
			EventBus.toast.emit("저장 파일을 열 수 없어요. 다른 칸을 골라 주세요.", "warn")
	else:
		_show_create(slot, show_slots)


func all_slots_empty() -> bool:
	for s in Game.repository.list_slots():
		if bool(s.get("exists", false)):
			return false
	return true


func _show_create(slot: int, back: Callable) -> void:
	var c := CreateScreen.new()
	c.slot = slot
	c.created.connect(func(): enter_town())
	c.back_pressed.connect(back)
	_set_screen(c)


func enter_town() -> void:
	resume.active = false
	_set_screen(null)
	_back_to_town()
	in_town = true
	world.refresh_all()
	world.player.global_position = TownWorld.SPAWN
	world.rig.zoom = CameraRig.ZOOM_DEFAULT
	world.rig.yaw_deg = 45.0
	world.set_input_enabled(true)
	var at := resume.restore()
	resume.active = true
	hud.visible = _hud_wanted()
	hud.refresh()
	_update_minimap()
	if regions.current_id() == "town":   # 다른 곳에서 이어 하면 region_changed가 그곳 음악을 튼다
		Audio.play_scene("town")
	if not Game.tutorial_done() and regions.current_id() == "town":   # 미미는 마을에 있다
		EventBus.toast.emit("안내 로봇 미미가 기다려요! 느낌표(!)가 있는 미미를 클릭해 보세요.", "info")
	else:
		EventBus.toast.emit("다시 만나서 반가워요, %s!" % Game.nickname(), "info")
	if at != "" and at != "town":
		EventBus.toast.emit("지난번에 있던 %s에서 이어서 시작해요." % ResumeSpot.place_name(at), "info")
	# 버전 업데이트 안내(기록 옮김·읽기 전용·예전 버전에서 더 플레이함)는 한 번만 보여 준다.
	for text in Game.take_notices():
		EventBus.toast.emit(text, "info")
	_show_story.call_deferred()
	if adv_test_on_enter and regions.has_region(AdvTestStage.ID):
		adv_test_on_enter = false
		regions.switch_to.call_deferred(AdvTestStage.ID)
	elif adv_a2_on_enter and regions.has_region(AdvA2Stage.ID):
		adv_a2_on_enter = false
		regions.switch_to.call_deferred(AdvA2Stage.ID)
	elif adv_boss_on_enter and regions.has_region(AdvA3Boss.ID):
		adv_boss_on_enter = false
		regions.switch_to.call_deferred(AdvA3Boss.ID)


# ------------------------------------------------------------ modals

func open_modal(panel: ModalPanel) -> ModalPanel:
	modal_holder.add_child(panel)
	panel.closed.connect(_on_modal_closed.bind(panel))
	_update_modal_state()
	if panel.freeze_world:
		_freeze_world()
	return panel


func _wants_frozen_world() -> bool:
	if not in_town:
		return false
	for ch in modal_holder.get_children():
		if ch is ModalPanel and not ch.is_queued_for_deletion() and (ch as ModalPanel).freeze_world:
			return true
	return false


## 큰 창 뒤의 마을은 어두운 막에 가려 움직임이 거의 보이지 않는데도 매 프레임 수백 번 그려진다.
## 창을 연 뒤 UI를 뺀 3D 화면을 한 번 찍어 그림으로 깔고, 창이 닫힐 때까지 3D 그리기를 멈춘다.
## 찍는 한 프레임 동안만 UI를 투명하게 한다(창은 원래 짧게 나타나는 효과가 있다).
## 숨기지 않고 투명하게 하는 까닭: 숨기면 키보드 초점이 풀린다.
func _freeze_world() -> void:
	if world_frozen or _freezing or DisplayServer.get_name() == "headless":
		return
	_freezing = true
	ui_root.modulate.a = 0.0
	await RenderingServer.frame_post_draw
	ui_root.modulate.a = 1.0
	_freezing = false
	if not _wants_frozen_world() or not is_inside_tree():
		return
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return
	backdrop.texture = ImageTexture.create_from_image(img)
	backdrop.visible = true
	get_viewport().disable_3d = true
	world_frozen = true


func _unfreeze_world() -> void:
	if not world_frozen:
		return
	get_viewport().disable_3d = false
	backdrop.visible = false
	backdrop.texture = null
	world_frozen = false


func _on_modal_closed(_panel: ModalPanel) -> void:
	_update_modal_state.call_deferred()
	_show_story.call_deferred()


## 퀘스트 이야기 대사(E3)는 다른 창이 모두 닫혔을 때 하나씩 띄운다(공부·대화 중에는 기다린다).
## 프로젝트 발표(E4)는 이야기보다 먼저 띄운다(발표 대사와 자기 평가).
func _show_story() -> void:
	if not in_town or top_modal():
		return
	if Projects.has_result():
		var pp := ProjectPresentPanel.new()
		pp.project_id = Projects.take_result()
		open_modal(pp)
		return
	if not Quests.has_story():
		return
	var p := QuestStoryPanel.new()
	p.story = Quests.take_story()
	open_modal(p)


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


## 모험 스테이지(StageRegion)에서는 마을 HUD를 숨긴다. 스테이지는 자기 화면 버튼을 쓴다.
func _hud_wanted() -> bool:
	return not (regions.current is StageRegion or regions.current is AdventureMapRegion or regions.current is IslandRegion \
		or regions.current is IslandBossRegion or regions.current is MakerRegion or regions.current is TrainRideRegion or regions.current is BalloonRideRegion or regions.current is SubmarineRideRegion or regions.current is TimeMachineRideRegion or regions.current is TunnelRideRegion)


func _on_region_changed(_id: String) -> void:
	if in_town:
		hud.visible = top_modal() == null and _hud_wanted()
	_update_minimap()


func _update_modal_state() -> void:
	var open := top_modal() != null
	EventBus.ui_modal_changed.emit(open)
	if in_town and regions.current:
		regions.current.set_input_enabled(not open)
	hud.set_menu_enabled(not open)
	# 창이 열려 있는 동안 HUD는 어두운 막 뒤에 가려져 쓸 수 없다. 그리지 않는다(드로우콜 R-15).
	if in_town:
		hud.visible = not open and _hud_wanted()
	_update_minimap()
	if not open and not _late_travel.is_empty():
		_run_late_travel.call_deferred()
	if not _wants_frozen_world():
		_unfreeze_world()


## N1: 작은 지도는 지도를 주는 지역(마을·숲·바닷가·탐험 섬)에서, 창이 없을 때만 보인다(창 뒤에 그리지 않음, R-15).
func _update_minimap() -> void:
	if minimap == null:
		return
	var on := in_town and top_modal() == null and regions != null and not regions.busy and minimap.available()
	minimap.visible = on
	if on:
		minimap.refresh_now()


## N1: 작은 지도의 "확대" → 지금 지역 전체 지도(마을이면 가방의 마을 지도와 같은 창).
func open_region_map() -> void:
	if not in_town or top_modal() or regions == null or regions.current == null:
		return
	var p: RegionMapPanel = MapPanel.new() if regions.current is TownRegion else RegionMapPanel.new()
	p.region = regions.current
	open_modal(p)


func open_menu(id: String) -> void:
	if not in_town or not Game.has_profile():
		return
	if top_modal():
		return
	match id:
		"bag":
			var bag := BagPanel.new()
			bag.host = self
			open_modal(bag)
		"shop":
			open_modal(ShopPanel.new())
		"missions":
			open_modal(MissionsPanel.new())
		"quests":
			open_modal(QuestPanel.new())
		"projects":
			var pj := ProjectPanel.new()
			pj.host = self
			open_modal(pj)
		"design_tasks":
			open_modal(DesignTasksPanel.new())   # Q5
		"codex":
			open_modal(CodexPanel.new())
		"achievements":
			open_modal(AchievementsPanel.new())
		"progress":
			open_modal(ProgressPanel.new())
		"town":
			open_modal(TownPanel.new())
		"settings":
			var sp := SettingsPanel.new()
			sp.in_game = true
			sp.to_title.connect(show_title)
			open_modal(sp)


## 화면의 카메라 버튼(왼쪽/오른쪽 회전, 크게/작게)
func _on_camera_requested(action: String) -> void:
	var rig := active_rig()
	if not in_town or top_modal() or rig == null:
		return
	match action:
		"rotate_left":
			rig.rotate_by(-90)
		"rotate_right":
			rig.rotate_by(90)
		"zoom_in":
			rig.zoom_by(-3)
		"zoom_out":
			rig.zoom_by(3)


## 지금 지역의 카메라(마을이면 world.rig).
func active_rig() -> CameraRig:
	return regions.current.get_rig() if regions and regions.current else null


## 마을이 아닌 지역에 있으면 페이드 없이 마을로 돌아온다(타이틀·불러오기 때).
func _back_to_town() -> void:
	if regions and regions.current_id() != "town":
		regions.switch_to("town", "", true)


## 3.15.0: 탈것 장면이 끝나는 순간 창(가방·이야기)이 열려 있으면, 창을 닫은 뒤 도착 마을로 간다(장면에 갇히지 않게).
var _late_travel: Array = []


func _on_travel(region_id: String, gate: String) -> void:
	if not in_town:
		return
	if top_modal():
		if regions.current_id() in ToastLayer.RIDE_REGIONS:
			_late_travel = [region_id, gate]
		return
	_late_travel = []
	regions.switch_to(region_id, gate)


func _run_late_travel() -> void:
	if _late_travel.is_empty() or top_modal():
		return
	var go := _late_travel
	_late_travel = []
	if in_town and regions.current_id() in ToastLayer.RIDE_REGIONS:
		regions.switch_to(String(go[0]), String(go[1]))


## S1: 기차역 "어디로 갈까요?" 창.
func _on_open_station(town_id: String) -> void:
	if not in_town or top_modal():
		return
	var p := TravelPanel.new()
	p.from_town = town_id
	open_modal(p)


## O1: 마인드 타운 잠수함 항구(같은 창, 제목만 "잠수함 항구").
func _on_open_harbor(town_id: String) -> void:
	if not in_town or top_modal():
		return
	var p := TravelPanel.new()
	p.from_town = town_id
	p.via = "harbor"
	open_modal(p)


## J1: 마인드 타운 타임머신 정류장(같은 창, 제목만 "타임머신 정류장").
func _on_open_timeport(town_id: String) -> void:
	if not in_town or top_modal():
		return
	var p := TravelPanel.new()
	p.from_town = town_id
	p.via = "timeport"
	open_modal(p)


## 3.12.1: 마인드 타운 열기구 정류장(같은 창, 열기구로 가는 구름 마을만).
func _on_open_balloonport(town_id: String) -> void:
	if not in_town or top_modal():
		return
	var p := TravelPanel.new()
	p.from_town = town_id
	p.via = "balloonport"
	open_modal(p)


## U1(3.15.0): 마인드 타운 지하철역(같은 창, 지하터널 열차로 가는 땅속 마을만).
func _on_open_tunnelport(town_id: String) -> void:
	if not in_town or top_modal():
		return
	var p := TravelPanel.new()
	p.from_town = town_id
	p.via = "tunnelport"
	open_modal(p)


## S4: 다른 마을 놀이 창(눈사람 꾸미기·고드름 실로폰).
func _on_open_town_play(town_id: String, kind: String) -> void:
	if not in_town or top_modal():
		return
	if kind == "snowman":
		var p := SnowmanPanel.new()
		p.town_id = town_id
		open_modal(p)
	elif kind == "icicle":
		open_modal(IciclePanel.new())
	elif kind == "bottle":   # D3 사막 마을 놀이
		var b := SandBottlePanel.new()
		b.town_id = town_id
		open_modal(b)
	elif kind == "waterway":
		var w := WaterwayPanel.new()
		w.town_id = town_id
		open_modal(w)
	elif kind == "jars":
		open_modal(JarPanel.new())
	elif kind.begins_with("decor:"):   # C3 구름 마을 꾸미기 자리
		var d := CloudDecorPanel.new()
		d.town_id = town_id
		d.index = clampi(int(kind.trim_prefix("decor:")), 0, CloudDecorRules.SLOTS - 1)
		open_modal(d)


## S5: 다른 마을에 내리면 방문을 세고, 처음 온 날에는 안내 곰이 마을 이야기를 들려준다.
func _on_region_for_towns(region_id: String) -> void:
	var tw := Content.town_for_region(region_id)
	if tw.is_empty() or String(tw.get("region", "")) == "town" or not Game.has_profile():
		return
	var tid := String(tw["id"])
	Game.add_stat(tid.trim_suffix("_town") + "_visits")
	if not Game.state.towns.seen(tid, "arrived"):
		_tell_arrival.call_deferred(tid)


func _tell_arrival(tid: String) -> void:
	for i in 240:
		if not regions.busy:
			break
		await get_tree().process_frame
	for i in 20:   # 마을이 한 번 다 그려진 뒤에 창을 연다(얼굴 그림을 화면이 바뀌는 순간에 찍지 않게)
		await get_tree().process_frame
	if not is_inside_tree() or Content.town_for_region(regions.current_id()).get("id", "") != tid:
		return
	TownTravel.mark(tid, "arrived")
	EventBus.town_story.emit(tid, TownTravel.guide_of(tid), "arrive")


func _on_town_story(town_id: String, person_id: String, key: String) -> void:
	if not in_town or person_id == "":
		return
	if top_modal():
		close_all_modals()
	var p := ResidentPanel.new()
	p.town_id = town_id
	p.person_id = person_id
	p.story_key = key
	open_modal(p)


## S2: 다른 마을 사람과 이야기.
func _on_talk_resident(town_id: String, person_id: String) -> void:
	if not in_town or top_modal():
		return
	var p := ResidentPanel.new()
	p.town_id = town_id
	p.person_id = person_id
	open_modal(p)


func _on_open_marker(region_id: String, marker_id: String) -> void:
	if not in_town or top_modal():
		return
	var p := MarkerCardPanel.new()
	p.region_id = region_id
	p.marker_id = marker_id
	open_modal(p)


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
	elif screen == "creations" or screen.begins_with("creations_pick:"):
		var cp := CreationsPanel.new()
		cp.host = self
		cp.pick_key = screen.substr(len("creations_pick:")) if screen.begins_with("creations_pick:") else ""
		open_modal(cp)
	elif screen == "build_shop" and regions.current is HomeRegion:
		var bs := BuildShopPanel.new()
		bs.region = regions.current
		open_modal(bs)
	elif screen.begins_with("portals:") and regions.current is HomeRegion:
		var pp := PortalPanel.new()
		pp.region = regions.current
		var xyz := screen.substr(len("portals:")).split(",")
		if xyz.size() == 3:
			pp.from_cell = Vector3i(int(xyz[0]), int(xyz[1]), int(xyz[2]))
		open_modal(pp)
	elif screen == "guide_replay":
		# Q4: 설정 "안내 다시 보기" — 미미의 전체 안내를 다시 본다(기록은 바꾸지 않음)
		var dp := DialoguePanel.new()
		dp.npc_id = "npc_mimi"
		dp.replay = true
		open_modal(dp)
	elif screen.begins_with("creation:"):
		var vp := CreationViewPanel.new()
		vp.creation_id = screen.substr(len("creation:"))
		open_modal(vp)
	else:
		open_menu(screen)


func _on_stage_changed(facility_id: String, stage: int) -> void:
	var f := Content.facility(facility_id)
	var msg: String = ["", "%s에 불이 켜졌어요!", "%s에 꽃과 깃발이 생겼어요!", "%s 완전 복구! 지붕 장식이 반짝여요!"][clampi(stage, 0, 3)]
	if String(f.get("region", "")) == "dino_town":   # J2: 쥐라기에는 꽃이 아직 없다. 배움터 단계 글(DinoSite)과 같은 말로
		msg = ["", "%s에 새싹이 돋았어요!", "%s에 덩굴 등불이 켜졌어요!", "%s 완전 복구! 알 등불이 반짝여요!"][clampi(stage, 0, 3)]
	elif String(f.get("region", "")) == "cave_town":   # U2: 땅속 배움터 단계 글(CaveSite)과 같은 말로
		msg = ["", "%s에 등불이 켜졌어요!", "%s에 수정이 자랐어요!", "%s 완전 복구! 보석처럼 반짝여요!"][clampi(stage, 0, 3)]
	if msg != "":
		EventBus.toast.emit(msg % f.get("name", ""), "level")


## 글자 크기·고대비가 바뀌면 테마를 다시 만들고 화면을 새로 그린다.
func _on_settings_changed() -> void:
	ui_root.theme = UiTheme.build()
	MeshKit.rescale_labels(get_tree())   # Q4: 월드 글자도 큰 글자 설정을 따른다
	hud.rebuild()
	if current_screen and current_screen.has_method("rebuild"):
		current_screen.rebuild()
	for ch in modal_holder.get_children():
		if ch is ModalPanel:
			(ch as ModalPanel).restyle_frame()
		if ch is ModalPanel and ch.has_method("on_settings_changed"):
			ch.on_settings_changed()
