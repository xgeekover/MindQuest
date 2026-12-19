extends "res://tools/spikes/visual/visual_spike.gd"
## V0 시안 성능 측정(게임 코드와 따로). 둥근 블록 캐릭터·바닥을 그대로 쓸 때와 줄일 때의
## 삼각형 수·드로우콜을 FHD에서 잰다. 결과는 <출력폴더>/perf.json과 비교 그림.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 \
##   --path . -s res://tools/spikes/visual/visual_perf.gd -- <출력폴더>

var results := {}


func _tris(mesh: Mesh) -> int:
	var t := 0
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		if a[Mesh.ARRAY_INDEX] != null:
			t += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		else:
			t += (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return t


func _count(node: Node) -> Dictionary:
	var c := {"nodes": 0, "mesh_instances": 0, "tris": 0}
	var stack: Array = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		c["nodes"] += 1
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			c["mesh_instances"] += 1
			c["tris"] += _tris((n as MeshInstance3D).mesh)
		elif n is MultiMeshInstance3D:
			var mm := (n as MultiMeshInstance3D).multimesh
			c["mesh_instances"] += 1
			c["tris"] += _tris(mm.mesh) * mm.instance_count
		stack.append_array(n.get_children())
	return c


func _frame_stats(label: String) -> Dictionary:
	for i in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	var dc := 0
	var prim := 0
	var obj := 0
	var t0 := Time.get_ticks_usec()
	for i in 30:
		await RenderingServer.frame_post_draw
		dc = maxi(dc, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		prim = maxi(prim, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		obj = maxi(obj, int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)))
	var ms := float(Time.get_ticks_usec() - t0) / 30000.0
	var c := _count(world)
	var r := {"draw_calls": dc, "primitives": prim, "objects": obj, "frame_ms_software": snappedf(ms, 0.1),
		"nodes": c["nodes"], "mesh_instances": c["mesh_instances"], "scene_tris": c["tris"]}
	print(label, " ", r)
	return r


func _clear() -> void:
	for c in world.get_children():
		if c is Node3D and c.name != "Rig" and not (c is WorldEnvironment) and not (c is DirectionalLight3D):
			c.queue_free()
	await process_frame
	await process_frame


func _tiles_fast(n: int) -> void:
	## 바닥 타일을 한 모양(나눔 2)으로 만들고 MultiMesh 한 번에 그린다.
	var mesh := rbox_mesh(Vector3(0.98, 0.4, 0.98), 0.06, 1.0, 2)
	var xf := []
	var cols := []
	var g1 := Color("#8fd16a")
	var g2 := Color("#83c75f")
	var path := Color("#ead9b5")
	for x in range(-n, n + 1):
		for z in range(-n, n + 1):
			var col := g1 if (x + z) % 2 == 0 else g2
			if z == 1 or z == 2:
				col = path if (x + z) % 2 == 0 else path.darkened(0.04)
			xf.append(Transform3D(Basis.IDENTITY, Vector3(x, -0.2, z)))
			cols.append(col)
	world.add_child(MeshKit.multimesh(mesh, xf, cols))


func _town(fast: bool, kids: int) -> void:
	seg_count = 3 if fast else 8
	if fast:
		_tiles_fast(9)
	else:
		ground_tiles(9, Vector3.ZERO)
	for p in [Vector3(-4, 0, -3), Vector3(4, 0, -4), Vector3(-6, 0, 4), Vector3(6, 0, 3), Vector3(-2, 0, -6), Vector3(7, 0, -1)]:
		if fast:
			var holder := Node3D.new()
			var keep := world
			world = holder
			block_tree(p, 1.0)
			world = keep
			world.add_child(MeshKit.bake(holder))
		else:
			block_tree(p, 1.0)
	for i in kids:
		var k := block_kid(LOOKS[i % LOOKS.size()])
		k.position = Vector3(-4.5 + (i % 8) * 1.2, 0, 1.2 + int(i / 8) * 1.3)
		k.rotation_degrees.y = 25 + i * 20
		world.add_child(MeshKit.bake(k) if fast else k)


func _go() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1920, 1080)
	root.msaa_3d = Viewport.MSAA_4X
	world = Node3D.new()
	root.add_child(world)
	_env()
	# 1) 둥근 상자 하나의 삼각형 수
	var per := {}
	for s in [1, 2, 3, 4, 8]:
		per[str(s)] = _tris(rbox_mesh(Vector3(0.5, 0.5, 0.5), 0.1, 1.0, s))
	results["rbox_tris_by_segs"] = per
	# 2) 캐릭터 하나: 그대로 / 나눔 3 / 나눔 3 + 굽기
	for s in [8, 3]:
		seg_count = s
		var k := block_kid(LOOKS[1])
		results["kid_segs%d" % s] = _count(k)
		var b := MeshKit.bake(k)
		results["kid_segs%d_baked" % s] = _count(b)
		b.free()
	# 3) 마을 크기 장면(19x19 타일, 나무 6, 아이 12명) 시점은 확대 14
	var rig := Node3D.new()
	rig.name = "Rig"
	rig.rotation_degrees = Vector3(0, 45, 0)
	world.add_child(rig)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var pitch := deg_to_rad(-35.0)
	cam.position = Vector3(0, -sin(pitch) * 40.0, cos(pitch) * 40.0)
	cam.rotation = Vector3(pitch, 0, 0)
	rig.add_child(cam)
	rig.position = Vector3(0.0, 0, 1.6)
	cam.current = true
	cam.size = 14.0
	_town(false, 12)
	results["town_naive"] = await _frame_stats("town_naive")
	await _shot("05_town_naive_zoom14")
	await _clear()
	_town(true, 12)
	results["town_fast"] = await _frame_stats("town_fast")
	await _shot("06_town_fast_zoom14")
	cam.size = 8.0
	await _shot("07_town_fast_zoom8")
	var f := FileAccess.open(out_dir + "/perf.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(results, "  "))
	f.close()
	print("VISUAL_PERF DONE")
	quit()
