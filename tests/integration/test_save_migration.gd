extends "res://tests/test_case.gd"
## 세이브 v1 → v2 변환 검사 (docs/expansion/04_SAVE_MIGRATION.md §7.2).
## 기준 파일은 tests/fixtures/saves/ — 1.0.0·1.1.0 코드로 실제 생성한 세이브다.

const FIX := "res://tests/fixtures/saves"
const DIR := "user://test_migration"
const NOW := "2026-12-17T15:00:00"
const V1_OK := ["v1_fresh", "v1_mid", "v1_complete", "v1_band_changed", "v1_from_100"]

var repo: JsonFileRepository
var _old_repo: SaveRepository


func before_each() -> void:
	_clean()
	repo = JsonFileRepository.new(DIR, "2.0.0-test")


func after_all() -> void:
	_clean()


func _clean() -> void:
	var da := DirAccess.open("user://")
	if da and da.dir_exists("test_migration"):
		var d2 := DirAccess.open(DIR)
		for f in d2.get_files():
			d2.remove(f)
		da.remove("test_migration")


func _fixture(name: String) -> Dictionary:
	var text := FileAccess.get_file_as_string("%s/%s.json" % [FIX, name])
	return JsonUtil.normalize(JSON.parse_string(text))


func _put(name: String, as_file: String) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var src := FileAccess.get_file_as_string("%s/%s.json" % [FIX, name])
	var f := FileAccess.open("%s/%s" % [DIR, as_file], FileAccess.WRITE)
	f.store_string(src)
	f.close()


func _hash(path: String) -> String:
	return FileAccess.get_sha256(path)


## a의 모든 키·값이 b에 그대로 있는가(b는 키가 더 있어도 된다).
func _subset(a, b) -> bool:
	if typeof(a) == TYPE_DICTIONARY:
		if typeof(b) != TYPE_DICTIONARY:
			return false
		for k in a.keys():
			if not b.has(k) or not _subset(a[k], b[k]):
				return false
		return true
	return a == b


func _convert(name: String) -> Dictionary:
	var res := SaveMigrations.run(SaveSchema.fill_missing_v1(_fixture(name)), 1, 2, "2.0.0-test", NOW)
	ok(res["ok"], "%s 변환 성공 %s" % [name, res["error"]])
	return res["doc"]


func test_fixtures_are_real_v1() -> void:
	for name in V1_OK:
		var d := _fixture(name)
		eq(int(d["schema_version"]), 1, name + " schema 1")
		ok(d["missions"].has("main_index"), name + " main_index 있음")
		eq(SaveSchema.validate_common(d).size(), 0, name + " v1 검증")
	ok(JSON.new().parse(FileAccess.get_file_as_string(FIX + "/v1_corrupt_main.json")) != OK, "손상 샘플은 실제로 파싱 실패")


func test_preserve_kept_keys() -> void:
	for name in V1_OK:
		var src := _fixture(name)
		var out := _convert(name)
		for k in ["profile", "topics", "answer_log", "inventory", "achievements", "codex", "decor", "minigames", "facility_stage"]:
			eq(out[k], src[k], "%s.%s 그대로" % [name, k])
		ok(_subset(src["avatar"], out["avatar"]), name + " avatar 값 보존")
		ok(_subset(src["stats"], out["stats"]), name + " stats 값 보존")
		eq(out["missions"]["daily"], src["missions"]["daily"], name + " 오늘의 미션 그대로")
		eq(String(out["missions"]["daily_day"]), String(src["missions"]["daily_day"]), name + " daily_day 그대로")
		eq(int(out["schema_version"]), 2)
		eq(SaveMigrations.validate_version(out, 2).size(), 0, name + " v2 검증")


func test_main_index_to_main_done() -> void:
	var cases := {"v1_fresh": 0, "v1_mid": 4, "v1_complete": 10, "v1_band_changed": 2, "v1_from_100": 4}
	for name in cases.keys():
		var out := _convert(name)
		var n: int = cases[name]
		eq(int(_fixture(name)["missions"]["main_index"]), n, name + " 샘플 main_index")
		eq(out["missions"]["main_done"], SaveMigrations.V1_MAIN_ORDER.slice(0, n), name + " main_done 순서·id")
		eq(int(out["missions"]["legacy_main_index"]), n, name + " 원래 값 보존")
		ok(not out["missions"].has("main_index"), name + " main_index 제거")
		eq(bool(out["flags"].get("ch1_done", false)), n == 10, name + " ch1_done")


func test_idempotent_and_pure() -> void:
	for name in V1_OK:
		var src := SaveSchema.fill_missing_v1(_fixture(name))
		var before := src.duplicate(true)
		var once := SaveMigrations.v1_to_v2(src, "2.0.0-test", NOW)
		var twice := SaveMigrations.v1_to_v2(once, "2.0.0-test", NOW)
		eq(twice, once, name + " 멱등")
		eq(src, before, name + " 입력 불변")
	var odd := SaveMigrations.v1_to_v2({"missions": {"main_index": 99}}, "x", NOW)
	eq(odd["missions"]["main_done"].size(), 10, "범위 밖 main_index는 10으로 자름")


func test_repository_migrates_without_touching_v1() -> void:
	_put("v1_mid", "slot_1.json")
	var v1 := DIR + "/slot_1.json"
	var h := _hash(v1)
	var slots := repo.list_slots()
	ok(bool(slots[0].get("pending_migration", false)), "목록: 옮겨질 기록 표시")
	ok(not FileAccess.file_exists(repo.path_for(1)), "목록 보기만으로는 v2 파일을 만들지 않음")
	var res := repo.load_slot(1)
	ok(res["ok"] and res["migrated"], "불러오며 옮김")
	ok(FileAccess.file_exists(repo.path_for(1)), "v2 파일 생김")
	eq(_hash(v1), h, "v1 원본 바이트 그대로")
	eq(int(res["data"]["schema_version"]), 2)
	eq(String(res["data"]["app"]["written_by"]), "2.0.0-test")
	var again := repo.load_slot(1)
	ok(again["ok"] and not again["migrated"], "두 번째부터는 v2 파일을 읽음")
	eq(again["data"]["missions"]["main_done"], res["data"]["missions"]["main_done"])
	# 1.1.0 로더가 보는 것: 옛 파일은 여전히 유효한 v1 문서
	var old := _fixture("v1_mid")
	var still = JsonUtil.normalize(JSON.parse_string(FileAccess.get_file_as_string(v1)))
	eq(still, old, "옛 버전이 열 파일 내용 그대로")


func test_corrupt_v1_main_uses_backup_and_keeps_files() -> void:
	_put("v1_corrupt_main", "slot_2.json")
	_put("v1_corrupt_main.bak", "slot_2.bak.json")
	var h1 := _hash(DIR + "/slot_2.json")
	var h2 := _hash(DIR + "/slot_2.bak.json")
	var res := repo.load_slot(2)
	ok(res["ok"] and res["recovered"] and res["migrated"], "백업에서 옮김")
	eq(String(res["data"]["profile"]["nickname"]), "복구할기록")
	eq(_hash(DIR + "/slot_2.json"), h1, "손상된 v1 본 파일도 그대로(이름 안 바꿈)")
	eq(_hash(DIR + "/slot_2.bak.json"), h2, "v1 백업 그대로")
	ok(not FileAccess.file_exists(DIR + "/slot_2.corrupt.json"), "1.x처럼 .corrupt로 옮기지 않음")


func test_future_version_is_read_only() -> void:
	_put("v3_future", "slot_3.v2.json")
	var p := repo.path_for(3)
	var h := _hash(p)
	var res := repo.load_slot(3)
	ok(res["ok"] and res["read_only"], "더 새로운 버전 기록은 읽기 전용")
	ok(not repo.save_slot(3, res["data"]), "저장소가 쓰기를 거부")
	eq(_hash(p), h, "파일 그대로")
	ok(bool(repo.list_slots()[2].get("read_only", false)), "목록에도 읽기 전용 표시")


func test_unknown_keys_survive_save() -> void:
	_put("v2_future_keys", "slot_1.v2.json")
	var res := repo.load_slot(1)
	ok(res["ok"] and not res["read_only"], "같은 v2는 쓸 수 있음")
	var st := GameState.new(res["data"])
	st.profile.set_coins(st.profile.coins() + 5)
	SaveMigrations.stamp(st.doc, "2.0.0-test")
	ok(repo.save_slot(1, st.doc), "저장")
	var back: Dictionary = repo.load_slot(1)["data"]
	ok(back.has("future_feature"), "모르는 최상위 키 유지")
	eq(back["future_feature"]["garden"]["beds"], 3)
	eq(back["town"]["future_sub"], [1, 2, 3], "모르는 하위 키 유지")


func test_size_and_time_budget() -> void:
	var out := _convert("v1_complete")
	var text := JSON.stringify(out, "\t")
	ok(text.length() <= 300 * 1024, "v1_complete 변환 결과 %d바이트 ≤ 300KB" % text.length())
	var t0 := Time.get_ticks_usec()
	ok(repo.save_slot(1, out))
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	ok(ms <= 100.0, "저장 %.1fms ≤ 100ms" % ms)


func test_legacy_newer_notice() -> void:
	_put("v1_mid", "slot_1.json")
	var res := repo.load_slot(1)
	ok(not res["legacy_newer"], "막 옮겼을 때는 안내 없음")
	# 1.1.0으로 돌아가 더 플레이한 상황: v1 파일의 updated_at이 v2를 만든 시각보다 늦다
	var v1 := _fixture("v1_mid")
	v1["profile"]["updated_at"] = "2999-01-01T00:00:00"
	var f := FileAccess.open(DIR + "/slot_1.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(v1))
	f.close()
	var again := repo.load_slot(1)
	ok(again["legacy_newer"], "옛 버전에서 더 플레이한 기록 안내")
	eq(int(again["data"]["profile"]["level"]), int(res["data"]["profile"]["level"]), "합치지 않음(OD-03)")


func test_delete_removes_both_generations() -> void:
	_put("v1_mid", "slot_2.json")
	repo.load_slot(2)
	ok(FileAccess.file_exists(repo.path_for(2)) and FileAccess.file_exists(repo.v1_path_for(2)))
	ok(repo.delete_slot(2), "지우기")
	ok(not FileAccess.file_exists(repo.path_for(2)) and not FileAccess.file_exists(repo.v1_path_for(2)), "v1·v2 모두 지움")


func test_mission_judgement_matches_110() -> void:
	_old_repo = Game.repository
	Game.repository = repo
	var cases := {"v1_fresh": [0, "main_tutorial"], "v1_mid": [4, "main_library"], "v1_complete": [10, ""],
		"v1_band_changed": [2, "main_digital"], "v1_from_100": [4, "main_library"]}
	var slot := 1
	for name in cases.keys():
		repo.delete_slot(slot)
		_put(name, "slot_%d.json" % slot)
		ok(Game.load_profile(slot), name + " 불러오기")
		eq(Missions.main_index(), cases[name][0], name + " 진행 위치가 1.1.0과 같음")
		eq(String(Missions.current_main().get("id", "")), cases[name][1], name + " 다음 미션")
		eq(Progression.town_grade()["index"], StarRules.town_grade(_stage_sum(_fixture(name)))["index"], name + " 마을 등급 같음")
		ok(Game.pending_notices.has("migrated"), name + " 옮김 안내 대기")
		Game.unload()
	Game.repository = _old_repo


func _stage_sum(d: Dictionary) -> int:
	var s := 0
	for k in d["facility_stage"].keys():
		s += int(d["facility_stage"][k])
	return s
