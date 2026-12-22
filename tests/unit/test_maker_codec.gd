extends "res://tests/test_case.gd"
## M1 모험 섬 공방: 고정 표(MakerCatalog), 섬 데이터(MakerMap), 파일 형식(MakerCodec, ADR-023).
## 받은 섬 파일도 같은 검사기를 쓰므로(§6.2) 망가지거나 조작한 파일을 모두 거절하는지 본다.

var types: BlockTypes


func before_all() -> void:
	types = Content.block_types()


func _rewrap(body: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(body)
	var out := PackedByteArray()
	out.append_array(MakerCodec.MAGIC.to_ascii_buffer())
	out.append_array(body)
	out.append_array(h.finish())
	out.append_array(MakerCodec.TAIL.to_ascii_buffer())
	return out


func _body(bytes: PackedByteArray) -> PackedByteArray:
	return bytes.slice(4, bytes.size() - 36)


func test_01_catalog() -> void:
	eq(MakerCatalog.WORDS_A.size(), 40, "꾸밈말 40")
	eq(MakerCatalog.WORDS_B.size(), 40, "장소 40")
	eq(MakerCatalog.WORDS_C.size(), 10, "끝말 10")
	for list in [MakerCatalog.WORDS_A, MakerCatalog.WORDS_B, MakerCatalog.WORDS_C]:
		for w in list:
			var t := String(w)
			ok(not NicknamePolicy.has_long_number(t) and not t.contains("@"), "낱말에 숫자·주소 없음: " + t)
	eq(MakerCatalog.title_text([0, 1, 0]), "반짝이는 동굴 대모험")
	eq(MakerCatalog.title_text([40, 0, 0]), "이름 없는 섬", "번호가 넘치면 이름 없는 섬")
	eq(MakerCatalog.title_text("x"), "이름 없는 섬")
	ok(MakerCatalog.valid_title([39, 39, 9]))
	ok(not MakerCatalog.valid_title([0, 0, 10]))
	ok(not MakerCatalog.valid_title([0, 0]))
	var pal := MakerCatalog.palette(types, [])
	ok(pal.has("grass") and pal.has("plank") and pal.has("water"), "처음 땅·기본 블록")
	for no in ["bedrock", "sapling", "portal", "c_red", "lamp_warm"]:
		ok(not pal.has(no), "처음 판에 없음: " + no)
	ok(MakerCatalog.palette(types, ["c_red", "portal"]).has("c_red"), "연 색 블록은 씀")
	ok(not MakerCatalog.palette(types, ["c_red", "portal"]).has("portal"), "연 순간이동 문도 공방에서는 안 씀")
	ok(MakerCatalog.block_ok(types, types.num_of("c_red")), "받은 섬은 아직 안 연 블록도 됨")
	ok(not MakerCatalog.block_ok(types, types.num_of("bedrock")))
	ok(not MakerCatalog.block_ok(types, 250), "모르는 번호")


func test_02_blank_grounds() -> void:
	var grass := types.num_of("grass")
	var dirt := types.num_of("dirt")
	for sz in MakerCatalog.SIZES:
		var sea := MakerMap.blank(sz, MakerCatalog.GROUND_SEA, types)
		eq(sea.cells.size(), sz * sz * MakerCatalog.HEIGHT, "칸 수 %d" % sz)
		eq(sea.count_blocks(), 8 * 8 * 2, "빈 바다는 가운데 풀밭 하나")
		eq(sea.get_block(Vector3i(sz / 2, 1, sz / 2)), grass)
		eq(sea.get_block(Vector3i(0, 1, 0)), 0)
		var flat := MakerMap.blank(sz, MakerCatalog.GROUND_FLAT, types)
		eq(flat.count_blocks(), sz * sz * 2, "평평한 풀밭")
		eq(flat.get_block(Vector3i(sz - 1, 0, sz - 1)), dirt)
		var hills := MakerMap.blank(sz, MakerCatalog.GROUND_HILLS, types)
		ok(hills.count_blocks() > flat.count_blocks(), "언덕이 더 있음")
		ok(MakerMap.blank(sz, MakerCatalog.GROUND_HILLS, types).same_as(hills), "언덕 섬은 무작위 없음")
		var water := 0
		for v in hills.cells:
			if v == types.num_of("water"):
				water += 1
		ok(water > 0, "연못")
	var m := MakerMap.new(32)
	ok(not m.set_block(Vector3i(32, 0, 0), 1), "판 밖")
	ok(not m.set_block(Vector3i(0, 24, 0), 1), "높이 밖")
	ok(m.set_block(Vector3i(31, 23, 31), 1))
	eq(m.get_block(Vector3i(31, 23, 31)), 1)
	eq(m.box_count(Vector3i(-5, -5, -5), Vector3i(1, 1, 1)), 8, "판 밖은 잘라 셈")
	eq(m.box_count(Vector3i(40, 0, 0), Vector3i(50, 0, 0)), 0)


func test_03_to_land() -> void:
	var m := MakerMap.blank(32, MakerCatalog.GROUND_HILLS, types)
	var land := m.to_land(types)
	var same := true
	for y in MakerCatalog.HEIGHT:
		for z in 32:
			for x in 32:
				if land.get_block(Vector3i(x, y, z)) != m.get_block(Vector3i(x, y, z)):
					same = false
	ok(same, "블록 땅이 섬과 같음")
	eq(land.get_block(Vector3i(-1, -1, -1)), LandTerrain.GRASS, "섬 밖은 처음 땅")


func test_04_roundtrip() -> void:
	for sz in MakerCatalog.SIZES:
		for g in 3:
			var m := MakerMap.blank(sz, g, types)
			m.subject = g
			m.title = [g, 39 - g, 9]
			m.cleared = g == 1
			m.set_block(Vector3i(3, 23, 4), types.num_of("glass"))
			m.pieces = [{"k": MakerCatalog.P_START, "a": [1, 2, 3], "b": [1, 2, 3], "n": 0},
				{"k": MakerCatalog.P_ENEMY, "a": [4, 2, 4], "b": [9, 2, 4], "n": 7}]
			var bytes := MakerCodec.encode(m)
			ok(bytes.size() < 64 * 1024, "작은 파일 %d" % bytes.size())
			var r := MakerCodec.decode(bytes, types)
			ok(r["ok"], "다시 읽힘 %d/%d %s" % [sz, g, r["error"]])
			if r["ok"]:
				ok((r["map"] as MakerMap).same_as(m), "같은 섬 %d/%d" % [sz, g])
	eq(MakerCodec.content_hash(MakerCodec.encode(MakerMap.blank(32, 1, types))),
		MakerCodec.content_hash(MakerCodec.encode(MakerMap.blank(32, 1, types))), "같은 섬은 같은 해시")


func test_05_rejects() -> void:
	var m := MakerMap.blank(32, 1, types)
	var good := MakerCodec.encode(m)
	var cases := {}
	cases["short"] = good.slice(0, 20)
	var bad_magic := good.duplicate()
	bad_magic[0] = 0x58
	cases["magic"] = bad_magic
	var flipped := good.duplicate()
	flipped[30] = flipped[30] ^ 0xff
	cases["checksum"] = flipped
	var big := PackedByteArray()
	big.resize(MakerCodec.MAX_FILE + 1)
	cases["too_big"] = big
	var body := _body(good)
	var b2 := body.duplicate()
	b2[2] = 40   # 크기
	cases["size"] = _rewrap(b2)
	b2 = body.duplicate()
	b2[3] = 25   # 높이
	cases["height"] = _rewrap(b2)
	b2 = body.duplicate()
	b2[4] = 4    # 시작 땅(0~3)
	cases["meta"] = _rewrap(b2)
	b2 = body.duplicate()
	b2[6] = 40   # 제목 낱말
	cases["title"] = _rewrap(b2)
	b2 = body.duplicate()
	b2[9] = 2    # 표시
	cases["flags"] = _rewrap(b2)
	# 블록 번호: 단단한 바닥(놓을 수 없음)을 넣고 다시 감싸기
	var mb := m.copy()
	mb.set_block(Vector3i(0, 5, 0), types.num_of("bedrock"))
	cases["block"] = MakerCodec.encode(mb)
	var mu := m.copy()
	mu.set_block(Vector3i(0, 5, 0), 250)
	cases["unknown block"] = MakerCodec.encode(mu)
	# 거리: 종류 0, 판 밖, 수와 남은 바이트가 다름
	var mp := m.copy()
	mp.pieces = [{"k": 0, "a": [1, 2, 1], "b": [1, 2, 1], "n": 0}]
	cases["piece kind"] = MakerCodec.encode(mp)
	mp.pieces = [{"k": 1, "a": [33, 2, 1], "b": [1, 2, 1], "n": 0}]
	cases["piece out"] = MakerCodec.encode(mp)
	mp.pieces = [{"k": 99, "a": [1, 2, 1], "b": [1, 2, 1], "n": 0}]
	cases["piece unknown"] = MakerCodec.encode(mp)
	var extra := body.duplicate()
	extra.append(7)
	cases["trailing"] = _rewrap(extra)
	# 압축 바이트를 다른 크기 섬 것으로(풀면 크기가 다름)
	var other := _body(MakerCodec.encode(MakerMap.blank(48, 1, types)))
	var mix := body.slice(0, 10)
	mix.append_array(other.slice(10))
	cases["cells"] = _rewrap(mix)
	# 묶음 개수 0·판보다 많이(본문을 직접 만들어 다시 감쌈)
	for bad_rle in [[0, 0, 0], [0, 0xff, 0xff, 0, 0xff, 0xff]]:
		var hb := body.slice(0, 10)
		var rle := PackedByteArray(bad_rle)
		var sp := StreamPeerBuffer.new()
		sp.put_u32(rle.size())
		hb.append_array(sp.data_array)
		hb.append_array(rle)
		hb.append_array(PackedByteArray([0, 0]))
		cases["rle %d" % bad_rle.size()] = _rewrap(hb)
	for k in cases.keys():
		var r := MakerCodec.decode(cases[k], types)
		ok(not r["ok"] and r["map"] == null, "거절: %s (%s)" % [k, r["error"]])


func test_06_fuzz() -> void:
	var good := MakerCodec.encode(MakerMap.blank(32, 2, types))
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026122201
	var rejected := 0
	for i in 300:
		var b := PackedByteArray()
		b.resize(rng.randi_range(0, 400))
		for j in b.size():
			b[j] = rng.randi_range(0, 255)
		if i % 3 == 0:   # 머리·꼬리를 맞춘 무작위 본문(확인값에서 걸림)
			var body := b
			b = PackedByteArray()
			b.append_array(MakerCodec.MAGIC.to_ascii_buffer())
			b.append_array(body)
			b.append_array(good.slice(good.size() - 36))
		if not MakerCodec.decode(b, types)["ok"]:
			rejected += 1
	eq(rejected, 300, "무작위 바이트 300개 모두 거절")
	var cut_rejected := 0
	var cuts := 0
	for n in range(0, good.size(), 37):
		cuts += 1
		if not MakerCodec.decode(good.slice(0, n), types)["ok"]:
			cut_rejected += 1
	eq(cut_rejected, cuts, "잘린 파일 모두 거절")
	var flips := 0
	for i in range(4, good.size() - 4, 11):
		var f := good.duplicate()
		f[i] = f[i] ^ 0x5a
		if not MakerCodec.decode(f, types)["ok"]:
			flips += 1
	eq(flips, range(4, good.size() - 4, 11).size(), "한 바이트만 바뀌어도 거절")
