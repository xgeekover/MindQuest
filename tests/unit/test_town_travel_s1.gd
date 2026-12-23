extends "res://tests/test_case.gd"
## S1: 마을 사이 기차 규칙(TownTravel)과 마을 목록(towns).


func test_towns_list() -> void:
	var ts := Content.towns()
	ok(ts.size() >= 2, "마을 두 곳 이상")
	eq(String(ts[0]["id"]), "town", "첫 마을은 마인드 타운")
	eq(String(ts[0]["region"]), "town")
	eq(String(Content.town("snow_town").get("name", "")), "눈꽃 마을")
	eq(TownTravel.town_of_region("snow_town"), "snow_town")
	eq(TownTravel.town_of_region("town"), "town")
	eq(TownTravel.town_of_region("forest"), "", "탐험 지역은 마을이 아님")
	ok(TownTravel.enabled())


func test_lock_rule() -> void:
	var u := {"type": "core_stage", "n": 1}
	eq(TownTravel.lock_reason_for({"type": "open"}, [0, 0]), "", "open은 늘 열림")
	eq(TownTravel.lock_reason_for(u, [1, 1, 1, 1, 1, 1]), "", "여섯 곳 모두 1단계면 열림")
	eq(TownTravel.lock_reason_for(u, [3, 2, 1, 1, 2, 3]), "", "더 높아도 열림")
	var r := TownTravel.lock_reason_for(u, [1, 1, 1, 1, 1, 0])
	ok(r.contains("여섯 배움터") and r.contains("5곳"), "다섯 곳이면 닫힘과 지금 수: %s" % r)
	ok(TownTravel.lock_reason_for(u, []) != "", "배움터가 없으면 닫힘")
	ok(TownTravel.lock_reason_for({"type": "모름"}, [3, 3]) != "", "모르는 조건은 닫힘")
	ok(TownTravel.lock_reason_for({"type": "core_stage", "n": 2}, [1, 1, 1, 1, 1, 1]).contains("2단계"))


func test_route() -> void:
	eq(TownTravel.route_gate("town", "snow_town"), "town>snow_town")
	eq(TownTravel.parse_route("town>snow_town"), {"from": "town", "to": "snow_town"})
	eq(TownTravel.parse_route("snow_town>town"), {"from": "snow_town", "to": "town"})
	for bad in ["", "town", "town>", ">town", "town>nowhere", "a>b>c"]:
		eq(TownTravel.parse_route(bad), {}, "틀린 모양 %s" % bad)


func test_ride_curves() -> void:
	var r := TrainRideRegion.new()
	r.from_theme = "meadow"
	r.to_theme = "snow"
	eq(r.train_x_at(0.0), TrainRideRegion.DEPART_X, "타기 전에는 출발역")
	eq(r.train_x_at(TrainRideRegion.T_BOARD), TrainRideRegion.DEPART_X)
	eq(r.train_x_at(TrainRideRegion.T_STOP + 1.0), TrainRideRegion.ARRIVE_X, "다 달리면 도착역")
	var prev := -1.0
	for i in 40:
		var x: float = r.train_x_at(TrainRideRegion.T_BOARD + TrainRideRegion.T_RUN * float(i) / 39.0)
		ok(x >= prev, "뒤로 가지 않음")
		prev = x
	eq(r.door_open_amount(0.0), 0.0, "처음엔 닫힘")
	eq(r.door_open_amount(1.5), 1.0, "타는 동안 열림")
	eq(r.door_open_amount(TrainRideRegion.T_BOARD + 2.0), 0.0, "달리는 동안 닫힘")
	eq(r.door_open_amount(TrainRideRegion.T_STOP + 1.5), 1.0, "도착하면 열림")
	eq(TrainRideRegion.blend_at(TrainRideRegion.DEPART_X), 0.0, "출발역은 출발 마을 모습")
	eq(TrainRideRegion.blend_at(TrainRideRegion.ARRIVE_X), 1.0, "도착역은 도착 마을 모습")
	eq(r.snow_amount(TrainRideRegion.DEPART_X), 0.0, "풀밭 출발역에는 눈이 안 내림")
	eq(r.snow_amount(TrainRideRegion.ARRIVE_X), 1.0, "눈꽃 마을 쪽에는 눈")
	r.from_theme = "snow"
	r.to_theme = "meadow"
	eq(r.snow_amount(TrainRideRegion.DEPART_X), 1.0, "돌아올 때는 출발역에 눈")
	eq(r.snow_amount(TrainRideRegion.ARRIVE_X), 0.0)
	r.free()


func test_snow_ground_kinds() -> void:
	eq(SnowTownRegion.ground_kind(Vector2.ZERO), "plaza")
	eq(SnowTownRegion.ground_kind(Vector2(0, -12)), "path", "광장에서 역까지 눈길")
	eq(SnowTownRegion.ground_kind(Vector2(-12, 18)), "snow")
	eq(SnowTownRegion.ground_kind(Vector2(40, 0)), "", "마을 밖")
