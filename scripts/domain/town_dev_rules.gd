class_name TownDevRules
extends RefCounted
## 마을 발전도(TD) 규칙 (ADR-008, 확장 GDD §4.1). 순수 함수만 둔다.
##
## - TD는 활동마다 정해진 점수를 더한 값이다. 단계(1~10)는 시설 수와 무관하게 점수표로 정한다.
## - 점수는 내려가지 않는다(ADR-013). 1.1.0 마을 등급표(StarRules.town_grade)와는 따로 센다.
## - LEVEL_POINTS와 INITIAL은 한번 배포하면 바꾸지 않는다(이미 받은 단계가 바뀌면 안 된다).
##   바꿔야 하면 새 표를 더하고 저장 문서에 표 버전을 둔다. tests/unit/test_town_dev.gd가 값을 고정한다.

## 단계별 필요 누적 점수. 인덱스 = 단계 - 1.
const LEVEL_POINTS := [0, 20, 60, 120, 200, 300, 420, 560, 720, 900]
const MAX_LEVEL := 10

## 활동별 점수. tools/economy_sim.py가 이 줄을 읽어 시뮬레이션한다(같은 표를 두 번 쓰지 않으려고).
const POINTS := {"session": 3, "minigame": 1, "creation": 1, "codex": 2, "facility_step": 10,
	"request": 3, "heart": 2, "upgrade": 20}

## 2.0.0 이전 기록의 첫 TD(1회, town.td_seeded). E2 시점 규칙을 따로 고정해 둔다.
## 이미 해 둔 일(시설 복구 단계 합, 도감 수, 업적 수)만 인정한다. 세션·미니게임 횟수는 세지 않는다
## (예전 기록에는 날짜별 구분이 없어 과하게 쌓이기 쉽다).
const INITIAL := {"facility_step": 10, "codex": 2, "achievement": 1}


static func level_for(points: int) -> int:
	var lv := 1
	for i in LEVEL_POINTS.size():
		if points >= int(LEVEL_POINTS[i]):
			lv = i + 1
	return lv


## 다음 단계에 필요한 누적 점수. 마지막 단계면 -1.
static func next_threshold(level: int) -> int:
	if level >= MAX_LEVEL:
		return -1
	return int(LEVEL_POINTS[clampi(level, 1, MAX_LEVEL - 1)])


## 화면용 요약: {level, points, base, next, into, need}. need는 다음 단계까지 남은 점수(마지막 단계면 0).
static func progress(points: int) -> Dictionary:
	var p := maxi(points, 0)
	var lv := level_for(p)
	var base := int(LEVEL_POINTS[lv - 1])
	var nxt := next_threshold(lv)
	return {"level": lv, "points": p, "base": base, "next": nxt,
		"into": p - base, "need": 0 if nxt < 0 else nxt - p}


## 활동 점수. 모르는 활동은 0.
static func points_for(source: String, times: int = 1) -> int:
	return int(POINTS.get(source, 0)) * maxi(times, 0)


static func initial_points(stage_sum: int, codex_count: int, achievement_count: int) -> int:
	return int(INITIAL["facility_step"]) * maxi(stage_sum, 0) \
		+ int(INITIAL["codex"]) * maxi(codex_count, 0) \
		+ int(INITIAL["achievement"]) * maxi(achievement_count, 0)
