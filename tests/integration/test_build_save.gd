extends "res://tests/test_case.gd"
## W2 세이브 build 칸과 땅 폴더(ADR-020 3항, docs/world3d/02 §4).
## - 읽기는 build 키를 만들지 않는다(2.2.0 세이브 그대로).
## - 처음 땅 열기·가방 저장·다시 열기.
## - 실제 2.2.0 빌드(09cf613)가 build 칸 있는 세이브와 land/ 폴더 슬롯을 읽고 다시 저장한 파일을
##   지금 코드가 열면 build 칸·모르는 하위 키·블록이 그대로(tests/fixtures/saves/README.md).
## - 2.2.0에서 슬롯을 지우면 land/가 남는다(실제 2.2.0으로 확인) → 새 캐릭터는 그 땅을 옆으로 옮기고 새 땅.

const FIX := "res://tests/fixtures/saves"
const LAND_FIX := "res://tests/fixtures/land_w2"
const DIR := "user://test_build_save"
var _old_repo


func before_all() -> void:
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new(DIR)


func after_all() -> void:
	if Game.has_profile():
		Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo


func _repo() -> JsonFileRepository:
	return Game.repository


func _copy_land_fixture(slot: int) -> void:
	var to := _repo().land_store().dir_for(slot)
	DirAccess.make_dir_recursive_absolute(to)
	for f in DirAccess.get_files_at(LAND_FIX):
		if f.ends_with(".mqland") or f == "meta.json":
			DirAccess.copy_absolute(ProjectSettings.globalize_path(LAND_FIX + "/" + f), to + "/" + f)


func _open_land(slot: int) -> LandData:
	var store := _repo().land_store()
	var land := LandData.new(Content.block_types())
	land.loader = store.loader_for(slot)
	land.set_index(store.index(slot))
	return land


func test_read_does_not_create_key() -> void:
	_repo().delete_slot(1)
	ok(Game.new_profile(1, "짓기", 2, {}))
	var b: BuildSlice = Game.state.build
	ok(not b.has_land())
	eq(b.bag(), {})
	eq(b.count("plank"), 0)
	eq(b.unlocked(), [])
	eq(b.last_pos(), Vector3i.ZERO)
	ok(not Game.state.doc.has("build"), "읽기만으로 build 키를 만들지 않음")
	ok(Game.save_now())
	var j = JSON.parse_string(FileAccess.get_file_as_string(_repo().path_for(1)))
	ok(not j.has("build"), "저장 파일에도 없음")
	Game.unload()


func test_start_land_roundtrip() -> void:
	_repo().delete_slot(1)
	ok(Game.new_profile(1, "짓기", 2, {}))
	var b: BuildSlice = Game.state.build
	var store := _repo().land_store()
	eq(store.claim(1, b.land_id())["moved"], "", "땅 폴더 없음")
	var id := LandStore.new_land_id()
	ok(b.start_land(id, Content.block_types().starter_bag()), "처음 땅 열기")
	ok(not b.start_land("other", {"plank": 99}), "두 번 열지 않음")
	eq(b.count("plank"), 64, "처음 가방")
	ok(b.is_unlocked("glass"))
	var land := _open_land(1)
	var bag := b.bag_for_write()
	ok(is_same(bag, b.bag_for_write()), "가방은 늘 같은 사전")
	ok(BuildRules.place(land, bag, Vector3i(1, 0, 1), "plank")["ok"])
	var r := BuildRules.dig(land, bag, Vector3i(4, -1, 4))
	eq(b.note_got(r["got"]), ["grass"], "처음 얻은 종류")
	b.set_last_pos(Vector3i(1, 1, 1))
	eq(store.save_dirty(1, land, b.land_id())["errors"], [])
	ok(Game.save_now())
	Game.unload()
	ok(Game.load_profile(1))
	b = Game.state.build
	eq(b.land_id(), id, "땅 id 그대로")
	eq(b.count("plank"), 63)
	eq(b.count("grass"), 1)
	eq(b.last_pos(), Vector3i(1, 1, 1))
	eq(store.claim(1, b.land_id())["moved"], "", "내 땅은 그대로")
	var back := _open_land(1)
	eq(back.get_block(Vector3i(1, 0, 1)), Content.block_types().num_of("plank"))
	eq(back.get_block(Vector3i(4, -1, 4)), 0)
	Game.unload()


func test_220_resaved_keeps_build_and_land() -> void:
	var repo := _repo()
	repo.delete_slot(2)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var f := FileAccess.open(repo.path_for(2), FileAccess.WRITE)
	f.store_string(FileAccess.get_file_as_string(FIX + "/v2_build_w2_after_220.json"))
	f.close()
	_copy_land_fixture(2)
	ok(Game.load_profile(2), "2.2.0이 다시 저장한 세이브를 읽음")
	var b: BuildSlice = Game.state.build
	eq(b.land_id(), "l20261219_w2fix", "땅 id")
	eq(b.count("plank"), 30, "가방 그대로")
	eq(b.count("future_block"), 2, "모르는 블록 id도 둠")
	eq(b.last_pos(), Vector3i(3, 4, 2))
	ok(b.is_unlocked("campfire"))
	var store := repo.land_store()
	eq(store.claim(2, b.land_id())["moved"], "", "땅 id가 맞아 그대로 씀")
	var land := _open_land(2)
	var exp = JSON.parse_string(FileAccess.get_file_as_string(LAND_FIX + "/land_blocks.json"))
	var t := Content.block_types()
	for key in exp["blocks"].keys():
		var xyz := String(key).split(",")
		var p := Vector3i(int(xyz[0]), int(xyz[1]), int(xyz[2]))
		var id := String(exp["blocks"][key])
		eq(land.get_block(p), t.num_of(id) if id != "" else 0, "블록 그대로 " + String(key))
	eq(land.placed_total, int(exp["placed_total"]), "놓은 블록 수")
	eq(land.broken_cols.size(), 0)
	# 지금 버전에서 고쳐 저장해도 모르는 하위 키는 남음
	var bag := b.bag_for_write()
	ok(BuildRules.place(land, bag, Vector3i(20, 0, 20), "plank")["ok"])
	eq(store.save_dirty(2, land, b.land_id())["errors"], [])
	ok(Game.save_now())
	var j = JsonUtil.normalize(JSON.parse_string(FileAccess.get_file_as_string(repo.path_for(2))))
	eq(j["build"].get("future_sub_key"), {"x": 1}, "모르는 하위 키 그대로")
	eq(int(j["build"]["bag"]["future_block"]), 2)
	eq(int(j["build"]["bag"]["plank"]), 29)
	Game.unload()


func test_220_deleted_slot_leaves_land_then_new_character() -> void:
	var repo := _repo()
	repo.delete_slot(3)
	_copy_land_fixture(3)   # 2.2.0이 슬롯을 지워도 land/는 남는다(2.2.0 실행으로 확인한 상황)
	ok(Game.new_profile(3, "새친구", 1, {}), "같은 슬롯에 새 캐릭터")
	var b: BuildSlice = Game.state.build
	var store := repo.land_store()
	var r := store.claim(3, b.land_id())
	ok(String(r["moved"]).ends_with("land.stale_1"), "남의 땅은 옆으로 옮김(지우지 않음)")
	var land := _open_land(3)
	eq(land.get_block(Vector3i(0, 0, 0)), 0, "새 땅은 처음 땅")
	eq(land.placed_total, 0)
	Game.unload()
	ok(repo.delete_slot(3) or true)
	ok(not DirAccess.dir_exists_absolute(store.slot_dir(3) + "/land.stale_1"), "슬롯 지우기는 옮긴 땅도 지움")
	ok(not DirAccess.dir_exists_absolute(store.dir_for(3)))
