class_name AdventureRun
extends RefCounted
## 스테이지 한 판의 상태(메모리에만, docs/adventure/01 §8·9). 저장하지 않는다(최고 기록 저장은 A4).
## 하트·등불 기둥(다시 시작 자리)·빛 조각·흐림이 상태·힌트 깃털·이번 판에 낸 문제를 담는다.
## 하트가 줄어드는 까닭은 HURT_REASONS뿐이다. 흐림이에 닿거나 문제를 틀려서는 줄지 않는다(CP-11).
## 순수 규칙이라 노드·자동 로드·파일을 쓰지 않는다.

const MAX_HEARTS := 3
## 하트를 잃는 경우: 가시덤불, 낭떠러지(도움 모드는 제외), 보스의 안개 공(A3)
const HURT_REASONS := ["thorn", "pit", "boss_puff"]

var stage_id := ""
var band := 1
var assist := false
var topics: Array = []
var hearts := MAX_HEARTS
var checkpoint := Vector2.ZERO
var lit := {}                 # 켜진 등불 기둥 id → true
var shards := {}              # 주운 빛 조각 id → true
var shards_placed := 0        # 지도에 놓인 빛 조각 수
var bonus_shards := 0         # 반짝이가 떨어뜨린 빛 조각
var enemies := {}             # 흐림이 id → EncounterRules 상태
var feathers := 0             # 가진 힌트 깃털
var taken := {}               # 주운 물건(열매·깃털) id → true
var used_qids: Array = []     # 이번 판에 낸 문제(같은 판에서 다시 안 냄)
var topic_turn := 0
var restarts := 0             # 하트가 다 떨어져 등불 기둥에서 다시 한 횟수
var goal_lit := false
var review_keys: Array = []   # Q5 복습 숲: 흐림이에게 먼저 낼 복습 항목 열쇠(차례대로)


func _init(id: String = "", band_: int = 1, topic_list: Array = [], start: Vector2 = Vector2.ZERO, assist_: bool = false) -> void:
	stage_id = id
	band = band_
	topics = topic_list.duplicate()
	checkpoint = start
	assist = assist_


func add_enemy(id: String, role: String) -> void:
	enemies[id] = EncounterRules.new_state(role)


## 다치기. 돌려주는 값 {lost: 잃은 하트, restart: 하트가 다 떨어져 등불 기둥에서 다시 하는가}
func hurt(reason: String) -> Dictionary:
	if not (reason in HURT_REASONS):
		return {"lost": 0, "restart": false}
	if reason == "pit" and assist:
		return {"lost": 0, "restart": false}
	hearts -= 1
	if hearts <= 0:
		hearts = MAX_HEARTS
		restarts += 1
		return {"lost": 1, "restart": true}
	return {"lost": 1, "restart": false}


## 등불 열매: 하트 1개(최대 3)
func eat_fruit(id: String) -> bool:
	if taken.has(id):
		return false
	taken[id] = true
	hearts = mini(MAX_HEARTS, hearts + 1)
	return true


func take_feather(id: String) -> bool:
	if taken.has(id):
		return false
	taken[id] = true
	feathers += 1
	return true


## 다음 문제에 힌트 깃털을 쓴다(있으면 하나 줄이고 true)
func use_feather() -> bool:
	if feathers <= 0:
		return false
	feathers -= 1
	return true


## 등불 기둥 켜기: 여기가 다시 시작할 자리가 된다
func light(id: String, feet: Vector2) -> bool:
	if lit.has(id):
		return false
	lit[id] = true
	checkpoint = feet
	return true


func take_shard(id: String) -> bool:
	if shards.has(id):
		return false
	shards[id] = true
	return true


func shards_got() -> int:
	return shards.size() + bonus_shards


func shards_total() -> int:
	return shards_placed + EncounterRules.SHARDS_PER_FRIEND * enemies.size()


func friends() -> int:
	var n := 0
	for s in enemies.values():
		if EncounterRules.is_friend(s):
			n += 1
	return n


## 다음 문제의 주제(목록을 돌아가며)
func next_topic() -> String:
	if topics.is_empty():
		return ""
	var t := String(topics[topic_turn % topics.size()])
	topic_turn += 1
	return t


func score() -> Dictionary:
	return StageScore.compute(goal_lit, shards_got(), shards_total(), enemies.values())
