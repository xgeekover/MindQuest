class_name BuildBag
extends RefCounted
## 블록 가방 규칙(W2, OD-W04 B "주운 만큼만", docs/world3d/02 §5.1).
## 가방은 {블록 id: 개수} Dictionary(세이브 build.bag). 한 칸 9,999개까지, 넘는 만큼은 받지 않는다.

const MAX_STACK := 9999


static func count(bag: Dictionary, id: String) -> int:
	return int(bag.get(id, 0))


## 넣은 개수(가방이 꽉 차면 일부만).
static func add(bag: Dictionary, id: String, n: int = 1) -> int:
	if id == "" or n <= 0:
		return 0
	var have := count(bag, id)
	var put := mini(n, MAX_STACK - have)
	if put <= 0:
		return 0
	bag[id] = have + put
	return put


static func can_take(bag: Dictionary, id: String, n: int = 1) -> bool:
	return n > 0 and count(bag, id) >= n


static func take(bag: Dictionary, id: String, n: int = 1) -> bool:
	if not can_take(bag, id, n):
		return false
	var left := count(bag, id) - n
	if left <= 0:
		bag.erase(id)
	else:
		bag[id] = left
	return true


## 세이브에서 읽은 가방을 안전한 모양으로(모르는 값·음수·너무 큰 값 정리). 모르는 블록 id는 지우지 않는다(옛·새 버전 오가기).
static func sanitize(raw) -> Dictionary:
	var out := {}
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	for k in raw.keys():
		var v = raw[k]
		if typeof(v) in [TYPE_INT, TYPE_FLOAT]:
			var n := clampi(int(v), 0, MAX_STACK)
			if n > 0:
				out[String(k)] = n
	return out


## 가방 Dictionary를 그 자리에서 정리한다(같은 사전을 계속 쓰게, 다른 곳이 들고 있는 참조가 끊기지 않음).
static func sanitize_in_place(bag: Dictionary) -> void:
	for k in bag.keys():
		var v = bag[k]
		if typeof(k) != TYPE_STRING:
			bag.erase(k)
			if typeof(v) in [TYPE_INT, TYPE_FLOAT] and int(v) > 0:
				bag[String(k)] = clampi(int(v), 0, MAX_STACK)
			continue
		if not typeof(v) in [TYPE_INT, TYPE_FLOAT] or int(v) <= 0:
			bag.erase(k)
		else:
			bag[k] = clampi(int(v), 0, MAX_STACK)
