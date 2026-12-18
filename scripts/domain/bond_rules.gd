class_name BondRules
extends RefCounted
## 주민 친밀도 규칙 (확장 GDD §4.3, ADR-013). 순수 함수.
## 친밀도 점수는 더하기만 한다. 하트(0~5)는 점수에서 계산한다. 내려가는 길은 없다.

## 하트 단계별 필요 누적 점수. 인덱스 = 하트 수.
const HEART_POINTS := [0, 3, 8, 15, 24, 35]
const MAX_HEARTS := 5
## 대화는 주민마다 하루 한 번만 친밀도를 올린다(같은 말을 반복해 누르는 것을 막으려는 것. 놓쳐도 줄지 않는다).
const TALK_POINTS := 1
const REQUEST_POINTS := 2


static func hearts_for(points: int) -> int:
	var h := 0
	for i in HEART_POINTS.size():
		if points >= int(HEART_POINTS[i]):
			h = i
	return h


## 다음 하트까지 남은 점수. 다 찼으면 0.
static func need_for_next(points: int) -> int:
	var h := hearts_for(points)
	if h >= MAX_HEARTS:
		return 0
	return int(HEART_POINTS[h + 1]) - points


## 대화 한 번으로 더할 점수. 오늘 이미 이야기했으면 0.
static func talk_gain(already_talked_today: bool) -> int:
	return 0 if already_talked_today else TALK_POINTS


## 하트 단계에 맞는 대사 묶음 키. heart_lines의 키("1","3","5" 등) 중 hearts 이하에서 가장 큰 것. 없으면 "".
static func line_key(heart_lines: Dictionary, hearts: int) -> String:
	var best := -1
	for k in heart_lines.keys():
		var n := int(String(k))
		if n <= hearts and n > best:
			best = n
	return "" if best < 0 else str(best)
