extends "res://tests/test_case.gd"
## W2 땅 파일 저장(ADR-020 3항, docs/world3d/02 §4): 왕복, 망가진 파일은 그 기둥만, .old 되살리기,
## 처음 땅으로 돌아간 기둥은 파일 치움, 남의 땅 막기, 슬롯 지우기, 머리 수, 크기.

const BASE := "user://test_land_store"
var store: LandStore
var t: BlockTypes


func before_all() -> void:
	t = Content.block_types()
	store = LandStore.new(BASE)
	for s in [1, 2, 3]:
		store.remove_all(s)


func after_all() -> void:
	for s in [1, 2, 3]:
		store.remove_all(s)
		DirAccess.remove_absolute(store.slot_dir(s))
	DirAccess.remove_absolute(BASE)


func _land(slot: int) -> LandData:
	var land := LandData.new(t)
	land.loader = store.loader_for(slot)
	land.set_index(store.index(slot))
	return land


func test_roundtrip() -> void:
	var land := _land(1)
	var plank := t.num_of("plank")
	for i in 40:
		land.set_block(Vector3i(i - 20, i % 5, -3), plank)
	land.set_block(Vector3i(100, -1, 100), 0)        # 파기(다른 기둥)
	land.set_block(Vector3i(-500, 120, 900), t.num_of("glass"))
	var r := store.save_dirty(1, land, "l_test_1")
	eq(r["errors"], [], "오류 없음")
	eq(int(r["written"]), 4, "기둥 4개 씀(−1,−1·0,−1·1,1·−8,14)")
	eq(land.dirty_cols.size(), 0)
	eq(String(store.meta(1).get("land_id", "")), "l_test_1", "meta에 땅 id")
	var back := _land(1)
	eq(back.placed_total, land.placed_total, "머리 수로 놓은 블록 수가 맞음(열기 전)")
	for i in 40:
		eq(back.get_block(Vector3i(i - 20, i % 5, -3)), plank)
	eq(back.get_block(Vector3i(100, -1, 100)), 0, "판 자리 그대로")
	eq(back.get_block(Vector3i(-500, 120, 900)), t.num_of("glass"))
	eq(back.placed_total, land.placed_total, "연 뒤에도 같은 수")
	eq(back.loaded_cols.size(), 4, "만진 기둥만 읽음")


func test_pruned_column_file_removed() -> void:
	var land := _land(2)
	land.set_block(Vector3i(1, 0, 1), 6)
	store.save_dirty(2, land, "l_test_2")
	ok(FileAccess.file_exists(store.path_for(2, Vector2i(0, 0))))
	land.set_block(Vector3i(1, 0, 1), 0)
	var r := store.save_dirty(2, land, "l_test_2")
	eq(int(r["removed"]), 1, "처음 땅으로 돌아간 기둥")
	ok(not FileAccess.file_exists(store.path_for(2, Vector2i(0, 0))), "파일 치움")
	store.remove_all(2)


func _write_one(slot: int, col: Vector2i) -> void:
	var land := _land(slot)
	land.set_block(Vector3i(col.x * 64 + 1, 0, col.y * 64 + 1), 6)
	store.save_dirty(slot, land, "l_c")


func _corrupt_ok(why: String, mutate: Callable) -> void:
	store.remove_all(3)
	_write_one(3, Vector2i(0, 0))
	_write_one(3, Vector2i(2, 0))
	var p := store.path_for(3, Vector2i(0, 0))
	var b := FileAccess.get_file_as_bytes(p)
	b = mutate.call(b)
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_buffer(b)
	f.close()
	var land := _land(3)
	ok(land.is_broken_at(Vector3i(1, 0, 1)), why + ": 그 기둥은 망가짐")
	eq(land.get_block(Vector3i(129, 0, 1)), 6, why + ": 다른 기둥은 열림")
	ok(not land.set_block(Vector3i(5, 0, 5), 6), why + ": 망가진 기둥은 못 바꿈")
	land.set_block(Vector3i(130, 0, 1), 6)
	store.save_dirty(3, land, "l_c")
	eq(FileAccess.get_file_as_bytes(p), b, why + ": 망가진 파일은 그대로 둠")


func test_corrupt_variants() -> void:
	_corrupt_ok("머리", func(b: PackedByteArray) -> PackedByteArray:
		b[0] = 88
		return b)
	_corrupt_ok("잘림", func(b: PackedByteArray) -> PackedByteArray: return b.slice(0, b.size() - 9))
	_corrupt_ok("압축 바이트", func(b: PackedByteArray) -> PackedByteArray:
		b[b.size() - 8] = (b[b.size() - 8] + 1) % 256
		return b)
	_corrupt_ok("SHA", func(b: PackedByteArray) -> PackedByteArray:
		b[23] = (b[23] + 1) % 256
		return b)
	_corrupt_ok("빈 파일", func(_b: PackedByteArray) -> PackedByteArray: return PackedByteArray())
	_corrupt_ok("다른 기둥 파일", func(_b: PackedByteArray) -> PackedByteArray:
		return LandStore.encode(Vector2i(5, 5), {}, {}))
	store.remove_all(3)


func test_old_file_recovery() -> void:
	store.remove_all(3)
	_write_one(3, Vector2i(0, 0))
	var p := store.path_for(3, Vector2i(0, 0))
	DirAccess.rename_absolute(p, p + ".old")   # 이름 바꾸기 중간에 끊긴 것처럼
	var land := _land(3)
	eq(land.get_block(Vector3i(1, 0, 1)), 6, ".old에서 되살림")
	ok(not land.is_broken_at(Vector3i(1, 0, 1)))
	store.remove_all(3)


func test_claim_stale_land() -> void:
	store.remove_all(3)
	_write_one(3, Vector2i(0, 0))
	store.write_meta(3, "l_owner")
	eq(store.claim(3, "l_owner")["moved"], "", "주인 땅은 그대로")
	var r := store.claim(3, "")
	ok(String(r["moved"]).ends_with("land.stale_1"), "세이브에 땅 id가 없으면 옆으로 옮김")
	ok(not DirAccess.dir_exists_absolute(store.dir_for(3)), "land 폴더 비움")
	ok(FileAccess.file_exists(String(r["moved"]) + "/c_0_0.mqland"), "옮긴 폴더에 파일 그대로(지우지 않음)")
	_write_one(3, Vector2i(0, 0))
	store.write_meta(3, "l_a")
	ok(String(store.claim(3, "l_b")["moved"]).ends_with("land.stale_2"), "다른 땅 id면 옮김")
	ok(store.remove_all(3), "슬롯 지우기")
	ok(not DirAccess.dir_exists_absolute(store.slot_dir(3) + "/land.stale_1"), "옮긴 땅도 지움")


func test_size_and_format() -> void:
	# 덩어리 하나를 무작위 색으로 채워도 압축 상한 안
	var raw := PackedByteArray()
	raw.resize(4096)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 4096:
		raw[i] = rng.randi_range(0, 18)
	var b := LandStore.encode(Vector2i(0, 0), {Vector3i(0, 0, 0): raw}, {})
	ok(b.size() < LandStore.MAX_COMP + 40, "무작위 덩어리 파일 %d바이트" % b.size())
	var full := LandTerrain.template(-2)
	var b2 := LandStore.encode(Vector2i(0, 0), {Vector3i(0, -2, 0): full}, {Vector3i(0, -2, 0): 0})
	ok(b2.size() < 80, "빽빽한 덩어리는 작음 %d바이트" % b2.size())
	var back := LandStore._parse(b, Vector2i(0, 0), true)
	ok(back["ok"])
	eq(back["chunks"][Vector3i(0, 0, 0)], raw, "바이트 그대로")
	eq(int(back["placed"][Vector3i(0, 0, 0)]), LandData.count_placed(Vector3i(0, 0, 0), raw), "놓은 수 계산")
	eq(LandStore._col_from_name("c_-3_12.mqland"), Vector2i(-3, 12))
	eq(LandStore._col_from_name("c_a_1.mqland"), null)
	eq(LandStore._col_from_name("meta.json"), null)
	ok(LandStore.new_land_id().begins_with("l"), "땅 id")


func test_repository_delete_slot_removes_land() -> void:
	var repo := JsonFileRepository.new(BASE)
	_write_one(1, Vector2i(0, 0))
	ok(DirAccess.dir_exists_absolute(store.dir_for(1)))
	repo.delete_slot(1)
	ok(not DirAccess.dir_exists_absolute(store.dir_for(1)), "슬롯 지우기는 land/도 지움")
	ok(not DirAccess.dir_exists_absolute(store.slot_dir(1)), "빈 슬롯 폴더도 치움")
