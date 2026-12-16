extends "res://tests/test_case.gd"

const DIR := "user://test_saves"
var repo: JsonFileRepository


func before_each() -> void:
	_clean()
	repo = JsonFileRepository.new(DIR)


func after_all() -> void:
	_clean()


func _clean() -> void:
	var da := DirAccess.open("user://")
	if da and da.dir_exists("test_saves"):
		var d2 := DirAccess.open(DIR)
		for f in d2.get_files():
			d2.remove(f)
		da.remove("test_saves")


func test_save_load_roundtrip() -> void:
	var data := SaveSchema.default_save("테스터", 2, {})
	data["profile"]["coins"] = 123
	ok(repo.save_slot(1, data), "저장")
	ok(repo.slot_exists(1))
	var res := repo.load_slot(1)
	ok(res["ok"], "불러오기")
	var back: Dictionary = res["data"]
	eq(back["profile"]["coins"], 123, "정수로 정규화")
	eq(back["profile"]["nickname"], "테스터")


func test_corrupt_main_recovers_from_backup() -> void:
	var data := SaveSchema.default_save("복구", 1, {})
	repo.save_slot(2, data)
	data["profile"]["coins"] = 77
	repo.save_slot(2, data)   # 첫 저장본이 .bak 으로 회전
	var f := FileAccess.open(repo.path_for(2), FileAccess.WRITE)
	f.store_string("{ broken json")
	f.close()
	var res := repo.load_slot(2)
	ok(res["ok"] and res["recovered"], "백업에서 복구")
	var back: Dictionary = res["data"]
	eq(back["profile"]["nickname"], "복구")
	ok(FileAccess.file_exists(DIR + "/slot_2.corrupt.json"), "손상본 보존")


func test_schema_validate_and_trim() -> void:
	var data := SaveSchema.default_save("a", 1, {})
	eq(SaveSchema.validate(data).size(), 0)
	ok(SaveSchema.validate({"x": 1}).size() > 0, "잘못된 문서 감지")
	for i in 700:
		data["answer_log"].append({"i": i})
	SaveSchema.trim_answer_log(data)
	eq(data["answer_log"].size(), SaveSchema.ANSWER_LOG_MAX)
	eq(int(data["answer_log"][-1]["i"]), 699, "최신 기록 유지")


func test_list_and_delete() -> void:
	repo.save_slot(3, SaveSchema.default_save("셋", 3, {}))
	var slots := repo.list_slots()
	eq(slots.size(), SaveRepository.SLOT_COUNT)
	ok(repo.delete_slot(3))
	ok(not repo.slot_exists(3))
