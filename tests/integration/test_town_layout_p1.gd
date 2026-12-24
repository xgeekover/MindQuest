extends "res://tests/test_case.gd"
## P1(Joon 2026-12-24 "마인드 타운의 회관 및 탈 것들의 장소들이 빽빽하게 되어 있는데, 배치를 다시 하더라도 효율적이면서
## 장소 인지 할 수 있도록"). 배움터 일곱 곳과 바깥 장소(문·역·항구·내 집)가 번갈아 넉넉히 떨어져 있는지,
## 둘레길·나들이 길·앞마당·공터·길 표지가 있는지, 꾸미기 자리와 소품이 길을 막지 않는지, 바닷속 마을 물결 빛을 본다.

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_town_layout_p1")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_town_layout_p1_settings.cfg"
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "배치", 2, {})
	Game.complete_tutorial()
	main.enter_town()
	await _frames(3)


func after_all() -> void:
	main.close_all_modals()
	main.queue_free()
	await _frames(2)
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.config_path))
	Settings.config_path = _old_cfg


func _frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


## 마을의 큰 장소: [이름, 자리, 반지름(차지하는 크기)]
func _landmarks(w: TownWorld) -> Array:
	var out: Array = []
	for fid in w.sites.keys():
		out.append([String(fid), (w.sites[fid] as Node3D).position, 4.6])
	out.append(["home", TownWorld.HOME_HOUSE_POS, 2.6])
	for r in Content.regions():
		out.append([String(r["id"]), TownWorld.region_gate_pos(String(r["id"])), 2.2])
	if Adventure.enabled():
		out.append(["adventure", TownWorld.ADV_GATE_POS, 2.2])
		out.append(["maker", TownWorld.MAKER_GATE_POS, 2.2])
	if w.station:
		out.append(["station", TownWorld.STATION_POS - TownWorld.STATION_POS.normalized() * 1.5, 4.0])
	if w.harbor:
		out.append(["harbor", TownWorld.HARBOR_POS, 3.6])
	return out


func test_halls_evenly_on_one_ring() -> void:
	var w: TownWorld = main.world
	eq(w.sites.size(), 7, "배움터 일곱 곳")
	var angles: Array = []
	for fid in w.sites.keys():
		var p: Vector3 = (w.sites[fid] as Node3D).position
		ok(absf(Vector2(p.x, p.z).length() - TownLayout.HALL_R) < 0.1, "%s는 배움터 거리(%.1f)" % [fid, Vector2(p.x, p.z).length()])
		ok(absf(TownLayout.angle_of(p) - TownLayout.hall_angle(String(fid))) < 0.5, "%s 각도가 배치표와 같음" % fid)
		angles.append(TownLayout.angle_of(p))
	angles.sort()
	for i in angles.size():
		var gap := fposmod(float(angles[(i + 1) % angles.size()]) - float(angles[i]), 360.0)
		ok(absf(gap - 360.0 / 7.0) < 0.5, "배움터 사이가 고르게(%.1f°)" % gap)


func test_places_are_spread_out() -> void:
	var w: TownWorld = main.world
	var lm := _landmarks(w)
	ok(lm.size() >= 11, "큰 장소 %d곳" % lm.size())
	for i in lm.size():
		var p: Vector3 = lm[i][1]
		ok(Vector2(p.x, p.z).length() < 40.0, "%s는 섬 안(%.1f)" % [lm[i][0], Vector2(p.x, p.z).length()])
		for j in range(i + 1, lm.size()):
			var q: Vector3 = lm[j][1]
			var gap := Vector2(p.x, p.z).distance_to(Vector2(q.x, q.z)) - float(lm[i][2]) - float(lm[j][2])
			ok(gap >= 6.0, "%s와 %s 사이 빈 땅 %.1fm" % [lm[i][0], lm[j][0], gap])


func test_roads_courts_and_signs() -> void:
	var w: TownWorld = main.world
	for fid in w.sites.keys():
		var p: Vector3 = (w.sites[fid] as Node3D).position
		var front := p - Vector3(p.x, 0, p.z).normalized() * 5.6
		eq(w._ground_kind(Vector2(front.x, front.z)), "court:" + String(fid), "%s 앞마당" % fid)
		var mid := p * (11.0 / TownLayout.HALL_R)
		eq(w._ground_kind(Vector2(mid.x, mid.z)), "path", "%s로 가는 길" % fid)
	ok(w._places.size() >= 3, "바깥 장소 %d곳" % w._places.size())
	for pl in w._places:
		var th := float(pl[1])
		var on_ring := TownLayout.at(th, TownLayout.RING_R)
		var tp := TownLayout.at(th, (TownLayout.RING_R + float(pl[4])) * 0.5)
		if TownLayout.BEHIND_HALL.has(String(pl[0])):   # J1 타임머신 정류장: 박물관 앞마당을 지나 그 바깥에서 나들이 길
			var hall := String(TownLayout.BEHIND_HALL[pl[0]])
			eq(w._ground_kind(Vector2(on_ring.x, on_ring.z)), "court:" + hall, "%s 앞은 %s 앞마당" % [pl[0], hall])
			tp = TownLayout.at(th, float(pl[4]) - 2.5)
		else:
			eq(w._ground_kind(Vector2(on_ring.x, on_ring.z)), "path", "%s 앞 둘레길" % pl[0])
		eq(w._ground_kind(Vector2(tp.x, tp.z)), "trail", "%s로 가는 나들이 길" % pl[0])
		var cp := TownLayout.at(th, float(pl[3]))
		eq(w._ground_kind(Vector2(cp.x, cp.z)), "clear:" + String(pl[0]), "%s 공터" % pl[0])
	var signs := w.get_node_or_null("Signposts")
	ok(signs != null, "길 표지가 있음")
	var texts: Array = []
	for c in signs.get_children():
		if c is Label3D:
			texts.append((c as Label3D).text)
	eq(texts.size(), w._places.size(), "바깥 장소마다 표지 하나")
	ok(texts.has("내 집"), "내 집 표지")
	if w.station:
		ok(texts.has("기차역"), "기차역 표지")
	if w.harbor:
		ok(texts.has("잠수함 항구"), "잠수함 항구 표지")


func test_plots_props_and_home_door() -> void:
	var w: TownWorld = main.world
	eq(w.plots.size(), TownWorld.PLOT_COUNT, "꾸미기 자리 수 그대로(저장 칸 0~7)")
	for i in w.plots.size():
		var p: Vector3 = w.plots[i].position
		eq(w._ground_kind(Vector2(p.x, p.z)), "grass", "꾸미기 자리 %d은 길 밖" % i)
	for tp in Content.town_props():
		if (tp.get("solid", []) as Array).size() != 2:
			continue
		var q: Array = tp["pos"]
		var k := w._ground_kind(Vector2(float(q[0]), float(q[1])))
		ok(k == "grass", "%s는 길·마당 밖(%s)" % [tp["id"], k])
		for fid in w.sites.keys():
			var sp: Vector3 = (w.sites[fid] as Node3D).position
			ok(Vector2(sp.x, sp.z).distance_to(Vector2(float(q[0]), float(q[1]))) > 7.0, "%s는 %s와 떨어짐" % [tp["id"], fid])
	for q in [TownWorld.GARDEN_POS, TownWorld.GALLERY_POS]:
		for fid in w.sites.keys():
			ok((w.sites[fid] as Node3D).position.distance_to(q) > 7.0, "텃밭·작품 게시판은 %s와 떨어짐" % fid)
	# 내 집 오두막 문(-x)이 광장 쪽을 본다
	var door_dir: Vector3 = -w.home_gate.global_transform.basis.x
	ok(door_dir.dot(-TownWorld.HOME_GATE_POS.normalized()) > 0.95, "오두막 문이 광장 쪽")
	var sp := (main.regions.current as Node).call("spawn_point", "home") as Vector3
	ok(sp.length() < TownWorld.HOME_GATE_POS.length(), "내 집에서 나오면 문 앞(광장 쪽)")


func test_minimap_covers_new_places() -> void:
	var info: Dictionary = (main.regions.current as Node).call("minimap_info")
	var b: Rect2 = info["bounds"]
	for p in info["points"]:
		ok(b.has_point(p["pos"]), "지도 안: %s" % p.get("id"))


func test_sea_town_water_look() -> void:
	ok(SeaTownRegion.ground_color("sand").b > SeaTownRegion.ground_color("sand").r * 0.8, "바닷속 모래는 누렇지 않음")
	var r := SeaTownRegion.new()
	tree.root.add_child(r)
	await _frames(2)
	ok(r.get_node_or_null("Caustics") is MeshInstance3D, "물결 빛 판")
	var mat := (r.get_node("Caustics") as MeshInstance3D).material_override as ShaderMaterial
	ok(mat != null and mat.shader.code.contains("blend_add"), "물결 빛은 더하기 셰이더")
	if Settings.reduce_motion:
		eq(float(mat.get_shader_parameter("speed")), 0.0, "움직임 줄이기면 멈춤")
	# 3.11.2(Joon "네, 더 채워 줘"): 빈 바닥을 채우는 산호 정원과 바다풀
	ok(r.get_node_or_null("Reef") != null, "산호 정원")
	var sg := r.get_node_or_null("Seagrass") as MultiMeshInstance3D
	ok(sg != null and sg.multimesh.instance_count >= 600, "바다풀 잎 %d개" % (sg.multimesh.instance_count if sg else 0))
	if sg:
		var spots: PackedVector3Array = sg.get_meta("spots", PackedVector3Array())
		eq(spots.size(), sg.multimesh.instance_count, "바다풀 자리 기록")
		for i in range(0, spots.size(), 7):
			var o := spots[i]
			ok(SeaTownRegion.clear_spot(Vector3(o.x, 0, o.z), 0.0), "바다풀이 길·배움터·꾸미기 자리 밖 %s" % str(o))
	r.queue_free()
	await _frames(2)


func test_fan_coral_is_a_fan() -> void:
	# 3.11.3: 부채 산호는 밑동에서 부채꼴로 퍼지는 앞뒤 두 겹 막과 가지. 네모 판(표지판처럼 보임)이 아님.
	var root := Node3D.new()
	SeaTownRegion.fan_coral(root, Vector3.ZERO, 1.0, Color("#b07ad0"), 0.7)
	var fan := root.get_child(0) as Node3D
	var web := fan.get_node_or_null("FanWeb") as MeshInstance3D
	ok(web != null, "부채 막이 있음")
	if web == null:
		root.free()
		return
	var a: Array = web.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var aabb := web.mesh.get_aabb()
	ok(aabb.size.x > 1.3 and aabb.size.y > 0.8, "부채가 넓게 퍼짐 %s" % str(aabb.size))
	var base_w := 0.0
	var top_w := 0.0
	for p in v:
		if p.y < 0.42:
			base_w = maxf(base_w, absf(p.x))
		if p.y > 0.9:
			top_w = maxf(top_w, absf(p.x))
	ok(base_w < 0.2 and top_w > 0.45, "밑동은 좁고 위로 갈수록 넓음 (밑 %.2f, 위 %.2f)" % [base_w, top_w])
	var front := 0
	var back := 0
	for q in nn:
		if q.z > 0.0:
			front += 1
		elif q.z < 0.0:
			back += 1
	ok(front > 0 and back > 0 and front == back, "앞뒤 두 겹이라 어느 쪽에서 봐도 보임 (%d/%d)" % [front, back])
	var ribs := 0
	for ch in fan.get_children():
		if ch is MeshInstance3D and (ch as MeshInstance3D).mesh is CylinderMesh and ch.name != "FanWeb":
			ribs += 1
	ok(ribs >= SeaTownRegion.FAN_RIBS * 3, "가지와 잔가지 %d개" % ribs)
	root.free()
