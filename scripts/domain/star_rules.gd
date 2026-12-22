class_name StarRules
extends RefCounted
## 주제 별, 시설 복구 단계, 마을 등급 규칙 (GDD §4).

const STAGE_THRESHOLDS := [2, 6, 10]
const TOWN_GRADES := [
	{"min": 0, "name": "꺼진 마을"},
	{"min": 3, "name": "깨어나는 마을"},
	{"min": 7, "name": "활기찬 마을"},
	{"min": 12, "name": "빛나는 마을"},
	{"min": 18, "name": "지식의 도시"},
]


static func stars_for(progress: Dictionary) -> int:
	var correct: int = int(progress.get("correct", 0))
	var d2: int = int(progress.get("correct_d2", 0))
	var d3: int = int(progress.get("correct_d3", 0))
	var stars := 0
	if correct >= 5:
		stars = 1
	if correct >= 12 and d2 + d3 >= 4:
		stars = 2
	if correct >= 20 and d3 >= 5:
		stars = 3
	return stars


## Q1: 다음 별까지 남은 조건(조건마다 하나). 별이 3개면 빈 배열.
## [{"kind": "correct"|"d2"|"d3", "have": n, "need": n}]  d2 = ★★ 이상 문제 정답, d3 = ★★★ 문제 정답
static func next_star_needs(progress: Dictionary) -> Array:
	var correct: int = int(progress.get("correct", 0))
	var d2: int = int(progress.get("correct_d2", 0))
	var d3: int = int(progress.get("correct_d3", 0))
	var stars := stars_for(progress)
	var out: Array = []
	match stars:
		0:
			out.append({"kind": "correct", "have": correct, "need": 5})
		1:
			out.append({"kind": "correct", "have": correct, "need": 12})
			out.append({"kind": "d2", "have": d2 + d3, "need": 4})
		2:
			out.append({"kind": "correct", "have": correct, "need": 20})
			out.append({"kind": "d3", "have": d3, "need": 5})
	return out


## 기준 별 수(STAGE_THRESHOLDS)는 주제 4개(별 12개)를 바탕으로 한다.
## 한 학년군의 주제가 4개보다 적은 core 시설(2.0.0에서 과학 5~6학년이 3개)은
## 별 비율대로 줄여 마지막 단계에도 닿게 한다. 12개 이상이면 그대로 쓴다.
const BASE_MAX_STARS := 12


static func stage_thresholds(max_stars: int = BASE_MAX_STARS) -> Array:
	if max_stars <= 0 or max_stars >= BASE_MAX_STARS:
		return STAGE_THRESHOLDS.duplicate()
	var out: Array = []
	for th in STAGE_THRESHOLDS:
		out.append(maxi(1, ceili(float(th) * max_stars / BASE_MAX_STARS)))
	return out


static func facility_stage(star_sum: int, max_stars: int = BASE_MAX_STARS) -> int:
	var ths := stage_thresholds(max_stars)
	var stage := 0
	for i in ths.size():
		if star_sum >= int(ths[i]):
			stage = i + 1
	return stage


static func town_grade(stage_sum: int) -> Dictionary:
	var idx := 0
	for i in TOWN_GRADES.size():
		if stage_sum >= int(TOWN_GRADES[i]["min"]):
			idx = i
	return {"index": idx, "name": String(TOWN_GRADES[idx]["name"])}
