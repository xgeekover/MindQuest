extends "res://tests/test_case.gd"
## D1: 세 번째 마을(사막 마을) 목록·여는 조건(town_stage)·물길 등급 이름·땅 종류.


func test_town_entry() -> void:
	var t := Content.town("desert_town")
	ok(not t.is_empty(), "사막 마을이 목록에 있음")
	eq(String(t.get("name", "")), "사막 마을")
	eq(String(t.get("theme", "")), "desert")
	eq(int(t.get("order", 0)), 3, "세 번째 마을")
	eq(TownTravel.town_of_region("desert_town"), "desert_town")
	eq(TownTravel.town_facilities("desert_town").size(), 4, "배움터 넷")
	for f in TownTravel.town_facilities("desert_town"):
		ok(not bool(f.get("core", false)), "%s는 core 아님(ADR-008)" % f["id"])
		eq((f.get("topics", []) as Array).size(), 3, "%s 주제 셋" % f["id"])
	eq(TownTravel.guide_of("desert_town"), "ds_dodam", "안내는 낙타 도담이")


func test_town_stage_rule() -> void:
	var u := {"type": "town_stage", "town": "snow_town", "n": 1}
	eq(TownTravel.lock_reason_for(u, [1, 1, 1, 1]), "", "눈꽃 마을 네 곳 1단계면 열림")
	eq(TownTravel.lock_reason_for(u, [3, 2, 1, 2]), "", "더 높아도 열림")
	var r := TownTravel.lock_reason_for(u, [1, 1, 0, 0])
	ok(r.contains("눈꽃 마을") and r.contains("2곳"), "닫힌 까닭과 지금 수: %s" % r)
	ok(TownTravel.lock_reason_for(u, []) != "", "배움터가 없으면 닫힘")


func test_grade_names() -> void:
	eq(TownTravel.grade_names("desert_town")[0], "메마른 마을")
	eq(TownTravel.grade_names("desert_town")[3], "오아시스 축제 마을")
	eq(TownTravel.grade_names("snow_town")[0], "꽁꽁 언 마을", "눈꽃 마을은 그대로")
	eq(TownTravel.grade_names("없는 마을").size(), 4, "모르면 기본 이름")


func test_ground_kinds() -> void:
	eq(DesertTownRegion.ground_kind(Vector2.ZERO), "plaza")
	eq(DesertTownRegion.ground_kind(Vector2(0, -12)), "path", "역으로 가는 길")
	eq(DesertTownRegion.ground_kind(Vector2(DesertTownRegion.POOL.x, DesertTownRegion.POOL.z)), "shore", "오아시스 못")
	eq(DesertTownRegion.ground_kind(Vector2(-20, 5)), "sand")
	eq(DesertTownRegion.ground_kind(Vector2(80, 0)), "", "마을 밖")
	for k in DesertTownRegion.SPOTS.keys():
		var p: Vector3 = DesertTownRegion.SPOTS[k]
		ok(not DesertTownRegion.clear_spot(p, 0.0), "배움터 %s 자리는 비움" % k)
		var f := Content.facility(k)
		var fp: Array = f.get("pos", [0, 0])
		ok(Vector2(float(fp[0]), float(fp[1])).distance_to(Vector2(p.x, p.z)) < 0.01, "%s 자리 = facilities.json" % k)


func test_ride_desert_theme() -> void:
	eq(TrainRideRegion.ground_color("desert"), Color("#ecd09a"))
	var n := Node3D.new()
	TrainRideRegion.cactus(n, Vector3.ZERO, 1.0)
	ok(n.get_child_count() >= 5, "선인장 모양")
	n.free()
	var st := TrainKit.build_station("desert")
	ok(st.get_child_count() > 0, "사막 역")
	st.free()
