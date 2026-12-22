class_name MakerRules
extends RefCounted
## 공방 거리 놓기 규칙(M2, docs/maker/PLAN_MAKER.md §4·§5.1). 만드는 판과 받은 섬 검사(M5)가 같은 규칙을 쓴다.
## 거리 = {"k": 종류, "a": [x, y, z], "b": [x, y, z], "n": 번호}. a는 거리가 서는 칸(발 높이).
## 자동 로드에 기대지 않아 단위 시험에서 바로 쓴다.

static func v3(raw) -> Vector3i:
	if typeof(raw) == TYPE_ARRAY and raw.size() == 3:
		return Vector3i(int(raw[0]), int(raw[1]), int(raw[2]))
	return Vector3i(-1, -1, -1)


static func arr(p: Vector3i) -> Array:
	return [p.x, p.y, p.z]


static func solid(m: MakerMap, types: BlockTypes, p: Vector3i) -> bool:
	var b := m.get_block(p)
	return b != 0 and types.solid[b] == 1


## 설 수 있는 칸: 그 칸과 위 칸이 비었고(물은 안 됨), 아래 칸이 단단하다. 판 안이어야 한다.
static func standable(m: MakerMap, types: BlockTypes, p: Vector3i) -> bool:
	if not m.in_board(p) or p.y < 1 or p.y + 1 >= MakerCatalog.HEIGHT:
		return false
	return m.get_block(p) == 0 and m.get_block(p + Vector3i.UP) == 0 and solid(m, types, p + Vector3i.DOWN)


## 이 거리가 차지하는 칸(겹침·블록 놓기 막기용). 흐림이는 길의 양 끝, 큰 흐림이는 두 칸.
static func cells_of(p: Dictionary) -> Array:
	var k := int(p.get("k", 0))
	var a := v3(p.get("a"))
	if k == MakerCatalog.P_GATE:
		var step := Vector3i(1, 0, 0) if MakerCatalog.gate_axis(int(p.get("n", 0))) == 1 else Vector3i(0, 0, 1)
		return [a, a + step]
	if k in MakerCatalog.TWO_POINT:
		var b := v3(p.get("b"))
		return [a] if b == a else [a, b]
	return [a]


## 사라지는 구름 발판이 비워 두어야 하는 칸: 구름 칸과 그 위 두 칸(밟고 서는 자리)
static func cloud_cells(p: Dictionary) -> Array:
	var a := v3(p.get("a"))
	return [a, a + Vector3i.UP, a + Vector3i.UP * 2]


## 흐림이·안개 공 길의 칸(a에서 b까지 한 줄)
static func path_cells(p: Dictionary) -> Array:
	var a := v3(p.get("a"))
	var b := v3(p.get("b"))
	var out: Array = []
	var d := b - a
	var n := maxi(absi(d.x), absi(d.z))
	var step := Vector3i(signi(d.x), 0, signi(d.z))
	for i in n + 1:
		out.append(a + step * i)
	return out


## 어느 거리가 이 칸을 차지하나(없으면 -1)
static func piece_at(m: MakerMap, c: Vector3i) -> int:
	for i in m.pieces.size():
		if cells_of(m.pieces[i]).has(c):
			return i
	return -1


## 이 칸 블록이 거리를 받치고 있나(빼면 거리가 뜸)
static func supports_piece(m: MakerMap, c: Vector3i) -> bool:
	for p in m.pieces:
		if int(p.get("k", 0)) == MakerCatalog.P_CLOUD:
			continue   # 구름은 떠 있다(받침 없음)
		for q in cells_of(p):
			if q + Vector3i.DOWN == c:
				return true
	return false


static func count_kind(m: MakerMap, k: int, skip: int = -1) -> int:
	var n := 0
	for i in m.pieces.size():
		if i != skip and int(m.pieces[i].get("k", 0)) == k:
			n += 1
	return n


static func count_traps(m: MakerMap, skip: int = -1) -> int:
	var n := 0
	for i in m.pieces.size():
		if i != skip and MakerCatalog.is_trap(int(m.pieces[i].get("k", 0))):
			n += 1
	return n


static func start_cell(m: MakerMap):
	for p in m.pieces:
		if int(p.get("k", 0)) == MakerCatalog.P_START:
			return v3(p.get("a"))
	return null


static func _near_start(m: MakerMap, c: Vector3i) -> bool:
	var s = start_cell(m)
	if s == null:
		return false
	return maxi(absi(c.x - s.x), absi(c.z - s.z)) <= MakerCatalog.START_CLEAR and absi(c.y - s.y) <= 2


## 이 거리를 놓을 수 있나. 되면 "", 안 되면 아이에게 보일 까닭. skip = 옮기는 중인 자기 자신(번호).
## replace_single: 시작·도착·보스 문처럼 하나뿐인 거리는 새로 놓으면 옛 것을 옮긴다(개수 검사에서 뺌).
static func check(m: MakerMap, types: BlockTypes, p: Dictionary, skip: int = -1) -> String:
	var k := int(p.get("k", 0))
	if k < 1 or k > MakerCatalog.PIECE_KINDS:
		return "모르는 거리예요."
	var n := int(p.get("n", 0))
	if n < 0 or n > 255:
		return "모르는 거리예요."
	var a := v3(p.get("a"))
	var single := int(MakerCatalog.PIECE_MAX.get(k, 1)) == 1
	if not single:
		if MakerCatalog.is_trap(k):
			if count_traps(m, skip) >= MakerCatalog.TRAP_MAX:
				return "함정은 %d개까지 놓을 수 있어요." % MakerCatalog.TRAP_MAX
		elif count_kind(m, k, skip) >= int(MakerCatalog.PIECE_MAX.get(k, 1)):
			return "%s %d개까지 놓을 수 있어요." % [Josa.eun(MakerCatalog.PIECE_NAMES[k]), int(MakerCatalog.PIECE_MAX.get(k, 1))]
	if k == MakerCatalog.P_SIGN and n >= MakerCatalog.SIGNS.size():
		return "모르는 표지판이에요."
	if k in [MakerCatalog.P_ENEMY, MakerCatalog.P_GATE] and MakerCatalog.enemy_look(n) != (n & 3):
		return "모르는 흐림이에요."
	if k == MakerCatalog.P_BOSS_DOOR and n >= MakerCatalog.BOSS_LOOKS.size():
		return "모르는 보스예요."
	# 도착 깃발과 보스 문은 섬의 끝이라 하나만
	if k in [MakerCatalog.P_GOAL, MakerCatalog.P_BOSS_DOOR]:
		var other_k := MakerCatalog.P_BOSS_DOOR if k == MakerCatalog.P_GOAL else MakerCatalog.P_GOAL
		if count_kind(m, other_k, skip) > 0:
			return "도착 깃발과 보스 문 가운데 하나만 놓을 수 있어요. 먼저 다른 하나를 빼 주세요."
	if k == MakerCatalog.P_CLOUD:
		return _check_cloud(m, a, skip)
	var cells := cells_of(p)
	if k == MakerCatalog.P_PORTAL:
		var pb := v3(p.get("b"))
		if pb == a:
			return "순간이동 문 두 개는 서로 다른 곳에 놓아요."
		if maxi(absi(pb.x - a.x), absi(pb.z - a.z)) < 2 and absi(pb.y - a.y) < 2:
			return "순간이동 문 두 개는 조금 떨어뜨려 놓아요."
	if k in MakerCatalog.PATHS:
		var b := v3(p.get("b"))
		if b.y != a.y or (b.x != a.x and b.z != a.z):
			return "길은 한 줄로 곧게 놓아요."
		if maxi(absi(b.x - a.x), absi(b.z - a.z)) > MakerCatalog.PATH_MAX:
			return "길은 %d칸까지예요." % (MakerCatalog.PATH_MAX + 1)
		cells = path_cells(p)
	for c in cells:
		if not standable(m, types, c):
			return "설 수 있는 땅 위에 놓아요."
		var other := piece_at(m, c)
		if other >= 0 and other != skip:
			return "여기에는 벌써 다른 거리가 있어요."
	if k == MakerCatalog.P_GATE:
		# 큰 흐림이는 두 칸 틈에: 두 칸 양쪽 끝 바로 밖이 단단한 벽이어야 한다
		var step := Vector3i(1, 0, 0) if MakerCatalog.gate_axis(n) == 1 else Vector3i(0, 0, 1)
		if not (solid(m, types, a - step) and solid(m, types, a + step * 2)):
			return "큰 흐림이는 벽 사이 두 칸 틈에 세워요."
	if k in [MakerCatalog.P_ENEMY, MakerCatalog.P_GATE] or MakerCatalog.is_trap(k):
		for c in cells:
			if _near_start(m, c):
				return "시작 자리 가까이에는 흐림이나 함정을 놓지 않아요."
	if k == MakerCatalog.P_START:
		for i in m.pieces.size():
			var q: Dictionary = m.pieces[i]
			var qk := int(q.get("k", 0))
			if i != skip and (qk in [MakerCatalog.P_ENEMY, MakerCatalog.P_GATE] or MakerCatalog.is_trap(qk)):
				for c in (path_cells(q) if qk in MakerCatalog.PATHS else cells_of(q)):
					if maxi(absi(c.x - a.x), absi(c.z - a.z)) <= MakerCatalog.START_CLEAR and absi(c.y - a.y) <= 2:
						return "흐림이나 함정과 너무 가까워요. 조금 떨어진 곳에 놓아요."
	return ""


## 구름 발판: 빈 칸(떠 있어도 됨)이고 위 두 칸이 비어 밟고 설 수 있어야 한다. 다른 거리·시작 자리 둘레와 겹치지 않는다.
static func _check_cloud(m: MakerMap, a: Vector3i, skip: int) -> String:
	if not m.in_board(a) or a.y < 1 or a.y + 2 >= MakerCatalog.HEIGHT:
		return "구름 발판은 섬 판 안 빈 곳에 놓아요."
	for c in [a, a + Vector3i.UP, a + Vector3i.UP * 2]:
		if m.get_block(c) != 0:
			return "구름 발판은 빈 곳에 놓고, 위에 설 자리를 비워 두어요."
	for i in m.pieces.size():
		if i == skip:
			continue
		var q: Dictionary = m.pieces[i]
		var qc: Array = cloud_cells(q) if int(q.get("k", 0)) == MakerCatalog.P_CLOUD else (path_cells(q) if int(q.get("k", 0)) in MakerCatalog.PATHS else cells_of(q))
		for c in [a, a + Vector3i.UP]:
			if qc.has(c):
				return "여기에는 벌써 다른 거리가 있어요."
	if _near_start(m, a + Vector3i.UP):
		return "시작 자리 가까이에는 흐림이나 함정을 놓지 않아요."
	if count_traps(m, skip) >= MakerCatalog.TRAP_MAX:
		return "함정은 %d개까지 놓을 수 있어요." % MakerCatalog.TRAP_MAX
	return ""


## 섬 전체 거리 검사(받은 섬·완성 전). 문제가 없으면 [].
static func check_all(m: MakerMap, types: BlockTypes) -> Array:
	var out: Array = []
	for i in m.pieces.size():
		var why := check(m, types, m.pieces[i], i)
		if why != "":
			out.append("%d: %s" % [i, why])
	for k in MakerCatalog.PIECE_MAX.keys():
		if int(MakerCatalog.PIECE_MAX[k]) == 1 and count_kind(m, int(k)) > 1:
			out.append("%s 여러 개" % MakerCatalog.PIECE_NAMES[int(k)])
	return out
