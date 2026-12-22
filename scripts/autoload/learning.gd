extends Node
## 학습 세션 진행: 문항 구성 → 채점 → 적응형 갱신 → 보상.

const SESSION_LENGTH := {1: 4, 2: 5, 3: 6}
const PRAISE := ["정답이에요!", "훌륭해요!", "멋져요!", "척척박사네요!", "바로 그거예요!"]
const ENCOURAGE := ["괜찮아요, 실수하며 배워요.", "아깝다! 해설을 같이 볼까요?", "다시 생각해 보면 할 수 있어요.", "좋은 도전이었어요!"]

const REVIEW_PER_SESSION := 2   # Q2: 판 앞에 넣는 복습 문항 수(ADR-025 §3)

var rng := RandomNumberGenerator.new()
## Q5: 이어서 맞힌 수(실행 동안만, 세이브에 남기지 않음). 3부터 연속 정답 소리가 한 칸씩 올라간다.
var streak := 0
var session := {}
## 시험용: 오늘 날짜를 바꾼다(""이면 PC 날짜)
var today_override := ""


func _ready() -> void:
	rng.randomize()


func today() -> String:
	return today_override if today_override != "" else Time.get_date_string_from_system()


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
		var idx: Array = []
		for i in choices.size():
			idx.append(i)
		var order := QuestionPicker.shuffled(idx, rng)   # Q2: 새 위치 → 원래 번호(같은 글 보기가 있어도 틀어지지 않음)
		var mixed: Array = []
		for i in order:
			mixed.append(choices[int(i)])
		q["choices"] = mixed
		q["answer"] = order.find(int(q["answer"]))
		q["perm"] = order
		# Q4: 보기 그림도 보기와 같이 섞는다(길이가 다르면 그림을 쓰지 않음)
		var art = q.get("choice_art")
		if typeof(art) == TYPE_ARRAY:
			if art.size() == choices.size():
				var mixed_art: Array = []
				for i in order:
					mixed_art.append(art[int(i)])
				q["choice_art"] = mixed_art
			else:
				q.erase("choice_art")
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
	# Q2: 같은 시설·학년군에서 복습 날이 된 항목을 판 앞에 최대 2개(ADR-025 §3)
	prune_review()
	var reviews := review_questions(facility_id, mini(REVIEW_PER_SESSION, maxi(0, n - 1)))
	var ex := {}
	for rq in reviews:
		ex[String(rq.get("id", ""))] = true
	var qs := reviews + _build(topic_id, int(prog.get("level", 1)), n - reviews.size(), ex, false)
	session = {
		"facility": facility_id, "topic": topic_id, "questions": qs, "index": 0, "base_count": qs.size(),
		"correct": 0, "results": [], "start_level": int(prog.get("level", 1)), "started_ms": Time.get_ticks_msec(),
		"extra_added": false, "review_ok": 0,
	}
	return session


## Q2: 오늘 복습 날이 된 항목 수(지금 학년군 주제만)
func due_today_count() -> int:
	if not Game.has_profile():
		return 0
	var topics: Array = []
	for f in Content.facilities():
		for t in Content.topics_for(String(f["id"]), Game.band()):
			topics.append(String(t["id"]))
	return ReviewRules.due_keys(Game.state.review.items(), today(), topics).size()


## Q5: 오늘 복습 숲 계획(ReviewForest.plan). 지금 학년군 모든 주제의 복습 항목, 채우기는 푼 적 있는 주제.
func review_forest_plan() -> Dictionary:
	var topics: Array = []
	for f in Content.facilities():
		for t in Content.topics_for(String(f["id"]), Game.band() if Game.has_profile() else 1):
			topics.append(String(t["id"]))
	var due: Array = []
	var played: Array = []
	if Game.has_profile():
		prune_review()
		due = ReviewRules.due_keys(Game.state.review.items(), today(), topics, ReviewForest.MAX)
		for t in topics:
			if int(Game.topic_progress_or_empty(t).get("attempts", 0)) > 0:
				played.append(t)
		played = Content.filter_for_grade(played, Game.grade())
	return ReviewForest.plan(today(), due, played)


## Q2: 시설의 지금 학년군 주제 중 복습 날이 된 문항(준비된 문항, q["review"] = true). 없으면 빈 배열.
func review_questions(facility_id: String, limit: int) -> Array:
	if limit <= 0 or not Game.has_profile():
		return []
	var topics: Array = []
	for t in Content.topics_for(facility_id, Game.band()):
		topics.append(String(t["id"]))
	if topics.is_empty():
		return []
	var items: Dictionary = Game.state.review.items()
	var out: Array = []
	var used := {}   # 이 판에 이미 넣은 문항(원래 id와 다른 문항 id 모두). 한 판에 같은 문항이 두 번 나오지 않게.
	for k in items.keys():
		if ReviewRules.due_keys({k: items[k]}, today(), topics).size() > 0 and not String(k).begins_with("gen:"):
			used[String(k)] = true
	for k in ReviewRules.due_keys(items, today(), topics, -1):
		if out.size() >= limit:
			break
		var q := review_question(String(k), items[k], used)
		if q.is_empty():
			# 낼 수 없게 된 항목(콘텐츠에서 사라진 문항)은 뺀다. 마을 띠 수가 영영 남지 않게.
			if not Game.read_only and _undeliverable(String(k), items[k]):
				Game.state.review.drop(String(k))
			continue
		used[String(q.get("id", ""))] = true
		q["review"] = true
		out.append(q)
	return out


func _undeliverable(key: String, e: Dictionary) -> bool:
	var topic := String(e.get("t", ""))
	if Content.topic(topic).is_empty():
		return true
	if key.begins_with("gen:"):
		return not MathGenerator.supports(topic)
	for q in Content.questions_for(topic):
		if String(q["id"]) == key:
			return false
	return true


## Q2: 학년군과 상관없이 콘텐츠에 없는 주제의 항목을 뺀다(판을 시작할 때 한 번)
func prune_review() -> void:
	if not Game.has_profile() or Game.read_only or not Game.state.doc.has("review"):
		return
	var items: Dictionary = Game.state.review.items()
	for k in items.keys():
		if Content.topic(String(items[k]["t"])).is_empty():
			Game.state.review.drop(String(k))


## 복습 항목 하나를 문항으로. 생성 문항은 같은 꼴·다른 숫자로 새로 만든다.
## 은행 문항은 상자 0이면 원래 문항, 상자 1~2면 같은 주제·난이도의 다른 문항을 먼저 쓴다(없으면 원래 문항).
func review_question(key: String, e: Dictionary, used: Dictionary = {}) -> Dictionary:
	var topic := String(e.get("t", ""))
	var d := int(e.get("d", 1))
	if key.begins_with("gen:"):
		if not MathGenerator.supports(topic):
			return {}
		var want := String(e.get("form", ""))
		var fallback := {}
		for i in 40:
			var g := MathGenerator.generate(topic, d, rng)
			if g.is_empty():
				continue
			if fallback.is_empty():
				fallback = g
			if want == "" or ReviewRules.form_of(g) == want:
				return prepare_question(g)
		return {} if fallback.is_empty() else prepare_question(fallback)
	var bank: Array = Content.questions_for(topic)
	var orig := {}
	for q in bank:
		if String(q["id"]) == key:
			orig = q
			break
	if orig.is_empty():
		return {}
	if int(e.get("box", 0)) >= 1:
		var alts: Array = []
		for q in bank:
			if String(q["id"]) != key and int(q.get("difficulty", 1)) == d and not used.has(String(q["id"])):
				alts.append(q)
		if not alts.is_empty():
			var alt: Dictionary = alts[rng.randi_range(0, alts.size() - 1)].duplicate(true)
			alt["review_key"] = key   # 맞히면 원래 항목의 상자를 올린다
			return prepare_question(alt)
	return prepare_question(orig)


## 결과 전에 "한 번 더" 문제가 붙을 것인가(피드백 단추 글에 쓴다)
func extra_pending() -> bool:
	return not _extra_candidate().is_empty()


## 한 번 더 문제를 미리 만들어 둔다(단추 글과 실제 동작이 같게). 낼 게 없으면 {}.
func _extra_candidate() -> Dictionary:
	if not has_session() or bool(session.get("extra_added", false)):
		return {}
	if session.has("extra_q"):
		return session["extra_q"]
	var wrong := false
	for r in session["results"]:
		if not bool(r.get("correct", false)) and not bool(r.get("question", {}).get("extra", false)):
			wrong = true
			break
	if not wrong:
		return {}
	var used := {}
	for q in session["questions"]:
		used[String(q.get("id", ""))] = true
	var topic := String(session["topic"])
	var lv := int(Game.topic_progress(topic).get("level", 1))
	var qs := _build(topic, lv, 1, used, true)
	var cand: Dictionary = {} if qs.is_empty() else qs[0]
	if not cand.is_empty():
		cand["extra"] = true
	session["extra_q"] = cand
	return cand


## Q2: 판에서 틀린 문제가 있으면 결과 전에 같은 주제의 다른 문제 하나를 더 낸다("한 번 더", 판에 한 번).
## 이 문제는 EXP만 주고 판 성적·별·주제 진행은 바꾸지 않는다. 더했으면 true.
func add_extra_if_needed() -> bool:
	var q := _extra_candidate()
	if not has_session():
		return false
	session["extra_added"] = true
	if q.is_empty():
		return false
	session["questions"].append(q)
	return true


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
func submit(answer, hints_used: int = 0, ms: int = 0, assisted: int = -1) -> Dictionary:
	var q := current_question()
	if q.is_empty():
		return {}
	var helped := hints_used > 0 if assisted < 0 else assisted > 0
	var result: Dictionary
	if bool(q.get("extra", false)):
		result = _grade_extra(q, answer, hints_used, ms, helped)
	else:
		# Q2: 복습 문항은 그 문항의 주제로 기록한다(다른 주제일 수 있음)
		result = _grade_and_record(String(q.get("topic", session["topic"])), q, answer, hints_used, ms, helped)
		if bool(result["correct"]):
			session["correct"] = int(session["correct"]) + 1
			if bool(q.get("review", false)):
				session["review_ok"] = int(session.get("review_ok", 0)) + 1
	# Q7(재검토): 틀리면 바로 다음에 비슷한 문제(생성 문항은 같은 꼴, 은행은 같은 주제 다른 문항)를 한 번 낸다.
	# "한 번 더"는 판에 한 번, 성적·별에는 안 든다(_grade_extra).
	if not bool(result.get("correct", false)) and not bool(q.get("extra", false)) and not bool(session.get("extra_added", false)):
		var nx := _retry_for(q)
		if not nx.is_empty():
			session["extra_added"] = true
			session.erase("extra_q")
			(session["questions"] as Array).insert(int(session["index"]) + 1, nx)
			result["retry_next"] = true
			result["retry_kind"] = String(nx.get("retry_kind", "similar"))
	session["results"].append(result)
	session["index"] = int(session["index"]) + 1
	EventBus.answer_checked.emit(result)
	return result


## 틀린 문제 바로 뒤에 낼 비슷한 문제. 생성 문항은 같은 꼴(숫자만 다름), 은행 문항은 같은 주제의 안 낸 문제.
func _retry_for(q: Dictionary) -> Dictionary:
	var topic := String(q.get("topic", session.get("topic", "")))
	var out := {}
	var used := {}
	for x in session["questions"]:
		used[String(x.get("id", ""))] = true
	var kind := "similar"
	if MathGenerator.supports(topic) and String(q.get("id", "")).begins_with("gen:"):
		# 같은 꼴 + 같은 기능(받아올림 여부 등) + 다른 답(앞 정답을 베껴 맞히지 않게)
		var want := ReviewRules.form_of(q)
		for i in 80:
			var g := MathGenerator.generate(topic, int(q.get("difficulty", 1)), rng)
			if g.is_empty() or ReviewRules.form_of(g) != want or String(g.get("prompt", "")) == String(q.get("prompt", "")) or used.has(String(g.get("id", ""))):
				continue
			if not MathGenerator.same_skill(q, g) or MathGenerator.answer_text(g) == MathGenerator.answer_text(q):
				continue
			out = prepare_question(g)
			break
	elif not String(q.get("id", "")).begins_with("gen:"):
		# 은행 문항: 같은 지식을 묻는(글이 많이 겹치는) 문항을 먼저
		var sim := QuestionPicker.most_similar(q, Content.questions_for(topic), used)
		if not sim.is_empty():
			out = prepare_question(sim)
	if out.is_empty():
		kind = "topic"
		var lv := int(Game.topic_progress(topic).get("level", 1)) if Game.has_profile() else 1
		var qs := _build(topic, lv, 1, used, true)
		out = {} if qs.is_empty() else qs[0]
	if not out.is_empty():
		out["extra"] = true
		out["retry_kind"] = kind
	return out


## 세션 밖에서 문제 하나를 채점한다(모험 모드). 기록·적응형 갱신·보상은 세션 문제와 똑같다.
## 세션 상태는 건드리지 않는다.
func submit_one(topic_id: String, q: Dictionary, answer, hints_used: int = 0, ms: int = 0, assisted: int = -1) -> Dictionary:
	if q.is_empty():
		return {}
	var helped := hints_used > 0 if assisted < 0 else assisted > 0
	var result := _grade_and_record(topic_id, q, answer, hints_used, ms, helped)
	EventBus.answer_checked.emit(result)
	return result


## 채점 → 주제 진행·적응형 level → 답 기록·통계 → 경험치·코인. 세션과 모험이 같이 쓴다.
## ms(응답 시간)는 기록만 하고 보상 계산에는 넘기지 않는다.
func _grade_and_record(topic_id: String, q: Dictionary, answer, hints_used: int, ms: int, assisted: bool = false) -> Dictionary:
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
	var upd := AdaptiveRules.update({"level": prog["level"], "recent": prog["recent"], "recent_nh": prog.get("recent_nh", []),
		"wrong_streak": prog["wrong_streak"]}, correct, assisted)
	prog["level"] = upd["state"]["level"]
	prog["recent"] = upd["state"]["recent"]
	prog["recent_nh"] = upd["state"]["recent_nh"]
	prog["wrong_streak"] = upd["state"]["wrong_streak"]
	prog["last_played"] = Time.get_datetime_string_from_system()
	var entry := {"at": prog["last_played"], "topic": topic_id, "q": String(q["id"]), "d": diff,
		"ok": correct, "hints": hints_used, "ms": ms}
	var pk := original_pick(q, answer)
	if pk >= 0:
		entry["pick"] = pk
	Game.log_answer(entry)
	var rv := _review(q, correct, assisted)
	Game.add_stat("answers")
	if correct:
		Game.add_stat("correct")
	if hints_used > 0:
		Game.add_stat("hints", hints_used)
	var exp_gain := RewardRules.answer_exp(diff, hints_used, correct)
	var coin_gain := RewardRules.answer_coins(correct, hints_used)
	Progression.grant_exp(exp_gain)
	Progression.grant_coins(coin_gain)
	streak = streak + 1 if correct else 0
	return {
		"streak": streak,
		"correct": correct, "question": q, "answer_text": AnswerChecker.answer_text(q),
		"given": answer, "given_text": AnswerChecker.given_text(q, answer),
		"explanation": String(q.get("explanation", "")), "exp": exp_gain, "coins": coin_gain,
		"promoted": upd["promoted"], "demoted": upd["demoted"], "suggest_hint": upd["suggest_hint"],
		"message": PRAISE[rng.randi_range(0, PRAISE.size() - 1)] if correct else ENCOURAGE[rng.randi_range(0, ENCOURAGE.size() - 1)],
		"level": prog["level"],
		"review": rv,
	}


## Q2: "한 번 더" 문제 채점. EXP만 주고 주제 진행·적응형·코인·판 성적은 바꾸지 않는다. 복습 상자는 갱신한다.
func _grade_extra(q: Dictionary, answer, hints_used: int, ms: int, assisted: bool) -> Dictionary:
	var correct := AnswerChecker.check(q, answer)
	var exp_gain := RewardRules.answer_exp(int(q.get("difficulty", 1)), hints_used, correct)
	Progression.grant_exp(exp_gain)
	var rv := _review(q, correct, assisted)
	return {
		"correct": correct, "question": q, "answer_text": AnswerChecker.answer_text(q),
		"given": answer, "given_text": AnswerChecker.given_text(q, answer),
		"explanation": String(q.get("explanation", "")), "exp": exp_gain, "coins": 0, "extra": true,
		"promoted": false, "demoted": false, "suggest_hint": false,
		"message": PRAISE[rng.randi_range(0, PRAISE.size() - 1)] if correct else ENCOURAGE[rng.randi_range(0, ENCOURAGE.size() - 1)],
		"level": int(Game.topic_progress(String(q.get("topic", session.get("topic", "")))).get("level", 1)) if Game.has_profile() else 1,
		"review": rv,
	}


## Q2: 복습 상자 갱신(ADR-025 §2). 다른 문항으로 복습했으면(review_key) 원래 항목을 움직인다.
func _review(q: Dictionary, correct: bool, assisted: bool) -> Dictionary:
	if not Game.has_profile() or Game.read_only:
		return {}
	var items := Game.state.review.items_w()
	var src := q
	var rk := String(q.get("review_key", ""))
	if rk != "":
		for x in Content.questions_for(String(q.get("topic", ""))):
			if String(x["id"]) == rk:
				src = x
				break
	var r := ReviewRules.on_answer(items, src, correct, assisted, today())
	if String(r.get("event", "")) == "mastered":
		Game.state.review.add_mastered(String(r["topic"]))
	return r


## 고른 보기의 원래 번호(섞기 전, 0부터). 고르기·OX가 아니면 -1.
func original_pick(q: Dictionary, answer) -> int:
	match String(q.get("type", "")):
		"choice":
			if not typeof(answer) in [TYPE_INT, TYPE_FLOAT]:
				return -1   # Q7 fuzz: 번호가 아닌 답
			var i := int(answer)
			var perm: Array = q.get("perm", [])
			if i >= 0 and i < perm.size():
				return int(perm[i])
			return i
		"ox":
			return 0 if String(answer) == "O" else (1 if String(answer) == "X" else -1)
	return -1


## 세션 종료 처리(보너스·별·도감·저장). 요약 dict를 돌려준다.
func finish_session() -> Dictionary:
	if not has_session():
		return {}
	var total: int = int(session.get("base_count", session["questions"].size()))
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
	# Q2: 복습 문항이 다른 주제였으면 그 주제의 별·도감도 바로 갱신한다
	var touched := {}
	for r in session["results"]:
		var tq := String(r.get("question", {}).get("topic", ""))
		if tq != "" and tq != topic_id and not bool(r.get("extra", false)):
			touched[tq] = true
	for t in touched.keys():
		Progression.refresh_topic(String(t))
	var stars := Progression.refresh_topic(topic_id)
	var summary := {
		"facility": session["facility"], "topic": topic_id, "total": total, "correct": correct,
		"bonus_exp": bonus["exp"], "bonus_coins": bonus["coins"], "perfect": bonus["perfect"],
		"stars": stars, "new_star": stars > before_stars, "new_codex": Game.state.learning.codex_count() > codex_before,
		"level": int(Game.topic_progress(topic_id)["level"]),
		"review_ok": int(session.get("review_ok", 0)),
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
