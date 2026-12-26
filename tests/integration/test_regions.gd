extends "res://tests/test_case.gd"
## 지역 전환 골격 (ADR-011, T-E1-11). 실제 main.tscn에서 마을 ↔ 시험용 빈 지역을 오간다.

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_regions")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_regions_settings.cfg"
	_old_reduce = Settings.reduce_motion
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "지역시험", 2, {})
	main.enter_town()
	await _frames(3)


func after_all() -> void:
	Settings.reduce_motion = _old_reduce
	main.queue_free()
	await _frames(2)
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo
	Settings.config_path = _old_cfg


func _frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


## 전환이 끝날 때까지 기다린다(최대 300프레임). 멈추면 실패로 남기고 빠져나온다.
func _wait_idle(host: RegionHost, want: String) -> void:
	for i in 300:
		if not host.busy and (want == "" or host.current_id() == want):
			return
		await _frames(1)
	fail("전환이 끝나지 않음 busy=%s current=%s alpha=%.2f" % [host.busy, host.current_id(), host.fade_alpha()])


func _players() -> Array:
	return tree.get_nodes_in_group("player")


func test_01_starts_in_town() -> void:
	var host: RegionHost = main.regions
	eq(host.current_id(), "town")
	ok(host.current is TownRegion, "마을은 TownRegion으로 감쌈")
	ok(main.world == main.town_region.town, "main.world는 그대로 TownWorld")
	eq(_players().size(), 1, "플레이어 그룹에는 활성 지역 하나")
	var want := ["town", "home", "forest", "seashore"]
	# 모험 모드(A4)가 켜진 판(디버그 빌드)에는 모험 지도와 첫 세계 스테이지가 이어서 등록된다.
	if Adventure.enabled():
		want.append("adv_map")
		for isl in Content.adv_islands():   # W4 3D 탐험 섬, W5 섬마다 3D 보스 마당
			want.append(String(isl["id"]))
			want.append(IslandBossRegion.region_for(String(isl["id"])))
		for st in Content.adv_stages():
			want.append(String(st["id"]))
		want.append(MakerRegion.ID)   # M1 모험 섬 공방
	if TownTravel.enabled():   # S1 기차 타기 장면과 눈꽃 마을
		want.append(TrainRideRegion.ID)
		want.append(SnowTownRegion.ID)
		want.append(DesertTownRegion.ID)   # D1 사막 마을
		want.append(BalloonRideRegion.ID)   # C1 열기구 타기 장면과 구름 마을
		want.append(CloudTownRegion.ID)
		if not Content.town(SeaTownRegion.ID).is_empty():
			want.append(SubmarineRideRegion.ID)   # O1 잠수함 타기 장면과 바닷속 마을
			want.append(SeaTownRegion.ID)
		if not Content.town(DinoTownRegion.ID).is_empty():
			want.append(TimeMachineRideRegion.ID)   # J1 타임머신 장면과 쥐라기 마을
			want.append(DinoTownRegion.ID)
		if not Content.town(CaveTownRegion.ID).is_empty():
			want.append(TunnelRideRegion.ID)   # U1 지하터널 열차 장면과 땅속 마을
			want.append(CaveTownRegion.ID)
	eq(host.region_ids(), want, "보이는 지역 목록: 마을·내 집(E5)·초록 숲·바닷가(E7)·모험(A4)·섬(W4)·보스 마당(W5)·공방(M1)·기차·눈꽃 마을(S1)·사막 마을(D1)·열기구·구름 마을(C1)·잠수함·바닷속 마을(O1)·타임머신·쥐라기 마을(J1)·지하터널 열차·땅속 마을(U1)")
	ok(host.region_ids(true).has("test_empty"), "디버그 빌드에는 시험용 지역 등록")
	ok(not host.switch_to("town"), "같은 지역으로는 전환 안 함")
	ok(not host.switch_to("nowhere"), "모르는 지역은 거부")


func test_02_fade_switch_and_back() -> void:
	Settings.reduce_motion = false
	var host: RegionHost = main.regions
	var town_player: PlayerController = main.world.player
	var changed: Array = []
	var cb := func(id): changed.append(id)
	EventBus.region_changed.connect(cb)
	var t0 := Time.get_ticks_msec()
	host.switch_to("test_empty")
	ok(host.busy, "전환 중 표시")
	ok(not town_player.input_enabled, "전환 시작하자마자 입력 차단")
	ok(not host.switch_to("town"), "전환 중에는 다른 전환 거부")
	await _frames(2)
	ok(host.fade_alpha() > 0.0, "페이드 진행")
	await _wait_idle(host, "")
	var took := Time.get_ticks_msec() - t0
	ok(host.current is TestRegion, "시험용 지역으로 전환")
	eq(host.fade_alpha(), 0.0, "페이드 끝")
	ok(not main.town_region.visible, "마을은 숨김")
	eq(main.town_region.process_mode, Node.PROCESS_MODE_DISABLED, "마을은 멈춤")
	eq(_players().size(), 1, "플레이어 그룹에는 시험 지역 플레이어 하나")
	ok(_players()[0] == host.current.get_player(), "HUD가 쓰는 플레이어는 시험 지역 것")
	ok(host.current.get_rig().camera.current, "시험 지역 카메라 사용")
	ok(main.active_rig() == host.current.get_rig(), "카메라 버튼은 지금 지역 카메라")
	ok(host.current.get_player().global_position.distance_to(TestRegion.ORIGIN + Vector3(0, 0, 4)) < 0.6,
		"스폰 지점에 배치 %s" % host.current.get_player().global_position)
	ok(host.current.get_player().input_enabled, "전환 뒤 입력 다시 켜짐")
	ok(took < 1500, "페이드 포함 전환 %d ms (페이드 0.5초 포함)" % took)
	ok(host.last_build_ms < 1000.0, "지역 생성 %.1f ms ≤ 1초" % host.last_build_ms)
	eq(Game.state.world.region(), "town", "시험용 지역은 저장하지 않음")
	# 문으로 돌아오기: 플레이어를 문 앞으로 옮기고 HUD 버튼과 같은 경로로 상호작용
	var test_region = host.current
	var p: PlayerController = host.current.get_player()
	p.global_position = test_region.gate.global_position + Vector3(0, 0, 1.2)
	await _frames(3)
	ok(p.current_target() == test_region.gate, "문이 상호작용 대상 %s p=%s gate=%s" % [p.current_target(), p.global_position, test_region.gate.global_position])
	eq(main.hud._target.get("kind"), "gate", "HUD 버튼에 문 표시")
	main.hud._on_hint_pressed()
	await _wait_idle(host, "town")
	await _frames(2)
	ok(not is_instance_valid(test_region), "나온 지역은 해제")
	ok(main.town_region.visible, "마을 다시 보임")
	ok(town_player.input_enabled, "마을 입력 다시 켜짐")
	ok(main.world.rig.camera.current, "마을 카메라 복귀")
	eq(_players(), [town_player], "플레이어 그룹 복귀")
	eq(changed, ["test_empty", "town"], "region_changed 순서")
	EventBus.region_changed.disconnect(cb)


func test_03_reduce_motion_is_instant() -> void:
	Settings.reduce_motion = true
	var host: RegionHost = main.regions
	ok(host.switch_to("test_empty"), "전환 받아들임")
	ok(not host.busy, "움직임 줄이기: 같은 프레임에 끝")
	ok(host.current is TestRegion, "바로 전환")
	eq(host.fade_alpha(), 0.0, "페이드 없음")
	host.switch_to("town")
	ok(host.current is TownRegion and not host.busy, "바로 복귀")
	Settings.reduce_motion = false


func test_04_title_returns_to_town() -> void:
	var host: RegionHost = main.regions
	Settings.reduce_motion = true
	host.switch_to("test_empty")
	Settings.reduce_motion = false
	ok(host.current is TestRegion)
	main.show_title()
	await _frames(2)
	eq(host.current_id(), "town", "타이틀로 가면 마을로 복귀")
	ok(Game.repository.list_slots()[0].get("exists", false), "프로필은 저장되어 있음")


func test_05_stage_signal_while_away_is_safe() -> void:
	# 다른 지역에 있는 동안 마을이 진행 시그널을 받아도 오류가 없어야 한다.
	Game.load_profile(1)
	main.enter_town()
	await _frames(2)
	var host: RegionHost = main.regions
	Settings.reduce_motion = true
	host.switch_to("test_empty")
	EventBus.facility_stage_changed.emit("math", 1)
	EventBus.decor_changed.emit()
	await _frames(3)
	host.switch_to("town")
	Settings.reduce_motion = false
	await _frames(2)
	ok(host.current is TownRegion, "돌아옴(엔진 오류가 있으면 러너가 실패 처리)")
