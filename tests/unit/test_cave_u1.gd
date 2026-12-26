extends "res://tests/test_case.gd"
## U1~U4(Joon 2026-12-26 "땅 속 마을도 만들어주세요. 땅속으로 가는 지하터널 열차 타고 가는 방식으로 이동하여,
## 땅속 마을 친구들이 거주하고 지하 광물이나 땅속 샘물들이 있는 테마로"). 길 규칙, 팩 내용, 관찰 자리, 꾸미기 규칙·소품,
## 동물 친구·열차 모형, 열차 길 모양.


func test_routes() -> void:
	eq(TownTravel.travel_of("cave_town"), "tunnel", "땅속 마을은 지하터널 열차")
	eq(TownTravel.port_of("cave_town"), "town", "마인드 타운 지하철역에서 떠남")
	eq(TownTravel.ride_region("town", "cave_town"), TownTravel.TUNNEL_REGION)
	eq(TownTravel.ride_region("cave_town", "town"), TownTravel.TUNNEL_REGION)
	eq(TownTravel.ride_region("town", "dino_town"), TownTravel.TIME_REGION, "쥐라기 마을은 그대로 타임머신")
	eq(TownTravel.route_reason("town", "cave_town"), "")
	eq(TownTravel.route_reason("cave_town", "town"), "")
	eq(TownTravel.route_reason("snow_town", "cave_town"), "마인드 타운 지하철역에서 지하터널 열차를 타요.")
	ok(TownTravel.route_reason("cave_town", "dino_town").contains("타임머신 정류장"), "땅속에서 쥐라기로 바로 못 감")
	eq(TownTravel.route_reason("cave_town", "snow_town"), "지하터널 열차는 마인드 타운 지하철역에만 닿아요.")
	eq(TownTravel.arrive_gate("cave_town", "town"), TownTravel.TUNNELPORT_GATE, "돌아오면 지하철역 앞")
	eq(TownTravel.arrive_gate("town", "cave_town"), TownTravel.ARRIVE_GATE)
	ok(TownWorld.tunnelport_enabled() or not TownTravel.enabled(), "마인드 타운에 지하철역을 지음")
	eq(TownLayout.BEHIND_HALL.get("tunnelport", ""), "digital", "디지털 센터 뒤")
	var tp := TownLayout.at(TownLayout.place_angle("tunnelport"), float(TownLayout.PLACES["tunnelport"][2]))
	ok(tp.distance_to(TownWorld.TUNNELPORT_POS) < 0.05, "지하철역 자리 = 배치표(%s)" % str(tp))
	ok(tp.length() < 40.5 - 4.4, "울타리 안")
	for id in TownLayout.PLACES.keys():
		if id != "tunnelport":
			var q := TownLayout.at(TownLayout.place_angle(id), float(TownLayout.PLACES[id][2]))
			ok(q.distance_to(tp) > 9.0, "%s와 떨어져 있음(%.1fm)" % [id, q.distance_to(tp)])


func test_pack_content() -> void:
	var t := Content.town("cave_town")
	eq(String(t.get("name", "")), "땅속 마을")
	eq(int(t.get("order", 0)), 7, "일곱 번째 마을")
	eq(String(t.get("unlock", {}).get("town", "")), "dino_town", "쥐라기 마을 배움터 1단계에 열림")
	eq(TownTravel.grade_names("cave_town")[3], "수정 빛 축제 마을")
	var facs := TownTravel.town_facilities("cave_town")
	eq(facs.size(), 4, "배움터 넷")
	var qn := 0
	for f in facs:
		ok(not bool(f.get("core", false)), "%s는 core 아님(ADR-008)" % f["id"])
		eq((f["topics"] as Array).size(), 3, "%s 주제 셋(학년군마다)" % f["id"])
		var p: Array = f["pos"]
		ok(CaveTownRegion.SPOTS[String(f["id"])].distance_to(Vector3(float(p[0]), 0, float(p[1]))) < 0.01, "%s 자리가 마을 지도와 같음" % f["id"])
		for tp in f["topics"]:
			eq(Content.questions_for(String(tp["id"])).size(), 20, "%s 문항 20" % tp["id"])
			qn += Content.questions_for(String(tp["id"])).size()
			ok(not Content.codex_entry("cx_" + String(tp["id"])).is_empty(), "%s 도감" % tp["id"])
	eq(qn, 240, "문항 240")
	eq(TownTravel.guide_of("cave_town"), "cv_dudi", "안내는 아기 두더지 두디")
	eq((t["people"] as Array).size(), 10, "땅속 친구 열")
	for pd in t["people"]:
		ok(CaveFolk.is_kind(String(pd["kind"])), "%s는 땅속 동물" % pd["id"])


## 사람·배움터·꾸미기·관찰 자리가 서로 겹치지 않고 걸어 닿는 곳에 있다
func test_layout_is_clear() -> void:
	var pts := {}
	for k in CaveTownRegion.SPOTS.keys():
		pts["배움터 " + k] = [CaveTownRegion.SPOTS[k], 3.4]
	for i in CaveTownRegion.DECOR_SLOTS.size():
		pts["꾸미기 %d" % i] = [CaveTownRegion.DECOR_SLOTS[i], 1.35]
	for k in CaveTownRegion.DISCOVERIES.keys():
		pts["관찰 " + k] = [CaveTownRegion.DISCOVERIES[k], 2.7 if k in CaveDiscovery.SPRINGS and k != "lake" else 1.4]
	for pd in Content.town("cave_town")["people"]:
		pts["친구 " + String(pd["id"])] = [Vector3(float(pd["pos"][0]), 0, float(pd["pos"][1])), 0.6]
	for sc in CaveTownRegion.festival_spots():
		pts["축제 " + String(sc["kind"])] = [sc["pos"], 1.1]
	var ks := pts.keys()
	for i in ks.size():
		var a: Array = pts[ks[i]]
		ok((a[0] as Vector3).length() < CaveTownRegion.WALK_RADIUS, "%s는 걸을 수 있는 곳" % ks[i])
		ok((a[0] as Vector3).length() > CaveTownRegion.PLAZA_R + 1.0, "%s는 빛샘 광장 밖" % ks[i])
		for j in range(i + 1, ks.size()):
			var b: Array = pts[ks[j]]
			var gap := (a[0] as Vector3).distance_to(b[0]) - float(a[1]) - float(b[1])
			ok(gap > 0.25, "%s와 %s 사이 %.2fm" % [ks[i], ks[j], gap])


func test_discoveries() -> void:
	eq(CaveTownRegion.DISCOVERIES.size(), CaveDiscovery.MINERALS.size() + CaveDiscovery.SPRINGS.size(), "광물 여덟·샘 셋")
	for id in CaveDiscovery.MINERALS + CaveDiscovery.SPRINGS:
		ok(CaveTownRegion.DISCOVERIES.has(id) and CaveDiscovery.NAMES.has(id), "%s 자리·이름" % id)
		var f := String(CaveDiscovery.FACTS[id])
		ok(f.length() > 20 and f.length() <= 90 and f.ends_with("요."), "%s 이야기 %d자" % [id, f.length()])
	for id in CaveDiscovery.MINERALS:
		var n := Node3D.new()
		CaveDiscovery.specimen(n, id, Vector3.ZERO)
		ok(n.get_child_count() >= 3, "%s 표본 모형" % id)
		var box := _aabb(n)
		ok(box.size.x < 2.8 and box.size.y < 2.2, "%s 크기 %s" % [id, str(box.size)])
		n.free()


func test_cave_decor_rules() -> void:
	eq(CloudDecorRules.prefix("cave_town"), "ud_")
	ok(CloudDecorRules.valid_id("ud_glow_jar", "cave_town") and not CloudDecorRules.valid_id("ud_glow_jar", "dino_town"), "앞말은 마을마다")
	var s := CloudDecorRules.sanitize({"0": {"item": "ud_mine_cart", "rot": 3, "color": 2}, "1": {"item": "jd_egg_lamp"}, "2": {"item": "ud_glow_jar", "color": 7}, "9": {"item": "ud_gem_path"}}, "cave_town")
	eq(s.keys().size(), 2, "땅속 소품만, 0~7 자리만")
	eq(s["2"]["color"], 3, "색 번호는 0~3")
	eq(CloudDecorRules.color_names("cave_town")[0], "보라")
	var its := CloudDecorCatalog.items("cave_town")
	eq(its.size(), CloudDecorRules.CAVE_MODELS.size(), "땅속 소품 여덟")
	var models := []
	for it in its:
		ok(String(it["id"]).begins_with("ud_") and int(it.get("price", 0)) > 0, "%s 코인 가격" % it["id"])
		ok(not CloudDecorCatalog.is_decor_id(String(it["id"]), "dino_town"), "쥐라기 목록에는 없음")
		models.append(CloudDecorCatalog.model_of(String(it["id"])))
	eq(CloudDecorCatalog.items("dino_town").size(), 8, "쥐라기 소품은 그대로")
	for m in CloudDecorRules.CAVE_MODELS:
		ok(models.has(m), "모델 %s를 쓰는 소품" % m)
		var n := CloudDecorKit.build(m, CloudDecorRules.color_of(1, "cave_town"))
		var box := _aabb(n)
		ok(box.size.y > 0.1 and box.size.x <= 2.4 and box.size.z <= 2.6 and box.end.y <= 3.2, "%s 크기 %s(꾸미기 자리 안)" % [m, str(box.size)])
		n.free()


func test_folk_and_train_models() -> void:
	for k in CaveFolk.KINDS:
		var n := CaveFolk.build(k, Color("#88aacc"))
		var box := _aabb(n)
		ok(box.size.y > 1.2 and box.size.y < 2.7, "%s 키 %.2f" % [k, box.size.y])
		ok(box.end.y <= CaveFolk.tag_height(k) + 0.05, "%s 이름표가 머리 위(%.2f ≤ %.2f)" % [k, box.end.y, CaveFolk.tag_height(k)])
		ok(absf(box.position.y) < 0.35, "%s 발이 땅에(%.2f)" % [k, box.position.y])
		n.free()
	var small := CaveFolk.build("mole", Color("#a1887f"), "cv_twin1")
	var big := CaveFolk.build("mole", Color("#a1887f"))
	ok(_aabb(small).size.y < _aabb(big).size.y * 0.9, "꼬마 두더지는 작음")
	small.free()
	big.free()
	ok(not CaveFolk.is_kind("person") and not CaveFolk.is_kind("dino"))
	var t: Dictionary = TunnelKit.build_train()
	eq((t["units"] as Array).size(), 3, "앞칸과 객차 둘")
	ok(t["door"] is Node3D, "첫 객차 문")
	TunnelKit.set_door(t["door"], 1.0)
	ok((t["door"] as Node3D).position.x > TunnelKit.DOOR_X + 0.8, "문이 옆으로 열림")
	(t["root"] as Node3D).free()


## 선로는 땅 위에서 시작해 끊김 없이 내려가고, 비탈은 너무 가파르지 않다. 층은 위에서 아래로 차례대로.
func test_tunnel_path() -> void:
	eq(TunnelRideRegion.height_from_town(0.0), 0.0)
	ok(absf(TunnelRideRegion.height_from_town(TunnelRideRegion.X_END) + TunnelRideRegion.DEPTH) < 0.001, "끝은 동굴 바닥")
	var steep := 0.0
	var m := 0.0
	while m < TunnelRideRegion.X_END:
		var d := TunnelRideRegion.height_from_town(m) - TunnelRideRegion.height_from_town(m + 0.5)
		ok(d >= -0.0001, "늘 내려가기만 함(%.1f)" % m)
		steep = maxf(steep, d / 0.5)
		m += 0.5
	ok(steep < 0.5, "가장 가파른 곳 %.2f" % steep)
	ok(TunnelRideRegion.height_from_town(TunnelRideRegion.X_CAVE) < -TunnelRideRegion.DEPTH + 0.01, "동굴에 닿기 전에 평평해짐")
	var last := -1
	for y in range(0, 60):
		var li := TunnelRideRegion.layer_index(-float(y), 40.0)
		ok(li >= last, "깊을수록 아래 층")
		last = li
	eq(last, TunnelRideRegion.LAYERS.size() - 1)


## 빛나는 조각의 색이 제각각이어도 그리기는 두 번(바탕·빛)이면 된다. 색마다 나뉘면 마을 전체가 500번을 넘었다.
func test_bake_keeps_draws_low() -> void:
	var n := Node3D.new()
	for k in 12:
		CaveKit.crystals(n, Vector3(k, 0, 0), 1.0, CaveKit.GEMS[k % 5], 0.1 + 0.05 * float(k), k)
		CaveKit.lantern(n, Vector3(k, 0, 2))
	var before := _aabb(n)
	var b := CaveKit.bake(n)
	eq(b.find_children("*", "MeshInstance3D", true, false).size(), 2, "바탕 하나와 빛 하나")
	var after := _aabb(b)   # 굽기 전 상자는 기울어진 조각 때문에 조금 넉넉하다
	ok(b.has_node("Glow") and before.grow(0.05).encloses(after) and after.size.x > before.size.x * 0.9 and after.size.y > before.size.y * 0.8, "모양과 자리는 그대로 %s → %s" % [before, after])
	b.free()


func test_stage_and_sound() -> void:
	ok("cave" in Audio.MUSIC and "cave_festival" in Audio.MUSIC, "마을 곡·축제 곡")
	for m in ["cave", "cave_festival"]:
		ok(ResourceLoader.exists(Audio.music_path(m)), "%s 곡 파일" % m)
	eq(Audio.scene_for_region(TownTravel.TUNNEL_REGION), "town")
	ok(Audio.cave_step().data.size() > 2000, "돌바닥 발소리")
	var st := SnowStage.new(false, true, "cave")
	ok(st.world.find_child("Decor", true, false) != null, "꾸미기 창 땅속 무대")
	st.free()


func _aabb(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var xf := Transform3D.IDENTITY
		var cur: Node = m
		while cur and cur != root:
			if cur is Node3D:
				xf = (cur as Node3D).transform * xf
			cur = cur.get_parent()
		if root.scale != Vector3.ONE:
			xf = Transform3D(root.transform.basis, Vector3.ZERO) * xf
		var b := xf * m.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out
