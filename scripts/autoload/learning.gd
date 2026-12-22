extends Node
## 학습 세션 진행: 문항 구성 → 채점 → 적응형 갱신 → 보상.

const SESSION_LENGTH := {1: 4, 2: 5, 3: 6}
const PRAISE := ["정답이에요!", "훌륭해요!", "멋져요!", "척척박사네요!", "바로 그거예요!"]
const ENCOURAGE := ["괜찮아요, 실수하며 배워요.", "아깝다! 해설을 같이 볼까요?", "다시 생각해 보면 할 수 있어요.", "좋은 도전이었어요!"]

var rng := RandomNumberGenerator.new()
var session := {}


func _ready() -> void:
	rng.randomize()


func has_session() -> bool:
	return not session.is_empty()


func session_length(band: int) -> int:
	return SESSION_LENGTH.get(band, 5)


## 주제의 적응형 level에 맞춰 문항을 구성한다.
func build_questions(topic_id: String, level: int, count: int) -> Array:
	return _build(topic_id, level, count, {}, false)


## 모험 모드용 한 문제. exclude_ids(같은 판에서 이미 낸 문항)는 반드시 피한다.
## level < 1이면 주제의 지금 적응형 level을 쓴다. 낼 문항이 없으면 {}.
## 수학 생성기 주제는 학습 세션처럼 은행 문항과 생성 문항을 반반 비율로 섞는다.
func ask_one(topic_id: String, exclude_ids: Array = [], level: int = -1) -> Dictionary:
	var lv := level
	if lv < 1:
		lv = int(Game.topic_progress(topic_id).get("level", 1)) if Game.has_profile() else 1
	var ex := {}
	for id in exclude_ids:
		ex[String(id)] = true
	var qs := _build(topic_id, lv, 1, ex, true)
	return {} if qs.is_empty() else qs[0]


func _build(topic_id: String, level: int, count: int, exclude: Dictionary, single_mix: bool) -> Array:
	var t := Content.topic(topic_id)
	var bank: Array = Content.questions_for(topic_id)
	if not exclude.is_empty():
		var kept: Array = []
		for q in bank:
			if not exclude.has(String(q["id"])):
				kept.append(q)
		bank = kept
	var recent := Game.recent_question_ids(topic_id) if Game.has_profile() else []
	var out: Array = []
	var gen := bool(t.get("generator", false)) and MathGenerator.supports(topic_id)
	if gen:
		var bank_quota := 0
		if not bank.is_empty():
			bank_quota = count / 2
			if single_mix and count == 1 and rng.randf() < 0.5:
				bank_quota = 1
		if bank_quota > 0:
			out = QuestionPicker.pick(bank, level, recent, bank_quota, rng)
		var guard := 0
		var seen := {}
		while out.size() < count and guard < 100:
			guard += 1
			var q := MathGenerator.generate(topic_id, level, rng)
			if q.is_empty() or seen.has(q["id"]) or exclude.has(String(q["id"])):
				continue
			seen[q["id"]] = true
			out.append(q)
		out = QuestionPicker.shuffled(out, rng)
	else:
		out = QuestionPicker.pick(bank, level, recent, count, rng)
	var prepared: Array = []
	for q in out:
		prepared.append(prepare_question(q))
	return prepared


## 원본 콘텐츠를 건드리지 않도록 복사하고, 문항 은행의 보기 순서를 섞는다.
## (작성 규칙상 은행 문항은 첫 보기가 정답이므로 섞지 않으면 위치로 정답이 드러난다.)
func prepare_question(src: Dictionary) -> Dictionary:
	var q: Dictionary = src.duplicate(true)
	if String(q.get("type", "")) == "choice" and not bool(q.get("generated", false)):
		var choices: Array = q["choices"]
		var correct_text = choices[int(q["answer"])]
		var mixed := QuestionPicker.shuffled(choices, rng)
		q["choices"] = mixed
		q["answer"] = mixed.find(correct_text)
	if String(q.get("type", "")) == "order":
		var items: Array = q["answer"].duplicate()
		var mixed2 := QuestionPicker.shuffled(items, rng)
		var guard := 0
		while mixed2 == q["answer"] and guard < 5:
			mixed2 = QuestionPicker.shuffled(items, rng)
			guard += 1
		q["shuffled"] = mixed2
	return q


func start_session(facility_id: String, topic_id: String, count: int = -1) -> Dictionary:
	var prog := Game.topic_progress(topic_id)
	var n := count if count > 0 else session_length(Game.band())
	var qs := build_questions(topic_id, int(prog.get("level", 1)), n)
	session = {
		"facility": facility_id, "topic": topic_id, "questions": qs, "index": 0,
		"correct": 0, "results": [], "start_level": int(prog.get("level", 1)), "started_ms": Time.get_ticks_msec(),
	}
	return session


func current_question() -> Dictionary:
	if not has_session():
		return {}
	var i := int(session["index"])
	if i >= session["questions"].size():
		return {}
	return session["questions"][i]


func is_finished() -> bool:
	return has_session() and int(session["index"]) >= session["questions"].size()


## 현재 문항 채점. 결과 dict를 돌려주고 다음 문항으로 넘어간다.
func submit(answer, hints_used: int = 0, ms: int = 0) -> Dictionary:
	var q := current_question()
	if q.is_empty():
		return {}
	var result := _grade_and_record(String(session["topic"]), q, answer, hints_used, ms)
	if bool(result["correct"]):
		session["correct"] = int(session["correct"]) + 1
	session["results"].append(result)
	session["index"] = int(session["index"]) + 1
	EventBus.answer_checked.emit(result)
	return result


## 세션 밖에서 문제 하나를 채점한다(모험 모드). 기록·적응형 갱신·보상은 세션 문제와 똑같다.
## 세션 상태는 건드리지 않는다.
func submit_one(topic_id: String, q: Dictionary, answer, hints_used: int = 0, ms: int = 0) -> Dictionary:
	if q.is_empty():
		return {}
	var result := _grade_and_record(topic_id, q, answer, hints_used, ms)
	EventBus.answer_checked.emit(result)
	return result


## 채점 → 주제 진행·적응형 level → 답 기록·통계 → 경험치·코인. 세션과 모험이 같이 쓴다.
## ms(응답 시간)는 기록만 하고 보상 계산에는 넘기지 않는다.
func _grade_and_record(topic_id: String, q: Dictionary, answer, hints_used: int, ms: int) -> Dictionary:
	var correct := AnswerChecker.check(q, answer)
	var prog := Game.topic_progress(topic_id)
	var diff := int(q.get("difficulty", 1))
	prog["attempts"] = int(prog["attempts"]) + 1
	if correct:
		prog["correct"] = int(prog["correct"]) + 1
		if diff >= 2:
			prog["correct_d2"] = int(prog["correct_d2"]) + 1
		if diff >= 3:
			prog["correct_d3"] = int(prog["correct_d3"]) + 1
	var upd := AdaptiveRules.update({"level": prog["level"], "recent": prog["recent"], "wrong_streak": prog["wrong_streak"]}, correct)
	prog["level"] = upd["state"]["level"]
	prog["recent"] = upd["state"]["recent"]
	prog["wrong_streak"] = upd["state"]["wrong_streak"]
	prog["last_played"] = Time.get_datetime_string_from_system()
	Game.log_answer({"at": prog["last_played"], "topic": topic_id, "q": String(q["id"]), "d": diff,
		"ok": correct, "hints": hints_used, "ms": ms})
	Game.add_stat("answers")
	if correct:
		Game.add_stat("correct")
	if hints_used > 0:
		Game.add_stat("hints", hints_used)
	var exp_gain := RewardRules.answer_exp(diff, hints_used, correct)
	var coin_gain := RewardRules.answer_coins(correct, hints_used)
	Progression.grant_exp(exp_gain)
	Progression.grant_coins(coin_gain)
	return {
		"correct": correct, "question": q, "answer_text": AnswerChecker.answer_text(q),
		"given": answer, "given_text": AnswerChecker.given_text(q, answer),
		"explanation": String(q.get("explanation", "")), "exp": exp_gain, "coins": coin_gain,
		"promoted": upd["promoted"], "demoted": upd["demoted"], "suggest_hint": upd["suggest_hint"],
		"message": PRAISE[rng.randi_range(0, PRAISE.size() - 1)] if correct else ENCOURAGE[rng.randi_range(0, ENCOURAGE.size() - 1)],
		"level": prog["level"],
	}


## 세션 종료 처리(보너스·별·도감·저장). 요약 dict를 돌려준다.
func finish_session() -> Dictionary:
	if not has_session():
		return {}
	var total: int = session["questions"].size()
	var correct := int(session["correct"])
	var topic_id := String(session["topic"])
	var bonus := RewardRules.session_bonus(correct, total)
	var before_stars := int(Game.topic_progress(topic_id).get("stars", 0))
	var codex_before: int = Game.state.learning.codex_count()
	Progression.grant_exp(int(bonus["exp"]))
	Progression.grant_coins(int(bonus["coins"]))
	Game.add_stat("sessions")
	if bonus["perfect"]:
		Game.add_stat("perfect_sessions")
	var stars := Progression.refresh_topic(topic_id)
	var summary := {
		"facility": session["facility"], "topic": topic_id, "total": total, "correct": correct,
		"bonus_exp": bonus["exp"], "bonus_coins": bonus["coins"], "perfect": bonus["perfect"],
		"stars": stars, "new_star": stars > before_stars, "new_codex": Game.state.learning.codex_count() > codex_before,
		"level": int(Game.topic_progress(topic_id)["level"]),
	}
	session = {}
	EventBus.session_finished.emit(summary)
	Game.save_now()
	return summary


func abort_session() -> void:
	if has_session():
		session = {}
		Game.save_now()


## 미니게임·활동 결과 반영(채점은 각 미니게임이 담당, 보상은 여기서 일괄).
func record_minigame(minigame_id: String, score: int, max_score: int) -> Dictionary:
	var ratio := 0.0 if max_score <= 0 else float(score) / float(max_score)
	var reward := RewardRules.minigame_reward(ratio)
	var rec: Dictionary = Game.minigame_record(minigame_id)
	var new_best := score > int(rec["best"])
	rec["best"] = max(int(rec["best"]), score)
	rec["plays"] = int(rec["plays"]) + 1
	Game.state.learning.set_minigame_record(minigame_id, rec)
	Game.add_stat("minigames")
	Progression.grant_exp(int(reward["exp"]))
	Progression.grant_coins(int(reward["coins"]))
	var result := {"id": minigame_id, "score": score, "max": max_score, "exp": reward["exp"], "coins": reward["coins"], "new_best": new_best}
	EventBus.minigame_finished.emit(result)
	Game.save_now()
	return result


func record_creation(activity_id: String) -> Dictionary:
	var reward := RewardRules.creation_reward()
	Game.add_stat("creations")
	Progression.grant_exp(int(reward["exp"]))
	Progression.grant_coins(int(reward["coins"]))
	EventBus.creation_finished.emit(activity_id)
	Game.save_now()
	return reward
