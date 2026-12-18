extends "res://tests/test_case.gd"
## E5 창작물 파일 저장소 (T-E5-03, ADR-012).
## 작품 하나 = 파일 하나, 64KB 상한, 원자적 쓰기, 한 파일이 망가져도 나머지는 정상,
## 슬롯 지우기 때 폴더째 지움(저장소 delete_slot과 연결).

const BASE := "user://test_creation_store"
var store: CreationStore


func before_all() -> void:
	store = CreationStore.new(BASE)
	store.remove_all(1)
	store.remove_all(2)


func after_all() -> void:
	store.remove_all(1)
	store.remove_all(2)
	DirAccess.remove_absolute(BASE)


func _paint(n_strokes: int = 2) -> Dictionary:
	var strokes: Array = []
	for i in n_strokes:
		strokes.append({"c": "#3b6fe0", "w": 8, "p": [10 * i, 20, 10 * i + 100, 200, 500, 500]})
	return {"v": 1, "kind": "paint", "strokes": strokes}


func _music() -> Dictionary:
	return {"v": 1, "kind": "music", "rows": ["도", "미", "솔"], "steps": 8, "notes": [[0, 0], [1, 2], [2, 4]]}


func test_ids() -> void:
	ok(CreationStore.valid_id("paint_001"))
	ok(not CreationStore.valid_id("../x"), "경로 문자 거부")
	ok(not CreationStore.valid_id("Paint_1"), "대문자 거부")
	ok(not CreationStore.valid_id("ab"), "너무 짧음")
	ok(not CreationStore.valid_id("a".repeat(41)), "너무 김")
	eq(store.dir_for(3), BASE + "/slot_3/creations")


func test_write_read_list_remove() -> void:
	eq(store.write(1, "paint_001", _paint()), "", "그림 쓰기")
	eq(store.write(1, "music_001", _music()), "", "노래 쓰기")
	var r := store.read(1, "paint_001")
	ok(r["ok"], "다시 읽기")
	eq(r["data"], _paint(), "쓴 그대로 읽힘")
	eq(store.list_ids(1), ["music_001", "paint_001"], "목록")
	ok(store.exists(1, "music_001"))
	ok(not FileAccess.file_exists(BASE + "/slot_1/creations/paint_001.tmp.json"), "임시 파일 남지 않음")
	eq(store.write(1, "paint_001", _paint(5)), "", "같은 id 덮어쓰기")
	eq(Array(store.read(1, "paint_001")["data"]["strokes"]).size(), 5)
	ok(store.remove(1, "music_001"))
	eq(store.list_ids(1), ["paint_001"])
	ok(store.remove(1, "music_001"), "없는 파일 지우기도 괜찮음")
	eq(store.read(1, "music_001")["error"], "missing")


func test_rejects_bad_docs() -> void:
	ne(store.write(1, "paint_009", {"v": 1, "kind": "paint", "strokes": "x"}), "", "형식이 틀린 문서")
	ne(store.write(1, "paint_009", {"v": 1, "kind": "photo"}), "", "모르는 종류")
	var extra := _paint()
	extra["url"] = "http://example"
	ne(store.write(1, "paint_009", extra), "", "모르는 키")
	ne(store.write(0, "paint_009", _paint()), "", "슬롯 0")
	ne(store.write(1, "bad/id", _paint()), "", "잘못된 id")
	ok(not store.exists(1, "paint_009"), "아무것도 쓰지 않음")


func test_size_limit() -> void:
	# 가장 큰 문서: 획 400개, 점 합계 5,000개, 모든 좌표 1000 → 64KB 아래여야 한다.
	var strokes: Array = []
	var left := CreationCodec.MAX_POINTS
	for i in CreationCodec.MAX_STROKES:
		var n := 12 if i < CreationCodec.MAX_STROKES - 1 else left
		n = mini(n, left)
		var p: Array = []
		for k in n:
			p.append(1000)
			p.append(1000)
		left -= n
		strokes.append({"c": "#ffffff", "w": 40, "p": p})
	var big := {"v": 1, "kind": "paint", "strokes": strokes}
	eq(CreationCodec.count_points(big), CreationCodec.MAX_POINTS)
	eq(CreationCodec.validate(big), [], "상한 안의 문서")
	var bytes := CreationCodec.to_text(big).to_utf8_buffer().size()
	ok(bytes <= CreationCodec.MAX_BYTES, "가장 큰 그림도 64KB 이하 (%d바이트)" % bytes)
	eq(store.write(2, "paint_big", big), "", "가장 큰 그림 쓰기")
	# 손으로 만든 64KB 넘는 파일은 읽지 않는다
	DirAccess.make_dir_recursive_absolute(store.dir_for(2))
	var f := FileAccess.open(store.path_for(2, "paint_huge"), FileAccess.WRITE)
	f.store_string(" ".repeat(CreationCodec.MAX_BYTES + 10) + JSON.stringify(_paint()))
	f.close()
	eq(store.read(2, "paint_huge")["error"], "too big", "64KB 넘는 파일은 열지 않음")
	var over := big.duplicate(true)
	over["strokes"][0]["p"].append_array([1, 1])
	ne(CreationCodec.validate(over), [], "점 상한을 넘으면 저장 거부")


func test_one_broken_file_keeps_others() -> void:
	for i in 3:
		eq(store.write(2, "paint_%03d" % (i + 1), _paint(i + 1)), "")
	var f := FileAccess.open(store.path_for(2, "paint_002"), FileAccess.WRITE)
	f.store_string("{망가진 파일")
	f.close()
	eq(store.read(2, "paint_002")["error"], "parse", "망가진 파일은 열지 못함")
	ok(store.read(2, "paint_001")["ok"], "다른 작품은 그대로")
	ok(store.read(2, "paint_003")["ok"], "다른 작품은 그대로")
	var g := FileAccess.open(store.path_for(2, "paint_003"), FileAccess.WRITE)
	g.store_string(JSON.stringify({"v": 1, "kind": "paint", "strokes": [{"c": "red", "w": 8, "p": [1, 2]}]}))
	g.close()
	eq(store.read(2, "paint_003")["error"], "invalid", "검사에 걸리는 파일도 열지 않음")
	ok(store.read(2, "paint_001")["ok"])


func test_remove_all_and_repository() -> void:
	eq(store.write(2, "music_001", _music()), "")
	ok(store.remove_all(2), "폴더째 지움")
	ok(not DirAccess.dir_exists_absolute(store.dir_for(2)))
	eq(store.list_ids(2), [])
	# 세이브 저장소: 슬롯 지우기가 작품 폴더도 지운다
	var repo := JsonFileRepository.new(BASE + "_repo")
	var cs: CreationStore = repo.creation_store()
	ok(cs != null, "파일 저장소는 작품 저장소를 줌")
	eq(cs.write(1, "paint_001", _paint()), "")
	ok(DirAccess.dir_exists_absolute(cs.dir_for(1)))
	repo.delete_slot(1)
	ok(not DirAccess.dir_exists_absolute(cs.dir_for(1)), "슬롯 지우기 = 작품 폴더도 지움")
	DirAccess.remove_absolute(BASE + "_repo")


func ne(actual, unexpected, msg: String = "") -> void:
	ok(actual != unexpected, "%s (값 %s)" % [msg, str(actual)])
