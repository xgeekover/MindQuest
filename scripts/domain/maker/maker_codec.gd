class_name MakerCodec
extends RefCounted
## 공방 섬 파일 형식 .mqisle(M1, docs/maker/PLAN_MAKER.md §5.2·§6.2, ADR-023).
## 내 섬 저장과 (M5) 섬 파일 주고받기가 같은 형식·같은 검사기를 쓴다. 글자·식·스크립트 칸이 없는 **번호만** 있는 형식이다.
##
## 모양(작은 끝 바이트 순서):
##   "MQIS"
##   본문: u16 형식(1) · u8 크기(32/48/64) · u8 높이(24) · u8 시작 땅 · u8 과목 · u8 제목 낱말 셋 · u8 표시(1 = 완성)
##         u32 묶음 길이 · 블록 묶음(같은 값이 이어지는 칸을 [u8 값, u16 개수]로, 풀면 크기×크기×24 바이트)
##         · u16 거리 수 · 거리마다 8바이트
##         (종류, a.x, a.y, a.z, b.x, b.y, b.z, 번호)
##   SHA-256(본문) 32바이트
##   "SIQM"
## 읽을 때: 길이 한도 → 앞뒤 표 → 확인값 → 묶음 풀기(개수 0이나 판보다 많이 이어지면 거절) → 푼 길이가 정확히 크기×크기×24인지
## → 블록 번호·거리 종류·좌표·한도를 하나하나 본다. 하나라도 틀리면 섬 전체를 받지 않는다.
## 엔진의 압축 풀기(deflate)는 쓰지 않는다: 조작한 바이트를 넣으면 엔진 오류를 남기므로, 끝이 정해진 우리 묶음 풀기만 쓴다.

const MAGIC := "MQIS"
const TAIL := "SIQM"
const FORMAT := 1
## 파일 하나 최대 크기(받은 파일도 이보다 크면 읽지 않는다)
const MAX_FILE := 512 * 1024
## 거리 수 최대(종류별 한도는 MakerRules가 본다)
const MAX_PIECES := 160
const PIECE_BYTES := 8


static func _sha(b: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(b)
	return h.finish()


## 파일 바이트 전체의 SHA-256 16진(받은 섬 이름·같은 섬 알아보기, M5)
static func content_hash(bytes: PackedByteArray) -> String:
	return _sha(bytes).hex_encode()


static func encode(m: MakerMap) -> PackedByteArray:
	var body := StreamPeerBuffer.new()
	body.put_u16(FORMAT)
	body.put_u8(m.size)
	body.put_u8(MakerCatalog.HEIGHT)
	body.put_u8(m.ground)
	body.put_u8(m.subject)
	for i in 3:
		body.put_u8(int(m.title[i]))
	body.put_u8(1 if m.cleared else 0)
	var comp := rle_encode(m.cells)
	body.put_u32(comp.size())
	body.put_data(comp)
	body.put_u16(m.pieces.size())
	for p in m.pieces:
		var a: Array = p.get("a", [0, 0, 0])
		var b: Array = p.get("b", a)
		body.put_u8(int(p.get("k", 0)))
		for v in a:
			body.put_u8(int(v))
		for v in b:
			body.put_u8(int(v))
		body.put_u8(int(p.get("n", 0)))
	var out := StreamPeerBuffer.new()
	out.put_data(MAGIC.to_ascii_buffer())
	out.put_data(body.data_array)
	out.put_data(_sha(body.data_array))
	out.put_data(TAIL.to_ascii_buffer())
	return out.data_array


## {"ok": bool, "map": MakerMap 또는 null, "error": 까닭}
static func decode(bytes: PackedByteArray, types: BlockTypes) -> Dictionary:
	var bad := func(why: String) -> Dictionary: return {"ok": false, "map": null, "error": why}
	if bytes.size() > MAX_FILE:
		return bad.call("too_big")
	if bytes.size() < 4 + 15 + 32 + 4:
		return bad.call("short")
	if bytes.slice(0, 4).get_string_from_ascii() != MAGIC or bytes.slice(bytes.size() - 4).get_string_from_ascii() != TAIL:
		return bad.call("magic")
	var body := bytes.slice(4, bytes.size() - 36)
	if _sha(body) != bytes.slice(bytes.size() - 36, bytes.size() - 4):
		return bad.call("checksum")
	var sp := StreamPeerBuffer.new()
	sp.data_array = body
	if sp.get_u16() != FORMAT:
		return bad.call("format")
	var sz := sp.get_u8()
	if MakerCatalog.size_index(sz) < 0:
		return bad.call("size")
	if sp.get_u8() != MakerCatalog.HEIGHT:
		return bad.call("height")
	var m := MakerMap.new(sz)
	m.ground = sp.get_u8()
	m.subject = sp.get_u8()
	if m.ground >= MakerCatalog.GROUND_NAMES.size() or m.subject >= MakerCatalog.SUBJECTS.size():
		return bad.call("meta")
	m.title = [sp.get_u8(), sp.get_u8(), sp.get_u8()]
	if not MakerCatalog.valid_title(m.title):
		return bad.call("title")
	var flags := sp.get_u8()
	if flags > 1:
		return bad.call("flags")
	m.cleared = flags == 1
	var clen := sp.get_u32()
	if clen == 0 or clen > sp.get_available_bytes():
		return bad.call("truncated")
	var comp: PackedByteArray = sp.get_data(clen)[1]
	var raw_size := sz * sz * MakerCatalog.HEIGHT
	var raw := rle_decode(comp, raw_size)
	if raw.size() != raw_size:
		return bad.call("cells")
	for v in raw:
		if v != 0 and not MakerCatalog.block_ok(types, v):
			return bad.call("block")
	m.cells = raw
	if sp.get_available_bytes() < 2:
		return bad.call("truncated")
	var n := sp.get_u16()
	if n > MAX_PIECES or sp.get_available_bytes() != n * PIECE_BYTES:
		return bad.call("pieces")
	for i in n:
		var k := sp.get_u8()
		var a := Vector3i(sp.get_u8(), sp.get_u8(), sp.get_u8())
		var b := Vector3i(sp.get_u8(), sp.get_u8(), sp.get_u8())
		var num := sp.get_u8()
		if k < 1 or k > MakerCatalog.PIECE_KINDS or not m.in_board(a) or not m.in_board(b):
			return bad.call("piece")
		m.pieces.append({"k": k, "a": [a.x, a.y, a.z], "b": [b.x, b.y, b.z], "n": num})
	return {"ok": true, "map": m, "error": ""}


## 같은 값이 이어지는 칸을 [값, 개수(1~65535)] 3바이트로 묶는다.
static func rle_encode(cells: PackedByteArray) -> PackedByteArray:
	var sp := StreamPeerBuffer.new()
	var n := cells.size()
	var i := 0
	while i < n:
		var v := cells[i]
		var j := i + 1
		while j < n and cells[j] == v and j - i < 65535:
			j += 1
		sp.put_u8(v)
		sp.put_u16(j - i)
		i = j
	return sp.data_array


## 묶음을 푼다. 개수 0, 남는 바이트, raw_size를 넘거나 모자라면 빈 배열.
static func rle_decode(comp: PackedByteArray, raw_size: int) -> PackedByteArray:
	var out := PackedByteArray()
	if comp.size() % 3 != 0:
		return out
	out.resize(raw_size)
	var at := 0
	var k := 0
	while k < comp.size():
		var v := comp[k]
		var run := comp[k + 1] | (comp[k + 2] << 8)
		k += 3
		if run == 0 or at + run > raw_size:
			return PackedByteArray()
		if v != 0:
			for t in run:
				out[at + t] = v
		at += run
	if at != raw_size:
		return PackedByteArray()
	return out
