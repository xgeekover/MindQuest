class_name MakerMap
extends RefCounted
## 공방 섬 하나(M1, docs/maker/PLAN_MAKER.md §3·§5, ADR-023).
## - 블록: 가로 size × 세로 size × 높이 24칸을 바이트 하나씩(0 = 빈 칸). 순서 x + z*size + y*size*size.
##   섬은 땅 좌표 (0, 0, 0)에서 (size-1, 23, size-1)까지. 그 밖(처음 땅·안개 바다)은 저장하지 않는다.
## - 놓을 거리(pieces): [{"k": 종류, "a": [x, y, z], "b": [x, y, z], "n": 번호}] (M2부터 씀).
## - 메타: 시작 땅·과목·제목 낱말 번호 세 개·완성 여부. 글자는 없다(§6.3).
## 자동 로드에 기대지 않아 단위 시험에서 바로 쓴다.

var size := 32
var cells := PackedByteArray()
var ground := MakerCatalog.GROUND_FLAT
var subject := 3
var title: Array = [0, 0, 0]
var cleared := false
var pieces: Array = []


func _init(sz: int = 32) -> void:
	size = sz
	cells.resize(sz * sz * MakerCatalog.HEIGHT)
	cells.fill(0)


func in_board(p: Vector3i) -> bool:
	return p.x >= 0 and p.z >= 0 and p.x < size and p.z < size and p.y >= 0 and p.y < MakerCatalog.HEIGHT


func index(p: Vector3i) -> int:
	return p.x + p.z * size + p.y * size * size


func get_block(p: Vector3i) -> int:
	return cells[index(p)] if in_board(p) else 0


## 판 안이면 바꾸고 true(같은 값이어도 true). 판 밖이면 false.
func set_block(p: Vector3i, num: int) -> bool:
	if not in_board(p) or num < 0 or num > 255:
		return false
	cells[index(p)] = num
	return true


## 빈 칸이 아닌 칸 수
func count_blocks() -> int:
	var n := 0
	for v in cells:
		if v != 0:
			n += 1
	return n


## 두 칸 사이 상자의 칸 수(판 밖으로 잘라 셈)
func box_count(a: Vector3i, b: Vector3i) -> int:
	var lo := Vector3i(maxi(mini(a.x, b.x), 0), maxi(mini(a.y, b.y), 0), maxi(mini(a.z, b.z), 0))
	var hi := Vector3i(mini(maxi(a.x, b.x), size - 1), mini(maxi(a.y, b.y), MakerCatalog.HEIGHT - 1), mini(maxi(a.z, b.z), size - 1))
	if lo.x > hi.x or lo.y > hi.y or lo.z > hi.z:
		return 0
	return (hi.x - lo.x + 1) * (hi.y - lo.y + 1) * (hi.z - lo.z + 1)


func copy() -> MakerMap:
	var m := MakerMap.new(size)
	m.cells = cells.duplicate()
	m.ground = ground
	m.subject = subject
	m.title = title.duplicate()
	m.cleared = cleared
	m.pieces = pieces.duplicate(true)
	return m


## 같은 섬인가(시험·되돌리기 확인용)
func same_as(o: MakerMap) -> bool:
	return o != null and o.size == size and o.cells == cells and o.ground == ground and o.subject == subject \
		and o.title == title and o.cleared == cleared and o.pieces == pieces


## 새 섬. 시작 땅(§3.2): 빈 바다 = 가운데 8×8 풀밭 하나, 평평한 풀밭 = 판 전체 흙·잔디,
## 언덕 섬 = 평평한 풀밭 + 정해진 언덕 셋과 연못 하나(무작위 없음, 크기에 맞춰 자리만 늘림).
static func blank(sz: int, ground_kind: int, types: BlockTypes) -> MakerMap:
	var m := MakerMap.new(sz)
	m.ground = ground_kind
	var dirt := types.num_of("dirt")
	var grass := types.num_of("grass")
	if ground_kind == MakerCatalog.GROUND_SEA:
		var c := sz / 2
		_slab(m, Vector3i(c - 4, 0, c - 4), Vector3i(c + 3, 0, c + 3), dirt)
		_slab(m, Vector3i(c - 4, 1, c - 4), Vector3i(c + 3, 1, c + 3), grass)
		return m
	_slab(m, Vector3i(0, 0, 0), Vector3i(sz - 1, 0, sz - 1), dirt)
	_slab(m, Vector3i(0, 1, 0), Vector3i(sz - 1, 1, sz - 1), grass)
	if ground_kind == MakerCatalog.GROUND_HILLS:
		var k := float(sz) / 32.0
		_hill(m, Vector2i(int(8 * k), int(9 * k)), int(5 * k), 3, types)
		_hill(m, Vector2i(int(23 * k), int(7 * k)), int(4 * k), 2, types)
		_hill(m, Vector2i(int(20 * k), int(24 * k)), int(6 * k), 4, types)
		_pond(m, Vector2i(int(9 * k), int(23 * k)), int(3 * k) + 1, types)
	return m


static func _slab(m: MakerMap, a: Vector3i, b: Vector3i, num: int) -> void:
	for y in range(a.y, b.y + 1):
		for z in range(a.z, b.z + 1):
			for x in range(a.x, b.x + 1):
				m.set_block(Vector3i(x, y, z), num)


## 계단처럼 층층이 줄어드는 둥근 언덕(위층마다 반지름 1~2칸 줄임). 맨 위는 잔디, 속은 흙.
static func _hill(m: MakerMap, c: Vector2i, r: int, h: int, types: BlockTypes) -> void:
	var dirt := types.num_of("dirt")
	var grass := types.num_of("grass")
	for layer in h:
		var rr := r - layer * maxi(1, r / h)
		if rr < 1:
			break
		var y := 2 + layer
		for z in range(c.y - rr, c.y + rr + 1):
			for x in range(c.x - rr, c.x + rr + 1):
				var d := Vector2(x - c.x, z - c.y).length()
				if d <= float(rr) + 0.3:
					m.set_block(Vector3i(x, y - 1, z), dirt)
					m.set_block(Vector3i(x, y, z), grass)


## 둥근 연못: 잔디 층을 물로, 가장자리는 모래.
static func _pond(m: MakerMap, c: Vector2i, r: int, types: BlockTypes) -> void:
	var water := types.num_of("water")
	var sand := types.num_of("sand")
	for z in range(c.y - r - 1, c.y + r + 2):
		for x in range(c.x - r - 1, c.x + r + 2):
			var d := Vector2(x - c.x, z - c.y).length()
			var p := Vector3i(x, 1, z)
			if d <= float(r) + 0.3:
				m.set_block(p, water)
			elif d <= float(r) + 1.3:
				m.set_block(p, sand)


## 땅 모양 틀(§3.3)이 바꿀 칸 {칸: 블록 번호}. at = 누른 땅 바로 위 칸, dir = 계단·다리가 뻗는 쪽(땅 위 네 방향 하나).
## 판 밖 칸도 돌려주므로 쓰는 쪽에서 잘라 낸다.
static func stamp_cells(kind: String, at: Vector3i, dir: Vector3i, types: BlockTypes) -> Dictionary:
	var out := {}
	var grass := types.num_of("grass")
	var dirt := types.num_of("dirt")
	match kind:
		"hill":
			for z in range(-3, 4):
				for x in range(-3, 4):
					var d := Vector2(x, z).length()
					if d <= 3.3:
						out[at + Vector3i(x, 0, z)] = grass
					if d <= 2.1:
						out[at + Vector3i(x, 0, z)] = dirt
						out[at + Vector3i(x, 1, z)] = grass
		"pond":
			var water := types.num_of("water")
			var sand := types.num_of("sand")
			for z in range(-3, 4):
				for x in range(-3, 4):
					var d := Vector2(x, z).length()
					var g := at + Vector3i(x, -1, z)
					if d <= 2.3:
						out[g] = water
						out[g + Vector3i.UP] = 0
					elif d <= 3.3:
						out[g] = sand
		"stairs":
			var plank := types.num_of("plank")
			for i in 4:
				for h in i + 1:
					out[at + dir * i + Vector3i(0, h, 0)] = plank
		"bridge":
			var board := types.num_of("plank")
			for i in 7:
				out[at + dir * i + Vector3i.DOWN] = board
	return out


## 내 땅에서 떠 오기(§3.2): center(x, z)를 가운데로 크기만큼 복사한다. 섬 0층 = 내 땅 −2층(흙), 1층 = −1층(잔디),
## 2층부터 = 내 땅 0층부터(놓은 블록). 공방에서 안 쓰는 블록(순간이동 문·묘목 등)은 빈 칸으로. 내 땅은 바꾸지 않는다.
static func from_land(land: LandData, center: Vector2i, sz: int, types: BlockTypes) -> MakerMap:
	var m := MakerMap.new(sz)
	m.ground = MakerCatalog.GROUND_LAND
	var x0 := center.x - sz / 2
	var z0 := center.y - sz / 2
	for y in MakerCatalog.HEIGHT:
		for z in sz:
			for x in sz:
				var v := land.get_block(Vector3i(x0 + x, y - 2, z0 + z))
				if v != 0 and MakerCatalog.block_ok(types, v):
					m.cells[x + z * sz + y * sz * sz] = v
	return m


## 블록 땅으로 짓는다(그리기·걷기·광선용). 섬 칸만 놓고, 그 밖은 처음 땅 그대로(안개 바다가 덮음).
func to_land(types: BlockTypes) -> LandData:
	var land := LandData.new(types)
	var n := size * size
	for i in cells.size():
		var v := cells[i]
		if v != 0:
			var y := i / n
			var r := i - y * n
			land.set_block(Vector3i(r % size, y, r / size), v)
	return land
