class_name LandView
extends Node3D
## 블록 땅 그리기 노드(W2, ADR-020 1항). LandData를 보고 덩어리 메시를 만들고, 블록이 바뀌면 그 덩어리와
## 맞닿은 이웃 덩어리(경계·꼭짓점 그늘)만 다시 만든다.
## - 보이는 범위: 가운데 기둥(64칸)에서 radius 기둥까지. 그 밖은 데이터만 있고 메시는 없다.
## - 처음 땅 그대로인 땅속 덩어리는 윗면 한 장씩, 보이는 범위 전체를 메시 하나(Ground)로 묶는다(드로우콜 1번).
## - 비침 겉면(유리·물)은 덩어리마다 따로 그리지 않고 64칸 기둥마다 메시 하나로 묶는다(W3, 드로우콜).
## - 위층 가리기(W3): cut_y보다 위 블록은 그리지 않는다.
## - 블록이 바뀌면 그 덩어리와 면을 맞댄 이웃(urgent)은 바로 다음 화면에 꼭 만들고,
##   꼭짓점 그늘만 바뀌는 모서리 이웃은 한 화면에 budget_ms까지 나눠 만든다. 시험·짓기 화면은 rebuild_now.

const CH := 16
const SHADER_SOLID := "res://assets/shaders/block_voxel.gdshader"
const SHADER_CLEAR := "res://assets/shaders/block_voxel_clear.gdshader"

var land: LandData
var radius := 2
var budget_ms := 8.0
var center_col := Vector2i.ZERO
var mat_solid: ShaderMaterial
var mat_clear: ShaderMaterial
var chunk_nodes := {}   # Vector3i -> MeshInstance3D
var ground_node: MeshInstance3D
var clear_nodes := {}   # Vector2i(기둥) -> MeshInstance3D (비침 겉면 묶음)
var _clear_parts := {}  # Vector3i(덩어리) -> LandMesher._Surf
var _clear_dirty := {}  # Vector2i -> true
## 위층 가리기 높이(이보다 위는 숨김). 99999 = 끔
var cut_y := 99999
var _ground_dirty := false
var _dirty_chunks := {}
var _urgent := {}       # 다음 화면에 꼭 만들 덩어리(바뀐 덩어리·면 이웃)
var _dirty_cols := {}
var _cols := {}         # 보이는 기둥
var _seen_mat := {}     # 이미 이웃을 챙긴 만든 덩어리
## 처음 땅 한 장으로 그린 덩어리 수
var ground_quads := 0
## 마지막 다시 만들기에 걸린 시간(ms)
var last_rebuild_ms := 0.0


func setup(l: LandData, r: int = 2) -> void:
	land = l
	radius = r
	mat_solid = ShaderMaterial.new()
	mat_solid.shader = load(SHADER_SOLID)
	mat_clear = ShaderMaterial.new()
	mat_clear.shader = load(SHADER_CLEAR)
	if not land.block_changed.is_connected(_on_block_changed):
		land.block_changed.connect(_on_block_changed)


func _exit_tree() -> void:
	if land != null and land.block_changed.is_connected(_on_block_changed):
		land.block_changed.disconnect(_on_block_changed)


## 보는 자리를 옮긴다(캐릭터·카메라). 새로 보이는 기둥은 만들고, 멀어진 기둥 메시는 치운다.
func focus(world_pos: Vector3) -> void:
	var cc := Vector2i(floori(world_pos.x / 64.0), floori(world_pos.z / 64.0))
	if cc == center_col and not _cols.is_empty():
		return
	center_col = cc
	var want := {}
	for dx in range(-radius, radius + 1):
		for dz in range(-radius, radius + 1):
			var col := cc + Vector2i(dx, dz)
			if col.x < -32 or col.x > 31 or col.y < -32 or col.y > 31:
				continue
			want[col] = true
			if not _cols.has(col):
				_mark_col_all(col)
	for col in _cols.keys():
		if not want.has(col):
			_drop_col(col)
	_cols = want


func _mark_col_all(col: Vector2i) -> void:
	land.ensure_col(col)
	_dirty_cols[col] = true
	_ground_dirty = true
	for c in _needed_chunks(col):
		_dirty_chunks[c] = true


func _drop_col(col: Vector2i) -> void:
	_ground_dirty = true
	if clear_nodes.has(col):
		clear_nodes[col].queue_free()
		clear_nodes.erase(col)
	_clear_dirty.erase(col)
	for c in _clear_parts.keys():
		if (c.x >> 2) == col.x and (c.z >> 2) == col.y:
			_clear_parts.erase(c)
	for c in chunk_nodes.keys():
		if (c.x >> 2) == col.x and (c.z >> 2) == col.y:
			chunk_nodes[c].queue_free()
			chunk_nodes.erase(c)
			_dirty_chunks.erase(c)
	_dirty_cols.erase(col)


## 이 기둥에서 덩어리 메시가 필요한 덩어리: 만든(materialized) 덩어리와, 그 이웃 중 처음 땅 덩어리(땅속).
func _needed_chunks(col: Vector2i) -> Array:
	var out := {}
	for c in land.column_chunk_keys(col):
		out[c] = true
	# 이웃 기둥의 만든 덩어리가 이 기둥 경계에 닿아도 이 기둥 땅속 덩어리 옆면이 드러난다
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			if dx == 0 and dz == 0:
				continue
			for c in land.column_chunk_keys(col + Vector2i(dx, dz)):
				for d in _NB6:
					var nc: Vector3i = c + d
					if (nc.x >> 2) == col.x and (nc.z >> 2) == col.y:
						out[nc] = true
	for c in out.keys().duplicate():
		for d in _NB6:
			var nc: Vector3i = c + d
			if (nc.x >> 2) == col.x and (nc.z >> 2) == col.y and nc.y < 0 and nc.y >= LandTerrain.MIN_CY:
				out[nc] = true
	return out.keys()


const _NB6 := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]


## 처음 땅 한 장으로 그려도 되는 cy=-1 덩어리: 자신과 위·아래, 옆 네 덩어리가 모두 처음 땅 그대로.
func _fast_ground(c: Vector3i) -> bool:
	# 위 덩어리(0층 위)에 블록을 놓아도 땅속 면은 드러나지 않는다. 아래는 파야만 바뀐다.
	if land.is_materialized(c) or land.is_materialized(c + Vector3i.DOWN):
		return false
	for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		var nc: Vector3i = c + d
		if LandTerrain.chunk_in_bounds(nc) and land.is_materialized(nc):
			return false
	return true


func _on_block_changed(p: Vector3i, _old: int, _now: int) -> void:
	var c := LandData.chunk_of(p)
	var l := Vector3i(p.x & 15, p.y & 15, p.z & 15)
	var xs := [0] + ([-1] if l.x == 0 else []) + ([1] if l.x == 15 else [])
	var ys := [0] + ([-1] if l.y == 0 else []) + ([1] if l.y == 15 else [])
	var zs := [0] + ([-1] if l.z == 0 else []) + ([1] if l.z == 15 else [])
	for dx in xs:
		for dy in ys:
			for dz in zs:
				var nc: Vector3i = c + Vector3i(dx, dy, dz)
				if not LandTerrain.chunk_in_bounds(nc):
					continue
				var col := LandData.col_of_chunk(nc)
				if _cols.has(col):
					_dirty_chunks[nc] = true
					# 자기 덩어리와 면을 맞댄 이웃은 바로(구멍이 한 화면이라도 보이지 않게)
					if absi(dx) + absi(dy) + absi(dz) <= 1:
						_urgent[nc] = true
	if c.y <= 0:
		_ground_dirty = true
	# 처음 바뀐 덩어리면 땅속 이웃도 이제 옆면을 그려야 한다(덩어리마다 한 번)
	if _seen_mat.has(c):
		return
	_seen_mat[c] = true
	for d in _NB6:
		var nc: Vector3i = c + d
		if nc.y < 0 and nc.y >= LandTerrain.MIN_CY and _cols.has(LandData.col_of_chunk(nc)) and not chunk_nodes.has(nc):
			_dirty_chunks[nc] = true
			_urgent[nc] = true
			_ground_dirty = true


func _process(_dt: float) -> void:
	if _dirty_chunks.is_empty() and _dirty_cols.is_empty() and not _ground_dirty and _clear_dirty.is_empty():
		return
	_rebuild(budget_ms)


## 밀린 메시를 모두 바로 만든다. 걸린 ms.
func rebuild_now() -> float:
	return _rebuild(INF)


func _rebuild(limit_ms: float) -> float:
	var t0 := Time.get_ticks_usec()
	for col in _dirty_cols.keys():
		_check_col(col)
		_dirty_cols.erase(col)
	if _ground_dirty:
		_build_ground()
	for c in _urgent.keys():
		_build_chunk(c)
		_dirty_chunks.erase(c)
	_urgent.clear()
	for c in _dirty_chunks.keys():
		if float(Time.get_ticks_usec() - t0) / 1000.0 > limit_ms:
			break
		_build_chunk(c)
		_dirty_chunks.erase(c)
	for col in _clear_dirty.keys():
		_build_clear(col)
	_clear_dirty.clear()
	last_rebuild_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	return last_rebuild_ms


## 바뀐 덩어리만 바로 만들고 나머지는 남겨 둔다(짓기 화면의 한 화면과 같음). 걸린 ms.
func rebuild_urgent() -> float:
	return _rebuild(0.0)


## 이 기둥의 땅속 덩어리 가운데 한 장으로 못 그리는 것을 덩어리 메시 목록에 넣는다.
func _check_col(col: Vector2i) -> void:
	for lx in 4:
		for lz in 4:
			var c := Vector3i(col.x * 4 + lx, -1, col.y * 4 + lz)
			if not _fast_ground(c) and not chunk_nodes.has(c):
				_dirty_chunks[c] = true


func _build_ground() -> void:
	_ground_dirty = false
	var fast: Array = []
	for col in _cols.keys():
		for lx in 4:
			for lz in 4:
				var c := Vector3i(col.x * 4 + lx, -1, col.y * 4 + lz)
				if _fast_ground(c) and not chunk_nodes.has(c):
					fast.append(Vector2i(c.x, c.z))
	var m := LandMesher.ground_mesh(land.types, fast)
	if m == null:
		if ground_node != null:
			ground_node.queue_free()
			ground_node = null
		return
	if ground_node == null:
		ground_node = MeshInstance3D.new()
		ground_node.name = "Ground"
		add_child(ground_node)
	ground_node.mesh = m
	ground_node.material_override = mat_solid
	ground_quads = fast.size()


func _build_chunk(c: Vector3i) -> void:
	var node: MeshInstance3D = chunk_nodes.get(c)
	# 처음 땅 한 장으로 그리는 덩어리는 따로 그리지 않는다
	var parts: Array = [null, null]
	if not (c.y == -1 and _fast_ground(c)):
		parts = LandMesher.build_parts(land, c, cut_y)
	var had_clear := _clear_parts.has(c)
	if parts[1] != null:
		_clear_parts[c] = parts[1]
	else:
		_clear_parts.erase(c)
	if had_clear or parts[1] != null:
		_clear_dirty[LandData.col_of_chunk(c)] = true
	if parts[0] == null:
		if node != null:
			node.queue_free()
			chunk_nodes.erase(c)
			if c.y == -1:
				_ground_dirty = true   # 이제 한 장으로 그림
		return
	var m := ArrayMesh.new()
	parts[0].commit(m)
	if node == null:
		node = MeshInstance3D.new()
		node.name = "Chunk_%d_%d_%d" % [c.x, c.y, c.z]
		node.position = Vector3(c * CH)
		add_child(node)
		chunk_nodes[c] = node
	node.mesh = m
	node.material_override = mat_solid


## 기둥의 비침 겉면(유리·물)을 메시 하나로 묶는다.
func _build_clear(col: Vector2i) -> void:
	var s := LandMesher._Surf.new()
	for c in _clear_parts.keys():
		if (c.x >> 2) == col.x and (c.z >> 2) == col.y:
			s.append(_clear_parts[c], Vector3(c * CH))
	var node: MeshInstance3D = clear_nodes.get(col)
	if s.v.is_empty():
		if node != null:
			node.queue_free()
			clear_nodes.erase(col)
		return
	var m := ArrayMesh.new()
	s.commit(m)
	if node == null:
		node = MeshInstance3D.new()
		node.name = "Clear_%d_%d" % [col.x, col.y]
		add_child(node)
		clear_nodes[col] = node
	node.mesh = m
	node.material_override = mat_clear


## 위층 가리기 높이를 바꾼다(그 위 블록을 숨김). 99999면 모두 보임. 보이는 덩어리를 다시 만든다.
func set_cut(y: int) -> void:
	y = maxi(0, y)
	if y == cut_y:
		return
	cut_y = y
	for c in chunk_nodes.keys():
		_dirty_chunks[c] = true
	for c in _clear_parts.keys():
		_dirty_chunks[c] = true
	for col in _cols.keys():
		for c in land.column_chunk_keys(col):
			_dirty_chunks[c] = true


## 메시 수(드로우콜 어림): 덩어리 겉면 수 + 땅 윗면 1
func surface_count() -> int:
	return (1 if ground_node != null else 0) + chunk_nodes.size() + clear_nodes.size()
