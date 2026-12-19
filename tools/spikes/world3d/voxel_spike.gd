extends SceneTree
## W0 시안(게임 코드와 따로): 내 집 땅 블록 짓기를 덩어리(16×16×16) 메시로 그릴 때의
## 드로우콜·삼각형·메시 만드는 시간, 블록 하나 바꿀 때 다시 만드는 시간을 잰다.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 \
##   --path . -s res://tools/spikes/world3d/voxel_spike.gd -- <출력폴더>

const CH := 16
const PALETTE := [
	Color("f4f1ea"), Color("e2553f"), Color("f2a93b"), Color("f7d84a"), Color("7cc46a"), Color("3f9d6b"),
	Color("4aa8d8"), Color("3d6fc4"), Color("8c6bd1"), Color("e98bb5"), Color("a8774f"), Color("6e5035"),
	Color("9aa3ad"), Color("5c6670"), Color("ffffff"), Color("2f3540"),
]
const DIRS := [
	[Vector3i(1, 0, 0), [Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(1, 1, 1), Vector3(1, 0, 1)]],
	[Vector3i(-1, 0, 0), [Vector3(0, 0, 1), Vector3(0, 1, 1), Vector3(0, 1, 0), Vector3(0, 0, 0)]],
	[Vector3i(0, 1, 0), [Vector3(0, 1, 0), Vector3(0, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, 0)]],
	[Vector3i(0, -1, 0), [Vector3(0, 0, 1), Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, 1)]],
	[Vector3i(0, 0, 1), [Vector3(1, 0, 1), Vector3(1, 1, 1), Vector3(0, 1, 1), Vector3(0, 0, 1)]],
	[Vector3i(0, 0, -1), [Vector3(0, 0, 0), Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(1, 0, 0)]],
]

var blocks := {}  # Vector3i -> 색 번호(1~16)
var chunks := {}  # Vector3i(덩어리) -> MeshInstance3D
var world := Node3D.new()
var mat: ShaderMaterial
var out_dir := "/tmp/w0"
var results := {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.add_child(world)
	mat = ShaderMaterial.new()
	mat.shader = load("res://tools/spikes/world3d/block_voxel.gdshader")
	_env()
	_run.call_deferred()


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
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("8fcf6c")
	gm.roughness = 0.9
	g.material_override = gm
	world.add_child(g)


# ---- 아이들이 지을 법한 것들 ----
func _box(a: Vector3i, b: Vector3i, c: int, hollow := false) -> void:
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for z in range(a.z, b.z + 1):
				if hollow and x > a.x and x < b.x and z > a.z and z < b.z and y > a.y and y < b.y:
					continue
				blocks[Vector3i(x, y, z)] = c


func _house(o: Vector3i, w: int, d: int, h: int, wall: int, roof: int) -> void:
	_box(o, o + Vector3i(w - 1, h - 1, d - 1), wall, true)
	for i in range(0, w / 2 + 1):
		_box(o + Vector3i(i, h + i, -1), o + Vector3i(w - 1 - i, h + i, d), roof)
	# 문·창
	blocks.erase(o + Vector3i(w / 2, 0, 0))
	blocks.erase(o + Vector3i(w / 2, 1, 0))
	blocks.erase(o + Vector3i(1, 2, 0))
	blocks.erase(o + Vector3i(w - 2, 2, 0))


func _build_scene(kind: String) -> void:
	blocks.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	if kind == "village":
		# 집 12채, 탑 4개, 피라미드 1개, 성벽, 흩어진 블록 — 96×96 안
		for i in 12:
			var o := Vector3i(rng.randi_range(-44, 30), 0, rng.randi_range(-44, 30))
			_house(o, rng.randi_range(7, 11), rng.randi_range(6, 10), rng.randi_range(4, 7), rng.randi_range(1, 13), rng.randi_range(1, 13))
		for i in 4:
			var o := Vector3i(rng.randi_range(-40, 36), 0, rng.randi_range(-40, 36))
			_box(o, o + Vector3i(4, rng.randi_range(14, 30), 4), rng.randi_range(1, 13), true)
		for s in 12:
			_box(Vector3i(20 + s, s, -20 + s), Vector3i(44 - s, s, 4 - s), 3)
		_box(Vector3i(-48, 0, -48), Vector3i(47, 3, -47), 12)
		_box(Vector3i(-48, 0, -48), Vector3i(-47, 3, 47), 12)
		for i in 1500:
			blocks[Vector3i(rng.randi_range(-48, 47), rng.randi_range(0, 2), rng.randi_range(-48, 47))] = rng.randi_range(1, 16)
	elif kind == "huge":
		# 아주 큰 작품: 64×64 바닥 전체를 4층 높이로 채운 덩어리 + 속이 빈 큰 성
		_box(Vector3i(-32, 0, -32), Vector3i(31, 3, 31), 5)
		_box(Vector3i(-24, 4, -24), Vector3i(23, 20, 23), 13, true)
		for i in 3000:
			blocks[Vector3i(rng.randi_range(-32, 31), rng.randi_range(4, 30), rng.randi_range(-32, 31))] = rng.randi_range(1, 16)


func _ck(p: Vector3i) -> Vector3i:
	return Vector3i(floori(float(p.x) / CH), floori(float(p.y) / CH), floori(float(p.z) / CH))


func _solid(p: Vector3i) -> bool:
	return p.y < 0 or blocks.has(p)


func _ao(p: Vector3i, n: Vector3i, corner: Vector3) -> float:
	# 꼭짓점 그늘: 면 바깥쪽 이웃 세 칸이 막혔는지
	var a := Vector3i(n)
	var tx := Vector3i(int(corner.x * 2.0) - 1, int(corner.y * 2.0) - 1, int(corner.z * 2.0) - 1)
	var s1 := Vector3i(tx.x if n.x == 0 else 0, 0, 0)
	var s2 := Vector3i(0, tx.y if n.y == 0 else 0, 0)
	var s3 := Vector3i(0, 0, tx.z if n.z == 0 else 0)
	var side := [s1, s2, s3].filter(func(v): return v != Vector3i.ZERO)
	var occ := 0
	for v in side:
		if _solid(p + a + v):
			occ += 1
	if side.size() == 2 and _solid(p + a + side[0] + side[1]):
		occ += 1
	return 1.0 - 0.28 * float(occ)


func _mesh_chunk(c: Vector3i) -> ArrayMesh:
	var v := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var base := c * CH
	for x in CH:
		for y in CH:
			for z in CH:
				var p := base + Vector3i(x, y, z)
				if not blocks.has(p):
					continue
				var colr: Color = PALETTE[int(blocks[p]) - 1]
				for d in DIRS:
					var n: Vector3i = d[0]
					if _solid(p + n):
						continue
					var i0 := v.size()
					var corners: Array = d[1]
					var fuv := [Vector2(0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)]
					for k in 4:
						var cv: Vector3 = corners[k]
						v.append(Vector3(p) + cv)
						nrm.append(Vector3(n))
						col.append(colr)
						uv.append(fuv[k])
						uv2.append(Vector2(_ao(p, n, cv), 0))
					# Godot는 시계 방향이 앞면이다. 면 바깥에서 보아 반시계면 순서를 뒤집는다.
					var c0: Vector3 = corners[0]
					var c1: Vector3 = corners[1]
					var c2: Vector3 = corners[2]
					if (c1 - c0).cross(c2 - c0).dot(Vector3(n)) > 0.0:
						idx.append_array([i0, i0 + 2, i0 + 1, i0, i0 + 3, i0 + 2])
					else:
						idx.append_array([i0, i0 + 1, i0 + 2, i0, i0 + 2, i0 + 3])
	if v.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _rebuild_all() -> Dictionary:
	for mi in chunks.values():
		mi.queue_free()
	chunks.clear()
	var keys := {}
	for p in blocks:
		keys[_ck(p)] = true
	var t0 := Time.get_ticks_usec()
	var tris := 0
	for c in keys:
		var m := _mesh_chunk(c)
		if m == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = mat
		world.add_child(mi)
		chunks[c] = mi
		tris += m.surface_get_array_index_len(0) / 3
	var ms := float(Time.get_ticks_usec() - t0) / 1000.0
	return {"blocks": blocks.size(), "chunks": chunks.size(), "tris": tris, "build_all_ms": snappedf(ms, 1.0),
		"per_chunk_ms": snappedf(ms / maxf(1.0, chunks.size()), 0.1)}


func _edit_one() -> float:
	# 블록 하나 놓기 → 그 덩어리만 다시 만든다(경계면이면 옆 덩어리도)
	var p := Vector3i(3, 7, 3)
	blocks[p] = 7
	var t0 := Time.get_ticks_usec()
	var c := _ck(p)
	var m := _mesh_chunk(c)
	if chunks.has(c):
		chunks[c].mesh = m
	return float(Time.get_ticks_usec() - t0) / 1000.0


func _cam(zoom: float, yaw: float) -> Camera3D:
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = zoom
	cam.near = 1.0
	cam.far = 400.0
	world.add_child(cam)
	var target := Vector3(0, 2, 0)
	var dir := Vector3(0, sin(deg_to_rad(35.0)), cos(deg_to_rad(35.0))).rotated(Vector3.UP, deg_to_rad(yaw))
	cam.position = target + dir * 80.0
	cam.look_at(target)
	cam.current = true
	return cam


func _stats(label: String) -> Dictionary:
	for i in 10:
		await process_frame
	var dc := 0
	var prim := 0
	var t0 := Time.get_ticks_usec()
	for i in 20:
		await RenderingServer.frame_post_draw
		dc = maxi(dc, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		prim = maxi(prim, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	var r := {"draw_calls": dc, "primitives": prim, "frame_ms_software": snappedf(float(Time.get_ticks_usec() - t0) / 20000.0, 0.1)}
	print(label, " ", r)
	return r


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	img.save_jpg("%s/%s.jpg" % [out_dir, name], 0.88)


func _run() -> void:
	root.get_viewport().msaa_3d = Viewport.MSAA_4X
	for kind in ["village", "huge"]:
		_build_scene(kind)
		var b := _rebuild_all()
		b["edit_one_ms"] = snappedf(_edit_one(), 0.1)
		print(kind, " build ", b)
		var r := {"build": b}
		for z in [14.0, 30.0]:
			var cam := _cam(z, 35.0)
			r["zoom_%d" % int(z)] = await _stats("%s zoom %d" % [kind, int(z)])
			await _shot("%s_zoom%d" % [kind, int(z)])
			cam.queue_free()
		results[kind] = r
	var f := FileAccess.open(out_dir + "/voxel_stats.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(results, "  "))
	f.close()
	print("DONE")
	quit(0)
