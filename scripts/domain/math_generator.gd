class_name MathGenerator
extends RefCounted
## 수학 절차 생성기. 정답은 코드로 계산하므로 정답 오류가 없다.
## 반환 형식은 문항 dict (ADR-004).

const TOPICS := [
	"m1_addsub", "m1_multable", "m1_pattern", "m1_clock",
	"m2_bigops", "m2_muldiv", "m2_fraction", "m2_angles", "m2_logic",
	"m3_factor", "m3_fracops", "m3_ratio", "m3_area", "m3_mixed",
]


static func supports(topic: String) -> bool:
	return topic in TOPICS


static func generate(topic: String, difficulty: int, rng: RandomNumberGenerator) -> Dictionary:
	var d := clampi(difficulty, 1, 3)
	var q: Dictionary
	match topic:
		"m1_addsub": q = _addsub(d, rng)
		"m1_multable": q = _multable(d, rng)
		"m1_pattern": q = _pattern(d, rng)
		"m1_clock": q = _clock(d, rng)
		"m2_bigops": q = _bigops(d, rng)
		"m2_muldiv": q = _muldiv(d, rng)
		"m2_fraction": q = _fraction(d, rng)
		"m2_angles": q = _angles(d, rng)
		"m2_logic": q = _logic(d, rng)
		"m3_factor": q = _factor(d, rng)
		"m3_fracops": q = _fracops(d, rng)
		"m3_ratio": q = _ratio(d, rng)
		"m3_area": q = _area(d, rng)
		"m3_mixed": q = _mixed(d, rng)
		_:
			push_error("MathGenerator: unknown topic %s" % topic)
			return {}
	q["topic"] = topic
	q["difficulty"] = d
	q["band"] = int(topic.substr(1, 1))
	q["generated"] = true
	if not q.has("basis"):
		q["basis"] = "수학 · %s학년군" % ["1~2", "3~4", "5~6"][q["band"] - 1]
	var key := "%s|%s|%s|%s" % [q["prompt"], str(q.get("visual", {})), str(q.get("choices", [])), str(q.get("answer", ""))]
	q["id"] = "gen:%s:%s" % [topic, key.md5_text().substr(0, 10)]
	return q


# ---------------------------------------------------------------- helpers

static func _choice(prompt: String, correct: String, distractors: Array, n: int, rng: RandomNumberGenerator) -> Dictionary:
	var opts: Array = [correct]
	for dd in distractors:
		var s := String(dd)
		if s != correct and not s in opts and opts.size() < n:
			opts.append(s)
	# 보기가 모자라면 숫자 보기에 한해 근처 값으로 채운다.
	var k := 2
	while opts.size() < n and correct.is_valid_int() and k < 50:
		var c := str(int(correct) + k)
		if not c in opts:
			opts.append(c)
		k += 1
	opts = QuestionPicker.shuffled(opts, rng)
	return {"type": "choice", "prompt": prompt, "choices": opts, "answer": opts.find(correct)}


## Q7(재검토): 생성 문항의 오답 보기마다 "왜 아닌지". reasons는 [보기 글, 이유] 목록이고,
## 같은 글이 두 번 나오면 앞의 것(흔한 오개념을 앞에 둔다)이 이긴다. 보기에 없는 글은 건너뛴다.
## 열쇠는 이 문항 보기의 번호다. 생성 문항은 prepare_question에서 다시 섞지 않으므로(perm 없음) 원래 번호와 같다.
static func _why(q: Dictionary, reasons: Array) -> void:
	var first := {}
	for pair in reasons:
		var t := String(pair[0])
		if not first.has(t) and String(pair[1]) != "":
			first[t] = String(pair[1])
	var ww := {}
	var ch: Array = q.get("choices", [])
	for i in ch.size():
		if i == int(q.get("answer", -1)):
			continue
		var t := String(ch[i])
		if first.has(t):
			ww[str(i)] = first[t]
	if not ww.is_empty():
		q["why_wrong"] = ww


static func _num(prompt: String, answer: float, unit: String = "") -> Dictionary:
	return {"type": "number", "prompt": prompt, "answer": answer, "unit": unit}


static func _gcd(a: int, b: int) -> int:
	a = absi(a)
	b = absi(b)
	while b != 0:
		var t := a % b
		a = b
		b = t
	return max(a, 1)


static func _lcm(a: int, b: int) -> int:
	return a / _gcd(a, b) * b


static func frac_str(n: int, d: int) -> String:
	var g := _gcd(n, d)
	n /= g
	d /= g
	if d == 1:
		return str(n)
	return "%d/%d" % [n, d]


# ---------------------------------------------------------------- band 1

static func _addsub(d: int, rng: RandomNumberGenerator) -> Dictionary:
	var a := 0
	var b := 0
	var plus := rng.randf() < 0.5
	match d:
		1:
			a = rng.randi_range(1, 9)
			b = rng.randi_range(1, 9)
			if not plus and b > a:
				var t := a; a = b; b = t
		2:
			if plus:
				# 받아올림이 있는 (두 자리)+(한 자리): 일의 자리가 0이면 받아올림이 불가능하므로 1~9로 고른다.
				a = rng.randi_range(1, 8) * 10 + rng.randi_range(1, 9)
				b = rng.randi_range(10 - a % 10, 9)
			else:
				a = rng.randi_range(11, 99)
				while a % 10 == 9:
					a = rng.randi_range(11, 99)
				b = rng.randi_range(a % 10 + 1, 9)
		_:
			a = rng.randi_range(11, 88)
			b = rng.randi_range(11, 89)
			if plus:
				b = rng.randi_range(11, 99 - a)   # 합이 99를 넘지 않게(무한 루프 방지)
			elif b > a:
				var t := a; a = b; b = t
	var r := a + b if plus else a - b
	var op := "+" if plus else "-"
	var dis: Array = [str(r + 1), str(max(r - 1, 0)), str(r + 10), str(absi(r - 10))]
	# Q7(재검토): 받아올림·받아내림 단계에서는 십의 자리 실수(가장 흔한 오개념)를 보기에 꼭 넣는다.
	if d == 2:
		dis.push_front(str(r - 10) if plus else str(r + 10))
	var q := _choice("%d %s %d = ?" % [a, op, b], str(r), dis, 3, rng)
	var reasons: Array = [
		[str(r + 1), "하나를 더 셌어요. %d만큼만 이어 세어요." % b if plus else "하나를 덜 뺐어요. %d만큼 다 거꾸로 셌는지 확인해요." % b],
		[str(max(r - 1, 0)), ("%d부터 세기 시작하면 하나가 모자라요. %d 다음 수부터 세어요." % [a, a]) if plus else "하나를 더 뺐어요. %d만큼만 거꾸로 세어요." % b],
	]
	# 받아올림·받아내림이 있는 단계(어려움 2)에서만 십의 자리 실수를 말한다.
	if d == 2:
		if plus:
			reasons.append([str(r - 10), "받아올림을 잊었어요. 일의 자리에서 10이 넘으면 십의 자리에 1을 더해요."])
			reasons.append([str(r + 10), "받아올림을 두 번 했어요. 십의 자리에는 1만 더해요."])
		else:
			reasons.append([str(r + 10), "받아내림하고 십의 자리에서 1을 빼지 않았어요."])
			reasons.append([str(r - 10), "십의 자리에서 1을 두 번 뺐어요."])
	else:
		# 한 자리 계산(어려움 1)에는 십의 자리가 없으므로 "다시 세어 봐요"(재검토 3회차)
		var again := "십의 자리를 다시 봐요." if (a >= 10 or b >= 10) else "다시 세어 봐요."
		reasons.append([str(r + 10), "10만큼 더 커요. " + again])
		if r >= 10:
			reasons.append([str(r - 10), "10만큼 작아요. " + again])
	_why(q, reasons)
	q["hints"] = [
		"%d에서 %d만큼 %s 세어 봐요." % [a, b, "이어" if plus else "거꾸로"],
		"일의 자리끼리 먼저 계산해요." if d > 1 else "손가락이나 구슬을 써도 좋아요.",
	]
	q["explanation"] = addsub_steps(a, b, plus, r)
	# Q4: 한 자리 수 계산(어려움 1)에는 열 칸 틀 그림. 덧셈은 두 틀(a개·b개), 뺄셈은 a개 틀 하나.
	if d == 1:
		q["visual"] = {"kind": "tenframe", "frames": [a, b] if plus else [a]}
	return q


## Q3: 덧셈·뺄셈 풀이 과정(받아올림·받아내림을 말로)
## 정답 글(고르기는 정답 보기, 그 밖은 answer)
static func answer_text(q: Dictionary) -> String:
	if String(q.get("type", "")) == "choice":
		var ch: Array = q.get("choices", [])
		var a := int(q.get("answer", -1))
		return String(ch[a]) if a >= 0 and a < ch.size() else ""
	return str(q.get("answer", ""))


## 바로 다시 풀기 짝이 같은 기능을 연습하는지: "a + b"/"a - b" 꼴은 받아올림·받아내림 여부(한 자리 덧셈은 10을 넘는지)가 같아야 한다.
static func same_skill(a: Dictionary, b: Dictionary) -> bool:
	return _carry_sig(String(a.get("prompt", ""))) == _carry_sig(String(b.get("prompt", "")))


static func _carry_sig(p: String) -> String:
	var m := RegEx.create_from_string("^(\\d+) ([+-]) (\\d+) =").search(p)
	if m == null:
		return ""
	var x := int(m.get_string(1))
	var y := int(m.get_string(3))
	if m.get_string(2) == "+":
		if x < 10 and y < 10:
			return "+%s" % (x + y > 10)   # 한 자리 덧셈: 10을 넘는지
		return "+%s" % ((x % 10 + y % 10) >= 10)
	return "-%s" % ((x % 10) < (y % 10))


static func addsub_steps(a: int, b: int, plus: bool, r: int) -> String:
	var op := "+" if plus else "-"
	if a < 10 and b < 10 and plus and r > 10:
		# Q7(재검토 2회차): 1학년 교과서의 "10 만들기" 전략
		var fill := 10 - a
		return "%d에 %s 더하면 10이 돼요. 남은 %s 10에 더하면 %s. 그래서 %d + %d = %d 이에요." % [a, Josa.eul(str(fill)), Josa.eul(str(b - fill)), Josa.ieyo(str(r)), a, b, r]
	if a < 10 and b < 10:
		return "%d에서 %d만큼 %s 세면 %s. 그래서 %d %s %d = %d 이에요." % [a, b, "이어" if plus else "거꾸로", Josa.ieyo(str(r)), a, op, b, r]
	var ua := a % 10
	var ub := b % 10
	if plus:
		if ua + ub >= 10:
			return "일의 자리 %d + %d = %d 이므로 1을 십의 자리로 받아올려요. 그래서 %d + %d = %d 이에요." % [ua, ub, ua + ub, a, b, r]
		return "일의 자리끼리 %d + %d = %d, 다음 십의 자리끼리 더하면 %d + %d = %d 이에요." % [ua, ub, ua + ub, a, b, r]
	if ua < ub:
		return "일의 자리 %d에서 %s 뺄 수 없어 십의 자리에서 10을 받아내려요. %d - %d = %d, 그래서 %d - %d = %d 이에요." % [ua, Josa.eul(str(ub)), ua + 10, ub, ua + 10 - ub, a, b, r]
	return "일의 자리끼리 %d - %d = %d, 다음 십의 자리끼리 빼면 %d - %d = %d 이에요." % [ua, ub, ua - ub, a, b, r]


static func _multable(d: int, rng: RandomNumberGenerator) -> Dictionary:
	var dans: Array = [[2, 5], [3, 4, 6], [7, 8, 9]][d - 1]
	var dan: int = dans[rng.randi_range(0, dans.size() - 1)]
	var k := rng.randi_range(1, 9)
	var r := dan * k
	var q := _choice("%d × %d = ?" % [dan, k], str(r), [str(r + dan), str(max(r - dan, 1)), str(r + 1)], 3, rng)
	q["hints"] = ["%d단은 %d씩 커져요." % [dan, dan], "%s %d번 더해 봐요." % [Josa.eul(str(dan)), k]]
	var skips := PackedStringArray()
	for i in range(1, k + 1):
		skips.append(str(dan * i))
	q["explanation"] = "%d × %s %s %d번 더한 거예요. %d씩 뛰어 세면 %s → %s." % [dan, Josa.eun(str(k)), Josa.eul(str(dan)), k, dan, ", ".join(skips), Josa.ieyo(str(r))]
	return q


static func _pattern(d: int, rng: RandomNumberGenerator) -> Dictionary:
	var seq: Array = []
	var rule := ""
	match d:
		1:
			var step: int = [1, 2, 5, 10][rng.randi_range(0, 3)]
			var start := rng.randi_range(1, 10)
			for i in 5:
				seq.append(start + step * i)
			rule = "%d씩 커지는" % step
		2:
			if rng.randf() < 0.5:
				var step2 := rng.randi_range(3, 4)
				var s2 := rng.randi_range(1, 9)
				for i in 5:
					seq.append(s2 + step2 * i)
				rule = "%d씩 커지는" % step2
			else:
				var s3 := rng.randi_range(20, 40)
				var step3: int = [2, 3, 5][rng.randi_range(0, 2)]
				for i in 5:
					seq.append(s3 - step3 * i)
				rule = "%d씩 작아지는" % step3
		_:
			if rng.randf() < 0.5:
				var s4 := rng.randi_range(1, 3)
				for i in 5:
					seq.append(s4 * int(pow(2, i)))
				rule = "2배씩 커지는"
			else:
				var a := rng.randi_range(1, 3)
				var b := a + rng.randi_range(1, 2)
				var v := rng.randi_range(1, 5)
				for i in 5:
					seq.append(v)
					v += a if i % 2 == 0 else b
				rule = "%d, %s 번갈아 더하는" % [a, Josa.eul(str(b))]
	var blank := rng.randi_range(2, 4)
	var answer: int = seq[blank]
	var shown := PackedStringArray()
	for i in seq.size():
		shown.append("?" if i == blank else str(seq[i]))
	var q := _choice("규칙을 찾아 ?에 알맞은 수를 골라요.\n%s" % ", ".join(shown), str(answer),
		[str(answer + 1), str(max(answer - 1, 0)), str(answer + 2)], 3, rng)
	q["hints"] = ["옆에 있는 두 수의 차이를 살펴봐요.", "이 수들은 %s 규칙이에요." % rule]
	q["explanation"] = "%s 규칙이에요. ? 바로 앞의 수 %d 다음을 규칙대로 이으면 ?에는 %s 들어가요." % [rule, seq[blank - 1], Josa.i(str(answer))]
	return q


static func clock_text(h: int, m: int) -> String:
	return "%d시" % h if m == 0 else "%d시 %d분" % [h, m]


static func _clock(d: int, rng: RandomNumberGenerator) -> Dictionary:
	var h := rng.randi_range(1, 12)
	var m := 0
	if d == 2:
		m = 30
	elif d == 3:
		m = 5 * rng.randi_range(1, 11)
	var correct := clock_text(h, m)
	var h2 := h % 12 + 1
	var distract: Array = [clock_text(h2, m)]
	if m == 0:
		distract.append(clock_text(((h + 5) % 12) + 1, 0))
		distract.append(clock_text(12 if h != 12 else 6, 0))
	else:
		distract.append(clock_text(h, m / 5 if m / 5 > 0 and m / 5 != m else (m + 5) % 60))
		distract.append(clock_text(h, (m + 30) % 60 if (m + 30) % 60 != 0 else 15))
	# Q3: 정각은 "몇 시"로 묻는다(정답이 "11시"인데 "몇 시 몇 분"을 묻던 문제)
	var q := _choice("시계가 가리키는 시각은 몇 시일까요?" if m == 0 else "시계가 가리키는 시각은 몇 시 몇 분일까요?", correct, distract, 3, rng)
	q["visual"] = {"kind": "clock", "h": h, "m": m}
	q["hints"] = ["짧은바늘은 '시', 긴바늘은 '분'을 알려 줘요.",
		"긴바늘이 숫자 1을 가리키면 5분, 2면 10분이에요." if d == 3 else "긴바늘이 12를 가리키면 '정각', 6을 가리키면 '30분'이에요."]
	q["explanation"] = "짧은바늘이 %d 쪽을, 긴바늘이 %s 가리키니까 %s." % [h, Josa.eul("12" if m == 0 else str(m / 5)), Josa.ieyo(correct)]
	return q


# ---------------------------------------------------------------- band 2

static func _bigops(d: int, rng: RandomNumberGenerator) -> Dictionary:
	var plus := rng.randf() < 0.5
	var a := 0
	var b := 0
	var tries := 0
	while tries < 500:
		tries += 1
		a = rng.randi_range(100, 899)
		b = rng.randi_range(100, 899)
		if not plus and b > a:
			var t := a; a = b; b = t
		if plus and a + b > 999:
			continue
		var carries := _count_carries(a, b, plus)
		if (d == 1 and carries == 0) or (d == 2 and carries == 1) or (d == 3 and carries >= 2):
			break
	var r := a + b if plus else a - b
	var op := "+" if plus else "-"
	var q := _num("%d %s %d = ?" % [a, op, b], r)
	q["hints"] = ["일의 자리, 십의 자리, 백의 자리 순서로 계산해요.",
		"받아올림이 있으면 윗자리에 1을 더해요." if plus else "빼는 수가 더 크면 윗자리에서 10을 받아내려요."]
	var carries := _count_carries(a, b, plus)
	var how := "받아올림" if plus else "받아내림"
	q["explanation"] = "자리를 맞춰 세로로 쓰고 일의 자리부터 계산해요. %s%s. 그래서 %d %s %d = %d 이에요." % [
		how, "이 없어요" if carries == 0 else "을 %d번 해요" % carries, a, op, b, r]
	return q


static func _count_carries(a: int, b: int, plus: bool) -> int:
	var c := 0
	var carry := 0
	var x := a
	var y := b
	for i in 3:
		var da := x % 10
		var db := y % 10
		if plus:
			if da + db + carry >= 10:
				c += 1
				carry = 1
			else:
				carry = 0
		else:
			if da - carry < db:
				c += 1
				carry = 1
			else:
				carry = 0
		x /= 10
		y /= 10
	return c


static func _muldiv(d: int, rng: RandomNumberGenerator) -> Dictionary:
	var q: Dictionary
	match d:
		1:
			if rng.randf() < 0.5:
				var a := rng.randi_range(11, 49)
				var b := rng.randi_range(2, 9)
				q = _num("%d × %d = ?" % [a, b], a * b)
				q["hints"] = ["%s 십의 자리와 일의 자리로 나누어 곱해요." % Josa.eul(str(a)), "%d × %s %d × %s 더해요." % [a / 10 * 10, Josa.wa(str(b)), a % 10, Josa.eul(str(b))]]
				q["explanation"] = "%s 십의 자리와 일의 자리로 나누어 곱한 다음 더해요. %d × %d = %d × %d + %d × %d = %d 이에요." % [Josa.eul(str(a)), a, b, a / 10 * 10, b, a % 10, b, a * b]
			else:
				var b2 := rng.randi_range(2, 9)
				var k := rng.randi_range(2, 9)
				q = _num("%d ÷ %d = ?" % [b2 * k, b2], k)
				q["hints"] = ["%d단 곱셈구구를 떠올려 봐요." % b2, "%d × ? = %d" % [b2, b2 * k]]
				q["explanation"] = "%d × %d = %d 이므로 %d ÷ %d = %d 이에요." % [b2, k, b2 * k, b2 * k, b2, k]
		2:
			var dv := rng.randi_range(3, 9)
			var qt := rng.randi_range(3, 12)
			var rm := rng.randi_range(1, dv - 1)
			var n := dv * qt + rm
			var correct := "몫 %d, 나머지 %d" % [qt, rm]
			q = _choice("%d ÷ %d 의 몫과 나머지는?" % [n, dv], correct,
				["몫 %d, 나머지 %d" % [qt + 1, rm], "몫 %d, 나머지 %d" % [qt, rm + dv], "몫 %d, 나머지 %d" % [qt - 1, rm + dv]], 4, rng)
			q["hints"] = ["%d × %d = %d 를 생각해 봐요." % [dv, qt, dv * qt], "나머지는 나누는 수 %d보다 작아야 해요." % dv]
			q["explanation"] = "%d × %d = %d, %d - %d = %d 이므로 몫은 %d, 나머지는 %s." % [dv, qt, dv * qt, n, dv * qt, rm, qt, Josa.ieyo(str(rm))]
		_:
			var a3 := rng.randi_range(12, 49)
			var b3 := rng.randi_range(12, 29)
			q = _num("%d × %d = ?" % [a3, b3], a3 * b3)
			q["hints"] = ["%d × %d 와 %d × %d 를 각각 구해요." % [a3, b3 % 10, a3, b3 / 10 * 10], "두 결과를 더해요."]
			if b3 % 10 == 0:
				q["explanation"] = "먼저 %d × %d = %s 구해요. %s %d의 10배이니까 %d × 10 = %d 이에요." % [a3, b3 / 10, Josa.eul(str(a3 * (b3 / 10))), Josa.eun(str(b3)), b3 / 10, a3 * (b3 / 10), a3 * b3]
			else:
				q["explanation"] = "%s %s %s 나누어 곱해요. %d × %d = %d, %d × %d = %d, 두 결과를 합하면 %d 이에요." % [Josa.eul(str(b3)), Josa.wa(str(b3 / 10 * 10)), Josa.ro(str(b3 % 10)), a3, b3 / 10 * 10, a3 * (b3 / 10 * 10), a3, b3 % 10, a3 * (b3 % 10), a3 * b3]
	return q


static func _fraction(d: int, rng: RandomNumberGenerator) -> Dictionary:
	var q: Dictionary
	match d:
		1:
			var n := rng.randi_range(4, 12)
			var a := rng.randi_range(1, n - 1)
			var b := rng.randi_range(1, n - 1)
			while b == a:
				b = rng.randi_range(1, n - 1)
			var big: int = max(a, b)
			q = _choice("%d/%d 와 %d/%d 중 더 큰 분수는?" % [a, n, b, n], "%d/%d" % [big, n], ["%d/%d" % [min(a, b), n], "크기가 같아요"], 3, rng)
			q["visual"] = {"kind": "frac", "terms": [[a, n], "와", [b, n]]}
			q["hints"] = ["분모가 같으면 분자를 비교해요.", "분자가 클수록 더 큰 분수예요."]
			q["explanation"] = "분모가 %s 같으니까 한 조각의 크기가 같아요. 그래서 조각이 더 많은, 분자가 큰 %s 더 커요." % [Josa.ro(str(n)), Josa.i("%d/%d" % [big, n])]
		2:
			var x := rng.randi_range(2, 9)
			var y := rng.randi_range(2, 9)
			while y == x:
				y = rng.randi_range(2, 9)
			var small_den: int = min(x, y)
			q = _choice("1/%d 과 1/%d 중 더 큰 분수는?" % [x, y], "1/%d" % small_den, ["1/%d" % max(x, y), "크기가 같아요"], 3, rng)
			q["visual"] = {"kind": "frac", "terms": [[1, x], "와", [1, y]]}
			q["hints"] = ["피자를 %d조각과 %d조각으로 나눈다고 생각해 봐요." % [x, y], "적게 나눌수록 한 조각이 커요."]
			q["explanation"] = "단위분수는 분모가 작을수록 커요. 그래서 %s 더 커요." % Josa.i("1/%d" % small_den)
		_:
			var t := rng.randi_range(1, 9)
			q = _choice("%d/10 을 소수로 나타내면?" % t, "0.%d" % t, ["%d.0" % t, "0.0%d" % t, "%d.1" % t], 4, rng)
			q["hints"] = ["1/10 = 0.1 이에요.", "0.1이 %d개 있으면 얼마일까요?" % t]
			q["explanation"] = "1/10 = 0.1 이므로 %d/10 은 0.1이 %d개인 0.%d 이에요." % [t, t, t]
	return q


static func _angles(d: int, rng: RandomNumberGenerator) -> Dictionary:
	var q: Dictionary
	match d:
		1:
			var kind := rng.randi_range(0, 2)
			var deg: int = [rng.randi_range(2, 17) * 5, 90, rng.randi_range(19, 35) * 5][kind]
			var names := ["예각", "직각", "둔각"]
			q = _choice("%d°인 각의 이름은?" % deg, names[kind], [names[(kind + 1) % 3], names[(kind + 2) % 3]], 3, rng)
			q["hints"] = ["직각은 90°예요.", "90°보다 작으면 예각, 크면(180° 미만) 둔각이에요."]
			q["explanation"] = "90°보다 작으면 예각, 90°면 직각, 90°보다 크고 180°보다 작으면 둔각이므로 %d°는 %s." % [deg, Josa.ieyo(String(names[kind]))]
		2:
			var a := rng.randi_range(4, 12) * 5
			var b := rng.randi_range(4, 12) * 5
			var c := 180 - a - b
			q = _num("삼각형의 두 각이 %d°, %d°일 때 나머지 한 각은 몇 도일까요?" % [a, b], c, "°")
			q["hints"] = ["삼각형 세 각의 합은 180°예요.", "180 - %d - %d 를 계산해요." % [a, b]]
			q["explanation"] = "삼각형 세 각의 합은 180°이므로 두 각을 빼면 돼요. 180° - %d° - %d° = %d° 이에요." % [a, b, c]
		_:
			var a2 := rng.randi_range(12, 22) * 5
			var b2 := rng.randi_range(12, 22) * 5
			var c2 := rng.randi_range(10, 20) * 5
			var d2 := 360 - a2 - b2 - c2
			q = _num("사각형의 세 각이 %d°, %d°, %d°일 때 나머지 한 각은?" % [a2, b2, c2], d2, "°")
			q["hints"] = ["사각형 네 각의 합은 360°예요.", "사각형은 삼각형 2개로 나눌 수 있어요."]
			q["explanation"] = "사각형 네 각의 합은 360°이므로 세 각을 빼면 돼요. 360° - %d° - %d° - %d° = %d° 이에요." % [a2, b2, c2, d2]
	return q


static func _logic(d: int, rng: RandomNumberGenerator) -> Dictionary:
	var templates := [
		["세발자전거 %d대의 바퀴는 모두 몇 개일까요? (1대: 3개, 2대: 6개, 3대: 9개)", 3, 0],
		["문어 %d마리의 다리는 모두 몇 개일까요? (1마리: 8개, 2마리: 16개)", 8, 0],
	]
	var q: Dictionary
	match d:
		1:
			var k := rng.randi_range(2, 9)
			var xs := [1, 2, 3]
			var x := rng.randi_range(5, 9)
			var tbl := PackedStringArray()
			for v in xs:
				tbl.append("%d → %d" % [v, v + k])
			q = _num("규칙을 찾아 보세요: %s\n%d → ?" % [", ".join(tbl), x], x + k)
			q["hints"] = ["왼쪽 수와 오른쪽 수의 차이를 봐요.", "항상 %s 더하고 있어요." % Josa.eul(str(k))]
			q["explanation"] = "오른쪽 수 = 왼쪽 수 + %d 이므로 %d + %d = %d 이에요." % [k, x, k, x + k]
		2:
			var k2 := rng.randi_range(3, 9)
			var x2 := rng.randi_range(5, 12)
			var tbl2 := PackedStringArray()
			for v in [1, 2, 3]:
				tbl2.append("%d → %d" % [v, v * k2])
			q = _num("규칙을 찾아 보세요: %s\n%d → ?" % [", ".join(tbl2), x2], x2 * k2)
			q["hints"] = ["왼쪽 수가 1 커질 때 오른쪽 수는 얼마나 커지나요?", "항상 %s 곱하고 있어요." % Josa.eul(str(k2))]
			q["explanation"] = "오른쪽 수 = 왼쪽 수 × %d 이므로 %d × %d = %d 이에요." % [k2, x2, k2, x2 * k2]
		_:
			var t: Array = templates[rng.randi_range(0, templates.size() - 1)]
			var n := rng.randi_range(6, 15)
			q = _num(String(t[0]) % n, n * int(t[1]) + int(t[2]), "개")
			q["hints"] = ["하나에 %d개씩이에요." % int(t[1]), "%d × %d 를 계산해요." % [n, int(t[1])]]
			q["explanation"] = "하나에 %d개씩이므로 %s 곱해요. %d × %d = %d 이에요." % [int(t[1]), Josa.eul(str(int(t[1]))), n, int(t[1]), n * int(t[1])]
	return q


# ---------------------------------------------------------------- band 3

static func _factor(d: int, rng: RandomNumberGenerator) -> Dictionary:
	var q: Dictionary
	match d:
		1:
			var n: int = [12, 18, 20, 24, 30, 36][rng.randi_range(0, 5)]
			var divs: Array = []
			var nons: Array = []
			for i in range(2, n):
				if n % i == 0:
					divs.append(str(i))
				elif i <= n / 2 + 2:
					nons.append(str(i))
			var non: String = nons[rng.randi_range(0, nons.size() - 1)]
			var ds := QuestionPicker.shuffled(divs, rng)
			q = _choice("%d의 약수가 아닌 것은?" % n, non, ds.slice(0, 3), 4, rng)
			q["hints"] = ["약수는 %s 나누어떨어지게 하는 수예요." % Josa.eul(str(n)), "%s 각 수로 나누어 나머지를 확인해요." % Josa.eul(str(n))]
			q["explanation"] = "%d ÷ %s 나누어떨어지지 않으므로 %s 약수가 아니에요." % [n, Josa.eun(str(non)), Josa.eun(str(non))]
		2:
			var g := rng.randi_range(2, 9)
			var a := rng.randi_range(2, 7)
			var b := rng.randi_range(2, 7)
			while _gcd(a, b) != 1 or a == b:
				b = rng.randi_range(2, 7)
			q = _num("%s %d의 최대공약수는?" % [Josa.wa(str(g * a)), g * b], g)
			q["hints"] = ["두 수의 공통인 약수를 모두 찾아요.", "그중 가장 큰 수가 최대공약수예요."]
			q["explanation"] = "%d = %d × %d, %d = %d × %d 이므로 최대공약수는 %s." % [g * a, g, a, g * b, g, b, Josa.ieyo(str(g))]
		_:
			var x := rng.randi_range(2, 12)
			var y := rng.randi_range(2, 12)
			# Q3: 난이도 3에서 한 수가 다른 수의 배수인 쌍(9와 3)은 너무 쉬워서 뺀다
			while y == x or x % y == 0 or y % x == 0:
				y = rng.randi_range(2, 12)
			q = _num("%s %d의 최소공배수는?" % [Josa.wa(str(x)), y], _lcm(x, y))
			q["hints"] = ["%d의 배수와 %d의 배수를 차례로 써 봐요." % [x, y], "공통으로 나오는 가장 작은 수를 찾아요."]
			q["explanation"] = "두 수의 공배수 중 가장 작은 수는 %s. (%d × %d ÷ 최대공약수 %d)" % [Josa.ieyo(str(_lcm(x, y))), x, y, _gcd(x, y)]
	return q


## 분수 계산 해설 끝맺음: 약분이 되면 결과를, 안 되면 그대로라고 말한다.
static func _reduce_tail(num: int, den: int, correct: String) -> String:
	if correct == "%d/%d" % [num, den]:
		return " 이에요. 더 약분되지 않아요."
	return ", 약분하면 %s 이에요." % correct


static func _fracops(d: int, rng: RandomNumberGenerator) -> Dictionary:
	var q: Dictionary
	match d:
		1:
			# Q7(재검토): 5~6학년 첫 단계는 분모가 배수 관계인 덧셈(통분 한 번). 분모가 같은 덧셈은 3~4학년 내용이라 뺐다.
			var n := rng.randi_range(2, 5)
			var k := rng.randi_range(2, 3)
			var den := n * k
			var a := rng.randi_range(1, n - 1)
			var b := rng.randi_range(1, den - a * k - 1)
			var num := a * k + b
			var correct := frac_str(num, den)
			var wrong_den := "%d/%d" % [a + b, n + den]
			var no_common := frac_str(a + b, den)
			q = _choice("%d/%d + %d/%d = ? (기약분수로)" % [a, n, b, den], correct,
				[wrong_den, no_common, frac_str(num + 1, den), frac_str(maxi(num - 1, 1), den)], 4, rng)
			q["visual"] = {"kind": "frac", "terms": [[a, n], "+", [b, den], "="]}
			q["hints"] = ["%s 분모가 %d인 분수로 바꿔요." % [Josa.eul("%d/%d" % [a, n]), den], "통분한 다음 분자끼리 더하고, 약분할 수 있는지 봐요."]
			q["explanation"] = "%d/%d = %d/%d 이에요. 그래서 %d/%d + %d/%d = %d/%d%s" % [a, n, a * k, den, a * k, den, b, den, num, den, _reduce_tail(num, den, correct)]
			_why(q, [
				[no_common, "%s %s 바꾸지 않고 분자를 더했어요." % [Josa.eul("%d/%d" % [a, n]), Josa.ro("%d/%d" % [a * k, den])]],
				[wrong_den, "분모끼리 더하면 안 돼요. 분모를 %s 같게 만든 다음 분자만 더해요." % Josa.ro(str(den))],
				[frac_str(num + 1, den), "분자를 더할 때 하나가 많아졌어요. %s 다시 계산해요." % Josa.eul("%d + %d" % [a * k, b])],
				[frac_str(maxi(num - 1, 1), den), "분자를 더할 때 하나가 모자라요. %s 다시 계산해요." % Josa.eul("%d + %d" % [a * k, b])],
			])
		2:
			var x := rng.randi_range(2, 6)
			var y := rng.randi_range(2, 6)
			while y == x:
				y = rng.randi_range(2, 6)
			var den := _lcm(x, y)
			var plus := rng.randf() < 0.5
			var nx := 1
			var ny := 1
			var num := den / x + den / y if plus else absi(den / x - den / y)
			var big: int = min(x, y)
			var small: int = max(x, y)
			var prompt := ("1/%d + 1/%d = ? (기약분수로)" % [x, y]) if plus else ("1/%d - 1/%d = ? (기약분수로)" % [big, small])
			var correct := frac_str(num, den)
			var vis := {"kind": "frac", "terms": [[1, x], "+", [1, y], "="] if plus else [[1, big], "-", [1, small], "="]}
			q = _choice(prompt, correct, ["%d/%d" % [nx + ny, x + y] if plus else "0", frac_str(num + 1, den), frac_str(max(num - 1, 1), den * 2)], 4, rng)
			q["visual"] = vis
			q["hints"] = ["분모를 %s %d의 공배수 %s 통분해요." % [Josa.wa(str(x)), y, Josa.ro(str(den))], "통분한 다음 분자끼리 계산해요."]
			var fa := den / (x if plus else big)
			var fb := den / (y if plus else small)
			q["explanation"] = "분모를 %s 통분하면 %d/%d %s %d/%d 이므로 분자끼리 계산해 %d/%d%s" % [Josa.ro(str(den)), fa, den, "+" if plus else "-", fb, den, num, den, _reduce_tail(num, den, correct)]
		_:
			var a2 := rng.randi_range(1, 4)
			var b2 := rng.randi_range(a2 + 1, 7)
			var c2 := rng.randi_range(1, 4)
			var d2 := rng.randi_range(c2 + 1, 7)
			var correct2 := frac_str(a2 * c2, b2 * d2)
			q = _choice("%d/%d × %d/%d = ? (기약분수로)" % [a2, b2, c2, d2], correct2,
				[frac_str(a2 + c2, b2 + d2), frac_str(a2 * d2, b2 * c2), frac_str(a2 * c2 + 1, b2 * d2)], 4, rng)
			q["visual"] = {"kind": "frac", "terms": [[a2, b2], "×", [c2, d2], "="]}
			q["hints"] = ["분자는 분자끼리, 분모는 분모끼리 곱해요.", "마지막에 약분해요."]
			q["explanation"] = "분자끼리 곱하면 %d × %d = %d, 분모끼리 곱하면 %d × %d = %d 이므로 %d/%d%s" % [a2, c2, a2 * c2, b2, d2, b2 * d2, a2 * c2, b2 * d2, _reduce_tail(a2 * c2, b2 * d2, correct2)]
	return q


static func _ratio(d: int, rng: RandomNumberGenerator) -> Dictionary:
	var q: Dictionary
	match d:
		1:
			var a := rng.randi_range(2, 9)
			var b := rng.randi_range(2, 9)
			while b == a:
				b = rng.randi_range(2, 9)
			q = _num("비 %d : %d 에서 기준량은 얼마일까요?" % [a, b], b)
			q["hints"] = ["비 ■ : ▲ 는 '▲에 대한 ■의 비'라고 읽어요.", "기호 : 의 오른쪽 수가 기준량이에요."]
			q["explanation"] = "비 ■ : ▲에서 기호 : 의 오른쪽 ▲가 기준량이므로 %d : %d 에서 기준량은 %s." % [a, b, Josa.ieyo(str(b))]
		2:
			var total: int = [20, 25, 40, 50, 200][rng.randi_range(0, 4)]
			var pct := rng.randi_range(1, 19) * 5
			var part := total * pct / 100
			while total * pct % 100 != 0:
				pct = rng.randi_range(1, 19) * 5
				part = total * pct / 100
			q = _num("전체 %d명 중 %d명이 안경을 썼어요. 안경 쓴 학생은 전체의 몇 %%일까요?" % [total, part], pct, "%")
			q["hints"] = ["비율 = 비교하는 양 ÷ 기준량이에요.", "%d ÷ %d 에 100을 곱해요." % [part, total]]
			q["explanation"] = "%d ÷ %d = %s, × 100 = %d%% 이에요." % [part, total, str(float(part) / total), pct]
		_:
			var a3 := rng.randi_range(2, 6)
			var b3 := rng.randi_range(2, 9)
			var k := rng.randi_range(2, 6)
			q = _num("비례식 %d : %d = %d : ■ 에서 ■는?" % [a3, b3, a3 * k], b3 * k)
			q["hints"] = ["%s %s 되려면 몇 배 했나요?" % [Josa.i(str(a3)), Josa.i(str(a3 * k))], "내항의 곱과 외항의 곱은 같아요."]
			q["explanation"] = "%d × %d = %d 이므로 ■ = %d × %d = %d 이에요." % [a3, k, a3 * k, b3, k, b3 * k]
	return q


static func _area(d: int, rng: RandomNumberGenerator) -> Dictionary:
	var q: Dictionary
	match d:
		1:
			var w := rng.randi_range(3, 15)
			var h := rng.randi_range(2, 12)
			q = _num("가로 %dcm, 세로 %dcm인 직사각형의 넓이는 몇 cm²일까요?" % [w, h], w * h, "cm²")
			q["visual"] = {"kind": "shape", "shape": "rect", "a": w, "h": h}
			q["hints"] = ["직사각형의 넓이 = 가로 × 세로", "%d × %d 를 계산해요." % [w, h]]
			q["explanation"] = "직사각형 넓이는 가로 × 세로이므로 %d × %d = %d (cm²) 이에요." % [w, h, w * h]
		2:
			var base := rng.randi_range(2, 12) * 2
			var h2 := rng.randi_range(3, 12)
			q = _num("밑변 %dcm, 높이 %dcm인 삼각형의 넓이는 몇 cm²일까요?" % [base, h2], base * h2 / 2, "cm²")
			q["visual"] = {"kind": "shape", "shape": "triangle", "a": base, "h": h2}
			q["hints"] = ["삼각형 넓이 = 밑변 × 높이 ÷ 2", "평행사변형의 절반이라고 생각해요."]
			q["explanation"] = "삼각형은 같은 평행사변형의 절반이므로 밑변 × 높이 ÷ 2 = %d × %d ÷ 2 = %d (cm²) 이에요." % [base, h2, base * h2 / 2]
		_:
			if rng.randf() < 0.5:
				var b3 := rng.randi_range(4, 15)
				var h3 := rng.randi_range(3, 12)
				q = _num("밑변 %dcm, 높이 %dcm인 평행사변형의 넓이는 몇 cm²일까요?" % [b3, h3], b3 * h3, "cm²")
				q["visual"] = {"kind": "shape", "shape": "parallelogram", "a": b3, "h": h3}
				q["hints"] = ["평행사변형 넓이 = 밑변 × 높이", "기울어진 변이 아니라 높이를 곱해요."]
				q["explanation"] = "평행사변형 넓이는 밑변 × 높이이므로 %d × %d = %d (cm²) 이에요." % [b3, h3, b3 * h3]
			else:
				var top := rng.randi_range(2, 8)
				var bottom := top + rng.randi_range(2, 8)
				var h4 := rng.randi_range(2, 10) * 2
				q = _num("윗변 %dcm, 아랫변 %dcm, 높이 %dcm인 사다리꼴의 넓이는 몇 cm²일까요?" % [top, bottom, h4], (top + bottom) * h4 / 2, "cm²")
				q["visual"] = {"kind": "shape", "shape": "trapezoid", "a": bottom, "b": top, "h": h4}
				q["hints"] = ["사다리꼴 넓이 = (윗변 + 아랫변) × 높이 ÷ 2", "(%d + %d) × %d ÷ 2" % [top, bottom, h4]]
				q["explanation"] = "사다리꼴 두 개를 붙이면 평행사변형이 되므로 (윗변 + 아랫변) × 높이 ÷ 2 = (%d + %d) × %d ÷ 2 = %d (cm²) 이에요." % [top, bottom, h4, (top + bottom) * h4 / 2]
	return q


static func _mixed(d: int, rng: RandomNumberGenerator) -> Dictionary:
	var q: Dictionary
	match d:
		1:
			var a := rng.randi_range(2, 20)
			var b := rng.randi_range(2, 9)
			var c := rng.randi_range(2, 9)
			q = _num("%d + %d × %d = ?" % [a, b, c], a + b * c)
			q["hints"] = ["곱셈을 덧셈보다 먼저 계산해요.", "%d × %d 부터 구해요." % [b, c]]
			q["explanation"] = "곱셈을 먼저 해요. %d × %d = %d, 그다음 %d + %d = %d 이에요." % [b, c, b * c, a, b * c, a + b * c]
		2:
			var a2 := rng.randi_range(2, 12)
			var b2 := rng.randi_range(2, 12)
			var c2 := rng.randi_range(2, 6)
			var d2 := rng.randi_range(1, (a2 + b2) * c2 - 1)
			var r2 := (a2 + b2) * c2 - d2
			q = _num("(%d + %d) × %d - %d = ?" % [a2, b2, c2, d2], r2)
			q["hints"] = ["괄호 안을 가장 먼저 계산해요.", "그다음 곱셈, 마지막에 뺄셈이에요."]
			q["explanation"] = "괄호 먼저 %d + %d = %d, 다음 곱셈 %d × %d = %d, 마지막 뺄셈 %d - %d = %d 이에요." % [a2, b2, a2 + b2, a2 + b2, c2, (a2 + b2) * c2, (a2 + b2) * c2, d2, r2]
		_:
			var dd := rng.randi_range(2, 6)
			var a3 := dd * rng.randi_range(1, 5)
			var c3 := rng.randi_range(1, 9)
			var b3 := c3 + rng.randi_range(1, 9)
			var r3 := a3 * (b3 - c3) / dd
			q = _num("%d × (%d - %d) ÷ %d = ?" % [a3, b3, c3, dd], r3)
			q["hints"] = ["괄호 → 곱셈·나눗셈(앞에서부터) 순서예요.", "%d - %d 부터 계산해요." % [b3, c3]]
			q["explanation"] = "괄호 먼저 %d - %d = %d, 다음 앞에서부터 %d × %d = %d, %d ÷ %d = %d 이에요." % [b3, c3, b3 - c3, a3, b3 - c3, a3 * (b3 - c3), a3 * (b3 - c3), dd, r3]
	return q
