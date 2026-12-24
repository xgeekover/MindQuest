extends "res://tests/test_case.gd"
## J1·J2·J3(Joon 2026-12-24 "쥬라기 마을(공룡 마을)도 추가해주세요. 여기는 기차가 아니라 타임머신 타고 이동하는 것으로…
## 공룡마을 테마에 맞춰 마을을 꾸밀 수 있게… 여러 가지 공룡들도 적절하게 배치해줘").
## 타임머신 길 규칙(마인드 타운과만 오감), 팩 내용 수, 쥐라기 꾸미기 규칙·소품 모형, 공룡·타임머신 모형, 시간 터널 글.


func test_routes() -> void:
	eq(TownTravel.travel_of("dino_town"), "timemachine", "쥐라기 마을은 타임머신")
	eq(TownTravel.port_of("dino_town"), "town", "마인드 타운 타임머신 정류장에서 떠남")
	eq(TownTravel.port_of("sea_town"), "town", "바닷속 마을 항구는 그대로")
	eq(TownTravel.ride_region("town", "dino_town"), TownTravel.TIME_REGION, "마인드 타운 → 쥐라기: 타임머신")
	eq(TownTravel.ride_region("dino_town", "town"), TownTravel.TIME_REGION, "쥐라기 → 마인드 타운: 타임머신")
	eq(TownTravel.ride_region("town", "sea_town"), TownTravel.SUB_REGION, "바닷속 마을은 그대로 잠수함")
	eq(TownTravel.route_reason("town", "dino_town"), "", "마인드 타운에서는 갈 수 있음")
	eq(TownTravel.route_reason("dino_town", "town"), "", "마인드 타운으로는 돌아올 수 있음")
	ok(TownTravel.route_reason("snow_town", "dino_town").contains("타임머신"), "다른 마을에서는 정류장으로 먼저: %s" % TownTravel.route_reason("snow_town", "dino_town"))
	ok(TownTravel.route_reason("sea_town", "dino_town") != "", "바닷속에서 쥐라기로 바로 못 감")
	ok(TownTravel.route_reason("dino_town", "sea_town") != "", "쥐라기에서 바닷속으로 바로 못 감")
	ok(TownTravel.route_reason("snow_town", "sea_town").contains("항구"), "잠수함 글은 그대로: %s" % TownTravel.route_reason("snow_town", "sea_town"))
	eq(TownTravel.arrive_gate("dino_town", "town"), TownTravel.TIMEPORT_GATE, "타임머신으로 돌아오면 정류장 앞")
	eq(TownTravel.arrive_gate("sea_town", "town"), TownTravel.HARBOR_GATE, "잠수함은 항구 앞 그대로")
	eq(TownTravel.arrive_gate("town", "dino_town"), TownTravel.ARRIVE_GATE, "쥐라기 마을은 정류장 앞")
	ok(TownWorld.timeport_enabled() or not TownTravel.enabled(), "마인드 타운에 타임머신 정류장을 지음")
	eq(TownLayout.PLACES.has("timeport"), true, "배치표에 타임머신 정류장 자리")


func test_pack_content() -> void:
	var t := Content.town("dino_town")
	eq(String(t.get("name", "")), "쥐라기 마을")
	eq(String(t.get("theme", "")), "dino")
	eq(int(t.get("order", 0)), 6, "여섯 번째 마을")
	eq(String(t.get("unlock", {}).get("town", "")), "sea_town", "바닷속 마을 배움터 1단계에 열림")
	eq(TownTravel.grade_names("dino_town")[3], "알 깨는 축제 마을")
	var facs := TownTravel.town_facilities("dino_town")
	eq(facs.size(), 4, "배움터 넷")
	var qn := 0
	var cx := 0
	for f in facs:
		ok(not bool(f.get("core", false)), "%s는 core 아님(ADR-008)" % f["id"])
		eq((f["topics"] as Array).size(), 3, "%s 주제 셋(학년군마다)" % f["id"])
		var p: Array = f["pos"]
		ok(DinoTownRegion.SPOTS[String(f["id"])].distance_to(Vector3(float(p[0]), 0, float(p[1]))) < 0.01, "%s 자리가 마을 지도와 같음" % f["id"])
		for tp in f["topics"]:
			var qs := Content.questions_for(String(tp["id"]))
			eq(qs.size(), 20, "%s 문항 20" % tp["id"])
			qn += qs.size()
			if not Content.codex_entry("cx_" + String(tp["id"])).is_empty():
				cx += 1
	eq(qn, 240, "문항 240")
	eq(cx, 12, "도감 12")
	eq(TownTravel.guide_of("dino_town"), "jr_kongi", "안내는 아기 공룡 콩이")
	# 문항 글에 쥬라기(비표준 표기)를 쓰지 않는다
	for f in facs:
		for tp in f["topics"]:
			for q in Content.questions_for(String(tp["id"])):
				ok(not JSON.stringify(q).contains("쥬라기"), "%s 표기는 쥐라기" % q["id"])


func test_dino_decor_rules() -> void:
	eq(CloudDecorRules.prefix("dino_town"), "jd_")
	eq(CloudDecorRules.prefix("sea_town"), "sd_", "바닷속은 그대로")
	ok(CloudDecorRules.valid_id("jd_egg_lamp", "dino_town") and not CloudDecorRules.valid_id("jd_egg_lamp", "sea_town"), "앞말은 마을마다")
	var raw := {"0": {"item": "jd_bone_swing", "rot": 3, "color": 2}, "1": {"item": "sd_kelp"}, "2": {"item": "jd_egg_lamp", "color": 7}, "9": {"item": "jd_fern_arch"}}
	var s := CloudDecorRules.sanitize(raw, "dino_town")
	eq(s.keys().size(), 2, "쥐라기 소품만, 0~7 자리만: %s" % str(s.keys()))
	eq(s["2"]["color"], 3, "색 번호는 0~3으로 자름")
	eq(CloudDecorRules.color_of(0, "dino_town"), Color("#ffab66"), "쥐라기 첫 색은 주황")
	eq(CloudDecorRules.color_names("dino_town")[1], "초록")
	var its := CloudDecorCatalog.items("dino_town")
	eq(its.size(), CloudDecorRules.DINO_MODELS.size(), "쥐라기 소품 여덟")
	var models := []
	for it in its:
		ok(String(it["id"]).begins_with("jd_") and int(it.get("price", 0)) > 0, "%s 코인 가격" % it["id"])
		ok(CloudDecorCatalog.is_decor_id(String(it["id"]), "dino_town"))
		ok(not CloudDecorCatalog.is_decor_id(String(it["id"]), "sea_town"), "바닷속 목록에는 없음")
		models.append(CloudDecorCatalog.model_of(String(it["id"])))
	eq(CloudDecorCatalog.items("sea_town").size(), 8, "바닷속 소품 목록은 그대로 여덟")
	for m in CloudDecorRules.DINO_MODELS:
		ok(models.has(m), "모델 %s를 쓰는 소품" % m)
		var n := CloudDecorKit.build(m, CloudDecorRules.color_of(1, "dino_town"))
		ok(n.find_children("*", "MeshInstance3D", true, false).size() > 0, "%s 모형" % m)
		var box := _aabb(n)
		ok(box.size.x <= 2.4 and box.size.z <= 2.6 and box.size.y <= 3.2, "%s 크기 %s(꾸미기 자리 안)" % [m, str(box.size)])
		n.free()
	var st := GameState.new()
	st.towns.set_decor_slot("dino_town", 2, {"item": "jd_dino_slide", "rot": 1, "color": 0})
	st.towns.set_decor_slot("sea_town", 2, {"item": "sd_kelp"})
	eq(st.towns.decor("dino_town")["2"]["item"], "jd_dino_slide", "쥐라기 저장 칸")
	eq(st.towns.decor("sea_town")["2"]["item"], "sd_kelp", "바닷속 저장 칸과 따로")
	eq(st.towns.set_decor_slot("dino_town", 1, {"item": "sd_kelp"}), {}, "다른 마을 소품은 놓지 않음")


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
		var b := xf * m.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


func test_dino_models() -> void:
	for sp in DinoKit.SPECIES:
		var parts := DinoKit.build(sp)
		ok(parts["root"] is Node3D and parts["head"] is Node3D and parts["body"] is Node3D, "%s 모형" % sp)
		ok(float(parts["height"]) > 0.2, "%s 키 %.1f" % [sp, float(parts["height"])])
		ok(DinoKit.NAMES.has(sp) and String(DinoKit.FACTS.get(sp, "")).length() > 10, "%s 이름·설명" % sp)
		if sp in ["archae", "ptero", "pteranodon"]:
			eq((parts["wings"] as Array).size(), 2, "%s 날개 둘" % sp)
		elif sp != "baby":
			ok((parts["legs"] as Array).size() >= 2, "%s 다리" % sp)
		(parts["root"] as Node3D).free()
	var big := DinoKit.build("brachio")
	var small := DinoKit.build("compy")
	ok(float(big["height"]) > float(small["height"]) * 4.0, "브라키오사우루스가 콤프소그나투스보다 훨씬 큼")
	(big["root"] as Node3D).free()
	(small["root"] as Node3D).free()
	# 3.12.1: 마을 안팎은 쥐라기 공룡, 시간의 문 너머는 백악기 공룡(test_trip_k1)
	var plan := DinoTownRegion.dino_plan()
	var kinds := []
	for d in plan:
		ok(String(d["species"]) in DinoKit.SPECIES, "아는 종: %s" % d["species"])
		if not String(d["species"]) in kinds:
			kinds.append(String(d["species"]))
	ok(kinds.size() >= 7, "공룡 일곱 종 이상이 산다: %s" % str(kinds))
	ok(not kinds.has("baby"), "아기 공룡은 축제 때만")
	var tm := TimeMachineKit.build()
	ok(tm["root"] is Node3D and tm["dome"] != null and (tm["rings"] as Array).size() == 2, "타임머신 모형(돔·고리 둘)")
	TimeMachineKit.set_dome(tm["dome"], true)
	ok(absf((tm["dome"] as Node3D).rotation.x) > 1.0, "유리 돔이 열림")
	(tm["root"] as Node3D).free()
	var kongi := SnowResident.dino_model(Color("#8fd16a"))
	ok(kongi.find_children("*", "MeshInstance3D", true, false).size() > 0, "아기 공룡 콩이 모형")
	kongi.free()
	var hat := SnowResident.explorer_hat(Color("#5c6bc0"))
	ok(hat.find_children("*", "MeshInstance3D", true, false).size() > 0, "탐험 모자")
	hat.free()
	for fid in DinoTownRegion.SPOTS.keys():
		for s in 4:
			var b := DinoSite.build_body(fid, Color("#ffb74d"), s)
			ok(b.find_children("*", "MeshInstance3D", true, false).size() > 0, "%s %d단계" % [fid, s])
			b.free()
	var nest := EggNest.new()
	nest._ready()
	eq(nest.lit_count(), 0, "처음엔 알이 모두 잠듦")
	nest.set_level(1)
	eq(nest.lit_count(), 2)
	nest.set_level(3)
	eq(nest.lit_count(), 7, "축제: 일곱 알 모두 깨어남")
	nest.free()
	var vol := DinoFlora.volcano(Vector3.ZERO, 1.0, false)
	ok(vol.find_child("Smoke", true, false) == null, "연기 없이도 만들 수 있음(움직임 줄이기)")
	vol.free()
	var vol2 := DinoFlora.volcano(Vector3.ZERO, 1.0, true)
	ok(vol2.find_child("Smoke", true, false) != null, "연기 나는 화산")
	vol2.free()


func test_time_tunnel_text() -> void:
	var r := TimeMachineRideRegion.new()
	r.back_in_time = true
	eq(r.year_text_at(0.0), "오늘", "처음은 오늘")
	ok(r.year_text_at(1.0).contains("쥐라기"), "끝은 쥐라기: %s" % r.year_text_at(1.0))
	var seen := []
	for i in 21:
		var txt := r.year_text_at(float(i) / 20.0)
		if not txt in seen:
			seen.append(txt)
	ok(seen.size() >= 6, "시간 터널을 지나며 연도가 여러 번 바뀜: %s" % str(seen))
	ok(seen.has("6,600만 년 전 · 많은 공룡이 사라진 때"), "공룡이 사라진 때를 지남")
	for txt in seen:
		ok(not RegEx.create_from_string("\\d{6,}").search(String(txt)), "큰 수는 쉼표·한글 단위: %s" % txt)
	eq(r.phase_at(0.5), "board", "처음은 타기")
	eq(r.phase_at(TimeMachineRideRegion.T_BOARD + 0.5), "charge", "빛이 차오름")
	eq(r.phase_at(TimeMachineRideRegion.T_GO + 2.0), "warp", "시간 터널")
	eq(r.phase_at(TimeMachineRideRegion.T_OUT + 0.5), "arrive", "도착")
	ok(r.warp_ratio_at(TimeMachineRideRegion.T_OUT) >= 0.99, "터널 끝")
	r.free()
	eq(Audio.scene_for_region("dino_town"), "dino", "쥐라기 마을 곡")
	eq(Audio.scene_for_region("timemachine_ride"), "town", "타임머신 장면은 마을 곡")
