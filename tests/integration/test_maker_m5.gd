extends "res://tests/test_case.gd"
## M5 공방 나누기(docs/maker/PLAN_MAKER.md §6·§7, OD-M02·M03·M07·M08 A)를 실제 main.tscn에서 본다.
## 2번 칸 아이가 만든 완성 섬 → 1번 칸의 "같은 컴퓨터 친구 섬"(읽기만) → 놀고 처음 깨면 10코인(하루 3번) →
## 내 섬을 섬 파일로 내보내기 → 파일 가져오기(검사: 내 섬·완성 안 함·망가짐·확장자·크기·같은 섬·30개) → 받은 섬 놀기·지우기 → 끌어 놓기.

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false
var out_dir := "user://test_maker_m5_out"
var friend_path := ""


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_maker_m5")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	DirAccess.make_dir_recursive_absolute(out_dir)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_maker_m5_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = true
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	# 2번 칸: 친구가 섬 둘(완성 하나, 미완성 하나)
	Game.new_profile(2, "하랑", 2, {})
	Game.complete_tutorial()
	Game.state.adventure.record_clear("w1_s1", {})
	var a := _make_island([7, 8, 9], true)
	_make_island([1, 1, 1], false)
	friend_path = Game.repository.maker_store().path_for(2, a)
	Game.save_now()
	Game.unload()
	# 1번 칸: 나
	Game.new_profile(1, "나", 2, {})
	Game.complete_tutorial()
	Game.state.adventure.open_world("w1")
	Game.state.adventure.record_clear("w1_s1", {})
	main.enter_town()
	await _frames(3)


func after_all() -> void:
	var host: RegionHost = main.regions
	main.close_all_modals()
	if host.current_id() != "town":
		host.switch_to("town", "", true)
	main.queue_free()
	await _frames(2)
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	var d := DirAccess.open(out_dir)
	if d:
		for f in d.get_files():
			DirAccess.remove_absolute(out_dir.path_join(f))
	DirAccess.remove_absolute(out_dir)
	Game.repository = _old_repo
	Settings.config_path = _old_cfg
	Settings.reduce_motion = _old_reduce


func _frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


func _phys(n: int = 1) -> void:
	for i in n:
		await tree.physics_frame


func _wait_idle() -> void:
	for i in 240:
		if not main.regions.busy:
			return
		await tree.process_frame


func _mk() -> MakerRegion:
	return main.regions.current as MakerRegion


func _find(n: Node, nm: String) -> Node:
	return n.find_child(nm, true, false)


## 지금 칸에 섬 하나(시작·도착, cleared면 완성 표시)
func _make_island(title: Array, cleared: bool) -> String:
	var r: Dictionary = Maker.create(0, MakerCatalog.GROUND_FLAT, 0, title)
	var m: MakerMap = r["map"]
	m.pieces.append({"k": MakerCatalog.P_START, "a": [3, 2, 3], "b": [3, 2, 3], "n": 0})
	m.pieces.append({"k": MakerCatalog.P_GOAL, "a": [20, 2, 20], "b": [20, 2, 20], "n": 0})
	m.cleared = cleared
	eq(Maker.save_map(String(r["id"]), m), "")
	return String(r["id"])


func _write(path: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func test_01_same_pc_friend() -> void:
	await _wait_idle()
	main.regions.switch_to(MakerRegion.ID, "from_town", true)
	await _frames(3)
	await _wait_idle()
	var r := _mk()
	var fr: Array = Maker.friend_islands()
	eq(fr.size(), 1, "2번 칸의 완성 섬 하나만(미완성은 안 보임)")
	eq(int(fr[0]["slot"]), 2)
	eq(String(fr[0]["title"]), MakerCatalog.title_text([7, 8, 9]))
	(_find(r.ui, "ListTab_friends") as Button).pressed.emit()
	await _frames(1)
	ok(_find(r.ui, "ImportIsland") != null, "섬 파일 가져오기 단추")
	var row := _find(r.ui, "Friend_slot2_isle_001")
	ok(row != null, "같은 컴퓨터 친구 섬 줄")
	var labels := row.find_children("*", "Label", true, false)
	var texts := ""
	for l in labels:
		texts += (l as Label).text + " "
	ok(texts.contains("2번 칸 친구의 섬"), texts)
	ok(not texts.contains("하랑"), "만든 아이 별명은 안 보임(OD-M07)")
	ok(not texts.contains("깼어요"))
	# 놀기 → 끝까지 → 10코인
	var coins := Game.coins()
	(row.find_child("PlayFriend", true, false) as Button).pressed.emit()
	await _frames(2)
	ok(r.play != null and r.play_mode == "play", "친구 섬 놀기")
	ok(not r.friend.is_empty())
	r.play.player.teleport_local(Vector3(20.5, 2, 20.5))
	await _phys(4)
	ok(r.play.done)
	eq(int(r.play_result.get("coins", -1)), MakerCatalog.FRIEND_COINS)
	eq(Game.coins(), coins + MakerCatalog.FRIEND_COINS, "처음 깨면 10코인")
	(_find(r.play, "PlayBack") as Button).pressed.emit()
	await _frames(2)
	eq(r.screen, "list")
	ok(r.friend.is_empty() and r.map == null)
	# 다시 깨도 코인 없음, 2번 칸 섬 파일은 그대로
	var before_bytes := FileAccess.get_file_as_bytes(friend_path)
	eq(r.play_friend("slot2:isle_001"), "")
	r.play.player.teleport_local(Vector3(20.5, 2, 20.5))
	await _phys(4)
	eq(int(r.play_result.get("coins", -1)), 0, "두 번째는 코인 없음")
	r.stop_play()
	await _frames(1)
	eq(FileAccess.get_file_as_bytes(friend_path), before_bytes, "친구 섬은 읽기만")
	r.ui.list_tab = "friends"
	r.ui.show_list()
	await _frames(1)
	var t2 := ""
	for l in _find(r.ui, "Friend_slot2_isle_001").find_children("*", "Label", true, false):
		t2 += (l as Label).text
	ok(t2.contains("깼어요"), "깬 표시")


func test_02_daily_limit() -> void:
	var c0 := Game.coins()
	var res: Array = []
	for i in 4:
		res.append(Maker.reward_friend("%064x" % (i + 1)))
	# 오늘 이미 하나(10) 받았으므로 둘 더 받고, 넷째·다섯째는 한도(-1)
	eq(res, [MakerCatalog.FRIEND_COINS, MakerCatalog.FRIEND_COINS, -1, -1], "하루 3번까지")
	eq(Game.coins(), c0 + MakerCatalog.FRIEND_COINS * 2)
	eq(Maker.reward_friend("%064x" % 1), 0, "받은 섬은 다시 없음")
	ok(Game.state.maker.played("%064x" % 3) and not Game.state.maker.paid("%064x" % 3), "한도 날 깬 섬은 아직 안 받음(다른 날 받음)")
	eq(Maker.reward_friend("not-a-hash"), 0)
	# 기록은 500개까지만
	for i in 520:
		Game.state.maker.mark_played("%064x" % (5000 + i), Maker.PLAYED_KEEP)
	ok(not Game.state.maker.played("%064x" % 5000) and Game.state.maker.played("%064x" % 5519), "오래된 기록부터 지움")


func test_03_export_import() -> void:
	var r := _mk()
	# 내 섬: 완성 하나, 미완성 하나
	var mine := _make_island([2, 3, 4], true)
	var draft := _make_island([5, 5, 5], false)
	r.ui.list_tab = "mine"
	r.ui.show_list()
	await _frames(1)
	ok(_find(r.ui, "Export_" + mine) != null, "완성 섬에 파일로 단추")
	ok(_find(r.ui, "Export_" + draft) == null, "미완성 섬은 없음")
	ok(r.export_map(draft, out_dir.path_join("draft.mqisle")) != "", "미완성은 못 내보냄")
	eq(r.export_map(mine, out_dir.path_join("mine")), "", "확장자는 붙여 줌")
	ok(FileAccess.file_exists(out_dir.path_join("mine.mqisle")))
	ok(not FileAccess.file_exists(out_dir.path_join("mine.mqisle.tmp")), "임시 파일 없음")
	ok(r.export_map(mine, out_dir.path_join("mine")).contains("벌써 있어요"), "붙여 준 이름은 덮어쓰지 않음")
	ok(r.export_map(mine, Game.repository.maker_store().path_for(2, "isle_009")).contains("저장 폴더"), "게임 저장 폴더 안은 안 됨")
	ok(not Maker.import_file("\\\\server\\share\\a.mqisle")["ok"], "네트워크 공유 경로")
	# 내 섬 파일은 받은 섬으로 안 들어옴
	ok(Maker.import_file(out_dir.path_join("mine.mqisle"))["message"].contains("내가 만든 섬"))
	# 친구 섬 파일 가져오기
	var copy := out_dir.path_join("friend.mqisle")
	_write(copy, FileAccess.get_file_as_bytes(friend_path))
	var res: Dictionary = Maker.import_file(copy)
	ok(res["ok"], String(res["message"]))
	ok(String(res["message"]).contains(MakerCatalog.title_text([7, 8, 9])))
	ok(Maker.import_file(copy)["message"].contains("벌써 받은 섬"), "같은 섬 두 번 안 받음")
	eq(Maker.received_count(), 1)
	# 거절: 확장자·망가짐·완성 안 함·너무 큼
	_write(out_dir.path_join("x.txt"), FileAccess.get_file_as_bytes(friend_path))
	ok(not Maker.import_file(out_dir.path_join("x.txt"))["ok"], "확장자")
	var broken := FileAccess.get_file_as_bytes(friend_path)
	broken[40] = (broken[40] + 1) % 256
	_write(out_dir.path_join("broken.mqisle"), broken)
	ok(Maker.import_file(out_dir.path_join("broken.mqisle"))["message"].contains("망가졌어요"), "확인값 틀림")
	var unfinished: Dictionary = Maker.load_map(draft)
	(unfinished["map"] as MakerMap).title = [6, 6, 6]   # 내 섬과 다른 내용(내 섬 검사가 먼저라)
	_write(out_dir.path_join("draft2.mqisle"), MakerCodec.encode(unfinished["map"]))
	ok(Maker.import_file(out_dir.path_join("draft2.mqisle"))["message"].contains("완성하지 않은 섬"), "미완성 섬")
	var big := PackedByteArray()
	big.resize(MakerCodec.MAX_FILE + 10)
	_write(out_dir.path_join("big.mqisle"), big)
	ok(Maker.import_file(out_dir.path_join("big.mqisle"))["message"].contains("너무 크거나"), "너무 큼")
	ok(not Maker.import_file(out_dir.path_join("none.mqisle"))["ok"], "없는 파일")
	eq(Maker.received_count(), 1, "거절한 것은 안 들어옴")
	var many: Array = []
	for i in 12:
		many.append(out_dir.path_join("x.txt"))
	var lines: Array = Maker.import_files(many)
	eq(lines.size(), Maker.IMPORT_BATCH + 1)
	ok(String(lines[-1]).contains("한 번에 10개"), "한 번에 10개까지")


func test_04_received_play_and_delete() -> void:
	var r := _mk()
	var recv: Array = Maker.received_islands()
	eq(recv.size(), 1)
	var key := String(recv[0]["key"])
	r.ui.list_tab = "friends"
	r.ui.show_list()
	await _frames(1)
	var row := _find(r.ui, "Friend_" + key.replace(":", "_"))
	ok(row != null, "받은 섬 줄")
	var coins := Game.coins()
	eq(r.play_friend(key), "")
	r.play.player.teleport_local(Vector3(20.5, 2, 20.5))
	await _phys(4)
	ok(r.play.done)
	eq(Game.coins(), coins, "같은 컴퓨터에서 이미 깬 섬(같은 내용)이라 코인 없음")
	r.stop_play()
	await _frames(1)
	r.ui.list_tab = "friends"
	r.ui.show_list()
	await _frames(1)
	(_find(_find(r.ui, "Friend_" + key.replace(":", "_")), "DeleteFriend") as Button).pressed.emit()
	await _frames(1)
	ok(_find(r.ui, "ConfirmDelete") != null, "두 번 확인")
	(_find(r.ui, "ConfirmDelete") as Button).pressed.emit()
	await _frames(1)
	eq(Maker.received_count(), 0, "지움")


func test_05_drop_and_limit() -> void:
	var r := _mk()
	r.show_list()
	await _frames(1)
	r._on_files_dropped(PackedStringArray([out_dir.path_join("friend.mqisle")]))
	await _frames(1)
	eq(Maker.received_count(), 1, "끌어 놓아 가져옴")
	eq(r.ui.list_tab, "friends")
	ok((_find(r.ui, "MakerListNote") as Label).text.contains("받았어요"))
	# 30개 한도: 이름(해시)만 다른 파일로 채운다
	var st := Game.repository.maker_store()
	var bytes := FileAccess.get_file_as_bytes(friend_path)
	for i in MakerCatalog.MAX_RECEIVED - 1:
		st.write_received(Game.slot, "%064x" % (1000 + i), bytes)
	eq(Maker.received_count(), MakerCatalog.MAX_RECEIVED)
	var other: MakerMap = (MakerCodec.decode(bytes, Maker.types()))["map"]
	other.title = [3, 3, 3]
	_write(out_dir.path_join("other.mqisle"), MakerCodec.encode(other))
	ok(Maker.import_file(out_dir.path_join("other.mqisle"))["message"].contains("30개까지"), "받은 섬 한도")
	# 다른 지역에 있을 때는 끌어 놓기를 받지 않음
	r.go_town()
	await _frames(3)
	await _wait_idle()
	ok(main.regions.current_id() == "town")
	for st2 in range(MakerCatalog.MAX_RECEIVED - 1):
		st.remove_received(Game.slot, "%064x" % (1000 + st2))
	tree.root.get_window().files_dropped.emit(PackedStringArray([out_dir.path_join("other.mqisle")]))
	await _frames(1)
	eq(Maker.received_count(), 1, "마을에서는 끌어 놓아도 안 가져옴(연결 끊김)")
