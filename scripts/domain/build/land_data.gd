class_name LandData
extends RefCounted
## 내 땅 블록 데이터(W2, ADR-020, docs/world3d/02 §2·§4).
## - 16×16×16 덩어리. 손대지 않은 덩어리는 처음 땅(LandTerrain) 그대로라 메모리에 두지 않는다.
##   블록을 바꾸면 그 덩어리만 처음 땅으로 채워 만든 뒤 고친다(materialize).
## - 바이트 순서: x + z*16 + y*256 (덩어리 안 좌표).
## - 놓은 블록 수 = 처음 땅과 다른 칸 중 빈 칸이 아닌 칸. 200만 개 한도.
## - 64칸 기둥(가로·세로 64, 덩어리 4×4×10) 단위로 파일을 읽고 쓴다. loader가 있으면 처음 만질 때 그 기둥을 읽는다.
##   읽다가 망가진 기둥은 broken: 처음 땅처럼 보이고 바꿀 수 없다(파일은 그대로 둔다).

signal block_changed(p: Vector3i, old: int, now: int)

const CH := 16
const COL := 64
const MAX_PLACED := 2000000

var types: BlockTypes
var chunks := {}          # Vector3i -> PackedByteArray(4096)
var chunk_placed := {}    # Vector3i -> int
var placed_total := 0
var dirty_cols := {}      # Vector2i -> true
var loaded_cols := {}     # Vector2i -> true
var broken_cols := {}     # Vector2i -> 까닭
var unloaded_placed := {} # Vector2i -> int (파일 머리에서 읽은 수, 아직 안 연 기둥)
## 저장하지 않는 겹침(W3): 집 터 가구가 차지한 칸. 걷기·길찾기에서 단단하고 블록을 놓을 수 없다.
var blockers := {}        # Vector3i -> true
## 팔 수 없는 칸(가구·바닥 물건 아래 바닥)
var no_dig := {}          # Vector3i -> true
var no_place := {}        # Vector3i -> true (W3: 깔개처럼 밟을 수 있는 가구 칸, 블록 놓기만 막음)
## func(col: Vector2i) -> {"ok": bool, "chunks": {Vector3i: PackedByteArray}, "placed": {Vector3i: int}, "error": String}
var loader: Callable


func _init(t: BlockTypes = null) -> void:
	types = t


static func chunk_of(p: Vector3i) -> Vector3i:
	return Vector3i(p.x >> 4, p.y >> 4, p.z >> 4)


static func col_of_chunk(c: Vector3i) -> Vector2i:
	return Vector2i(c.x >> 2, c.z >> 2)


static func col_of(p: Vector3i) -> Vector2i:
	return Vector2i(p.x >> 6, p.z >> 6)


static func local_index(p: Vector3i) -> int:
	return (p.x & 15) + (p.z & 15) * 16 + (p.y & 15) * 256


## 기둥 머리 수를 알려 준다(LandStore.index). 아직 열지 않은 기둥의 놓은 블록 수.
func set_index(counts: Dictionary) -> void:
	for col in counts.keys():
		if not loaded_cols.has(col):
			placed_total -= int(unloaded_placed.get(col, 0))
			unloaded_placed[col] = int(counts[col])
			placed_total += int(counts[col])


func ensure_col(col: Vector2i) -> void:
	if loaded_cols.has(col):
		return
	loaded_cols[col] = true
	placed_total -= int(unloaded_placed.get(col, 0))
	unloaded_placed.erase(col)
	if not loader.is_valid():
		return
	var res: Dictionary = loader.call(col)
	if not bool(res.get("ok", false)):
		broken_cols[col] = String(res.get("error", "broken"))
		return
	var cs: Dictionary = res.get("chunks", {})
	var pl: Dictionary = res.get("placed", {})
	for c in cs.keys():
		chunks[c] = cs[c]
		var n := int(pl[c]) if pl.has(c) else count_placed(c, cs[c])
		chunk_placed[c] = n
		placed_total += n


func is_broken_at(p: Vector3i) -> bool:
	var col := col_of(p)
	ensure_col(col)
	return broken_cols.has(col)


func get_block(p: Vector3i) -> int:
	if not LandTerrain.in_bounds(p):
		return 0
	var c := chunk_of(p)
	var col := Vector2i(c.x >> 2, c.z >> 2)
	if not loaded_cols.has(col):
		ensure_col(col)
	var b = chunks.get(c)
	if b == null:
		return LandTerrain.block_at_y(p.y)
	return b[local_index(p)]


## 덩어리 바이트(없으면 처음 땅 틀). 메시가 읽는다. 고치면 안 된다(복사본이 아니어도 PackedByteArray는 값으로 넘어간다).
func chunk_bytes(c: Vector3i) -> PackedByteArray:
	var col := col_of_chunk(c)
	if not loaded_cols.has(col):
		ensure_col(col)
	var b = chunks.get(c)
	return b if b != null else LandTerrain.template(c.y)


func is_materialized(c: Vector3i) -> bool:
	ensure_col(col_of_chunk(c))
	return chunks.has(c)


func can_edit(p: Vector3i) -> bool:
	return LandTerrain.in_bounds(p) and not is_broken_at(p)


## 블록 바꾸기. 놓은 블록 한도를 넘거나 땅 밖·망가진 기둥이면 false. 규칙(가방 등)은 BuildRules가 본다.
func set_block(p: Vector3i, num: int) -> bool:
	if num < 0 or num > 255 or not can_edit(p):
		return false
	var c := chunk_of(p)
	var b = chunks.get(c)
	var i := local_index(p)
	var terr := LandTerrain.block_at_y(p.y)
	var old: int = b[i] if b != null else terr
	if old == num:
		return true
	var delta := _placed_of(num, terr) - _placed_of(old, terr)
	if delta > 0 and placed_total + delta > MAX_PLACED:
		return false
	if b == null:
		b = LandTerrain.template(c.y).duplicate()
		chunk_placed[c] = 0
	b[i] = num
	chunks[c] = b
	chunk_placed[c] = int(chunk_placed.get(c, 0)) + delta
	placed_total += delta
	dirty_cols[col_of_chunk(c)] = true
	block_changed.emit(p, old, num)
	return true


static func _placed_of(num: int, terr: int) -> int:
	return 1 if num != 0 and num != terr else 0


static func count_placed(c: Vector3i, b: PackedByteArray) -> int:
	var n := 0
	for ly in CH:
		var terr := LandTerrain.block_at_y(c.y * CH + ly)
		var o := ly * 256
		for i in 256:
			var v: int = b[o + i]
			if v != 0 and v != terr:
				n += 1
	return n


## 처음 땅과 같아진 덩어리를 치운다(저장 전). 치운 덩어리 수.
func prune_col(col: Vector2i) -> int:
	var n := 0
	for c in column_chunk_keys(col):
		if chunks[c] == LandTerrain.template(c.y):
			chunks.erase(c)
			chunk_placed.erase(c)
			n += 1
	return n


## 이 기둥에 있는 만든 덩어리 키
func column_chunk_keys(col: Vector2i) -> Array:
	var out: Array = []
	for c in chunks.keys():
		if (c.x >> 2) == col.x and (c.z >> 2) == col.y:
			out.append(c)
	return out


## 서 있을 칸 찾기용: 이 (x, z)에서 위에서부터 처음 단단한 블록 바로 위 높이. 없으면 MIN_Y.
func top_y(x: int, z: int, from_y: int = LandTerrain.MAX_Y) -> int:
	for y in range(from_y, LandTerrain.MIN_Y - 1, -1):
		var v := get_block(Vector3i(x, y, z))
		if v != 0 and types != null and types.solid[v] == 1:
			return y + 1
	return LandTerrain.MIN_Y
