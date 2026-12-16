class_name QuestionPicker
extends RefCounted
## 문항 은행에서 적응형 level에 맞는 문항을 고른다.
## level과 같은 난이도 우선 → 부족하면 인접 난이도 → 그래도 부족하면 최근 출제 문항 허용.


static func pick(bank: Array, level: int, recent_ids: Array, count: int, rng: RandomNumberGenerator) -> Array:
	var result: Array = []
	var used := {}
	var tiers := [[level], [level - 1, level + 1], [level - 2, level + 2]]
	for allow_recent in [false, true]:
		for tier in tiers:
			var pool: Array = []
			for q in bank:
				var qid := String(q["id"])
				if used.has(qid):
					continue
				if not allow_recent and qid in recent_ids:
					continue
				if int(q.get("difficulty", 1)) in tier:
					pool.append(q)
			_shuffle(pool, rng)
			for q in pool:
				if result.size() >= count:
					return result
				result.append(q)
				used[String(q["id"])] = true
	return result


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
