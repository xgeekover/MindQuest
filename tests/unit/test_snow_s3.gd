extends "res://tests/test_case.gd"
## S3: 눈꽃 마을 배움터 4곳·주제 12·문항 240·도감 12와 온기 등급 규칙.


func test_content() -> void:
	var facs := TownTravel.town_facilities("snow_town")
	eq(facs.size(), 4, "배움터 넷")
	var topics := 0
	var qn := 0
	for f in facs:
		ok(not bool(f.get("core", false)), "%s core 아님(ADR-008)" % f["id"])
		var fp: Array = f["pos"]
		eq(Vector3(float(fp[0]), 0, float(fp[1])), SnowTownRegion.SPOTS[String(f["id"])], "%s 자리가 마을 배치와 같음" % f["id"])
		for band in [1, 2, 3]:
			eq(Content.topics_for(String(f["id"]), band).size(), 1, "%s 학년군 %d 주제 하나" % [f["id"], band])
		for t in f["topics"]:
			topics += 1
			var qs: Array = Content.questions_for(String(t["id"]))
			eq(qs.size(), 20, "%s 문항 20" % t["id"])
			qn += qs.size()
			ok(not Content.codex_for_topic(String(t["id"])).is_empty(), "%s 도감" % t["id"])
	eq(topics, 12, "주제 열둘")
	eq(qn, 240, "문항 240")
	ok(Content.core_facilities().size() == 6, "core는 그대로 여섯")
	for f in Content.town_facilities():
		ok(String(f["id"]).begins_with("snow_") == false, "마인드 타운에 눈꽃 배움터가 서지 않음")


func test_warmth_rule() -> void:
	eq(TownTravel.warmth_index_for([0, 0, 0, 0]), 0)
	eq(TownTravel.warmth_index_for([1, 0, 0, 0]), 1)
	eq(TownTravel.warmth_index_for([1, 1, 1, 0]), 1)
	eq(TownTravel.warmth_index_for([2, 2, 0, 0]), 2)
	eq(TownTravel.warmth_index_for([3, 3, 2, 0]), 2, "한 곳이 꺼져 있으면 축제 아님")
	eq(TownTravel.warmth_index_for([2, 2, 2, 2]), 3, "모두 1단계 이상·합 8이면 축제")
	eq(TownTravel.warmth_index_for([1, 1, 1, 1]), 2)
	eq(TownTravel.warmth_index_for([]), 0)
	eq(TownTravel.WARMTH_NAMES.size(), 4)


func test_stage_scale_like_town_building() -> void:
	# 다른 마을 배움터는 마을 건물처럼 학년군 별 수(주제 1개 = 3별)로 단계를 매긴다(탐험 학습소의 고정 기준이 아님).
	eq(Progression.stage_max_stars("snow_math", 1), Progression.facility_max_stars("snow_math", 1))
	eq(Progression.facility_max_stars("snow_math", 2), 3)
	eq(Progression.stage_max_stars("forest_lab", 1), StarRules.BASE_MAX_STARS, "숲 학습소는 그대로")


func test_site_models_build() -> void:
	for fid in ["snow_science", "snow_math", "snow_customs", "snow_story"]:
		for s in 4:
			var b := SnowSite.build_body(fid, Color("#888888"), s)
			ok(b.get_child_count() >= 1, "%s %d단계 모양" % [fid, s])
			b.free()
