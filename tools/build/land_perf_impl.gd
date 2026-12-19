extends RefCounted
## land_perf.gd 본체.

var tree: SceneTree
var out_dir := ""
var world: Node3D
var results := {}
var t: BlockTypes
const COLORS := ["white", "brick", "plank", "gray", "charcoal", "roof", "sand", "log", "glass", "sunset_stone", "leaves", "stone"]


func run(st: SceneTree, dir: String) -> void:
	tree = st
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	t = Content.block_types()
	world = Node3D.new()
	tree.root.add_child(world)
	tree.root.get_viewport().msaa_3d = Viewport.MSAA_4X
	_env()
	for kind in ["village", "huge", "dig"]:
		var land := LandData.new(t)
		var n := _build(kind, land)
		var view := LandView.new()
		view.setup(land, 2)
		world.add_child(view)
		view.focus(Vector3(0, 0, 0))
		var build_ms := view.rebuild_now()
		var r := {"blocks_placed": land.placed_total, "edits": n, "chunks_materialized": land.chunks.size(),
			"chunk_meshes": view.chunk_nodes.size(), "ground_quads": view.ground_quads,
			"surfaces": view.surface_count(), "build_all_ms": snappedf(build_ms, 1.0)}
		r["edit_ms"] = _edits(land, view)
		for z in [14.0, 30.0]:
			var cam := _cam(z)
			r["zoom_%d" % int(z)] = await _stats("%s zoom %d" % [kind, int(z)])
			await _shot("%s_zoom%d" % [kind, int(z)])
			cam.queue_free()
		r["store"] = _store(land)
		print(kind, " ", r)
		results[kind] = r
		view.queue_free()
		await tree.process_frame
	var f := FileAccess.open(out_dir + "/land_stats.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(results, "  "))
	f.close()
	print("DONE")


func _env() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = 1.1
	world.add_child(sun)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("bfe3f5")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("dfeaf2")
	e.ambient_light_energy = 0.55
	we.environment = e
	world.add_child(we)


func _put(land: LandData, p: Vector3i, id: String) -> void:
	land.set_block(p, t.num_of(id) if id != "" else 0)


func _box(land: LandData, a: Vector3i, b: Vector3i, id: String, hollow := false) -> int:
	var n := 0
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for z in range(a.z, b.z + 1):
				if hollow and x > a.x and x < b.x and z > a.z and z < b.z and y > a.y and y < b.y:
					continue
				_put(land, Vector3i(x, y, z), id)
				n += 1
	return n


func _house(land: LandData, o: Vector3i, w: int, d: int, h: int, wall: String, roof: String) -> int:
	var n := _box(land, o, o + Vector3i(w - 1, h - 1, d - 1), wall, true)
	for i in range(0, w / 2 + 1):
		n += _box(land, o + Vector3i(i, h + i, -1), o + Vector3i(w - 1 - i, h + i, d), roof)
	_put(land, o + Vector3i(w / 2, 0, 0), "")
	_put(land, o + Vector3i(w / 2, 1, 0), "")
	_put(land, o + Vector3i(1, 2, 0), "glass")
	_put(land, o + Vector3i(w - 2, 2, 0), "glass")
	return n


## 시안(W0)과 같은 장면을 지금 땅 좌표로. village 1.2만·huge 2.6만, dig는 땅 파기(지하실·연못·굴).
func _build(kind: String, land: LandData) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var n := 0
	var pick := func() -> String: return COLORS[rng.randi_range(0, COLORS.size() - 1)]
	if kind == "village":
		for i in 12:
			var o := Vector3i(rng.randi_range(-44, 30), 0, rng.randi_range(-44, 30))
			n += _house(land, o, rng.randi_range(7, 11), rng.randi_range(6, 10), rng.randi_range(4, 7), pick.call(), pick.call())
		for i in 4:
			var o := Vector3i(rng.randi_range(-40, 36), 0, rng.randi_range(-40, 36))
			n += _box(land, o, o + Vector3i(4, rng.randi_range(14, 30), 4), pick.call(), true)
		for s in 12:
			n += _box(land, Vector3i(20 + s, s, -20 + s), Vector3i(44 - s, s, 4 - s), "sand")
		n += _box(land, Vector3i(-48, 0, -48), Vector3i(47, 3, -47), "stone")
		n += _box(land, Vector3i(-48, 0, -48), Vector3i(-47, 3, 47), "stone")
		for i in 1500:
			_put(land, Vector3i(rng.randi_range(-48, 47), rng.randi_range(0, 2), rng.randi_range(-48, 47)), pick.call())
			n += 1
	elif kind == "huge":
		n += _box(land, Vector3i(-32, 0, -32), Vector3i(31, 3, 31), "leaves")
		n += _box(land, Vector3i(-24, 4, -24), Vector3i(23, 20, 23), "gray", true)
		for i in 3000:
			_put(land, Vector3i(rng.randi_range(-32, 31), rng.randi_range(4, 30), rng.randi_range(-32, 31)), pick.call())
			n += 1
	else:
		n += _box(land, Vector3i(-10, -6, -10), Vector3i(9, -1, 9), "")          # 지하실
		n += _box(land, Vector3i(-10, -6, -10), Vector3i(9, -6, 9), "plank")
		n += _box(land, Vector3i(14, -3, -6), Vector3i(24, -1, 6), "")           # 연못
		n += _box(land, Vector3i(14, -3, -6), Vector3i(24, -2, 6), "water")
		n += _box(land, Vector3i(-40, -4, 20), Vector3i(40, -2, 22), "")         # 긴 굴
		n += _house(land, Vector3i(-6, 0, -30), 10, 8, 5, "white", "roof")
		for i in 6:
			_put(land, Vector3i(30 + i * 3, 0, -20), "sapling")
			TreeGrowth.grow(land, Vector3i(30 + i * 3, 0, -20))
	return n


## 블록 하나 바꾸기 20번(5번에 1번은 덩어리 경계). urgent = 바꾼 덩어리·면 이웃(그 화면에 보임),
## all = 꼭짓점 그늘 이웃까지 모두.
func _edits(land: LandData, view: LandView) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var urgent: Array = []
	var all: Array = []
	for i in 20:
		var p := Vector3i(rng.randi_range(-40, 40), rng.randi_range(-3, 6), rng.randi_range(-40, 40))
		if i % 4 == 0:
			p.x = 15 + 16 * rng.randi_range(-2, 2)   # 덩어리 경계
		if i % 8 == 0:
			p.z = 16 * rng.randi_range(-2, 2)        # 덩어리 모서리
		land.set_block(p, 0 if land.get_block(p) != 0 else t.num_of("brick"))
		var u := view.rebuild_urgent()
		urgent.append(u)
		all.append(u + view.rebuild_now())
	return {"urgent": _sum(urgent), "all": _sum(all)}


func _sum(times: Array) -> Dictionary:
	times.sort()
	var s := 0.0
	for x in times:
		s += x
	return {"avg": snappedf(s / times.size(), 0.1), "median": snappedf(times[times.size() / 2], 0.1), "max": snappedf(times[-1], 0.1)}


func _cam(zoom: float) -> Camera3D:
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = zoom
	cam.near = 1.0
	cam.far = 400.0
	world.add_child(cam)
	var target := Vector3(0, 2, 0)
	var dir := Vector3(0, sin(deg_to_rad(35.0)), cos(deg_to_rad(35.0))).rotated(Vector3.UP, deg_to_rad(35.0))
	cam.position = target + dir * 80.0
	cam.look_at(target)
	cam.current = true
	return cam


func _stats(label: String) -> Dictionary:
	for i in 10:
		await tree.process_frame
	var dc := 0
	var prim := 0
	for i in 20:
		await RenderingServer.frame_post_draw
		dc = maxi(dc, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		prim = maxi(prim, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	return {"draw_calls": dc, "primitives": prim}


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := tree.root.get_viewport().get_texture().get_image()
	img.save_jpg("%s/%s.jpg" % [out_dir, name], 0.88)


func _store(land: LandData) -> Dictionary:
	var store := LandStore.new(out_dir + "/repo")
	store.remove_all(1)
	var t0 := Time.get_ticks_usec()
	var r := store.save_dirty(1, land, "l_perf")
	var save_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	var bytes := 0
	var d := DirAccess.open(store.dir_for(1))
	for f in d.get_files():
		bytes += FileAccess.get_file_as_bytes(store.dir_for(1) + "/" + f).size()
	t0 = Time.get_ticks_usec()
	var back := LandData.new(t)
	back.loader = store.loader_for(1)
	back.set_index(store.index(1))
	for col in store.index(1).keys():
		back.ensure_col(col)
	var load_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	var same := back.placed_total == land.placed_total
	store.remove_all(1)
	return {"files": r["written"], "bytes": bytes, "save_ms": snappedf(save_ms, 1.0), "load_ms": snappedf(load_ms, 1.0), "same_count": same}
