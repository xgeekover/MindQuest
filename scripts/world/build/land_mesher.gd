class_name LandMesher
extends RefCounted
## 블록 땅 덩어리 메시 만들기(W2, ADR-020 1항, docs/world3d/02 §3).
## - 덩어리(16³) 하나 = ArrayMesh 하나. 겉면 0 = 불투명(블록·십자 모양), 겉면 1 = 비침(유리·물).
## - 다른 불투명 블록에 가린 면은 만들지 않는다. 꼭짓점 그늘(UV2.x)은 면 바깥 이웃 세 칸으로.
## - 옆 덩어리까지 한 칸 더 읽은 18³ 배열을 먼저 채워 안쪽 반복에서 함수 호출을 줄인다.
## - 처음 땅 그대로인 땅속 덩어리는 64칸 기둥마다 잔디 윗면 한 장(ground_mesh)으로 그린다.
## 꼭짓점 좌표는 덩어리 원점 기준(MeshInstance3D 위치 = 덩어리 × 16).

const CH := 16
const P := 18
const P2 := 324
const AO_LEVELS := [0.55, 0.7, 0.85, 1.0]
const WATER_TOP := 0.875
const CLEAR_ALPHA := {"glass": 0.38, "water": 0.62, "ice": 0.6}
const BELOW_WORLD := 4   # 땅 아래는 단단한 바닥으로 본다(바닥 면을 만들지 않음)
## Y5: 윗면 모서리 이어 붙이기. 같은 블록이 같은 높이로 붙은 쪽 모서리는 셰이더가 어둡게 하지 않는다(홈 없앰).
## 불투명 겉면의 꼭짓점 색 알파 = 1 - 비트/15. 비트 1 = UV.x 0쪽(x-), 2 = UV.x 1쪽(x+), 4 = UV.y 0쪽(z+), 8 = UV.y 1쪽(z-).
## 알파 1(비트 0)이면 예전처럼 네 모서리 모두 둥글게 보인다.
const SEAM_ALL := 15

# 방향: 법선, 네 꼭짓점(0/1), 면 안 두 축(u, v)
const DIRS := [
	[Vector3i(1, 0, 0), [Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(1, 1, 1), Vector3(1, 0, 1)]],
	[Vector3i(-1, 0, 0), [Vector3(0, 0, 1), Vector3(0, 1, 1), Vector3(0, 1, 0), Vector3(0, 0, 0)]],
	[Vector3i(0, 1, 0), [Vector3(0, 1, 0), Vector3(0, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, 0)]],
	[Vector3i(0, -1, 0), [Vector3(0, 0, 1), Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, 1)]],
	[Vector3i(0, 0, 1), [Vector3(1, 0, 1), Vector3(1, 1, 1), Vector3(0, 1, 1), Vector3(0, 0, 1)]],
	[Vector3i(0, 0, -1), [Vector3(0, 0, 0), Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(1, 0, 0)]],
]
const FACE_UV := [Vector2(0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)]

static var _pre: Array = []   # 방향별 {off, n, corners, flip, ao: [[s1, s2, c] 오프셋 × 4]}
static var _offs := PackedInt32Array()   # 방향별 이웃 오프셋(안쪽 반복용)
static var _cv := PackedVector3Array()   # 방향 × 4 꼭짓점
static var _aoo := PackedInt32Array()    # 방향 × 4 꼭짓점 × (옆1, 옆2, 구석)
static var _flipb := PackedByteArray()   # 방향별 감기 순서 뒤집기
static var _nvs := PackedVector3Array()  # 방향별 법선


static func _prepare() -> void:
	if not _pre.is_empty():
		return
	for d in DIRS:
		var n: Vector3i = d[0]
		var corners: Array = d[1]
		var c0: Vector3 = corners[0]
		var c1: Vector3 = corners[1]
		var c2: Vector3 = corners[2]
		var flip := (c1 - c0).cross(c2 - c0).dot(Vector3(n)) > 0.0
		var aos: Array = []
		for cv in corners:
			var t := Vector3i(int(cv.x) * 2 - 1, int(cv.y) * 2 - 1, int(cv.z) * 2 - 1)
			var sides: Array = []
			if n.x == 0:
				sides.append(Vector3i(t.x, 0, 0))
			if n.y == 0:
				sides.append(Vector3i(0, t.y, 0))
			if n.z == 0:
				sides.append(Vector3i(0, 0, t.z))
			var s1: Vector3i = n + sides[0]
			var s2: Vector3i = n + sides[1]
			var cc: Vector3i = n + sides[0] + sides[1]
			aos.append([_po(s1), _po(s2), _po(cc)])
		_pre.append({"n": n, "off": _po(n), "corners": corners, "flip": flip, "ao": aos, "nv": Vector3(n)})
		_offs.append(_po(n))
		for k in 4:
			_cv.append(corners[k])
			for j in 3:
				_aoo.append(aos[k][j])
		_flipb.append(1 if flip else 0)
		_nvs.append(Vector3(n))


static func _po(v: Vector3i) -> int:
	return v.x + v.z * P + v.y * P2


## 18³ 바이트: 덩어리와 한 칸 둘레. 순서 (x+1) + (z+1)*18 + (y+1)*324.
## 줄(가로 18칸)마다 왼쪽 이웃 1칸 + 가운데 16칸(통째로 잘라 붙임) + 오른쪽 이웃 1칸으로 만든다.
static var _below := PackedByteArray()
static var _air := PackedByteArray()


static func padded(land: LandData, c: Vector3i, cut_y: int = 99999) -> PackedByteArray:
	if _air.is_empty():
		_air.resize(4096)
		_air.fill(0)
		_below.resize(4096)
		_below.fill(BELOW_WORLD)
	var src := []   # [dy+1][dz+1][dx+1]
	for dy in [-1, 0, 1]:
		var plane := []
		for dz in [-1, 0, 1]:
			var row := []
			for dx in [-1, 0, 1]:
				var nc := c + Vector3i(dx, dy, dz)
				if nc.y < LandTerrain.MIN_CY:
					row.append(_below)
				elif nc.y > LandTerrain.MAX_CY or not LandTerrain.chunk_in_bounds(nc):
					row.append(_air)
				else:
					row.append(land.chunk_bytes(nc))
			plane.append(row)
		src.append(plane)
	var out := PackedByteArray()
	for py in P:
		var cy := 0 if py == 0 else (2 if py == P - 1 else 1)
		var ly := 15 if py == 0 else (0 if py == P - 1 else py - 1)
		for pz in P:
			var cz := 0 if pz == 0 else (2 if pz == P - 1 else 1)
			var lz := 15 if pz == 0 else (0 if pz == P - 1 else pz - 1)
			var srow := ly * 256 + lz * 16
			var r: Array = src[cy][cz]
			var left: PackedByteArray = r[0]
			var mid: PackedByteArray = r[1]
			var right: PackedByteArray = r[2]
			out.append(left[srow + 15])
			out.append_array(mid.slice(srow, srow + 16))
			out.append(right[srow])
	# 위층 가리기(W3): 자른 높이보다 위 칸은 빈 칸으로 본다(잘린 면이 드러남)
	var first_cut := cut_y + 1 - (c.y * CH - 1)
	if first_cut < P:
		for py in range(maxi(0, first_cut), P):
			for k in P2:
				out[py * P2 + k] = 0
	return out


## 덩어리 메시. 그릴 것이 없으면 null. 겉면 0 = 불투명, 1 = 비침(있으면). cut_y = 위층 가리기 높이.
static func build_chunk(land: LandData, c: Vector3i, cut_y: int = 99999) -> ArrayMesh:
	var parts := build_parts(land, c, cut_y)
	var s0: _Surf = parts[0]
	var s1: _Surf = parts[1]
	if s0 == null and s1 == null:
		return null
	var m := ArrayMesh.new()
	if s0 != null:
		s0.commit(m)
	if s1 != null:
		s1.commit(m)
	# 겉면 순서를 알려 준다(불투명이 없으면 0번이 비침)
	m.set_meta("clear_surface", 1 if s0 != null and s1 != null else (0 if s0 == null else -1))
	return m


## [불투명 겉면 또는 null, 비침 겉면 또는 null]. 꼭짓점은 덩어리 원점 기준. 그리기 노드는 비침 겉면을 기둥마다 묶는다.
static func build_parts(land: LandData, c: Vector3i, cut_y: int = 99999) -> Array:
	_prepare()
	if c.y >= 0 and not land.is_materialized(c):
		return [null, null]   # 손대지 않은 하늘 덩어리는 비어 있다
	if c.y * CH > cut_y:
		return [null, null]   # 위층 가리기로 모두 숨김
	var t := land.types
	var pad := padded(land, c, cut_y)
	var s1 := _Surf.new()   # 비침 겉면(드묾): 함수로
	var sx := _Surf.new()   # 십자 모양(드묾): 함수로, 끝에 불투명 겉면에 붙임
	# 불투명 면(대부분)은 지역 배열에 바로 넣는다(함수 호출·속성 찾기를 줄여 빠르게)
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var C := PackedColorArray()
	var U := PackedVector2Array()
	var W := PackedVector2Array()
	var I := PackedInt32Array()
	var opaque := t.opaque
	var liquid := t.liquid
	var shape := t.shape
	var glows := t.glow
	var offs := _offs
	var aoo := _aoo
	var cvs := _cv
	var nvs := _nvs
	var flips := _flipb
	var lv: Array = AO_LEVELS
	var o0 := offs[0]
	var o1 := offs[1]
	var o2 := offs[2]
	var o3 := offs[3]
	var o4 := offs[4]
	var o5 := offs[5]
	var uv0 := Vector2(0, 1)
	var uv1 := Vector2(0, 0)
	var uv2 := Vector2(1, 0)
	var uv3 := Vector2(1, 1)
	for ly in CH:
		for lz in CH:
			var row := (ly + 1) * P2 + (lz + 1) * P + 1
			for lx in CH:
				var i := row + lx
				var b: int = pad[i]
				if b == 0:
					continue
				var is_op: bool = opaque[b] == 1
				# 안쪽 블록 빨리 건너뛰기: 여섯 이웃이 모두 불투명
				if is_op and opaque[pad[i + o0]] == 1 and opaque[pad[i + o1]] == 1 and opaque[pad[i + o2]] == 1 \
						and opaque[pad[i + o3]] == 1 and opaque[pad[i + o4]] == 1 and opaque[pad[i + o5]] == 1:
					continue
				var pos := Vector3(lx, ly, lz)
				if shape[b] != BlockTypes.SHAPE_CUBE:
					_cross(sx, pos, t.color[b], glows[b], t.look[b])
					continue
				var glow: float = glows[b]
				if not is_op:
					_clear_block(s1, t, pad, i, b, pos, opaque, liquid)
					continue
				var cside: Color = t.color[b]
				var ctop: Color = t.top_color[b]
				for k in 6:
					if opaque[pad[i + offs[k]]] == 1:
						continue
					var vi := V.size()
					var nv: Vector3 = nvs[k]
					var col: Color = ctop if k == 2 else cside
					# 알파는 이음 비트 자리라 블록 색의 알파는 쓰지 않는다(독립 리뷰 Y5: #rrggbbaa 색이 들어와도 모서리 그대로)
					col.a = 1.0 - _seams(pad, i, b, opaque) / float(SEAM_ALL) if k == 2 else 1.0
					var q := k * 12
					var sa: int = opaque[pad[i + aoo[q]]]
					var sb: int = opaque[pad[i + aoo[q + 1]]]
					var a0: int = 0 if (sa == 1 and sb == 1) else 3 - sa - sb - opaque[pad[i + aoo[q + 2]]]
					sa = opaque[pad[i + aoo[q + 3]]]
					sb = opaque[pad[i + aoo[q + 4]]]
					var a1: int = 0 if (sa == 1 and sb == 1) else 3 - sa - sb - opaque[pad[i + aoo[q + 5]]]
					sa = opaque[pad[i + aoo[q + 6]]]
					sb = opaque[pad[i + aoo[q + 7]]]
					var a2: int = 0 if (sa == 1 and sb == 1) else 3 - sa - sb - opaque[pad[i + aoo[q + 8]]]
					sa = opaque[pad[i + aoo[q + 9]]]
					sb = opaque[pad[i + aoo[q + 10]]]
					var a3: int = 0 if (sa == 1 and sb == 1) else 3 - sa - sb - opaque[pad[i + aoo[q + 11]]]
					var ck := k * 4
					V.append(pos + cvs[ck])
					V.append(pos + cvs[ck + 1])
					V.append(pos + cvs[ck + 2])
					V.append(pos + cvs[ck + 3])
					N.append(nv)
					N.append(nv)
					N.append(nv)
					N.append(nv)
					C.append(col)
					C.append(col)
					C.append(col)
					C.append(col)
					U.append(uv0)
					U.append(uv1)
					U.append(uv2)
					U.append(uv3)
					W.append(Vector2(lv[a0], glow))
					W.append(Vector2(lv[a1], glow))
					W.append(Vector2(lv[a2], glow))
					W.append(Vector2(lv[a3], glow))
					# 그늘이 고르지 않으면 대각선을 바꿔 줄무늬를 막는다
					var turn: bool = a0 + a2 < a1 + a3
					if flips[k] == 0:
						if turn:
							I.append_array([vi + 1, vi + 2, vi + 3, vi + 1, vi + 3, vi])
						else:
							I.append_array([vi, vi + 1, vi + 2, vi, vi + 2, vi + 3])
					else:
						if turn:
							I.append_array([vi + 1, vi + 3, vi + 2, vi + 1, vi, vi + 3])
						else:
							I.append_array([vi, vi + 2, vi + 1, vi, vi + 3, vi + 2])
	# 십자 모양을 불투명 겉면에 붙인다
	if not sx.v.is_empty():
		var base := V.size()
		V.append_array(sx.v)
		N.append_array(sx.n)
		C.append_array(sx.col)
		U.append_array(sx.uv)
		W.append_array(sx.uv2)
		for x in sx.idx:
			I.append(x + base)
	var s0: _Surf = null
	if not V.is_empty():
		s0 = _Surf.new()
		s0.v = V
		s0.n = N
		s0.col = C
		s0.uv = U
		s0.uv2 = W
		s0.idx = I
	return [s0, s1 if not s1.v.is_empty() else null]


## 비침 블록(유리·물) 한 칸의 면들.
static func _clear_block(s1: _Surf, t: BlockTypes, pad: PackedByteArray, i: int, b: int, pos: Vector3,
		opaque: PackedByteArray, liquid: PackedByteArray) -> void:
	var is_liq: bool = liquid[b] == 1
	var alpha: float = CLEAR_ALPHA.get(t.id_of(b), 0.45)
	var low_top: bool = is_liq and liquid[pad[i + P2]] == 0
	for k in 6:
		var nb: int = pad[i + _offs[k]]
		if opaque[nb] == 1:
			continue
		if nb == b or (is_liq and liquid[nb] == 1):
			continue
		if is_liq and k == 3 and nb != 0 and t.shape[nb] == BlockTypes.SHAPE_CUBE:
			continue   # 물 아래가 유리 등이면 바닥 면은 생략
		var col: Color = t.top_color[b] if k == 2 else t.color[b]
		col.a = alpha
		_face(s1, pad, i, k, pos, col, t.glow[b], opaque, low_top)


static func _face(s: _Surf, pad: PackedByteArray, i: int, k: int, pos: Vector3, col: Color, glow: float,
		opaque: PackedByteArray, low_top: bool) -> void:
	var i0 := s.v.size()
	var nv: Vector3 = _nvs[k]
	var base := k * 12
	var a0 := 0
	var a1 := 0
	var a2 := 0
	var a3 := 0
	for q in 4:
		var o := base + q * 3
		var a: int = opaque[pad[i + _aoo[o]]]
		var b: int = opaque[pad[i + _aoo[o + 1]]]
		var c: int = opaque[pad[i + _aoo[o + 2]]]
		var av: int = 0 if (a == 1 and b == 1) else 3 - a - b - c
		match q:
			0: a0 = av
			1: a1 = av
			2: a2 = av
			_: a3 = av
		var cv: Vector3 = _cv[k * 4 + q]
		if low_top and cv.y > 0.5:
			cv.y = WATER_TOP
		s.v.append(pos + cv)
		s.n.append(nv)
		s.col.append(col)
		s.uv.append(FACE_UV[q])
		s.uv2.append(Vector2(AO_LEVELS[av], glow))
	# 그늘이 고르지 않으면 대각선을 바꿔 줄무늬를 막는다
	var turn: bool = a0 + a2 < a1 + a3
	if _flipb[k] == 0:
		if turn:
			s.idx.append_array([i0 + 1, i0 + 2, i0 + 3, i0 + 1, i0 + 3, i0])
		else:
			s.idx.append_array([i0, i0 + 1, i0 + 2, i0, i0 + 2, i0 + 3])
	else:
		if turn:
			s.idx.append_array([i0 + 1, i0 + 3, i0 + 2, i0 + 1, i0, i0 + 3])
		else:
			s.idx.append_array([i0, i0 + 2, i0 + 1, i0, i0 + 3, i0 + 2])


## 작은 장식 블록(십자 모양, W3): 칸 안의 작은 상자 몇 개. 납작한 대각선 판은 비스듬히 위에서 보면 색 네모로만 보여서 바꿨다.
## 묘목 = 줄기 + 잎 상자, 모닥불 = 엇갈린 장작 둘 + 불꽃(빛남은 불꽃만). 모서리 음영 없음(UV 0.5).
const _TRUNK := Color(0.47, 0.32, 0.19)
const _LOG := Color(0.45, 0.28, 0.15)


static func _cross(s: _Surf, pos: Vector3, col: Color, glow: float, look: int = BlockTypes.LOOK_PLANT) -> void:
	col.a = 1.0   # 불투명 겉면 알파 = 이음 비트 자리(모서리 그대로)
	match look:
		BlockTypes.LOOK_FLOWER:
			_mini_box(s, pos, Vector3(0.46, 0.0, 0.46), Vector3(0.54, 0.5, 0.54), Color(0.36, 0.62, 0.3), 0.0)
			_mini_box(s, pos, Vector3(0.3, 0.12, 0.44), Vector3(0.46, 0.2, 0.56), Color(0.42, 0.7, 0.34), 0.0)
			_mini_box(s, pos, Vector3(0.3, 0.46, 0.3), Vector3(0.7, 0.62, 0.7), col, glow)
			_mini_box(s, pos, Vector3(0.42, 0.62, 0.42), Vector3(0.58, 0.68, 0.58), Color(1.0, 0.92, 0.55), glow)
			return
		BlockTypes.LOOK_MUSHROOM:
			_mini_box(s, pos, Vector3(0.4, 0.0, 0.4), Vector3(0.6, 0.36, 0.6), Color(0.96, 0.93, 0.86), 0.0)
			_mini_box(s, pos, Vector3(0.2, 0.36, 0.2), Vector3(0.8, 0.58, 0.8), col, glow)
			_mini_box(s, pos, Vector3(0.32, 0.58, 0.32), Vector3(0.68, 0.66, 0.68), col.lightened(0.15), glow)
			return
		BlockTypes.LOOK_PILLAR:
			_mini_box(s, pos, Vector3(0.18, 0.0, 0.18), Vector3(0.82, 0.12, 0.82), col.darkened(0.08), glow)
			_mini_box(s, pos, Vector3(0.26, 0.12, 0.26), Vector3(0.74, 0.88, 0.74), col, glow)
			_mini_box(s, pos, Vector3(0.18, 0.88, 0.18), Vector3(0.82, 1.0, 0.82), col.darkened(0.08), glow)
			return
		BlockTypes.LOOK_FENCE:
			_mini_box(s, pos, Vector3(0.38, 0.0, 0.38), Vector3(0.62, 1.0, 0.62), col, glow)
			for y in [0.32, 0.7]:
				_mini_box(s, pos, Vector3(0.0, y, 0.45), Vector3(1.0, y + 0.14, 0.55), col.darkened(0.06), glow)
				_mini_box(s, pos, Vector3(0.45, y, 0.0), Vector3(0.55, y + 0.14, 1.0), col.darkened(0.06), glow)
			return
		BlockTypes.LOOK_WINDOW:
			var fr := col
			_mini_box(s, pos, Vector3(0.0, 0.0, 0.4), Vector3(1.0, 0.14, 0.6), fr, glow)
			_mini_box(s, pos, Vector3(0.0, 0.86, 0.4), Vector3(1.0, 1.0, 0.6), fr, glow)
			_mini_box(s, pos, Vector3(0.0, 0.14, 0.4), Vector3(0.14, 0.86, 0.6), fr, glow)
			_mini_box(s, pos, Vector3(0.86, 0.14, 0.4), Vector3(1.0, 0.86, 0.6), fr, glow)
			_mini_box(s, pos, Vector3(0.46, 0.14, 0.42), Vector3(0.54, 0.86, 0.58), fr.darkened(0.05), glow)
			_mini_box(s, pos, Vector3(0.14, 0.14, 0.47), Vector3(0.86, 0.86, 0.53), Color(0.78, 0.9, 0.97), 0.0)
			return
		BlockTypes.LOOK_LATTICE:
			for k in [0.08, 0.46, 0.84]:
				_mini_box(s, pos, Vector3(k, 0.0, 0.44), Vector3(k + 0.08, 1.0, 0.56), col, glow)
				_mini_box(s, pos, Vector3(0.0, k, 0.44), Vector3(1.0, k + 0.08, 0.56), col.darkened(0.06), glow)
			return
	if look == BlockTypes.LOOK_FIRE:
		_mini_box(s, pos, Vector3(0.12, 0.0, 0.38), Vector3(0.88, 0.16, 0.62), _LOG, 0.0)
		_mini_box(s, pos, Vector3(0.38, 0.0, 0.12), Vector3(0.62, 0.16, 0.88), _LOG.darkened(0.1), 0.0)
		_mini_box(s, pos, Vector3(0.3, 0.16, 0.3), Vector3(0.7, 0.5, 0.7), col, glow)
		_mini_box(s, pos, Vector3(0.4, 0.5, 0.4), Vector3(0.6, 0.72, 0.6), col.lightened(0.35), glow)
		return
	_mini_box(s, pos, Vector3(0.43, 0.0, 0.43), Vector3(0.57, 0.38, 0.57), _TRUNK, 0.0)
	_mini_box(s, pos, Vector3(0.24, 0.32, 0.24), Vector3(0.76, 0.78, 0.76), col, glow)
	_mini_box(s, pos, Vector3(0.36, 0.78, 0.36), Vector3(0.64, 0.92, 0.64), col.lightened(0.12), glow)


## 칸 안의 상자 하나(여섯 면, 바깥만). a·b = 칸 안 좌표(0~1).
static func _mini_box(s: _Surf, pos: Vector3, a: Vector3, b: Vector3, col: Color, glow: float) -> void:
	var faces := [
		[Vector3(1, 0, 0), [Vector3(b.x, a.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(b.x, a.y, b.z)]],
		[Vector3(-1, 0, 0), [Vector3(a.x, a.y, b.z), Vector3(a.x, b.y, b.z), Vector3(a.x, b.y, a.z), Vector3(a.x, a.y, a.z)]],
		[Vector3(0, 1, 0), [Vector3(a.x, b.y, a.z), Vector3(a.x, b.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, a.z)]],
		[Vector3(0, -1, 0), [Vector3(a.x, a.y, b.z), Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z)]],
		[Vector3(0, 0, 1), [Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z), Vector3(a.x, a.y, b.z)]],
		[Vector3(0, 0, -1), [Vector3(a.x, a.y, a.z), Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, a.y, a.z)]],
	]
	for f in faces:
		var nrm: Vector3 = f[0]
		var q: Array = f[1]
		var i0 := s.v.size()
		for k in 4:
			s.v.append(pos + q[k])
			s.n.append(nrm)
			s.col.append(col)
			s.uv.append(Vector2(0.5, 0.5))
			s.uv2.append(Vector2(1.0, glow))
		# 바깥에서 보는 면이 앞면이 되도록 감는 방향을 법선으로 맞춘다
		var c1: Vector3 = q[1] - q[0]
		var c2: Vector3 = q[2] - q[0]
		if c1.cross(c2).dot(nrm) > 0.0:   # 정육면체 면과 같은 규칙(_flipb)
			s.idx.append_array([i0, i0 + 2, i0 + 1, i0, i0 + 3, i0 + 2])
		else:
			s.idx.append_array([i0, i0 + 1, i0 + 2, i0, i0 + 2, i0 + 3])


## 처음 땅 윗면: "처음 땅 그대로 그려도 되는" cy=−1 덩어리(덩어리 x, z 목록)마다 16×16 한 장. 보이는 범위를 한 메시로
## 묶어 드로우콜 1번. 좌표는 땅 원점 기준. 그릴 것이 없으면 null.
static func ground_mesh(types: BlockTypes, chunks_xz: Array) -> ArrayMesh:
	if chunks_xz.is_empty():
		return null
	var s := _Surf.new()
	var col: Color = types.top_color[LandTerrain.GRASS]
	col.a = 0.0   # Y5: 처음 땅은 모두 같은 높이 잔디라 칸 사이 홈이 없다
	var flip := _up_flip()
	for xz in chunks_xz:
		var o := Vector3(xz.x * CH, 0, xz.y * CH)
		var i0 := s.v.size()
		var cs := [Vector3(0, 0, 0), Vector3(0, 0, CH), Vector3(CH, 0, CH), Vector3(CH, 0, 0)]
		var uvs := [Vector2(0, 0), Vector2(0, CH), Vector2(CH, CH), Vector2(CH, 0)]
		for k in 4:
			s.v.append(o + cs[k])
			s.n.append(Vector3.UP)
			s.col.append(col)
			s.uv.append(uvs[k])
			s.uv2.append(Vector2(1.0, 0.0))
		s.idx.append_array([i0, i0 + 2, i0 + 1, i0, i0 + 3, i0 + 2] if flip else [i0, i0 + 1, i0 + 2, i0, i0 + 2, i0 + 3])
	var m := ArrayMesh.new()
	s.commit(m)
	return m


## Y5: 윗면 네 쪽 중 같은 블록이 같은 높이로 이어지는 쪽의 비트(위 칸이 비어 그 블록 윗면도 드러남).
static func _seams(pad: PackedByteArray, i: int, b: int, opaque: PackedByteArray) -> int:
	var fl := 0
	if pad[i - 1] == b and opaque[pad[i - 1 + P2]] == 0:
		fl |= 1
	if pad[i + 1] == b and opaque[pad[i + 1 + P2]] == 0:
		fl |= 2
	if pad[i + P] == b and opaque[pad[i + P + P2]] == 0:
		fl |= 4
	if pad[i - P] == b and opaque[pad[i - P + P2]] == 0:
		fl |= 8
	return fl


## Y5: 꼭짓점 색 알파에서 이음 비트를 읽는다(시험·셰이더와 같은 규칙).
static func seams_of(alpha: float) -> int:
	return clampi(int(round((1.0 - alpha) * SEAM_ALL)), 0, SEAM_ALL)


static func _up_flip() -> bool:
	_prepare()
	return _pre[2]["flip"]


class _Surf:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()

	## 다른 겉면을 off만큼 옮겨 붙인다(기둥마다 비침 겉면 묶기).
	func append(o: _Surf, off: Vector3) -> void:
		var base := v.size()
		for p in o.v:
			v.append(p + off)
		n.append_array(o.n)
		col.append_array(o.col)
		uv.append_array(o.uv)
		uv2.append_array(o.uv2)
		for x in o.idx:
			idx.append(x + base)

	func commit(m: ArrayMesh) -> void:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = col
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_INDEX] = idx
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
