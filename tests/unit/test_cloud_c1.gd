extends "res://tests/test_case.gd"
## C1·C2: 네 번째 마을(구름 마을) 목록·여는 조건(사막 마을 배움터 1단계)·열기구 길·무지개 등급 이름·땅 종류.


func test_town_entry() -> void:
	var t := Content.town("cloud_town")
	ok(not t.is_empty(), "구름 마을이 목록에 있음")
	eq(String(t.get("name", "")), "구름 마을")
	eq(String(t.get("theme", "")), "cloud")
	eq(int(t.get("order", 0)), 4, "네 번째 마을")
	eq(TownTravel.town_of_region("cloud_town"), "cloud_town")
	eq(TownTravel.town_facilities("cloud_town").size(), 4, "배움터 넷")
	for f in TownTravel.town_facilities("cloud_town"):
		ok(not bool(f.get("core", false)), "%s는 core 아님(ADR-008)" % f["id"])
		eq((f.get("topics", []) as Array).size(), 3, "%s 주제 셋" % f["id"])
	eq(TownTravel.guide_of("cloud_town"), "cl_mongsil", "안내는 구름 양 몽실이")


func test_unlock_rule() -> void:
	var u: Dictionary = Content.town("cloud_town").get("unlock", {})
	eq(String(u.get("type", "")), "town_stage")
	eq(String(u.get("town", "")), "desert_town", "사막 마을 배움터로 열림")
	eq(TownTravel.lock_reason_for(u, [1, 1, 1, 1]), "")
	ok(TownTravel.lock_reason_for(u, [1, 0, 0, 0]).contains("사막 마을"), "닫힌 까닭에 사막 마을")


func test_travel_by_balloon() -> void:
	eq(TownTravel.travel_of("cloud_town"), "balloon")
	eq(TownTravel.travel_of("desert_town"), "train", "적지 않으면 기차")
	eq(TownTravel.travel_of("town"), "train")
	eq(TownTravel.ride_region("town", "cloud_town"), TownTravel.BALLOON_REGION, "올라갈 때 열기구")
	eq(TownTravel.ride_region("cloud_town", "snow_town"), TownTravel.BALLOON_REGION, "내려갈 때도 열기구")
	eq(TownTravel.ride_region("town", "desert_town"), TownTravel.RIDE_REGION, "땅 마을끼리는 기차")


func test_grade_names() -> void:
	eq(TownTravel.grade_names("cloud_town")[0], "빛바랜 구름 마을")
	eq(TownTravel.grade_names("cloud_town")[3], "무지개 축제 마을")


func test_ground_kinds() -> void:
	eq(CloudTownRegion.ground_kind(Vector2.ZERO), "plaza")
	eq(CloudTownRegion.ground_kind(Vector2(0, -12)), "path", "정류장으로 가는 길")
	eq(CloudTownRegion.ground_kind(Vector2(-20, 5)), "cloud")
	eq(CloudTownRegion.ground_kind(Vector2(80, 0)), "", "섬 밖")
	for k in CloudTownRegion.SPOTS.keys():
		var p: Vector3 = CloudTownRegion.SPOTS[k]
		ok(not CloudTownRegion.clear_spot(p, 0.0), "배움터 %s 자리는 비움" % k)
		var fp: Array = Content.facility(k).get("pos", [0, 0])
		ok(Vector2(float(fp[0]), float(fp[1])).distance_to(Vector2(p.x, p.z)) < 0.01, "%s 자리 = facilities.json" % k)
	# 꾸미기 자리는 배움터·정류장 길·서로와 넉넉히 떨어져 있다
	for i in CloudTownRegion.DECOR_SLOTS.size():
		var d: Vector3 = CloudTownRegion.DECOR_SLOTS[i]
		ok(Vector2(d.x, d.z).length() > CloudTownRegion.PLAZA_R + 1.0 and Vector2(d.x, d.z).length() < CloudTownRegion.WALK_RADIUS - 2.0, "꾸미기 자리 %d는 섬 안 광장 밖" % i)
		for k in CloudTownRegion.SPOTS.keys():
			ok(d.distance_to(CloudTownRegion.SPOTS[k]) > 5.5, "꾸미기 자리 %d와 %s 떨어짐" % [i, k])
		for j in range(i + 1, CloudTownRegion.DECOR_SLOTS.size()):
			ok(d.distance_to(CloudTownRegion.DECOR_SLOTS[j]) > 2.6, "꾸미기 자리 %d·%d 떨어짐" % [i, j])
		ok(not (absf(d.x) < 2.0 and d.z < 0.0 and d.z > CloudTownRegion.STATION_POS.z), "꾸미기 자리 %d는 정류장 길 밖" % i)


func test_models_build() -> void:
	var kit := BalloonKit.build()
	ok(kit["root"] is Node3D and kit["flame"] is Node3D, "열기구 모형과 불꽃")
	(kit["root"] as Node3D).free()
	for m in [SnowResident.sheep_model(), SnowResident.cloud_cap(Color.RED), CloudSite.build_body("cloud_math", Color.BLUE, 0),
			CloudSite.build_body("cloud_post", Color.BLUE, 3), CloudTownRegion.urureung_model()]:
		ok(m.get_child_count() > 0, "모형에 몸이 있음")
		m.free()
	eq(CloudSite.tint(Color.RED, 3), Color.RED, "3단계는 제 색")
	ok(CloudSite.tint(Color.RED, 0) != Color.RED, "0단계는 바랜 색")
	var a := RainbowArch.new()
	eq(a.level, -1)
	a.free()
	eq(RainbowArch.LIT_BY_LEVEL, [0, 2, 5, 7], "등급마다 돌아오는 무지개 줄 수")
