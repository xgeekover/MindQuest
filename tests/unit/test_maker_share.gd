extends "res://tests/test_case.gd"
## M5 섬 파일 나누기의 바탕(docs/maker/PLAN_MAKER.md §6.2): 받은 섬 저장소, 망가뜨린 파일 검사(퍼징).

var types: BlockTypes
var dir := "user://test_maker_share"


func before_all() -> void:
	types = Content.block_types()


func after_all() -> void:
	MakerStore.new(dir).remove_all(1)


func _island() -> MakerMap:
	var m := MakerMap.blank(32, MakerCatalog.GROUND_FLAT, types)
	m.pieces.append({"k": MakerCatalog.P_START, "a": [2, 2, 2], "b": [2, 2, 2], "n": 0})
	m.pieces.append({"k": MakerCatalog.P_THORN, "a": [10, 2, 10], "b": [10, 2, 10], "n": 0})
	m.pieces.append({"k": MakerCatalog.P_GOAL, "a": [28, 2, 28], "b": [28, 2, 28], "n": 0})
	m.title = [1, 2, 3]
	m.cleared = true
	return m


func test_01_received_store() -> void:
	var st := MakerStore.new(dir)
	var bytes := MakerCodec.encode(_island())
	var h := MakerCodec.content_hash(bytes)
	ok(MakerStore.valid_hash(h))
	ok(not MakerStore.valid_hash("../" + h.substr(3)), "경로 글자 거절")
	ok(not MakerStore.valid_hash(h.to_upper()), "대문자 거절")
	ok(not MakerStore.valid_hash(h.substr(1)), "길이")
	ok(st.write_received(1, "x" + h.substr(1), bytes) != "", "틀린 이름은 쓰지 않음")
	eq(st.write_received(1, h, bytes), "")
	eq(st.list_received(1), [h])
	eq(st.read_received(1, h)["bytes"], bytes)
	var big := PackedByteArray()
	big.resize(MakerCodec.MAX_FILE + 1)
	ok(st.write_received(1, h, big) != "", "너무 큰 파일")
	ok(st.remove_received(1, h))
	eq(st.list_received(1), [])
	# 슬롯 지우기는 받은 섬 폴더도 지움
	st.write_received(1, h, bytes)
	ok(st.remove_all(1))
	ok(not DirAccess.dir_exists_absolute(st.received_dir(1)))


## 퍼징: 좋은 섬 파일을 정해진 씨앗으로 이리저리 망가뜨려도 엔진 오류 없이 거절(ok false)하거나, 받아들인 섬은 규칙 검사를 지난다.
func test_02_fuzz_decode() -> void:
	var good := MakerCodec.encode(_island())
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261222
	var rejected := 0
	var tried := 0
	for i in 400:
		var b := good.duplicate()
		match i % 5:
			0:
				for j in 1 + rng.randi() % 4:
					var at := rng.randi() % b.size()
					b[at] = rng.randi() % 256
			1:
				b.resize(rng.randi() % b.size())
			2:
				for j in 1 + rng.randi() % 64:
					b.append(rng.randi() % 256)
			3:
				b = PackedByteArray()
				for j in rng.randi() % 600:
					b.append(rng.randi() % 256)
			4:
				# 확인값까지 다시 맞춘 몸통 바꾸기(검사기 뒤쪽 규칙을 거치게)
				var body := b.slice(4, b.size() - 36)
				var at2 := rng.randi() % body.size()
				body[at2] = rng.randi() % 256
				var ctx := HashingContext.new()
				ctx.start(HashingContext.HASH_SHA256)
				ctx.update(body)
				b = "MQIS".to_ascii_buffer() + body + ctx.finish() + "SIQM".to_ascii_buffer()
		tried += 1
		var d := MakerCodec.decode(b, types)
		if not d["ok"]:
			rejected += 1
			continue
		var m: MakerMap = d["map"]
		# 받아들였다면 크기·높이·거리 수가 한도 안
		ok(m.size in MakerCatalog.SIZES and m.pieces.size() <= MakerCodec.MAX_PIECES, "받아들인 섬은 한도 안")
		MakerRules.check_all(m, types)
		MakerReach.analyze(m, types)
	eq(tried, 400)
	ok(rejected >= 300, "망가진 파일 대부분 거절(%d/400)" % rejected)
