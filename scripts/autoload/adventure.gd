extends Node
## 모험 모드 서비스 (T-A2-03·07, docs/adventure/02 §5).
## 스테이지 한 판(AdventureRun)을 들고, 흐림이에게 문제를 내고(Learning.ask_one), 채점은 학습 세션과 똑같이 한다
## (Learning.submit_one: 답 기록·적응형 level·경험치·코인). 만남 규칙은 EncounterRules, 별은 StageScore가 정한다.
## 문제를 풀 때마다 바로 저장한다(Game.save_now). 판 자체(빛 조각·하트)는 저장하지 않는다.
## A4(T-A4-03·05): 모험 세계 열기(OD-A03 A: 배움터 하나가 1단계), 스테이지 최고 기록(AdventureSlice), 보상(AdventureRewards),
## 모험 도감 카드, 보스 보상(도구·도감). 콘텐츠 스테이지(adventure 팩)만 기록·보상한다. 숨은 시험 방(adv_a2 등)은 A2·A3 그대로.

## 공개 스위치. false이면 배포(release) 빌드에서는 마을 모험 문·모험 지도·모험 도감 탭·모험 업적이 보이지 않는다.
## 디버그 빌드(개발·테스트)에서는 늘 켜진다. A6(2.1.0)에서 켰다(docs/adventure/04 A6). 숨은 시험 방(adv_test 등)은 이와 상관없이 디버그 빌드에만 있다.
const PUBLIC := true
const BOOTS := "tool_cloud_boots"
## A5 도구: 등불 랜턴(w2 보스) — 숨은 발판이 보인다, 덩굴 장갑(w3 보스) — 덩굴 벽을 오른다
const LANTERN := "tool_lantern"
const GLOVES := "tool_vine_gloves"
const OPEN_FLAG := "adv_open"

## 학년 묶음별 모험 주제(A2 시험 스테이지용, 스테이지 데이터가 주제를 주면 그것을 쓴다)
const BAND_TOPICS := {
	1: ["m1_addsub", "m1_shapes"],
	2: ["m2_fraction", "m2_logic"],
	3: ["m3_fracops", "m3_ratio"],
}

var run: AdventureRun
## 보스 싸움 상태(BossRules). 보스 방이 아니면 빈 값.
var boss: Dictionary = {}
var boss_world := ""
var boss_enemy := "mungesem"   # 지금 싸우는 보스 종류(enemies.json id). 이름·모습·이긴 뒤 글에 쓴다.
## 마지막 보스 보상(창에 보여 줄 것). 보스 싸움을 새로 시작하면 비운다.
var last_boss_reward: Dictionary = {}
var _boss_pending: Dictionary = {}
## 특별 문제를 고를 때 모아 보는 후보 수
const BOSS_CANDIDATES := 6
## 흐림이별 지금 내고 있는 문제 {enemy_id: {q, topic, feather, hints_open, removed_choice}}
var _pending := {}
var rng := RandomNumberGenerator.new()
## 모험 지도에서 마지막으로 본 세계(저장하지 않음). 비어 있으면 열린 세계 가운데 마지막 것.
var map_world := ""


var _quiet := false


func _ready() -> void:
	rng.randomize()
	EventBus.profile_loaded.connect(_on_profile_loaded)
	# 단계가 오른 알림 뒤에 "모험 문이 열렸어요" 알림이 오도록 한 박자 늦춘다.
	EventBus.facility_stage_changed.connect(func(_f, _s): check_unlocks.call_deferred())
	EventBus.td_level_up.connect(func(_l): check_unlocks.call_deferred())
	# A5: 보스와 친구가 되면 다음 세계(adv_boss 조건)가 열린다.
	EventBus.adventure_boss_cleared.connect(func(_w): check_unlocks.call_deferred())


## 모험 모드가 보이는지(마을 모험 문·지도·도감 탭·업적). 규칙·저장은 늘 동작한다.
func enabled() -> bool:
	return PUBLIC or OS.is_debug_build()


func _on_profile_loaded() -> void:
	if not Game.has_profile():
		return
	_quiet = true
	var opened := check_unlocks()
	_quiet = false
	# A6(2.1.0): 2.0.0까지의 기록은 이미 배움터를 키워 두었어도 모험 문이 없었다. 불러오면서 처음 열렸으면
	# 타이틀 화면에 토스트가 쌓이지 않게 마을에 들어갈 때 안내 한 줄로 알린다. 읽기 전용 기록은 저장되지 않으니 알리지 않는다.
	if not opened.is_empty() and not Game.read_only:
		Game.pending_notices.append("adventure_open")


# ------------------------------------------------------------ 세계·스테이지 열기 (A4)

## 조건을 채운 모험 세계를 연다. 새로 연 세계 id 목록. 모험 모드가 안 보이면 열지 않는다.
func check_unlocks() -> Array:
	var opened: Array = []
	if not Game.has_profile() or not enabled():
		return opened
	var ctx := Game.state.quest_context()
	var had_open := any_world_open()
	for w in Content.adv_worlds():
		var wid := String(w["id"])
		if Game.state.adventure.is_world_open(wid):
			continue
		if ConditionEval.evaluate(w.get("unlock", {}), ctx, {}):
			Game.state.adventure.open_world(wid)
			Game.state.quests.set_flag(OPEN_FLAG)
			opened.append(wid)
			Game.mark_dirty()
			EventBus.adventure_world_opened.emit(wid)
			if not _quiet:
				if had_open:   # A5: 보스와 친구가 되어 다음 세계가 열림. 모험 지도는 새 세계를 먼저 보여 준다.
					map_world = wid
					EventBus.toast.emit("새 모험 세계 %s 열렸어요! 모험 지도 위쪽 세계 버튼으로 가 보세요." % Josa.i(String(w.get("title", wid))), "level")
				else:
					EventBus.toast.emit("모험 문이 열렸어요! 마을 가장자리 문으로 %s에 가 보세요." % String(w.get("title", wid)), "level")
				had_open = true
	return opened


func is_world_open(world_id: String) -> bool:
	return Game.has_profile() and Game.state.adventure.is_world_open(world_id)


## 열린 세계가 하나라도 있으면 모험 문이 열린다.
func any_world_open() -> bool:
	if not Game.has_profile():
		return false
	for w in Content.adv_worlds():
		if Game.state.adventure.is_world_open(String(w["id"])):
			return true
	return false


## 세계가 닫힌 까닭(모험 지도 세계 버튼). 열려 있으면 "". 앞 세계 보스 조건(adv_boss)이면 그 보스 이름을 말한다.
func world_lock_reason(world_id: String) -> String:
	if is_world_open(world_id):
		return ""
	var w := Content.adv_world(world_id)
	var u: Dictionary = w.get("unlock", {})
	if String(u.get("type", "")) == "adv_boss":
		var prev := Content.adv_world(String(u.get("world", "")))
		var bs := Content.adv_stage(String(prev.get("boss_stage", "")))
		var bname := String(boss_info(String(bs.get("boss_enemy", ""))).get("name", "보스"))
		return "%s의 %s 친구가 되면 열려요." % [String(prev.get("title", "앞 세계")), Josa.wa(bname)]
	return door_lock_reason()


## 열린 세계 가운데 order가 가장 큰 것(지도를 처음 열 때 보여 줄 세계). 없으면 첫 세계.
func latest_open_world() -> String:
	var out := ""
	for w in Content.adv_worlds():
		if is_world_open(String(w["id"])):
			out = String(w["id"])
	if out == "" and not Content.adv_worlds().is_empty():
		out = String(Content.adv_worlds()[0]["id"])
	return out


## 지금 가진 모험 도구 이름 목록(지도 안내용)
func tool_names() -> Array:
	var out := []
	for id in [BOOTS, LANTERN, GLOVES]:
		if Game.has_profile() and Character.has_tool(id):
			out.append(String(Content.item(id).get("name", id)))
	return out


## 마을 모험 문을 눌렀을 때 닫힌 까닭. 열려 있으면 "".
func door_lock_reason() -> String:
	if any_world_open():
		return ""
	return "배움터 한 곳을 1단계로 키우면 모험 문이 열려요. 배움터에서 문제를 풀어 보세요!"


## 스테이지가 열렸는지: 세계가 열렸고, 첫 스테이지이거나 바로 앞 스테이지를 깼으면.
func stage_open(stage_id: String) -> bool:
	var st := Content.adv_stage(stage_id)
	if st.is_empty() or not is_world_open(String(st.get("world", ""))):
		return false
	# 한 번 깬 스테이지는 앞 스테이지와 상관없이 늘 열려 있다(A5에서 보스 방 앞에 스테이지가 늘어도 그대로)
	if Game.state.adventure.is_cleared(stage_id):
		return true
	var prev := ""
	for s in Content.adv_stages_for(String(st["world"])):
		if String(s["id"]) == stage_id:
			break
		prev = String(s["id"])
	return prev == "" or Game.state.adventure.is_cleared(prev)


func stage_lock_reason(stage_id: String) -> String:
	if stage_open(stage_id):
		return ""
	var st := Content.adv_stage(stage_id)
	if not is_world_open(String(st.get("world", ""))):
		return door_lock_reason()
	for s in Content.adv_stages_for(String(st["world"])):
		if String(s["id"]) != stage_id and not Game.state.adventure.is_cleared(String(s["id"])):
			return "%s의 큰 등불을 먼저 켜 보세요." % String(s.get("title", s["id"]))
	return "아직 닫혀 있어요."


## StageRegion·BossRegion에 넘길 스테이지 데이터(콘텐츠 사본 + 놀이 켜기)
func region_data(stage_id: String) -> Dictionary:
	var d := Content.adv_stage(stage_id).duplicate(true)
	d["play"] = true
	d["content"] = true
	return d


func is_content_stage(stage_id: String) -> bool:
	return not Content.adv_stage(stage_id).is_empty()


## 도움 모드: 설정(켜짐·꺼짐)이 있으면 그대로, 없으면 1~2학년(학년군 1)만 켜짐(docs/adventure/01 §10).
func assist_on() -> bool:
	if not Game.has_profile():
		return false
	var v = Game.state.adventure.assist_setting()
	return bool(v) if typeof(v) == TYPE_BOOL else Game.band() == 1


func set_assist(on: bool) -> void:
	if not Game.has_profile():
		return
	Game.state.adventure.set_assist(on)
	Game.mark_dirty()
	EventBus.settings_changed.emit()


func has_boots() -> bool:
	return Character.has_tool(BOOTS)


func has_lantern() -> bool:
	return Game.has_profile() and Character.has_tool(LANTERN)


func has_gloves() -> bool:
	return Game.has_profile() and Character.has_tool(GLOVES)


## 흐림이 종류의 무늬(A5: number 숫자·dots 깜빡 점·leaf 나뭇잎). 모르면 "".
func enemy_look(enemy_kind: String) -> String:
	return String(Content.adv_enemy(enemy_kind).get("look", ""))


## 보스 흐림이 정보(이름·무늬). 보스 방의 boss_enemy로 찾는다. 없으면 {}.
func boss_info(enemy_kind: String) -> Dictionary:
	return Content.adv_enemy(enemy_kind)


## 스테이지 기록(읽기 전용 사본)
func stage_record(stage_id: String) -> Dictionary:
	return Game.state.adventure.stage(stage_id).duplicate(true) if Game.has_profile() else {}


func stars_of(stage_id: String) -> Array:
	return Game.state.adventure.stars_of(stage_id) if Game.has_profile() else [false, false, false]


func boss_done(world_id: String) -> bool:
	return Game.has_profile() and Game.state.adventure.boss_done(world_id)


func codex_taken(stage_id: String) -> bool:
	return Game.has_profile() and bool(Game.state.adventure.stage(stage_id).get("codex", false))


## 스테이지의 모험 도감 카드(C)를 줍는다. 처음이면 도감에 넣고 true.
func take_codex(stage_id: String) -> bool:
	if not Game.has_profile():
		return false
	var cx := String(Content.adv_stage(stage_id).get("codex", ""))
	if cx == "" or not Game.state.adventure.take_codex(stage_id):
		return false
	Game.unlock_codex(cx)   # "새 도감 카드" 알림은 main이 codex_unlocked로 띄운다(여기서 또 띄우면 두 번 뜬다)
	Game.mark_dirty()
	return true


func has_run() -> bool:
	return run != null


## 판을 시작한다. stage: {id, band(선택), topics(선택), spawn, enemies: [{id, role}], shards_placed}
## topics는 주제 id 목록, 또는 콘텐츠 스테이지처럼 학년군별 목록 {"1": [...], "2": [...], "3": [...]}(A4).
func start_stage(stage: Dictionary, assist: bool = false) -> AdventureRun:
	var band := int(stage.get("band", Game.band() if Game.has_profile() else 1))
	var topics := topics_for(stage.get("topics", []), band)
	if topics.is_empty():
		topics = BAND_TOPICS.get(band, BAND_TOPICS[1])
	topics = Content.filter_for_grade(topics, Game.grade() if Game.has_profile() else 0)
	run = AdventureRun.new(String(stage.get("id", "")), band, topics, stage.get("spawn", Vector2.ZERO), assist)
	run.shards_placed = int(stage.get("shards_placed", 0))
	var rk = stage.get("review_keys", [])
	run.review_keys = rk.duplicate() if typeof(rk) == TYPE_ARRAY else []
	for e in stage.get("enemies", []):
		run.add_enemy(String(e["id"]), String(e.get("role", EncounterRules.NORMAL)))
	_pending.clear()
	return run


## 스테이지 주제 값에서 이 학년군의 주제 목록을 꺼낸다(목록이면 그대로, 학년군별이면 그 학년군 것).
static func topics_for(value, band: int) -> Array:
	if typeof(value) == TYPE_ARRAY:
		return value
	if typeof(value) == TYPE_DICTIONARY:
		var v = value.get(str(clampi(band, 1, 3)), [])
		return v if typeof(v) == TYPE_ARRAY else []
	return []


## 이미 있는 판으로 바꾼다(W4 섬: 구역마다 판을 들고 있다가 그 구역에 다시 들어오면 이어 간다).
func use_run(r: AdventureRun) -> void:
	run = r
	_pending.clear()


func end_stage() -> void:
	run = null
	_pending.clear()
	boss = {}
	boss_world = ""
	_boss_pending = {}


## 흐림이에게 낼 문제. 돌려주는 값 {q, topic, hints_open, removed_choice, feather, easier} 또는 {}(이미 친구 등).
## 같은 판에서 낸 문제는 다시 내지 않는다. 낼 문제가 모자라면 다른 주제에서, 그래도 없으면 다시 낸다(드묾).
func next_question(enemy_id: String) -> Dictionary:
	if run == null or not run.enemies.has(enemy_id):
		return {}
	var st: Dictionary = run.enemies[enemy_id]
	if not EncounterRules.triggers(st):
		return {}
	if _pending.has(enemy_id):
		return _pending[enemy_id]
	var plan := EncounterRules.plan(st)
	var topic := String(st.get("topic", ""))
	if topic == "":
		topic = run.next_topic()
		st["topic"] = topic
	var base_level := int(Game.topic_progress(topic).get("level", 1)) if Game.has_profile() else 1
	var level := maxi(1, base_level - int(plan["level_drop"]))
	var q := {}
	# Q5 복습 숲: 복습 항목이 남았으면 그것부터(같은 상자 규칙으로 기록된다)
	if not st.has("review_tried"):
		var rq := _next_review_question()
		if not rq.is_empty():
			q = rq["q"]
			topic = String(rq["topic"])
			st["topic"] = topic
			st["review_tried"] = true
	if q.is_empty():
		q = Learning.ask_one(topic, run.used_qids, level)
	if q.is_empty():
		for t in run.topics:
			if String(t) != topic:
				q = Learning.ask_one(String(t), run.used_qids, -1)
				if not q.is_empty():
					topic = String(t)
					break
	if q.is_empty():
		# 모두 냈으면 다시 낸다. Q2: 그래도 방금 낸 문항은 빼서 다시 도전이 같은 문제가 되지 않게 한다.
		q = Learning.ask_one(topic, [run.used_qids.back()] if not run.used_qids.is_empty() else [], level)
		if q.is_empty():
			q = Learning.ask_one(topic, [], level)
	if q.is_empty():
		return {}
	run.used_qids.append(String(q["id"]))
	var hints_open := int(plan["hints_open"])
	var removed := -1
	var feather := false
	if run.use_feather():
		feather = true
		if String(q.get("type", "")) == "choice" and q.get("choices", []).size() > 2:
			removed = _pick_wrong_choice(q)
		else:
			hints_open += 1
	var out := {"q": q, "topic": topic, "hints_open": hints_open, "removed_choice": removed,
		"feather": feather, "easier": int(plan["level_drop"]) > 0, "level": level}
	_pending[enemy_id] = out
	return out


func _pick_wrong_choice(q: Dictionary) -> int:
	var wrong: Array = []
	for i in q["choices"].size():
		if i != int(q["answer"]):
			wrong.append(i)
	return int(wrong[rng.randi_range(0, wrong.size() - 1)])


## Q5: 복습 숲 판의 다음 복습 문항 {q, topic}. 낼 수 없는 항목은 건너뛴다. 없으면 {}.
func _next_review_question() -> Dictionary:
	if run == null or not Game.has_profile():
		return {}
	var items: Dictionary = Game.state.review.items()
	var used := {}
	for id in run.used_qids:
		used[String(id)] = true
	while not run.review_keys.is_empty():
		var key := String(run.review_keys.pop_front())
		if not items.has(key):
			continue
		var q := Learning.review_question(key, items[key], used)
		if not q.is_empty():
			return {"q": q, "topic": String(items[key].get("t", ""))}
	return {}


## 흐림이 문제의 답. 돌려주는 값: Learning 채점 결과 + {outcome, choices, shards, reveal, enemy}
## 힌트 깃털을 쓴 문제는 힌트를 써도 보상이 줄지 않는다(힌트 수 0으로 채점).
## ms(응답 시간)는 답 기록에만 남고 보상·별·만남 규칙에는 쓰지 않는다(CP-12).
func answer(enemy_id: String, given, hints_shown: int = 0, ms: int = 0) -> Dictionary:
	if run == null or not _pending.has(enemy_id):
		return {}
	var p: Dictionary = _pending[enemy_id]
	_pending.erase(enemy_id)
	var hints_for_reward := 0 if bool(p["feather"]) else hints_shown
	# Q2: 깃털·연 힌트·친구가 지운 보기는 "도움"(복습 상자·적응형 오르기에서 힌트 없이로 치지 않음, ADR-025 §2)
	var helped := bool(p["feather"]) or hints_shown > 0 or int(p.get("hints_open", 0)) > 0
	var res: Dictionary = Learning.submit_one(String(p["topic"]), p["q"], given, hints_for_reward, ms, 1 if helped else 0)
	var enc := EncounterRules.on_answer(run.enemies[enemy_id], bool(res["correct"]))
	var st: Dictionary = enc["state"]
	st["topic"] = String(run.enemies[enemy_id].get("topic", p["topic"]))
	run.enemies[enemy_id] = st
	run.bonus_shards += int(enc["shards"])
	res["outcome"] = enc["outcome"]
	res["choices"] = enc["choices"]
	res["shards"] = enc["shards"]
	res["reveal"] = enc["reveal"]
	res["enemy"] = enemy_id
	if EncounterRules.is_friend(st):
		if Game.has_profile() and is_content_stage(run.stage_id):
			Game.add_stat("adv_friends")
		if Game.has_profile() and run.stage_id == ReviewForest.RUN_ID:
			Game.add_stat("forest_friends")   # Q5 오늘의 미션 "복습 숲 반짝이 3마리"
		EventBus.adventure_enemy_cleared.emit(run.stage_id, enemy_id)
	if Game.has_profile():
		Game.save_now()
	return res


## 지나가기(보통 흐림이만). 문지기면 false.
func pass_enemy(enemy_id: String) -> bool:
	if run == null or not run.enemies.has(enemy_id):
		return false
	var r := EncounterRules.on_pass(run.enemies[enemy_id])
	if not r["ok"]:
		return false
	run.enemies[enemy_id] = r["state"]
	_pending.erase(enemy_id)
	return true


## 큰 등불을 켜서 판을 끝낸다. 별 결과를 돌려준다.
func finish_stage() -> Dictionary:
	if run == null:
		return {}
	run.goal_lit = true
	var sc := run.score()
	# A4: 콘텐츠 스테이지는 최고 기록을 합치고(별은 한 번 받으면 남음) 보상을 준다(처음만 코인, OD-A10 A).
	if Game.has_profile() and is_content_stage(run.stage_id):
		var first := Game.state.adventure.record_clear(run.stage_id, sc)
		var rw := AdventureRewards.stage(first)
		Progression.grant_exp(int(rw["exp"]))
		Progression.grant_coins(int(rw["coins"]))
		Game.mark_dirty()
		sc["first"] = first
		sc["reward"] = rw
		sc["best_stars"] = Game.state.adventure.star_count(run.stage_id)
	EventBus.adventure_stage_cleared.emit(run.stage_id, int(sc["stars"]))
	if Game.has_profile():
		Game.save_now()
	return sc


# ------------------------------------------------------------ 보스 (A3, T-A3-01·02·04)

## 보스 싸움을 시작한다. stage: {id, world(선택), band(선택), topics(선택), spawn}
func start_boss(stage: Dictionary, assist: bool = false) -> Dictionary:
	start_stage(stage, assist)
	boss = BossRules.new_state(run.band, assist)
	boss_world = String(stage.get("world", stage.get("id", "")))
	boss_enemy = String(stage.get("boss_enemy", "mungesem"))
	last_boss_reward = {}
	_boss_pending = {}
	return boss


## 지금 보스 이름(없으면 뭉게셈). 화면 글은 이 이름에 조사를 붙여 쓴다.
func boss_name() -> String:
	return String(boss_info(boss_enemy).get("name", "뭉게셈"))


## 이긴 뒤 한 줄(보스 데이터 boss.win_line)
func boss_win_line() -> String:
	var b: Dictionary = boss_info(boss_enemy).get("boss", {})
	return String(b.get("win_line", "뒤죽박죽이던 숫자들이 차례로 줄을 섰어요."))


func has_boss() -> bool:
	return run != null and not boss.is_empty()


## 피하기 구간이 끝남 → 보스가 내려앉고 특별 문제 차례
func boss_dodge_done() -> void:
	if has_boss():
		boss = BossRules.on_dodge_done(boss)


## 피하기 구간에서 하트가 다 떨어짐 → 피하기만 다시(걷힌 칸 유지)
func boss_hearts_out() -> void:
	if has_boss():
		boss = BossRules.on_hearts_out(boss)


## 특별 문제 하나. 돌려주는 값 {q, topic, hints_open, final, easier, level} 또는 {}(문제 차례가 아님).
## 이번 판 주제들에서 후보를 여럿 모아(이번 판에 낸 문제는 빼고, 난이도 2~3) BossRules.pick으로 고른다.
func boss_question() -> Dictionary:
	if not has_boss() or String(boss["phase"]) != BossRules.QUESTION:
		return {}
	if not _boss_pending.is_empty():
		return _boss_pending
	var first := run.next_topic()
	var order: Array = [first]
	for t in run.topics:
		if String(t) != first:
			order.append(String(t))
	var base_level := int(Game.topic_progress(first).get("level", 1)) if Game.has_profile() else 1
	var plan := BossRules.plan(boss, base_level)
	var level := int(plan["level"])
	var cands: Array = []
	var topic_of := {}
	var seen: Array = run.used_qids.duplicate()
	for i in BOSS_CANDIDATES:
		var t := String(order[i % order.size()])
		var q := Learning.ask_one(t, seen, level)
		if q.is_empty():
			continue
		seen.append(String(q["id"]))
		topic_of[String(q["id"])] = t
		cands.append(q)
	var q := BossRules.pick(cands, bool(plan["final"]), String(boss.get("last_type", "")))
	var topic := String(topic_of.get(String(q.get("id", "")), first))
	if q.is_empty():
		q = Learning.ask_one(first, [], level)   # 이번 판에 다 냈으면(드묾) 다시 낸다
		topic = first
	if q.is_empty():
		return {}
	run.used_qids.append(String(q["id"]))
	_boss_pending = {"q": q, "topic": topic, "hints_open": int(plan["hints_open"]), "final": bool(plan["final"]),
		"easier": bool(plan["easier"]), "level": level}
	return _boss_pending


## 특별 문제의 답. 채점·기록·보상은 흐림이 문제와 같다(Learning.submit_one). ms는 답 기록에만(CP-12).
## 돌려주는 값: Learning 채점 결과 + {outcome: cleared|retry|helped|won, reveal, cleared, total, final}
func boss_answer(given, hints_shown: int = 0, ms: int = 0) -> Dictionary:
	if not has_boss() or _boss_pending.is_empty():
		return {}
	var p: Dictionary = _boss_pending
	_boss_pending = {}
	var res: Dictionary = Learning.submit_one(String(p["topic"]), p["q"], given, hints_shown, ms)
	var r := BossRules.on_answer(boss, bool(res["correct"]), String(p["q"].get("type", "")))
	boss = r["state"]
	res["outcome"] = r["outcome"]
	res["reveal"] = r["reveal"]
	res["cleared"] = int(boss["cleared"])
	res["total"] = int(boss["total"])
	res["final"] = bool(p["final"])
	if BossRules.is_won(boss):
		last_boss_reward = _boss_reward()
		res["reward"] = last_boss_reward
		EventBus.adventure_boss_cleared.emit(boss_world)
	if Game.has_profile():
		Game.save_now()
	return res


## 보스와 친구가 됨: 처음이면 경험치·코인·보스 도감 카드·세계 보상 도구(구름 장화), 다시면 경험치만.
## 숨은 시험 방(콘텐츠가 아닌 방)은 보상 없음 {}.
func _boss_reward() -> Dictionary:
	if not Game.has_profile() or run == null or not is_content_stage(run.stage_id):
		return {}
	var w := Content.adv_world(boss_world)
	var first := Game.state.adventure.mark_boss(boss_world)
	Game.state.adventure.record_clear(run.stage_id, {"goal": true, "shards": true, "friends": true})
	var rw := AdventureRewards.boss(first)
	Progression.grant_exp(int(rw["exp"]))
	Progression.grant_coins(int(rw["coins"]))
	var out := {"exp": int(rw["exp"]), "coins": int(rw["coins"]), "first": first, "tool": "", "codex": ""}
	if first:
		var cx := String(w.get("boss_codex", ""))
		if cx != "" and Game.unlock_codex(cx):
			out["codex"] = cx
		var tool := String(w.get("reward_tool", ""))
		if tool != "" and not Game.has_item(tool):
			Game.add_item(tool)
			out["tool"] = tool
		Game.add_stat("adv_bosses")
	Game.mark_dirty()
	return out
