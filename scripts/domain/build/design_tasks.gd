class_name DesignTasks
extends RefCounted
## Q5(PLAN_Q): 내 땅 설계 과제. 배운 것(넓이·덧셈·곱셈·규칙·대칭)을 블록으로 지어 보고 칸을 세어 확인한다.
## 확인은 "마지막에 놓은 블록"과 같은 종류로 이어진 블록 덩어리(위·아래·앞·뒤·옆, 최대 CAP칸)를 센다.
## 땅과 이어져 너무 큰 덩어리(풀·흙 같은 땅 블록)는 셀 수 없다고 알려 준다.
## 자동 로드에 기대지 않는다(블록 읽기는 Callable로 받는다). 시험에서 바로 부른다.

const CAP := 200

## id, 이름, 할 일, 관련 공부 주제, 도감 카드
const TASKS := [
	{"id": "area12", "title": "넓이 12칸 텃밭", "goal": "한 층으로 깐 네모 밭의 넓이가 12칸이 되게 만들어요.", "topic": "m3_area", "codex": "cx_design_area12"},
	{"id": "fence16", "title": "블록 16개 울타리", "goal": "한 층 높이 울타리로 네모 마당을 빙 둘러요. 블록은 16개, 안은 비워요.", "topic": "m1_addsub", "codex": "cx_design_fence16"},
	{"id": "tower20", "title": "블록 20개로 탑", "goal": "블록 20개를 써서 높이 5칸 이상인 탑을 쌓아요.", "topic": "m1_multable", "codex": "cx_design_tower20"},
	{"id": "box24", "title": "24칸 직육면체 상자", "goal": "속이 꽉 찬 상자 모양을 만들어요. 가로 × 세로 × 높이가 24칸이에요.", "topic": "m1_multable", "codex": "cx_design_box24"},
	{"id": "stairs5", "title": "한 칸씩 높아지는 계단", "goal": "높이가 1, 2, 3, 4, 5칸으로 한 칸씩 높아지는 계단 5단을 만들어요.", "topic": "m1_pattern", "codex": "cx_design_stairs5"},
	{"id": "mirror", "title": "좌우가 같은 문 있는 벽", "goal": "한 줄 두께 벽(가로 5칸 이상, 높이 3칸 이상)에 2칸 높이 문을 내고, 왼쪽과 오른쪽을 똑같이 만들어요.", "topic": "w2_pattern", "codex": "cx_design_mirror"},
]


static func ids() -> Array:
	var out: Array = []
	for t in TASKS:
		out.append(String(t["id"]))
	return out


static func task(id: String) -> Dictionary:
	for t in TASKS:
		if String(t["id"]) == id:
			return t
	return {}


## 이어진 같은 블록 덩어리. {"cells": [Vector3i], "too_big": bool, "kind": 블록 번호}
static func component(get_block: Callable, start: Vector3i) -> Dictionary:
	var kind := int(get_block.call(start))
	if kind == 0:
		return {"cells": [], "too_big": false, "kind": 0}
	var seen := {start: true}
	var queue: Array = [start]
	var cells: Array = []
	var dirs := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
	while not queue.is_empty():
		var p: Vector3i = queue.pop_back()
		cells.append(p)
		if cells.size() > CAP:
			return {"cells": [], "too_big": true, "kind": kind}
		for d in dirs:
			var n: Vector3i = p + d
			if seen.has(n):
				continue
			seen[n] = true
			if int(get_block.call(n)) == kind:
				queue.append(n)
	return {"cells": cells, "too_big": false, "kind": kind}


static func _bounds(cells: Array) -> Dictionary:
	var lo: Vector3i = cells[0]
	var hi: Vector3i = cells[0]
	for c in cells:
		var p: Vector3i = c
		lo = Vector3i(mini(lo.x, p.x), mini(lo.y, p.y), mini(lo.z, p.z))
		hi = Vector3i(maxi(hi.x, p.x), maxi(hi.y, p.y), maxi(hi.z, p.z))
	return {"lo": lo, "hi": hi, "size": hi - lo + Vector3i.ONE}


static func _set_of(cells: Array) -> Dictionary:
	var s := {}
	for c in cells:
		s[c] = true
	return s


## 판정. {"ok": bool, "text": 아이에게 보일 한두 문장}
static func judge(id: String, get_block: Callable, start: Variant) -> Dictionary:
	if task(id).is_empty():
		return {"ok": false, "text": "고른 설계 과제가 없어요."}
	if start == null:
		return {"ok": false, "text": "블록을 놓은 다음 확인해요. 마지막에 놓은 블록이 있는 모양을 세어요."}
	var comp := component(get_block, start as Vector3i)
	if bool(comp["too_big"]):
		return {"ok": false, "text": "땅과 이어진 블록이라 셀 수 없어요. 땅과 다른 블록으로 만들어 보세요."}
	var cells: Array = comp["cells"]
	if cells.is_empty():
		return {"ok": false, "text": "마지막에 놓은 블록이 없어졌어요. 블록을 하나 더 놓고 확인해요."}
	var b := _bounds(cells)
	match id:
		"area12":
			return _judge_area(cells, b)
		"fence16":
			return _judge_fence(cells, b)
		"tower20":
			return _judge_tower(cells, b)
		"box24":
			return _judge_box(cells, b)
		"stairs5":
			return _judge_stairs(cells, b)
		"mirror":
			return _judge_mirror(cells, b)
	return {"ok": false, "text": "고른 설계 과제가 없어요."}


static func _judge_area(cells: Array, b: Dictionary) -> Dictionary:
	var s: Vector3i = b["size"]
	if s.y != 1:
		return {"ok": false, "text": "밭은 한 층으로 깔아요. 지금은 높이가 %d칸이에요." % s.y}
	var w := s.x
	var d := s.z
	if cells.size() != w * d:
		return {"ok": false, "text": "블록 %d개가 네모를 다 채우지 못했어요. 가로 %d, 세로 %d 네모에 빈 칸이 %d개 있어요." % [cells.size(), w, d, w * d - cells.size()]}
	if w * d != 12:
		return {"ok": false, "text": "가로 %d × 세로 %d = %d칸이에요. 넓이가 12칸이 되게 바꿔 봐요." % [w, d, w * d]}
	return {"ok": true, "text": "가로 %d × 세로 %d = 12칸! 넓이 12칸 텃밭이에요." % [w, d]}


static func _judge_fence(cells: Array, b: Dictionary) -> Dictionary:
	var s: Vector3i = b["size"]
	if s.y != 1:
		return {"ok": false, "text": "울타리는 한 층 높이로 둘러요. 지금은 높이가 %d칸이에요." % s.y}
	if s.x < 3 or s.z < 3:
		return {"ok": false, "text": "가운데에 빈 마당이 생기게 네모로 둘러요."}
	var lo: Vector3i = b["lo"]
	var filled := _set_of(cells)
	var gaps := 0
	var inside := 0
	for x in s.x:
		for z in s.z:
			var p := lo + Vector3i(x, 0, z)
			var edge := x == 0 or z == 0 or x == s.x - 1 or z == s.z - 1
			if edge and not filled.has(p):
				gaps += 1
			elif not edge and filled.has(p):
				inside += 1
	if gaps > 0:
		return {"ok": false, "text": "울타리에 빈 곳이 %d칸 있어요. 빙 둘러 이어 주세요." % gaps}
	if inside > 0:
		return {"ok": false, "text": "울타리 안에 블록이 %d개 있어요. 마당은 비워요." % inside}
	if cells.size() != 16:
		return {"ok": false, "text": "울타리 블록이 %d개예요. 가로 %d, 세로 %d로 둘렀어요. 16개가 되게 바꿔 봐요." % [cells.size(), s.x, s.z]}
	return {"ok": true, "text": "블록 16개로 가로 %d, 세로 %d 마당을 빙 둘렀어요!" % [s.x, s.z]}


static func _judge_tower(cells: Array, b: Dictionary) -> Dictionary:
	var s: Vector3i = b["size"]
	if cells.size() != 20:
		return {"ok": false, "text": "탑의 블록이 %d개예요. 20개가 되게 바꿔 봐요." % cells.size()}
	if s.y < 5:
		return {"ok": false, "text": "블록은 20개인데 높이가 %d칸이에요. 5칸 이상 쌓아 봐요." % s.y}
	return {"ok": true, "text": "블록 20개, 높이 %d칸 탑을 쌓았어요!" % s.y}


static func _judge_box(cells: Array, b: Dictionary) -> Dictionary:
	var s: Vector3i = b["size"]
	var v := s.x * s.y * s.z
	if s.x < 2 or s.y < 2 or s.z < 2:
		return {"ok": false, "text": "가로, 세로, 높이가 모두 2칸 이상인 상자를 만들어요."}
	if cells.size() != v:
		return {"ok": false, "text": "상자 속에 빈 칸이 %d개 있어요. 꽉 채워 주세요." % (v - cells.size())}
	if v != 24:
		return {"ok": false, "text": "가로 %d × 세로 %d × 높이 %d = %d칸이에요. 24칸이 되게 바꿔 봐요." % [s.x, s.z, s.y, v]}
	return {"ok": true, "text": "가로 %d × 세로 %d × 높이 %d = 24칸! 직육면체 상자예요." % [s.x, s.z, s.y]}


## 계단: x 또는 z 방향으로 다섯 줄, 줄마다 바닥부터 꽉 찬 높이가 1, 2, 3, 4, 5(거꾸로도 됨).
## 폭이 넓은 계단도 되게 두 방향을 다 보고, 하나라도 맞으면 통과. 둘 다 틀리면 긴 쪽 방향의 안내를 보인다.
static func _judge_stairs(cells: Array, b: Dictionary) -> Dictionary:
	var s: Vector3i = b["size"]
	var first := s.x >= s.z
	var r := _stairs_along(cells, b, first)
	if bool(r["ok"]):
		return r
	var r2 := _stairs_along(cells, b, not first)
	return r2 if bool(r2["ok"]) else r


static func _stairs_along(cells: Array, b: Dictionary, along_x: bool) -> Dictionary:
	var s: Vector3i = b["size"]
	var lo: Vector3i = b["lo"]
	var length := s.x if along_x else s.z
	var width := s.z if along_x else s.x
	if length != 5:
		return {"ok": false, "text": "계단은 5단이에요. 지금은 %d단이에요." % length}
	var filled := _set_of(cells)
	var heights: Array = []
	for i in length:
		var col_h := -1
		for c in width:
			var h := 0
			while h < s.y:
				var p := lo + (Vector3i(i, h, c) if along_x else Vector3i(c, h, i))
				if not filled.has(p):
					break
				h += 1
			# 위에 떠 있는 블록이 있으면 꽉 찬 줄이 아니다
			for y in range(h, s.y):
				var q := lo + (Vector3i(i, y, c) if along_x else Vector3i(c, y, i))
				if filled.has(q):
					return {"ok": false, "text": "계단 아래가 비어 있어요. 단마다 바닥부터 쌓아요."}
			if col_h == -1:
				col_h = h
			elif col_h != h:
				return {"ok": false, "text": "같은 단은 높이가 같아야 해요."}
		heights.append(col_h)
	var up := [1, 2, 3, 4, 5]
	var down := [5, 4, 3, 2, 1]
	if heights != up and heights != down:
		return {"ok": false, "text": "단 높이가 %s예요. 1, 2, 3, 4, 5처럼 한 칸씩 높아지게 바꿔 봐요." % ", ".join(PackedStringArray(heights.map(func(h): return str(h))))}
	return {"ok": true, "text": "1, 2, 3, 4, 5! 한 칸씩 높아지는 규칙 계단이에요. 블록은 모두 %d개예요." % cells.size()}


## 대칭 벽: 한 줄 두께, 가로 5칸 이상, 높이 3칸 이상, 아래에 2칸 높이 문 구멍, 왼쪽·오른쪽이 같다
static func _judge_mirror(cells: Array, b: Dictionary) -> Dictionary:
	var s: Vector3i = b["size"]
	var lo: Vector3i = b["lo"]
	if s.x != 1 and s.z != 1:
		return {"ok": false, "text": "벽은 한 줄 두께로 세워요."}
	var along_x := s.z == 1 and s.x >= s.z
	var w := s.x if along_x else s.z
	if w < 5 or s.y < 3:
		return {"ok": false, "text": "벽을 가로 5칸 이상, 높이 3칸 이상으로 세워요. 지금은 가로 %d, 높이 %d칸이에요." % [w, s.y]}
	var filled := _set_of(cells)
	var at := func(i: int, y: int) -> bool:
		return filled.has(lo + (Vector3i(i, y, 0) if along_x else Vector3i(0, y, i)))
	for y in s.y:
		for i in w / 2:
			if at.call(i, y) != at.call(w - 1 - i, y):
				return {"ok": false, "text": "아래에서 %d번째 줄의 왼쪽과 오른쪽이 달라요." % (y + 1)}
	# 문: 양 끝 열이 아닌 곳에 아래 2칸이 비고, 바로 위(문틀)는 막혀 있어야 한다
	var door := false
	for i in range(1, w - 1):
		if not at.call(i, 0) and not at.call(i, 1) and at.call(i, 2):
			door = true
	if not door:
		return {"ok": false, "text": "좌우는 같아요. 양 끝이 아닌 곳 아래에 2칸 높이 문을 내고 문 위는 막아 봐요."}
	return {"ok": true, "text": "가운데를 접으면 꼭 맞는 대칭 벽이에요. 문도 있어요!"}
