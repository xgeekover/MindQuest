extends "res://tests/test_case.gd"
## 버전 업데이트 안내 (T-E1-17, OD-03). 1.x 기록을 열 때 보이는 문구와 슬롯 화면 표시를 확인한다.

const FIX := "res://tests/fixtures/saves"
const DIR := "user://test_notices"

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _toasts: Array = []


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_notices_settings.cfg"
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	EventBus.toast.connect(_on_toast)


func before_each() -> void:
	Game.unload()
	_clean()
	Game.repository = JsonFileRepository.new(DIR, "2.0.0-test")
	_toasts.clear()


func after_all() -> void:
	EventBus.toast.disconnect(_on_toast)
	main.queue_free()
	await _frames(2)
	Game.unload()
	_clean()
	Game.repository = _old_repo
	Settings.config_path = _old_cfg


func _on_toast(text: String, _kind: String) -> void:
	_toasts.append(text)


func _frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


func _clean() -> void:
	var da := DirAccess.open("user://")
	if da and da.dir_exists("test_notices"):
		var d2 := DirAccess.open(DIR)
		for f in d2.get_files():
			d2.remove(f)
		da.remove("test_notices")


func _put_text(text: String, as_file: String) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open("%s/%s" % [DIR, as_file], FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _put(name: String, as_file: String) -> void:
	_put_text(FileAccess.get_file_as_string("%s/%s.json" % [FIX, name]), as_file)


## 1.x가 썼을 수 있는 이상한 문서: v2가 쓰려는 키(town)가 딕셔너리가 아니라서 변환 검증에 걸린다.
func _put_unmigratable(as_file: String) -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string("%s/v1_mid.json" % FIX))
	d["town"] = 5
	_put_text(JSON.stringify(d), as_file)


func _labels(node: Node, out: Array = []) -> Array:
	if node is Label and node.is_visible_in_tree():
		out.append((node as Label).text)
	for ch in node.get_children():
		_labels(ch, out)
	return out


func test_01_take_notices_once() -> void:
	_put("v1_mid", "slot_1.json")
	ok(Game.load_profile(1), "1.x 기록 열기")
	var texts := Game.take_notices()
	eq(texts, [Game.NOTICE_TEXTS["migrated"], Game.NOTICE_TEXTS["town_seeded"], Game.NOTICE_TEXTS["adventure_open"]],
		"옮김 안내 + 진행이 있는 기록은 마을 발전도 안내(E2) + 배움터가 1단계인 기록은 모험 문 안내(A6)")
	eq(Game.take_notices(), [], "두 번째는 비어 있음")
	Game.unload()
	ok(Game.load_profile(1), "다시 열기(이미 v2)")
	eq(Game.take_notices(), [], "이미 옮긴 기록은 안내 없음")


func test_02_enter_town_shows_notice_toast() -> void:
	_put("v1_mid", "slot_1.json")
	main._on_slot_chosen(1, true)
	await _frames(3)
	ok(main.in_town, "마을로 들어감")
	ok(_toasts.has(Game.NOTICE_TEXTS["migrated"]), "마을에 들어갈 때 옮김 안내 토스트")
	_toasts.clear()
	main.show_title()
	await _frames(2)
	main._on_slot_chosen(1, true)
	await _frames(3)
	ok(not _toasts.has(Game.NOTICE_TEXTS["migrated"]), "두 번째 입장에는 다시 안 보임")
	main.show_title()
	await _frames(2)


func test_03_read_only_and_legacy_newer_notices() -> void:
	_put("v3_future", "slot_2.v2.json")
	ok(Game.load_profile(2), "더 새로운 기록 열기")
	ok(Game.read_only, "읽기 전용")
	eq(Game.take_notices(), [Game.NOTICE_TEXTS["read_only"]], "읽기 전용 안내")
	Game.unload()
	_put("v1_mid", "slot_3.json")
	ok(Game.load_profile(3))
	Game.take_notices()
	Game.unload()
	var v1 = JSON.parse_string(FileAccess.get_file_as_string("%s/v1_mid.json" % FIX))
	v1["profile"]["updated_at"] = "2999-01-01T00:00:00"
	_put_text(JSON.stringify(v1), "slot_3.json")
	ok(Game.load_profile(3))
	eq(Game.take_notices(), [Game.NOTICE_TEXTS["legacy_newer"]], "예전 버전에서 더 플레이한 기록 안내")


func test_04_migration_failed_keeps_v1() -> void:
	_put_unmigratable("slot_1.json")
	var h := FileAccess.get_sha256(DIR + "/slot_1.json")
	var s: Dictionary = Game.repository.list_slots()[0]
	ok(bool(s.get("broken", false)) and bool(s.get("migration_failed", false)), "목록: 옮기기 실패 표시")
	ok(bool(s.get("has_v1", false)), "목록: 예전 기록 있음")
	ok(not Game.load_profile(1), "열 수 없음")
	ok(Game.last_load_error.begins_with("migration"), "오류 종류: migration (%s)" % Game.last_load_error)
	eq(FileAccess.get_sha256(DIR + "/slot_1.json"), h, "v1 파일 바이트 그대로")
	ok(not FileAccess.file_exists(Game.repository.path_for(1)), "v2 파일을 만들지 않음")
	_toasts.clear()
	main._on_slot_chosen(1, true)
	await _frames(2)
	ok(_toasts.has(main.MIGRATION_FAILED_TEXT), "옮기기 실패 안내 토스트")
	ok(not main.in_town, "마을로 들어가지 않음")


func test_05_slot_screen_notes_and_delete_text() -> void:
	_put("v1_mid", "slot_1.json")          # 열면 옮겨질 기록
	_put("v3_future", "slot_2.v2.json")    # 더 새로운 버전
	_put_unmigratable("slot_3.json")        # 옮기기 실패
	var scr := SlotScreen.new()
	main.add_child(scr)
	await _frames(2)
	var texts := _labels(scr)
	ok(texts.has("열면 새 버전으로 옮겨요(예전 기록은 남아요)"), "1번: 옮겨질 기록 안내")
	ok(texts.has("더 새로운 버전의 기록이라 저장되지 않아요"), "2번: 읽기 전용 안내")
	ok(texts.has("새 버전으로 옮기지 못했어요. 예전 기록은 남아 있어요"), "3번: 옮기기 실패 안내")
	var bare_save := false
	for t in texts:
		if String(t) == "마지막 저장: ":
			bare_save = true
	ok(not bare_save, "빈 '마지막 저장' 줄 없음")
	ok(not FileAccess.file_exists(Game.repository.path_for(1)), "목록을 보기만 해서는 옮기지 않음")
	scr._ask_delete(1)
	await _frames(1)
	ok(_labels(scr).has("정말 지울까요? 지우면 되돌릴 수 없어요. 예전 버전 기록도 함께 지워져요."), "예전 기록이 있으면 함께 지워진다고 알림")
	scr._ask_delete(2)
	await _frames(1)
	ok(_labels(scr).has("정말 지울까요? 지우면 되돌릴 수 없어요."), "예전 기록이 없으면 기본 문구")
	eq(scr._status_note({"legacy_newer": true}), "예전 버전에서 더 플레이한 기록이 있어요", "예전 버전 더 플레이 안내")
	eq(scr._status_note({}), "", "평범한 기록은 안내 없음")
	scr.queue_free()
	await _frames(1)


## A6(2.1.0): 2.0.0에서 배움터를 1단계로 키운 기록을 열면 모험 문이 조용히 열리고, 마을에 들어갈 때 한 번 알린다.
func test_06_adventure_open_notice_for_200_save() -> void:
	_put("v2_200_mid", "slot_1.v2.json")
	ok(Game.load_profile(1), "2.0.0 기록 열기")
	ok(Adventure.any_world_open(), "불러오면서 첫 모험 세계가 열림")
	eq(Game.take_notices(), [Game.NOTICE_TEXTS["adventure_open"]], "모험 문 안내만 한 번")
	Game.save_now()
	Game.unload()
	ok(Game.load_profile(1), "다시 열기")
	eq(Game.take_notices(), [], "이미 열린 기록은 다시 안내하지 않음")
	Game.unload()
	_put("v2_adventure_partial", "slot_2.v2.json")
	ok(Game.load_profile(2), "모험을 이미 시작한 기록 열기")
	eq(Game.take_notices(), [], "모험 세계가 이미 열려 있으면 안내 없음")
	_toasts.clear()
	Game.unload()
	_put("v2_200_mid", "slot_3.v2.json")
	main._on_slot_chosen(3, true)
	await _frames(3)
	ok(main.in_town, "마을로 들어감")
	ok(_toasts.has(Game.NOTICE_TEXTS["adventure_open"]), "마을에 들어갈 때 모험 문 안내 토스트")
	main.show_title()
	await _frames(2)
