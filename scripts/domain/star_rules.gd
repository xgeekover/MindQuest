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


static func facility_stage(star_sum: int) -> int:
	var stage := 0
	for i in STAGE_THRESHOLDS.size():
		if star_sum >= int(STAGE_THRESHOLDS[i]):
			stage = i + 1
	return stage


static func town_grade(stage_sum: int) -> Dictionary:
	var idx := 0
	for i in TOWN_GRADES.size():
		if stage_sum >= int(TOWN_GRADES[i]["min"]):
			idx = i
	return {"index": idx, "name": String(TOWN_GRADES[idx]["name"])}
