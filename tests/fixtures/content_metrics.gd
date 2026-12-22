extends RefCounted
## Q0(PLAN_Q §2): 문항 품질 측정값. 시험(test_content_quality)과 기록(SCORECARD)이 같이 쓴다.
## 은행 문항은 Content에서, 생성 문항은 MathGenerator로 고정 씨앗 표본을 만들어 잰다.

const ABSOLUTE_WORDS := ["항상", "모두", "오직", "절대", "반드시", "전혀", "언제나", "무조건"]
## 1~2학년 글 길이에서 뺄 주제(지문을 읽는 문항)
const READING_TOPICS := ["l1_reading"]
const GEN_SAMPLES := 30


static func _choice_text(c) -> String:
	if typeof(c) == TYPE_DICTIONARY:
		return String(c.get("text", c.get("label", "")))
	return String(c)


## 보기 글 길이(공백 뺌)
static func _len(s: String) -> int:
	return s.replace(" ", "").length()


## 정답이 혼자 가장 긴 보기인가(같은 길이 보기가 있으면 단서가 아니므로 아님)
static func answer_is_longest(q: Dictionary) -> bool:
	var ch: Array = q.get("choices", [])
	if ch.size() < 2:
		return false
	var a := int(q.get("answer", 0))
	if a < 0 or a >= ch.size():
		return false
	var al := _len(_choice_text(ch[a]))
	for i in ch.size():
		if i != a and _len(_choice_text(ch[i])) >= al:
			return false
	return true


static func facility_of_topic() -> Dictionary:
	var out := {}
	for f in Content.facilities():
		for t in f.get("topics", []):
			out[String(t["id"])] = String(f["id"])
	return out


static func bank() -> Array:
	var out: Array = []
	for t in Content.all_topics():
		for q in Content.questions_for(String(t["id"])):
			if not bool(q.get("generated", false)):
				out.append(q)
	return out


## 측정값 전체. {key: value} (비율은 0~1)
static func measure() -> Dictionary:
	var fac_of := facility_of_topic()
	var band_of := {}
	for t in Content.all_topics():
		band_of[String(t["id"])] = int(t.get("band", 0))
	var qs := bank()
	var longest := {}   # facility -> [longest, choice]
	var ox_abs := [0, 0]   # [X 답, 전체]
	var blank_q := 0
	var b1_len: Array = []
	var b1_total := 0
	var b1_visual := 0
	var choice_total := 0
	var why_total := 0
	var b1_choice := 0
	var b1_why := 0
	for q in qs:
		var topic := String(q.get("topic", ""))
		var fac := String(fac_of.get(topic, "pack"))
		var b := int(band_of.get(topic, 0))
		var type := String(q.get("type", ""))
		var prompt := String(q.get("prompt", ""))
		if type == "choice":
			choice_total += 1
			if not longest.has(fac):
				longest[fac] = [0, 0]
			longest[fac][1] += 1
			if answer_is_longest(q):
				longest[fac][0] += 1
			if typeof(q.get("why_wrong")) == TYPE_DICTIONARY and not q["why_wrong"].is_empty():
				why_total += 1
				if b == 1:
					b1_why += 1
			if b == 1:
				b1_choice += 1
		if type == "ox":
			for w in ABSOLUTE_WORDS:
				if prompt.contains(w):
					ox_abs[1] += 1
					if String(q.get("answer", "")) == "X":
						ox_abs[0] += 1
					break
		if prompt.contains("○"):
			blank_q += 1
		if b == 1:
			b1_total += 1
			if not topic in READING_TOPICS:
				b1_len.append(prompt.length())
			# 글 말고도 풀 실마리가 있는 문항: 그림(visual·choice_art) 또는 듣기 소리(audio, Q3c)
			if q.has("visual") or q.has("choice_art") or q.has("audio"):
				b1_visual += 1
	b1_len.sort()
	var out := {}
	var all_long := [0, 0]
	for f in longest.keys():
		out["longest_" + f] = float(longest[f][0]) / maxf(1.0, float(longest[f][1]))
		all_long[0] += longest[f][0]
		all_long[1] += longest[f][1]
	out["longest_all"] = float(all_long[0]) / maxf(1.0, float(all_long[1]))
	out["ox_absolute_x"] = float(ox_abs[0]) / maxf(1.0, float(ox_abs[1]))
	out["ox_absolute_n"] = ox_abs[1]
	out["blank_circle_questions"] = blank_q
	out["b1_prompt_median"] = b1_len[b1_len.size() / 2] if not b1_len.is_empty() else 0
	var over := 0
	for l in b1_len:
		if int(l) > 35:
			over += 1
	out["b1_prompt_over35"] = float(over) / maxf(1.0, float(b1_len.size()))
	out["b1_visual"] = float(b1_visual) / maxf(1.0, float(b1_total))
	out["why_wrong_all"] = float(why_total) / maxf(1.0, float(choice_total))
	out["why_wrong_b1"] = float(b1_why) / maxf(1.0, float(b1_choice))
	var std_missing := 0
	for t in Content.all_topics():
		if typeof(t.get("std")) != TYPE_ARRAY or t["std"].is_empty():
			std_missing += 1
	out["topics_without_std"] = std_missing
	out["gen_restate"] = generator_restate_ratio()
	return out


## 생성 문항 해설이 "식 = 답 이에요." 처럼 정답만 되풀이하는 비율
static func generator_restate_ratio() -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var n := 0
	var bad := 0
	for t in Content.all_topics():
		var tid := String(t["id"])
		if not MathGenerator.supports(tid):
			continue
		for i in GEN_SAMPLES:
			var q := MathGenerator.generate(tid, 1 + i % 3, rng)
			if q.is_empty():
				continue
			n += 1
			if is_restate(String(q.get("explanation", ""))):
				bad += 1
	return float(bad) / maxf(1.0, float(n))


## 한 문장이고 25자 이하이며 풀이 단계(→·먼저·그래서·이므로 등)가 없으면 되풀이로 본다.
static func is_restate(e: String) -> bool:
	var s := e.strip_edges()
	if s == "":
		return true
	for w in ["→", "먼저", "그래서", "이므로", "니까", "때문", "다음", "그다음", "받아", "통분", "약분", "곱하", "나누"]:
		if s.contains(w):
			return false
	return _len(s) <= 25 and s.count(".") <= 1
