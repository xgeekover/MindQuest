class_name QuestionPicker
extends RefCounted
## 문항 은행에서 적응형 level에 맞는 문항을 고른다.
## 1단계: 최근에 나오지 않은 문항 중에서 level과 같은 난이도 → 인접 난이도 순으로 무작위로 뽑는다.
## 2단계: 그래도 모자라면(은행을 거의 다 본 경우) 최근 문항도 허용하되,
##        가장 오래전에 본 문항부터 고른다. 같은 문항이 연달아 나오지 않고 카드 더미처럼 돈다.
## recent_ids는 최근 것이 앞에 오는 순서(Game.recent_question_ids)다.


static func pick(bank: Array, level: int, recent_ids: Array, count: int, rng: RandomNumberGenerator) -> Array:
	var result: Array = []
	var used := {}
	# 최근 순위: 0 = 방금 본 문항. 목록에 없으면 본 적 없는 문항이다.
	var rank := {}
	for i in recent_ids.size():
		var rid := String(recent_ids[i])
		if not rank.has(rid):
			rank[rid] = i
	var fresh_tiers := [[level], [level - 1, level + 1], [level - 2, level + 2]]
	var reuse_tiers := [[level, level - 1, level + 1], [level - 2, level + 2]]
	for allow_recent in [false, true]:
		var tiers: Array = reuse_tiers if allow_recent else fresh_tiers
		for tier in tiers:
			var pool: Array = []
			for q in bank:
				var qid := String(q["id"])
				if used.has(qid):
					continue
				if not allow_recent and rank.has(qid):
					continue
				if int(q.get("difficulty", 1)) in tier:
					pool.append(q)
			_shuffle(pool, rng)
			if allow_recent:
				_sort_oldest_first(pool, rank)
			for q in pool:
				if result.size() >= count:
					return result
				result.append(q)
				used[String(q["id"])] = true
	return result


## 오래전에 본 문항(순위 숫자가 큰 것)이 앞으로 오게 정렬한다.
## 안정 정렬(삽입 정렬)이라 섞은 뒤 부르면 순위가 같은 문항은 무작위 순서가 남는다. 풀은 수십 개라 충분히 빠르다.
static func _sort_oldest_first(pool: Array, rank: Dictionary) -> void:
	for i in range(1, pool.size()):
		var cur = pool[i]
		var key := int(rank.get(String(cur["id"]), 1 << 30))
		var j := i - 1
		while j >= 0 and int(rank.get(String(pool[j]["id"]), 1 << 30)) < key:
			pool[j + 1] = pool[j]
			j -= 1
		pool[j + 1] = cur


static func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = arr[i]
		arr[i] = arr[j]
		arr[j] = t


static func shuffled(arr: Array, rng: RandomNumberGenerator) -> Array:
	var copy := arr.duplicate()
	_shuffle(copy, rng)
	return copy


## Q7(재검토 2회차): 틀린 문제와 같은 지식을 묻는 문항 찾기. 문제 글 + 정답 글의 두 글자 묶음이 얼마나 겹치는지(0~1).
## 대괄호 안의 지문 표시는 빼고 본다. 은행 문항은 작성 규칙상 answer가 정답 보기 번호다.
const SIMILAR_MIN := 0.12


static func _key_text(q: Dictionary) -> String:
	var t := String(q.get("prompt", ""))
	if String(q.get("type", "")) == "choice":
		var ch: Array = q.get("choices", [])
		var a := int(q.get("answer", -1)) if typeof(q.get("answer")) in [TYPE_INT, TYPE_FLOAT] else -1
		if a >= 0 and a < ch.size():
			t += " " + String(ch[a])
	return t


static func _bigrams(s: String) -> Dictionary:
	var rx := RegEx.create_from_string("\\[[^\\]]*\\]")
	s = rx.sub(s, "", true)
	var keep := ""
	for i in s.length():
		var c := s.substr(i, 1)
		var u := s.unicode_at(i)
		if (u >= 0xAC00 and u < 0xAC00 + 11172) or c.is_valid_int() or (c.to_lower() != c.to_upper()):
			keep += c
	var out := {}
	for i in keep.length() - 1:
		out[keep.substr(i, 2)] = true
	return out


static func similarity(a: Dictionary, b: Dictionary) -> float:
	var x := _bigrams(_key_text(a))
	var y := _bigrams(_key_text(b))
	if x.is_empty() or y.is_empty():
		return 0.0
	var inter := 0
	for k in x:
		if y.has(k):
			inter += 1
	return float(inter) / float(x.size() + y.size() - inter)


## bank에서 q와 가장 비슷한 문항(exclude id는 뺌). SIMILAR_MIN보다 낮으면 빈 사전.
static func most_similar(q: Dictionary, bank: Array, exclude: Dictionary) -> Dictionary:
	var best := {}
	var best_s := SIMILAR_MIN
	for c in bank:
		var cid := String(c.get("id", ""))
		if cid == String(q.get("id", "")) or exclude.has(cid):
			continue
		var s := similarity(q, c)
		if s >= best_s:
			best_s = s
			best = c
	return best
