extends "res://tests/test_case.gd"


func test_content_loaded() -> void:
	eq(Content.load_errors.size(), 0, "로드 오류: " + str(Content.load_errors))
	eq(Content.facilities().size(), 33, "core 6곳 + 지역 학습소 2곳(E7) + 영어 회관(R1) + 눈꽃 마을 배움터 4곳(S3) + 사막 마을 배움터 4곳(D1) + 구름 마을 배움터 4곳(C1) + 바닷속 마을 배움터 4곳(O2) + 쥐라기 마을 배움터 4곳(J2) + 땅속 마을 배움터 4곳(U2)")
	eq(Content.core_facilities().size(), 6)
	eq(Content.town_facilities().size(), 7, "마을에 서는 건물은 core 6곳 + 영어 회관(core 아님)")
	ok(not bool(Content.facility("english").get("core", true)), "영어 회관은 마을 등급에 세지 않음(ADR-008)")
	ok(Content.question_count() >= 1840, "문항 1840개 이상")
	ok(Content.codex_entries().size() >= 97)


func test_bank_size_per_topic() -> void:
	# 1.1.0: 생성기가 없는 주제는 20문항 이상, 난이도마다 6문항 이상이어야 무작위 출제가 덜 겹친다.
	for t in Content.all_topics():
		if bool(t.get("generator", false)):
			continue
		var qs := Content.questions_for(String(t["id"]))
		ok(qs.size() >= 20, "%s 문항 %d개" % [t["id"], qs.size()])
		var per := {1: 0, 2: 0, 3: 0}
		for q in qs:
			per[int(q["difficulty"])] = int(per.get(int(q["difficulty"]), 0)) + 1
		for d in [1, 2, 3]:
			ok(int(per[d]) >= 6, "%s 난이도 %d: %d개" % [t["id"], d, per[d]])


func test_every_topic_playable() -> void:
	for t in Content.all_topics():
		for lv in [1, 2, 3]:
			var qs := Learning.build_questions(t["id"], lv, 5)
			ok(qs.size() >= 4, "%s lv%d 문항 %d개" % [t["id"], lv, qs.size()])
			for q in qs:
				ok(AnswerChecker.TYPES.has(String(q["type"])), "유형")


func test_bank_choice_shuffled() -> void:
	# 은행 문항은 원본에서 항상 0번이 정답 → 실행 시 섞이므로 0번 비율이 낮아야 한다.
	var zero := 0
	var n := 0
	for i in 60:
		for q in Learning.build_questions("s2_magnet", 1 + i % 3, 5):
			if q["type"] == "choice":
				n += 1
				if int(q["answer"]) == 0:
					zero += 1
				ok(AnswerChecker.check(q, int(q["answer"])), "섞은 뒤에도 정답 유지")
	ok(n > 50 and float(zero) / n < 0.5, "정답 위치가 고정되지 않음 (%d/%d)" % [zero, n])
	eq(int(Content.questions_for("s2_magnet")[0]["answer"]), 0, "원본은 변경되지 않음")


func test_minigames_per_facility() -> void:
	for fid in ["math", "digital"]:
		ok(Content.minigames_for(fid, 1).size() >= 3, fid + " 미니게임")
	for fid in ["science", "library", "museum", "workshop"]:
		ok(Content.minigames_for(fid, 2).size() >= 1, fid + " 활동")


## 2.0.0: 태양계·생태계를 3~4학년군으로 옮겨 과학 5~6학년 주제가 3개가 됐다.
## 모든 core 시설·학년군에서 별을 다 모으면 마지막 복구 단계에 닿아야 한다.
func test_every_core_band_reaches_last_stage() -> void:
	eq(Content.topic("s3_space")["band"], 2, "태양계와 별은 3~4학년군")
	eq(Content.topic("s3_ecosystem")["band"], 2, "생태계와 환경은 3~4학년군")
	for f in Content.core_facilities():
		for band in [1, 2, 3]:
			var mx := Progression.facility_max_stars(String(f["id"]), band)
			ok(mx >= 9, "%s %d학년군 주제 3개 이상" % [f["id"], band])
			eq(StarRules.facility_stage(mx, Progression.stage_max_stars(String(f["id"]), band)), StarRules.STAGE_THRESHOLDS.size(),
				"%s %d학년군 별을 다 모으면 마지막 단계" % [f["id"], band])
