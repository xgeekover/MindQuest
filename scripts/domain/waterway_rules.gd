class_name WaterwayRules
extends RefCounted
## D3 오아시스 물길 잇기 규칙(PLAN_D §4). 격자 칸마다 물길 조각이 있고, 돌려서(90°씩) 샘에서 야자나무까지 물을 잇는다.
## 방향 번호: 0 위(북, -z), 1 오른쪽(동, +x), 2 아래(남, +z), 3 왼쪽(서, -x).
## 조각: "line"(곧은 길, 0회전 = 위·아래), "bend"(굽은 길, 0회전 = 위·오른쪽), "tee"(세 갈래, 0회전 = 위·오른쪽·아래),
##       "cross"(네 갈래), "rock"(바위, 물이 못 지나고 돌릴 수 없음).
## 샘은 왼쪽 바깥에서 (0, src_row) 칸으로 물을 넣고, 야자나무는 오른쪽 바깥에서 (w-1, dst_row) 칸의 오른쪽 길로 받는다.

const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const BASE := {"line": [0, 2], "bend": [0, 1], "tee": [0, 1, 2], "cross": [0, 1, 2, 3], "rock": []}

## 판 셋(쉬움 → 어려움). tiles는 줄마다 "조각:정답 회전" 목록이고, start는 처음 회전(줄마다).
## 정답 회전으로 놓으면 이어지고, 처음 회전으로는 이어지지 않는다(시험으로 확인).
const LEVELS := [
	{"name": "첫 물길", "w": 4, "h": 3, "src": 1, "dst": 1,
		"tiles": [["rock:0", "bend:1", "line:1", "bend:2"],
				["line:1", "bend:3", "line:0", "bend:0"],
				["bend:3", "line:0", "rock:0", "bend:2"]],
		"start": [[0, 0, 0, 3], [0, 0, 1, 3], [3, 1, 0, 1]]},
	{"name": "바위 돌아가기", "w": 5, "h": 4, "src": 0, "dst": 3,
		"tiles": [["line:1", "bend:2", "rock:0", "bend:1", "rock:0"],
				["bend:0", "bend:0", "line:1", "bend:2", "line:0"],
				["rock:0", "bend:0", "line:0", "line:0", "line:1"],
				["bend:0", "line:0", "rock:0", "bend:0", "line:1"]],
		"start": [[0, 1, 0, 3, 0], [0, 3, 0, 3, 0], [0, 0, 1, 1, 0], [1, 0, 0, 3, 0]]},
	{"name": "세 갈래 오아시스", "w": 5, "h": 4, "src": 2, "dst": 0,
		"tiles": [["rock:0", "bend:3", "bend:1", "line:1", "bend:1"],
				["line:0", "rock:0", "bend:2", "bend:1", "bend:3"],
				["line:1", "bend:2", "rock:0", "tee:0", "line:0"],
				["line:1", "bend:0", "line:1", "bend:3", "bend:1"]],
		"start": [[0, 0, 0, 0, 2], [0, 0, 1, 0, 0], [0, 0, 0, 2, 1], [0, 3, 0, 0, 2]]},
]


static func level_count() -> int:
	return LEVELS.size()


static func level(i: int) -> Dictionary:
	return LEVELS[clampi(i, 0, LEVELS.size() - 1)]


static func kind_at(lv: Dictionary, c: Vector2i) -> String:
	return String(String(lv["tiles"][c.y][c.x]).split(":")[0])


static func answer_at(lv: Dictionary, c: Vector2i) -> int:
	return int(String(lv["tiles"][c.y][c.x]).split(":")[1])


static func can_rotate(kind: String) -> bool:
	return kind != "rock" and kind != "cross"


## 이 조각이 rot만큼 돌았을 때 열린 방향들
static func openings(kind: String, rot: int) -> Array:
	var out: Array = []
	for d in BASE.get(kind, []):
		out.append((int(d) + rot) % 4)
	return out


## 처음 회전 격자(판 데이터 복사)
static func start_rots(lv: Dictionary) -> Array:
	var g: Array = []
	for row in lv["start"]:
		g.append(Array(row).duplicate())
	return g


static func answer_rots(lv: Dictionary) -> Array:
	var g: Array = []
	for y in int(lv["h"]):
		var row: Array = []
		for x in int(lv["w"]):
			row.append(answer_at(lv, Vector2i(x, y)))
		g.append(row)
	return g


## 샘에서 물이 닿는 칸들(너비 우선). 두 칸이 서로 마주 보는 길을 열어야 이어진다.
static func flow(lv: Dictionary, rots: Array) -> Dictionary:
	var w := int(lv["w"])
	var h := int(lv["h"])
	var wet := {}
	var s := Vector2i(0, int(lv["src"]))
	if not openings(kind_at(lv, s), int(rots[s.y][s.x])).has(3):
		return wet
	var q: Array = [s]
	wet[s] = true
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		for d in openings(kind_at(lv, c), int(rots[c.y][c.x])):
			var n: Vector2i = c + DIRS[d]
			if n.x < 0 or n.y < 0 or n.x >= w or n.y >= h or wet.has(n):
				continue
			if openings(kind_at(lv, n), int(rots[n.y][n.x])).has((int(d) + 2) % 4):
				wet[n] = true
				q.append(n)
	return wet


static func solved(lv: Dictionary, rots: Array) -> bool:
	var t := Vector2i(int(lv["w"]) - 1, int(lv["dst"]))
	return flow(lv, rots).has(t) and openings(kind_at(lv, t), int(rots[t.y][t.x])).has(1)


## 회전과 상관없이 길이 있을 수 있는지(조각 모양만 보고 샘 → 나무 길을 찾음). 판 데이터 검사용.
static func path_exists(lv: Dictionary) -> bool:
	var w := int(lv["w"])
	var h := int(lv["h"])
	# 상태: (칸, 들어온 방향). 들어온 방향을 열고 나갈 방향을 여는 회전이 있으면 지나갈 수 있다.
	var start := [Vector2i(0, int(lv["src"])), 3]
	var seen := {}
	var q: Array = [start]
	while not q.is_empty():
		var st: Array = q.pop_front()
		var c: Vector2i = st[0]
		var came: int = st[1]
		var key := "%d,%d,%d" % [c.x, c.y, came]
		if seen.has(key):
			continue
		seen[key] = true
		var kind := kind_at(lv, c)
		for out_d in 4:
			if out_d == came:
				continue
			var ok := false
			for r in 4:
				var o := openings(kind, r)
				if o.has(came) and o.has(out_d):
					ok = true
					break
			if not ok:
				continue
			if c == Vector2i(w - 1, int(lv["dst"])) and out_d == 1:
				return true
			var n: Vector2i = c + DIRS[out_d]
			if n.x < 0 or n.y < 0 or n.x >= w or n.y >= h:
				continue
			q.append([n, (out_d + 2) % 4])
	return false
