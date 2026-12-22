extends "res://tests/test_case.gd"
## M1 공방 섬 파일 저장소(MakerStore): 섬 하나 = 파일 하나, 원자적 쓰기, .old 되살리기, 한도, 슬롯 지우기.

const BASE := "user://test_maker_store"
var store: MakerStore
var types: BlockTypes


func before_all() -> void:
	store = MakerStore.new(BASE)
	types = Content.block_types()
	store.remove_all(1)
	store.remove_all(2)


func after_all() -> void:
	store.remove_all(1)
	store.remove_all(2)
	for s in [1, 2]:
		DirAccess.remove_absolute("%s/slot_%d" % [BASE, s])
	DirAccess.remove_absolute(BASE)


func test_ids() -> void:
	ok(MakerStore.valid_id("isle_001"))
	ok(MakerStore.valid_id("isle_123456"))
	ok(not MakerStore.valid_id("isle_1"), "너무 짧음")
	ok(not MakerStore.valid_id("isle_../x"), "경로 문자")
	ok(not MakerStore.valid_id("isle_-01"))
	ok(not MakerStore.valid_id("paint_001"))
	eq(store.dir_for(3), BASE + "/slot_3/maker")


func test_write_read_list_remove() -> void:
	var m := MakerMap.blank(32, 2, types)
	var bytes := MakerCodec.encode(m)
	eq(store.write(1, "isle_001", bytes), "", "쓰기")
	eq(store.write(1, "isle_002", MakerCodec.encode(MakerMap.blank(48, 0, types))), "", "두 번째")
	var r := store.read(1, "isle_001")
	ok(r["ok"])
	eq(r["bytes"], bytes, "쓴 그대로")
	ok(MakerCodec.decode(r["bytes"], types)["map"].same_as(m), "섬으로 읽힘")
	eq(store.list_ids(1), ["isle_001", "isle_002"])
	ok(not FileAccess.file_exists(store.path_for(1, "isle_001") + ".tmp"), "임시 파일 없음")
	ok(not FileAccess.file_exists(store.path_for(1, "isle_001") + ".old"), "옛 파일 없음")
	# 덮어쓰기
	m.set_block(Vector3i(5, 10, 5), types.num_of("brick"))
	eq(store.write(1, "isle_001", MakerCodec.encode(m)), "")
	ok(MakerCodec.decode(store.read(1, "isle_001")["bytes"], types)["map"].same_as(m), "고친 섬")
	ok(store.remove(1, "isle_002"))
	eq(store.list_ids(1), ["isle_001"])
	eq(store.read(1, "isle_002")["error"], "missing")
	ok(store.write(0, "isle_001", bytes) != "", "슬롯 0 거부")
	ok(store.write(1, "bad", bytes) != "", "틀린 id 거부")
	var big := PackedByteArray()
	big.resize(MakerCodec.MAX_FILE + 1)
	eq(store.write(1, "isle_003", big), "too big")


func test_old_recovery_and_broken() -> void:
	var m := MakerMap.blank(32, 1, types)
	eq(store.write(2, "isle_001", MakerCodec.encode(m)), "")
	# 이름 바꾸기 중간에 끊긴 것처럼: 진짜 파일을 .old로
	var p := store.path_for(2, "isle_001")
	DirAccess.rename_absolute(p, p + ".old")
	var r := store.read(2, "isle_001")
	ok(r["ok"], ".old로 읽힘")
	ok(MakerCodec.decode(r["bytes"], types)["ok"])
	eq(store.write(2, "isle_001", MakerCodec.encode(m)), "", ".old가 있어도 다시 씀")
	ok(not FileAccess.file_exists(p + ".old"))
	# 망가진 파일: 읽기는 되지만 검사기가 거절, 파일은 그대로
	var f := FileAccess.open(store.path_for(2, "isle_002"), FileAccess.WRITE)
	f.store_buffer("MQIS-broken".to_ascii_buffer())
	f.close()
	var rb := store.read(2, "isle_002")
	ok(rb["ok"] and not MakerCodec.decode(rb["bytes"], types)["ok"], "망가진 섬은 열 수 없음")
	ok(FileAccess.file_exists(store.path_for(2, "isle_002")), "망가진 파일을 지우지 않음")
	ok(store.read(2, "isle_001")["ok"], "다른 섬은 그대로")
	# 받은 섬 폴더(M5)까지 슬롯 지우기로 지움
	DirAccess.make_dir_recursive_absolute(store.dir_for(2) + "/received")
	var g := FileAccess.open(store.dir_for(2) + "/received/abc.mqisle", FileAccess.WRITE)
	g.store_buffer(MakerCodec.encode(m))
	g.close()
	ok(store.remove_all(2), "모두 지움")
	ok(not DirAccess.dir_exists_absolute(store.dir_for(2)))
