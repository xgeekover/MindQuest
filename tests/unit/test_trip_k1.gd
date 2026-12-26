extends "res://tests/test_case.gd"
## 3.12.1(Joon 2026-12-24): "기차는 눈꽃마을과 사막마을만, 타임머신은 쥐라기 마을, 열기구는 구름 마을, 잠수정은 바닷속 마을만"
## 그리고 "백악기 시대의 공룡도 같이 출현하게". 탈것별 행선지(TownTravel.destinations)와 백악기 들판 배치를 본다.


func test_destinations_by_vehicle() -> void:
	eq(TownTravel.destinations("town", "train"), ["snow_town", "desert_town"], "마인드 타운 기차: 눈꽃·사막 마을")
	eq(TownTravel.destinations("town", "balloon"), ["cloud_town"], "열기구: 구름 마을만")
	eq(TownTravel.destinations("town", "submarine"), ["sea_town"], "잠수함: 바닷속 마을만")
	eq(TownTravel.destinations("town", "timemachine"), ["dino_town"], "타임머신: 쥐라기 마을만")
	eq(TownTravel.destinations("town", "tunnel"), ["cave_town"], "지하터널 열차: 땅속 마을만(U1)")
	eq(TownTravel.destinations("snow_town", "train"), ["town", "desert_town"], "눈꽃 마을 기차: 마인드 타운·사막 마을")
	eq(TownTravel.destinations("desert_town", "train"), ["town", "snow_town"], "사막 마을 기차: 마인드 타운·눈꽃 마을")
	for tid in ["cloud_town", "sea_town", "dino_town", "cave_town"]:
		eq(TownTravel.destinations(tid, TownTravel.home_vehicle(tid)), ["town"], "%s에서는 마인드 타운으로만" % tid)
		eq(TownTravel.destinations(tid, "train"), [], "%s에는 기차가 없음" % tid)
	eq(TownTravel.destinations("snow_town", "balloon"), [], "눈꽃 마을에서 열기구는 안 떠남")
	eq(TownTravel.destinations("desert_town", "timemachine"), [], "사막 마을에서 타임머신은 안 떠남")
	eq(TownTravel.home_vehicle("town"), "train")
	eq(TownTravel.home_vehicle("cloud_town"), "balloon")
	eq(TownTravel.home_vehicle("sea_town"), "submarine")
	eq(TownTravel.home_vehicle("dino_town"), "timemachine")
	eq(TownTravel.home_vehicle("cave_town"), "tunnel")


func test_routes_and_gates() -> void:
	eq(TownTravel.port_of("cloud_town"), "town", "구름 마을 열기구는 마인드 타운에서 떠남")
	eq(TownTravel.route_reason("town", "cloud_town"), "", "마인드 타운에서는 구름 마을로 갈 수 있음")
	ok(TownTravel.route_reason("desert_town", "cloud_town").contains("열기구 정류장"), "사막 마을에서는 열기구 정류장으로 먼저: %s" % TownTravel.route_reason("desert_town", "cloud_town"))
	ok(TownTravel.route_reason("cloud_town", "snow_town").contains("열기구"), "구름 마을에서 눈꽃 마을로 바로 못 감: %s" % TownTravel.route_reason("cloud_town", "snow_town"))
	eq(TownTravel.arrive_gate("cloud_town", "town"), TownTravel.BALLOONPORT_GATE, "열기구로 돌아오면 열기구 정류장 앞")
	eq(TownTravel.arrive_gate("snow_town", "town"), TownTravel.ARRIVE_GATE, "기차로 돌아오면 역 앞")
	eq(TownTravel.ride_region("town", "cloud_town"), TownTravel.BALLOON_REGION)
	ok(TownWorld.balloonport_enabled() or not TownTravel.enabled(), "마인드 타운에 열기구 정류장을 지음")
	ok(TownLayout.PLACES.has("balloonport") and TownLayout.BEHIND_HALL.get("balloonport", "") == "math", "배치표: 수학 회관 뒤 열기구 정류장")
	var bp := TownLayout.at(TownLayout.place_angle("balloonport"), float(TownLayout.PLACES["balloonport"][2]))
	ok(bp.distance_to(TownWorld.BALLOONPORT_POS) < 0.05, "열기구 정류장 자리 = 배치표(%s)" % str(bp))
	ok(Vector2(bp.x, bp.z).length() < 40.5 - 4.4, "울타리 안")
	for id in TownLayout.PLACES.keys():
		if id != "balloonport":
			var q := TownLayout.at(TownLayout.place_angle(id), float(TownLayout.PLACES[id][2]))
			ok(q.distance_to(bp) > 9.0, "%s와 떨어져 있음(%.1fm)" % [id, q.distance_to(bp)])


func test_cretaceous_dinos() -> void:
	for sp in DinoKit.CRETACEOUS:
		eq(String(DinoKit.PERIOD.get(sp, "")), "백악기", "%s는 백악기" % sp)
		ok(String(DinoKit.FACTS.get(sp, "")).contains("백악기"), "%s 설명에 백악기" % sp)
	for sp in ["brachio", "diplo", "stego", "allo", "compy", "archae", "ptero"]:
		eq(String(DinoKit.PERIOD.get(sp, "")), "쥐라기", "%s는 쥐라기" % sp)
	ok(String(DinoKit.FACTS["pteranodon"]).contains("공룡이 아니에요"), "프테라노돈은 익룡(공룡 아님)")
	var kinds := {}
	for d in DinoTownRegion.dino_plan():
		var sp := String(d["species"])
		var pos: Vector3 = d.get("pos", Vector3.ZERO)
		if sp in DinoKit.CRETACEOUS:
			kinds[sp] = true
			if String(d["mode"]) == "graze":
				ok(DinoTownRegion.in_cretaceous(pos), "%s는 시간의 문 너머 들판(%s)" % [sp, str(pos)])
			elif String(d["mode"]) == "walk":
				var r := float(d["radius"])
				ok(r >= DinoTownRegion.RADIUS + 6.0, "%s는 마을 밖 들판을 걸음(r %.0f)" % [sp, r])
				ok(DinoTownRegion.in_cretaceous(Vector3(cos(float(d["from"])), 0, sin(float(d["from"]))) * r) or r > DinoTownRegion.CRETACEOUS_R1, "%s 걷는 길이 들판 안이거나 그 너머" % sp)
				ok(float(d["from"]) >= DinoTownRegion.CRETACEOUS_FROM - 0.01 and float(d["to"]) <= DinoTownRegion.CRETACEOUS_TO, "%s 걷는 방향이 들판 안" % sp)
			else:
				var c: Vector3 = d["center"]
				ok(DinoTownRegion.in_cretaceous(c, 1.0), "%s는 들판 위를 낢" % sp)
		elif sp != "baby" and String(d["mode"]) == "graze":
			ok(not DinoTownRegion.in_cretaceous(pos), "쥐라기 공룡 %s는 들판 밖" % sp)
	eq(kinds.size(), 5, "백악기 다섯 종: %s" % str(kinds.keys()))
	# 티라노사우루스는 마을 밖 멀리(초식 공룡 무리보다 바깥), 화산과 호수에 묻히지 않는다
	for d2 in DinoTownRegion.dino_plan():
		if String(d2["species"]) == "trex":
			ok(float(d2["radius"]) > DinoTownRegion.CRETACEOUS_R0 + 15.0, "티라노사우루스는 들판 먼 쪽(r %.0f)" % float(d2["radius"]))
			for th in [float(d2["from"]), float(d2["to"])]:
				var p := Vector3(cos(th), 0, sin(th)) * float(d2["radius"])
				ok(p.distance_to(DinoTownRegion.VOLCANO_POS) > 30.0 and p.distance_to(DinoTownRegion.LAKE_C) > DinoTownRegion.LAKE_R + 6.0, "티라노사우루스 길이 화산·호수 밖(%s)" % str(p))
	ok(DinoTownRegion.clear_spot(DinoTownRegion.TIME_GATE_POS, 0.0) == false, "시간의 문 자리는 비워 둠")
	var lk: Dictionary = DinoTownRegion.LOOKOUTS[3]
	eq(String(lk["species"]), "trice", "넷째 관찰대는 트리케라톱스")
	ok((lk["pos"] as Vector3).distance_to(DinoTownRegion.TIME_GATE_POS) < 5.0, "넷째 관찰대는 시간의 문 앞")
	ok(Vector2((lk["pos"] as Vector3).x, (lk["pos"] as Vector3).z).length() <= DinoTownRegion.WALK_RADIUS - 0.4, "관찰대에 걸어갈 수 있음")


func test_cretaceous_models() -> void:
	var n := Node3D.new()
	DinoFlora.magnolia(n, Vector3.ZERO, 1.0, true)
	DinoFlora.flower_bush(n, Vector3(3, 0, 0), 1.0, false)
	ok(n.get_child_count() > 10, "꽃 피는 나무·꽃덤불 모형")
	n.free()
	var t := DinoKit.build("trex")
	var a := DinoKit.build("allo")
	ok(float(t["height"]) >= float(a["height"]), "티라노사우루스 키")
	eq((t["legs"] as Array).size(), 2, "티라노사우루스는 두 발")
	(t["root"] as Node3D).free()
	(a["root"] as Node3D).free()
	for sp in ["trice", "anky", "parasaur"]:
		var d := DinoKit.build(sp)
		eq((d["legs"] as Array).size(), 4, "%s 네 발" % sp)
		ok(d["neck"] != null and d["tail"] != null, "%s 목·꼬리 받침" % sp)
		(d["root"] as Node3D).free()
	var c := DinoCreature.new()
	c.setup("trice", "graze", {})
	eq(c.tag_text(), "트리케라톱스 · 백악기", "이름표에 시대")
	c.species = "stego"
	eq(c.tag_text(), "스테고사우루스 · 쥐라기")
	c.species = "baby"
	eq(c.tag_text(), "아기 공룡", "아기 공룡은 시대 없음")
	c.free()


## 3.12.2: 내려다보기 카메라가 큰 공룡을 위 HUD·아래 단추 줄에 가리지 않고 다 담는다
func test_frame_for_keeps_points_inside() -> void:
	var origin := Vector3(10, 0, 5)
	for yaw in [45.0, -30.0, 160.0]:
		var pts := [origin, origin + Vector3(0, 1.9, 0), origin + Vector3(6, 0, 4), origin + Vector3(6, 5.5, 4), origin + Vector3(9, 5.5, 7), origin + Vector3(3, 0, 1)]
		var res := CameraRig.frame_for(pts, origin, yaw)
		var z := maxf(CameraRig.ZOOM_DEFAULT, float(res["zoom"]))   # 실제 확대 = 아이가 고른 값과 담기에 필요한 값 중 큰 쪽
		ok(float(res["zoom"]) > 1.0 and z <= CameraRig.ZOOM_MAX, "확대(%.1f)" % z)
		var center: Vector3 = origin + (res["offset"] as Vector3)
		var pitch := deg_to_rad(-CameraRig.PITCH_DEG)
		var up := Vector3(0, cos(pitch), -sin(pitch))
		var inv := Basis(Vector3.UP, deg_to_rad(yaw)).inverse()
		for q in pts:
			var l: Vector3 = inv * ((q as Vector3) - center)
			var v := l.dot(up) / z
			var h := l.x / (z * 16.0 / 9.0)
			ok(absf(v) <= CameraRig.FRAME_USABLE_V * 0.5 + 0.001, "위아래 안(%.3f, 회전 %.0f)" % [v, yaw])
			ok(absf(h) <= CameraRig.FRAME_USABLE_H * 0.5 + 0.001, "옆 안(%.3f)" % h)
	var none := CameraRig.frame_for([origin], origin, 45.0)
	ok(float(none["zoom"]) < 0.01 and (none["offset"] as Vector3).length() < 0.01, "점 하나면 그대로")
	var big := [origin, origin + Vector3(0, 1.9, 0), origin + Vector3(14, 0, 9), origin + Vector3(14, 9, 9)]
	ok(float(CameraRig.frame_for(big, origin, 45.0)["zoom"]) > CameraRig.ZOOM_DEFAULT, "아주 크거나 멀면 멀리 당겨 봄")


## 3.12.3: 마을 바깥 바닥은 호수·화산·백악기 들판·공룡 자리를 비운다
func test_outer_floor_keeps_clear() -> void:
	ok(DinoTownRegion.outer_blocked(DinoTownRegion.LAKE_C, 0.0), "호수는 비움")
	ok(DinoTownRegion.outer_blocked(DinoTownRegion.VOLCANO_POS + Vector3(5, 0, 0), 0.0), "화산 둘레는 비움")
	ok(DinoTownRegion.outer_blocked(Vector3(cos(0.9), 0, sin(0.9)) * 48.0, 0.0), "백악기 들판은 따로 채움")
	for d in DinoTownRegion.dino_plan():
		if String(d["mode"]) == "graze":
			ok(DinoTownRegion.dino_spot(d["pos"] + Vector3(1.2, 0, 0), 0.0), "%s 풀 뜯는 자리는 비움" % d["species"])
		elif String(d["mode"]) == "walk" and float(d["radius"]) > DinoTownRegion.RADIUS:
			var a := (float(d["from"]) + float(d["to"])) * 0.5
			ok(DinoTownRegion.dino_spot(Vector3(cos(a), 0, sin(a)) * float(d["radius"]), 0.0), "%s 걷는 길은 비움" % d["species"])
	ok(not DinoTownRegion.outer_blocked(Vector3(cos(3.6), 0, sin(3.6)) * 45.0, 0.0), "빈 바깥 숲 바닥은 채울 수 있음")
	var n := Node3D.new()
	DinoFlora.floor_patch(n, Vector3(50, -0.15, 0), 2.0, Color("#5f7a3a"))
	DinoFlora.flower_patch(n, Vector3(40, 0, 30), 1.0, Color("#f2a7c3"))
	ok(n.get_child_count() == 7, "땅 얼룩 1 + 꽃 무리 6 조각(%d)" % n.get_child_count())
	n.free()
