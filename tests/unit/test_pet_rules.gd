extends "res://tests/test_case.gd"
## E6 펫 성장 규칙(PetRules, 순수 함수): 점수표, 단계 계산, 처음 가 본 곳만 탐험 점수, 단계·점수가 내려가지 않음,
## 돌보기는 친밀도만, 망가진 기록 고쳐 읽기, 날짜·시각을 읽지 않음.

const STAGES := [{"stage": 0, "need": 0}, {"stage": 1, "need": 30}, {"stage": 2, "need": 90}]


func test_points_and_stages() -> void:
	eq(PetRules.POINTS, {"study": 3, "minigame": 1, "creation": 1, "explore": 2}, "점수표")
	eq(PetRules.stage_for(0, STAGES), 0)
	eq(PetRules.stage_for(29, STAGES), 0)
	eq(PetRules.stage_for(30, STAGES), 1)
	eq(PetRules.stage_for(89, STAGES), 1)
	eq(PetRules.stage_for(90, STAGES), 2)
	eq(PetRules.stage_for(9999, STAGES), 2, "최대 2단계")
	eq(PetRules.next_need(0, STAGES), 30)
	eq(PetRules.next_need(1, STAGES), 90)
	eq(PetRules.next_need(2, STAGES), -1, "다 자라면 -1")
	eq(PetRules.stage_need(1, STAGES), 30)
	eq(PetRules.stage_name(0), "아기")
	eq(PetRules.stage_name(1), "어린이")
	eq(PetRules.stage_name(2), "어른")
	eq(PetRules.stage_name(7), "어른", "범위 밖은 끝 값")
	ok(PetRules.scale_for(0) < PetRules.scale_for(1) and PetRules.scale_for(1) < PetRules.scale_for(2), "단계마다 커짐")


func test_gain_and_growth() -> void:
	var rec := PetRules.empty_record()
	var res := PetRules.gain(rec, "study", "", STAGES)
	eq(int(res["added"]), 3, "공부 3점")
	eq(int(res["rec"]["pts"]), 3)
	ok(not res["grew"])
	res = PetRules.gain(res["rec"], "minigame", "", STAGES)
	eq(int(res["added"]), 1, "놀이 1점")
	res = PetRules.gain(res["rec"], "creation", "", STAGES)
	eq(int(res["added"]), 1, "창작 1점")
	res = PetRules.gain(res["rec"], "nap", "", STAGES)
	eq(int(res["added"]), 0, "모르는 활동은 0점")
	# 공부 9번 더 = 5 + 27 = 32 → 어린이
	var grew_at := -1
	for i in 9:
		res = PetRules.gain(res["rec"], "study", "", STAGES)
		if res["grew"]:
			grew_at = i
	eq(int(res["rec"]["pts"]), 32)
	eq(int(res["stage"]), 1, "30점에서 어린이")
	eq(grew_at, 8, "자란 순간에만 grew")
	# 같은 기록을 넣으면 원본이 바뀌지 않음
	var before: Dictionary = res["rec"].duplicate(true)
	PetRules.gain(before, "study", "", STAGES)
	eq(before, res["rec"], "입력 기록을 고치지 않음(사본 반환)")


func test_explore_once_per_place() -> void:
	var r := PetRules.gain({}, "explore", "library", STAGES)
	eq(int(r["added"]), 2, "처음 가 본 곳 2점")
	r = PetRules.gain(r["rec"], "explore", "library", STAGES)
	eq(int(r["added"]), 0, "같은 곳은 다시 점수 없음")
	r = PetRules.gain(r["rec"], "explore", "science", STAGES)
	eq(int(r["added"]), 2, "다른 곳은 점수")
	r = PetRules.gain(r["rec"], "explore", "", STAGES)
	eq(int(r["added"]), 0, "장소 없는 탐험은 0점")
	eq(r["rec"]["places"].size(), 2)


func test_never_decreases() -> void:
	# 저장된 단계가 점수보다 높으면(단계표가 나중에 올라간 경우) 단계는 그대로
	var rec := PetRules.normalize({"pts": 40, "stage": 2}, STAGES)
	eq(int(rec["stage"]), 2, "이미 오른 단계는 내려가지 않음")
	var harder := [{"stage": 0, "need": 0}, {"stage": 1, "need": 60}, {"stage": 2, "need": 200}]
	rec = PetRules.normalize({"pts": 40, "stage": 1}, harder)
	eq(int(rec["stage"]), 1, "단계표가 어려워져도 그대로")
	var r := PetRules.gain(rec, "study", "", harder)
	eq(int(r["stage"]), 1)
	ok(int(r["rec"]["pts"]) >= 40, "점수는 줄지 않음")


func test_care_affinity_only() -> void:
	var rec := PetRules.normalize({"pts": 10}, STAGES)
	for a in PetRules.CARE_ACTIONS:
		rec = PetRules.care(rec, a, STAGES)
	eq(int(rec["affinity"]), 3, "돌보기 3번 = 친밀도 3")
	eq(int(rec["pts"]), 10, "돌보기는 성장 점수를 올리지 않음")
	eq(int(rec["stage"]), 0)
	rec = PetRules.care(rec, "feed_cake", STAGES)
	eq(int(rec["affinity"]), 3, "모르는 돌보기는 그대로")
	for i in 100:
		rec = PetRules.care(rec, "pat", STAGES)
	eq(int(rec["affinity"]), PetRules.AFFINITY_MAX, "친밀도 최대")


func test_normalize_bad_records() -> void:
	eq(PetRules.normalize("망가짐", STAGES), PetRules.empty_record(), "문자열")
	eq(PetRules.normalize(null, STAGES), PetRules.empty_record(), "null")
	var r := PetRules.normalize({"pts": -5, "stage": "x", "affinity": 999, "places": [1, 2]}, STAGES)
	eq(int(r["pts"]), 0, "음수 점수는 0")
	eq(int(r["stage"]), 0)
	eq(int(r["affinity"]), PetRules.AFFINITY_MAX)
	eq(r["places"], {}, "목록 모양 장소는 버림")
	r = PetRules.normalize({"pts": 95.0, "stage": 9}, STAGES)
	eq(int(r["pts"]), 95, "실수 점수")
	eq(int(r["stage"]), 2, "단계는 최대 2")
	eq(PetRules.stage_for(50, []), 0, "단계표가 없으면 아기")


func test_rules_read_no_clock() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/domain/pet_rules.gd")
	for word in ["Time.", "OS.get_", "unix", "get_datetime", "get_ticks"]:
		ok(not src.contains(word), "성장 규칙은 시간을 읽지 않음: " + word)
	var src2 := FileAccess.get_file_as_string("res://scripts/autoload/character.gd")
	for word in ["Time.", "OS.get_", "get_datetime", "get_ticks"]:
		ok(not src2.contains(word), "Character도 시간을 읽지 않음: " + word)
