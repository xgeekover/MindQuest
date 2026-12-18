extends Node
## 두 방법을 같은 장애물·같은 출발/도착 쌍으로 잰다.
## A. NavigationRegion3D: 정적 충돌체에서 런타임으로 내비 메시 굽기 → NavigationServer3D.map_get_path
## B. AStarGrid2D: 0.5m 격자, 충돌체를 물리 질의로 막힘 칸 표시 → get_point_path
## 장면 1: 실제 마을(TownWorld). 장면 2: 앞으로의 숲 지역을 흉내 낸 60×60 공간 + 상자 150개.

const AGENT_R := 0.5   # 플레이어 반지름 0.35를 칸(0.25) 배수로 올림
const CELL := 0.5
const PAIRS := 200
var rng := RandomNumberGenerator.new()
var results: Array = []


func run() -> void:
	rng.seed = 20261217
	if OS.get_environment("SKIP_TOWN") == "":
		var town := TownWorld.new()
		get_tree().root.add_child(town)
		await _frames(5)
		town.set_input_enabled(false)
		await _measure("마을(1.x TownWorld)", town, 38.0, Vector3.ZERO)
		town.queue_free()
		await _frames(3)
	var forest := _synthetic_forest()
	get_tree().root.add_child(forest)
	await _frames(5)
	await _measure("가상 숲 60×60, 장애물 150개", forest, 29.0, forest.position)
	forest.queue_free()
	await _frames(2)
	print("SPIKE_RESULT ", JSON.stringify(results))
	get_tree().quit(0)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _synthetic_forest() -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(0, 0, 500)
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(60, 0.4, 60)
	cs.shape = b
	cs.position = Vector3(0, -0.2, 0)
	ground.add_child(cs)
	n.add_child(ground)
	for i in 150:
		var p := Vector3(rng.randf_range(-27, 27), 1, rng.randf_range(-27, 27))
		if p.length() < 3.0:
			continue
		var s := Vector3(rng.randf_range(0.8, 3.0), 2, rng.randf_range(0.8, 3.0))
		var body := StaticBody3D.new()
		var c2 := CollisionShape3D.new()
		var bb := BoxShape3D.new()
		bb.size = s
		c2.shape = bb
		body.add_child(c2)
		body.position = p
		n.add_child(body)
	return n


func _pairs(radius: float, center: Vector3, space: PhysicsDirectSpaceState3D) -> Array:
	var out: Array = []
	var guard := 0
	while out.size() < PAIRS and guard < 20000:
		guard += 1
		var a := center + Vector3(rng.randf_range(-radius, radius), 0, rng.randf_range(-radius, radius))
		var c := center + Vector3(rng.randf_range(-radius, radius), 0, rng.randf_range(-radius, radius))
		if (a - center).length() > radius or (c - center).length() > radius:
			continue
		if _blocked(space, a) or _blocked(space, c):
			continue
		out.append([a, c])
	return out


var _shape_q: PhysicsShapeQueryParameters3D


func _blocked(space: PhysicsDirectSpaceState3D, p: Vector3) -> bool:
	if _shape_q == null:
		_shape_q = PhysicsShapeQueryParameters3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(CELL, 1.2, CELL)
		_shape_q.shape = box
	_shape_q.transform = Transform3D(Basis(), p + Vector3(0, 0.8, 0))
	return not space.intersect_shape(_shape_q, 1).is_empty()


func _measure(label: String, scene: Node3D, radius: float, center: Vector3) -> void:
	var space := scene.get_world_3d().direct_space_state
	var pairs := _pairs(radius, center, space)
	var r := {"scene": label, "pairs": pairs.size()}
	# ---------------- A. NavigationRegion3D 런타임 굽기
	var nm := NavigationMesh.new()
	nm.agent_radius = AGENT_R
	nm.agent_height = 1.5
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	var src := NavigationMeshSourceGeometryData3D.new()
	var t0 := Time.get_ticks_usec()
	NavigationServer3D.parse_source_geometry_data(nm, src, scene)
	var t1 := Time.get_ticks_usec()
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	var t2 := Time.get_ticks_usec()
	# 굽힌 꼭짓점은 장면 기준 좌표라서, 다 굽은 메시를 장면 안에 새 지역 노드로 붙인다.
	var nav := NavigationRegion3D.new()
	nav.navigation_mesh = nm
	var ts := Time.get_ticks_usec()
	scene.add_child(nav)
	var map := nav.get_navigation_map()
	# 4.x 내비 맵은 별도 스레드에서 비동기로 동기화된다. 실제로 길을 찾을 수 있을 때까지 기다린다.
	var probe: Vector3 = pairs[0][0]
	var synced := false
	for i in 600:
		await _frames(1)
		var cp := NavigationServer3D.map_get_closest_point(map, probe)
		if Vector2(cp.x - probe.x, cp.z - probe.z).length() < 1.0:
			synced = true
			break
	r["nav_sync_ms"] = snappedf((Time.get_ticks_usec() - ts) / 1000.0, 0.1)
	r["nav_synced"] = synced
	r["nav_parse_ms"] = snappedf((t1 - t0) / 1000.0, 0.01)
	r["nav_bake_ms"] = snappedf((t2 - t1) / 1000.0, 0.01)
	r["nav_polygons"] = nm.get_polygon_count()
	r["nav_vertices"] = nm.get_vertices().size()
	var found := 0
	var total_len := 0.0
	var tq := Time.get_ticks_usec()
	for pr in pairs:
		var path := NavigationServer3D.map_get_path(map, pr[0], pr[1], true)
		if path.size() >= 2 and path[path.size() - 1].distance_to(pr[1]) < 0.8:
			found += 1
			for i in range(1, path.size()):
				total_len += path[i - 1].distance_to(path[i])
	var tqe := Time.get_ticks_usec()
	r["nav_query_avg_ms"] = snappedf((tqe - tq) / 1000.0 / max(1, pairs.size()), 0.001)
	r["nav_found"] = found
	r["nav_avg_len"] = snappedf(total_len / max(1, found), 0.01)
	nav.queue_free()
	# ---------------- B. AStarGrid2D
	var size := int(ceil(radius * 2.0 / CELL)) + 2
	var origin := center - Vector3(radius, 0, radius)
	var g := AStarGrid2D.new()
	var ta := Time.get_ticks_usec()
	g.region = Rect2i(0, 0, size, size)
	g.cell_size = Vector2(CELL, CELL)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.update()
	var solid := 0
	for x in size:
		for z in size:
			var wp := origin + Vector3(x * CELL, 0, z * CELL)
			if (wp - center).length() > radius or _blocked(space, wp):
				g.set_point_solid(Vector2i(x, z), true)
				solid += 1
	var tb := Time.get_ticks_usec()
	r["grid_cells"] = size * size
	r["grid_solid"] = solid
	r["grid_build_ms"] = snappedf((tb - ta) / 1000.0, 0.01)
	var gfound := 0
	var glen := 0.0
	var tg := Time.get_ticks_usec()
	for pr in pairs:
		var a := Vector2i(roundi((pr[0].x - origin.x) / CELL), roundi((pr[0].z - origin.z) / CELL))
		var c := Vector2i(roundi((pr[1].x - origin.x) / CELL), roundi((pr[1].z - origin.z) / CELL))
		if not g.is_in_boundsv(a) or not g.is_in_boundsv(c) or g.is_point_solid(a) or g.is_point_solid(c):
			continue
		var pts := g.get_point_path(a, c)
		if pts.size() >= 2:
			gfound += 1
			for i in range(1, pts.size()):
				glen += pts[i - 1].distance_to(pts[i])
	var tge := Time.get_ticks_usec()
	r["grid_query_avg_ms"] = snappedf((tge - tg) / 1000.0 / max(1, pairs.size()), 0.001)
	r["grid_found"] = gfound
	r["grid_avg_len"] = snappedf(glen / max(1, gfound), 0.01)
	results.append(r)
	print("SPIKE ", JSON.stringify(r))
