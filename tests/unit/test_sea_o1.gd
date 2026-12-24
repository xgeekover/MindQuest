extends "res://tests/test_case.gd"
## O1·O3(Joon 2026-12-24 "바닷속 마을도 추가해주세요. 마인드 타운에서 출발… 잠수함을 타고 내려가는 것으로… 바닷속 마을 테마에 맞춰 마을을 꾸밀 수 있게").
## 잠수함 길 규칙(항구 마을과만 오감), 팩 내용 수, 바닷속 꾸미기 규칙·소품 모형.


func test_routes() -> void:
	eq(TownTravel.travel_of("sea_town"), "submarine", "바닷속 마을은 잠수함")
	eq(TownTravel.port_of("sea_town"), "town", "마인드 타운 항구에서 떠남")
	eq(TownTravel.port_of("snow_town"), "", "기차 마을은 정류장 마을이 아님")
	eq(TownTravel.port_of("cloud_town"), "town", "3.12.1: 구름 마을 열기구도 마인드 타운에서만 떠남")
	eq(TownTravel.ride_region("town", "sea_town"), TownTravel.SUB_REGION, "마인드 타운 → 바닷속: 잠수함")
	eq(TownTravel.ride_region("sea_town", "town"), TownTravel.SUB_REGION, "바닷속 → 마인드 타운: 잠수함")
	eq(TownTravel.ride_region("town", "cloud_town"), TownTravel.BALLOON_REGION, "구름 마을은 그대로 열기구")
	eq(TownTravel.ride_region("town", "snow_town"), TownTravel.RIDE_REGION, "눈꽃 마을은 그대로 기차")
	eq(TownTravel.route_reason("town", "sea_town"), "", "마인드 타운에서는 갈 수 있음")
	eq(TownTravel.route_reason("sea_town", "town"), "", "마인드 타운으로는 돌아올 수 있음")
	ok(TownTravel.route_reason("snow_town", "sea_town").contains("항구"), "다른 마을에서는 항구로 먼저: %s" % TownTravel.route_reason("snow_town", "sea_town"))
	ok(TownTravel.route_reason("cloud_town", "sea_town") != "", "구름 마을에서도 바로 못 감")
	ok(TownTravel.route_reason("sea_town", "desert_town") != "", "바닷속에서 사막으로 바로 못 감")
	eq(TownTravel.route_reason("snow_town", "desert_town"), "", "다른 마을 사이 길은 그대로")
	eq(TownTravel.arrive_gate("sea_town", "town"), TownTravel.HARBOR_GATE, "잠수함으로 돌아오면 항구 앞")
	eq(TownTravel.arrive_gate("town", "sea_town"), TownTravel.ARRIVE_GATE, "바닷속 마을은 정류장 앞")
	eq(TownTravel.arrive_gate("cloud_town", "town"), TownTravel.BALLOONPORT_GATE, "3.12.1: 열기구로 돌아오면 열기구 정류장 앞")
	ok(TownWorld.harbor_enabled() or not TownTravel.enabled(), "마인드 타운에 항구를 지음")


func test_pack_content() -> void:
	var t := Content.town("sea_town")
	eq(String(t.get("theme", "")), "sea")
	eq(int(t.get("order", 0)), 5, "다섯 번째 마을")
	eq(String(t.get("unlock", {}).get("town", "")), "cloud_town", "구름 마을 배움터 1단계에 열림")
	eq(TownTravel.grade_names("sea_town")[3], "진주 축제 마을")
	var facs := TownTravel.town_facilities("sea_town")
	eq(facs.size(), 4, "배움터 넷")
	var qn := 0
	var cx := 0
	for f in facs:
		ok(not bool(f.get("core", false)), "%s는 core 아님(ADR-008)" % f["id"])
		eq((f["topics"] as Array).size(), 3, "%s 주제 셋(학년군마다)" % f["id"])
		for tp in f["topics"]:
			var qs := Content.questions_for(String(tp["id"]))
			eq(qs.size(), 20, "%s 문항 20" % tp["id"])
			qn += qs.size()
			if not Content.codex_entry("cx_" + String(tp["id"])).is_empty():
				cx += 1
	eq(qn, 240, "문항 240")
	eq(cx, 12, "도감 12")
	eq(TownTravel.guide_of("sea_town"), "se_neuri", "안내는 바다거북 느릿이")


func test_sea_decor_rules() -> void:
	eq(CloudDecorRules.prefix("sea_town"), "sd_")
	eq(CloudDecorRules.prefix(), "cd_", "기본은 구름 마을 그대로")
	ok(CloudDecorRules.valid_id("sd_coral_tree", "sea_town") and not CloudDecorRules.valid_id("sd_coral_tree"), "앞말은 마을마다")
	ok(not CloudDecorRules.valid_id("cd_bench", "sea_town"), "구름 소품은 바닷속에 못 놓음")
	var raw := {"0": {"item": "sd_kelp", "rot": 1, "color": 3}, "1": {"item": "cd_bench"}, "2": {"item": "sd_treasure", "color": 9}}
	var s := CloudDecorRules.sanitize(raw, "sea_town")
	eq(s.keys().size(), 2, "바닷속 소품만 남음: %s" % str(s.keys()))
	eq(s["2"]["color"], 3, "색 번호는 0~3으로 자름")
	eq(CloudDecorRules.sanitize(raw).keys(), ["1"], "구름 마을 다듬기는 그대로")
	eq(CloudDecorRules.color_of(0, "sea_town"), Color("#ff8a80"), "바닷속 첫 색은 산호")
	eq(CloudDecorRules.color_names("sea_town").size(), 4)
	var its := CloudDecorCatalog.items("sea_town")
	eq(its.size(), CloudDecorRules.SEA_MODELS.size(), "바닷속 소품 여덟")
	var models := []
	for it in its:
		ok(String(it["id"]).begins_with("sd_") and int(it.get("price", 0)) > 0, "%s 코인 가격" % it["id"])
		ok(CloudDecorCatalog.is_decor_id(String(it["id"]), "sea_town"))
		ok(not CloudDecorCatalog.is_decor_id(String(it["id"])), "구름 마을 목록에는 없음")
		models.append(CloudDecorCatalog.model_of(String(it["id"])))
	eq(CloudDecorCatalog.items().size(), 8, "구름 소품 목록은 그대로 여덟")
	for m in CloudDecorRules.SEA_MODELS:
		ok(models.has(m), "모델 %s를 쓰는 소품" % m)
		var n := CloudDecorKit.build(m, CloudDecorRules.color_of(1, "sea_town"))
		ok(n.find_children("*", "MeshInstance3D", true, false).size() > 0, "%s 모형" % m)
		n.free()
	var st := GameState.new()
	st.towns.set_decor_slot("sea_town", 4, {"item": "sd_whale_fountain", "rot": 2, "color": 1})
	st.towns.set_decor_slot("cloud_town", 4, {"item": "cd_bench"})
	eq(st.towns.decor("sea_town")["4"]["item"], "sd_whale_fountain", "바닷속 저장 칸")
	eq(st.towns.decor("cloud_town")["4"]["item"], "cd_bench", "구름 저장 칸과 따로")
	eq(st.towns.set_decor_slot("sea_town", 1, {"item": "cd_bench"}), {}, "다른 마을 소품은 놓지 않음")


func test_models() -> void:
	var sub := SubmarineKit.build()
	ok(sub["root"] is Node3D and sub["hatch"] != null and sub["prop"] != null, "잠수함 모형")
	SubmarineKit.set_hatch(sub["hatch"], true)
	ok((sub["hatch"] as Node3D).rotation.z > 1.0, "덮개가 열림")
	(sub["root"] as Node3D).free()
	var tu := SnowResident.turtle_model()
	ok(tu.find_children("*", "MeshInstance3D", true, false).size() > 0, "바다거북 모형")
	tu.free()
	var kk := SeaTownRegion.kkumul_model()
	ok(kk.find_children("*", "MeshInstance3D", true, false).size() > 0, "꼬마 문어 꾸물이 모형")
	kk.free()
	for s in 4:
		var b := SeaSite.build_body("sea_port", Color("#5c6bc0"), s)
		ok(b.find_children("*", "MeshInstance3D", true, false).size() > 0, "고래 항구 박물관 %d단계" % s)
		b.free()
	var pc := PearlCoral.new()
	pc._ready()
	eq(pc.lit_count(), 0, "처음엔 산호 등이 꺼짐")
	pc.set_level(2)
	eq(pc.lit_count(), 5)
	pc.set_level(3)
	eq(pc.lit_count(), 7, "축제: 일곱 등 모두")
	pc.free()
	eq(Audio.scene_for_region("sea_town"), "sea", "바닷속 마을 곡")
	eq(Audio.scene_for_region("submarine_ride"), "town", "잠수함 장면은 마을 곡")
