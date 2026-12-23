extends "res://tests/test_case.gd"
## S2: 눈꽃 마을 모습(자리 규칙·사람·난로 탑·눈 밟는 소리).


func test_spots_and_ground() -> void:
	eq(SnowTownRegion.ground_kind(Vector2(SnowTownRegion.POND.x, SnowTownRegion.POND.z)), "ice", "연못은 얼음")
	ok(not SnowTownRegion.clear_spot(Vector3.ZERO, 1.0), "광장에는 나무 없음")
	ok(not SnowTownRegion.clear_spot(Vector3(0, 0, -12), 1.0), "역 길에는 나무 없음")
	ok(not SnowTownRegion.clear_spot(SnowTownRegion.STATION_POS + Vector3(5, 0, 0), 1.0), "역·선로 자리 비움")
	ok(not SnowTownRegion.clear_spot(SnowTownRegion.POND, 0.5), "연못 비움")
	for k in SnowTownRegion.SPOTS.keys():
		ok(not SnowTownRegion.clear_spot(SnowTownRegion.SPOTS[k], 0.5), "배움터 자리 %s 비움" % k)
		var sp: Vector3 = SnowTownRegion.SPOTS[k]
		ok(Vector2(sp.x, sp.z).length() < SnowTownRegion.WALK_RADIUS - 6.0, "배움터 자리는 걸어갈 수 있는 안쪽")
	ok(SnowTownRegion.clear_spot(Vector3(-20, 0, 18), 1.0), "빈 눈밭에는 둘 수 있음")


func test_people_data() -> void:
	var ppl: Array = Content.town("snow_town").get("people", [])
	eq(ppl.size(), 6, "사람 여섯")
	var ids := {}
	for p in ppl:
		ok(not ids.has(p["id"]), "id 겹치지 않음")
		ids[p["id"]] = true
		for band in ["1", "2", "3"]:
			ok((p["lines"][band] as Array).size() >= 2, "%s 학년군 %s 말 두 개 이상" % [p["id"], band])
		var pos := Vector3(float(p["pos"][0]), 0, float(p["pos"][1]))
		ok(Vector2(pos.x, pos.z).length() < SnowTownRegion.WALK_RADIUS, "%s 마을 안" % p["id"])
		ok(pos.length() > SnowTownRegion.PLAZA_R - 0.5 or pos.length() > 2.0, "%s 난로 탑과 겹치지 않음" % p["id"])
	eq(ResidentPanel.find_person("snow_town", "sn_pogeun").get("name", ""), "포근이")
	eq(ResidentPanel.find_person("snow_town", "없음"), {})


func test_stove_levels() -> void:
	var st := StoveTower.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(st)
	eq(st.level, 0, "처음은 꺼짐")
	ok(not st.lit())
	ok(st._icicles.visible and not st._ring.visible and not st._light.visible, "꺼짐: 고드름만")
	st.set_level(2)
	ok(st.lit() and not st._icicles.visible and st._light.visible, "2단계: 불·고드름 녹음")
	st.set_level(3)
	ok(st._ring.visible, "3단계: 축제 불빛")
	st.set_level(9)
	eq(st.level, 3, "3보다 크면 3")
	st.free()


func test_snow_step_sound() -> void:
	var w := Audio.crunch()
	ok(w.data.size() > 4000, "뽀드득 소리 데이터")
	ok(Audio.has_stream("snow_step"))
	eq(Audio.scene_for_region("snow_town"), "snow", "눈꽃 마을 곡")
