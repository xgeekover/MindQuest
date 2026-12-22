extends "res://tests/test_case.gd"
## R(3.5.0 회관 확장): 영어 회관(core가 아닌 마을 시설)과 국어·과학·역사 새 주제.

const NEW_CORE_TOPICS := {
	"library": ["l1_sentence", "l2_dictionary", "l3_figurative"],
	"science": ["s1_daynight", "s2_sound", "s3_motion", "s3_light"],
	"museum": ["h1_korea", "h2_oldlife", "h3_figures", "h3_democracy"],
}


func test_english_hall_is_town_facility() -> void:
	var f := Content.facility("english")
	ok(not f.is_empty(), "영어 회관 있음")
	eq(String(f.get("region", "town")), "town", "마을에 선다")
	ok(not bool(f.get("core", false)), "마을 등급에는 세지 않음")
	ok(Content.town_facilities().has(f), "마을 건물 목록에 있음")
	ok(not Content.npc(String(f.get("teacher", ""))).is_empty(), "선생님 NPC 있음")
	var bands := {1: 0, 2: 0, 3: 0}
	for t in f["topics"]:
		bands[int(t["band"])] += 1
		eq(Content.questions_for(String(t["id"])).size(), 20, "%s 20문항" % t["id"])
		ok(not Content.codex_for_topic(String(t["id"])).is_empty(), "%s 도감 카드" % t["id"])
		if int(t["band"]) == 1:
			ok(String(t["std"][0]).contains("교과 밖"), "1~2학년 영어는 교육과정 밖 맛보기라고 적음")
	eq(bands, {1: 2, 2: 3, 3: 3})


func test_english_has_no_listening_items() -> void:
	for t in Content.facility("english")["topics"]:
		for q in Content.questions_for(String(t["id"])):
			ok(not q.has("audio"), "%s 듣기 없음(읽어 주기 뺌)" % q["id"])


func test_new_core_topics() -> void:
	for fid in NEW_CORE_TOPICS.keys():
		var ids: Array = []
		for t in Content.facility(fid)["topics"]:
			ids.append(String(t["id"]))
		for tid in NEW_CORE_TOPICS[fid]:
			ok(ids.has(tid), "%s에 %s" % [fid, tid])
			eq(Content.questions_for(tid).size(), 20, "%s 20문항" % tid)
			ok(not Content.codex_for_topic(tid).is_empty(), "%s 도감 카드" % tid)


## 영어 회관은 마을 건물이라 core처럼 학년군 별 수에 맞춰 단계 기준을 줄인다(별을 다 모으면 마지막 단계).
func test_english_stage_reaches_last() -> void:
	for band in [1, 2, 3]:
		var mx := Progression.facility_max_stars("english", band)
		eq(Progression.stage_max_stars("english", band), mx, "%d학년군 기준 별 수" % band)
		eq(StarRules.facility_stage(mx, Progression.stage_max_stars("english", band)), StarRules.STAGE_THRESHOLDS.size(),
			"영어 %d학년군 별을 다 모으면 마지막 단계" % band)
	eq(Progression.stage_max_stars("forest_lab", 1), StarRules.BASE_MAX_STARS, "탐험 지역 학습소는 그대로")


func test_no_duplicate_prompts_in_bank() -> void:
	var seen := {}
	for t in Content.all_topics():
		for q in Content.questions_for(String(t["id"])):
			if bool(q.get("generated", false)):
				continue
			# 듣기 문항은 글이 같아도 소리가 달라서 소리 이름까지 함께 본다.
			var key := "%s|%s|%s" % [q["topic"], q["prompt"], str(q.get("audio", ""))]
			ok(not seen.has(key), "같은 주제에 같은 문제 글: %s" % q["id"])
			seen[key] = true


## 마을 지도: 영어 회관이 보이고, 그 이름이 탐험 입구 이름과 겹치지 않는다.
func test_map_shows_english_hall_without_overlap() -> void:
	var tree: SceneTree = Engine.get_main_loop()
	var mv := MapPanel.MapView.new()
	tree.root.add_child(mv)
	var eng: Label = null
	var gates: Array = []
	for c in mv.get_children():
		if c is Label:
			if (c as Label).text == "영어 회관":
				eng = c
			elif (c as Label).text.contains(" 길"):
				gates.append(c)
	ok(eng != null, "지도에 영어 회관 이름")
	eq(gates.size(), 2, "탐험 입구 이름 2개")
	if eng:
		ok(eng.position.y >= 0.0, "이름이 지도 안에 있음")
		for g in gates:
			ok(not MapPanel.MapView.text_rect(eng).intersects(MapPanel.MapView.text_rect(g)), "영어 회관 이름이 %s와 겹치지 않음" % (g as Label).text)
	mv.queue_free()
