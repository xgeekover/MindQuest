class_name ReviewForest
## LandData.top_y는 그 칸 기둥에서 설 수 있는 높이(맨 위 블록 바로 위)를 준다.
extends RefCounted
## Q5(PLAN_Q): 복습 숲. 모험 지도에 매일 바뀌는 작은 섬 하나.
##  - 흐림이 수 = 오늘 복습할 문항 수(최소 MIN, 최대 MAX). 복습이 모자라면 지난 주제 섞기로 채운다.
##  - 섬은 공방 섬 형식(ADR-023, MakerMap)으로 그 자리에서 만든다. 지형 3종(숲길·언덕 숲·연못 숲)을 날짜로 돌려 쓴다.
##  - 결과는 시설 판과 같은 복습 상자 규칙(ADR-025)을 따른다(Learning.submit_one이 기록).
## 이 파일은 계산만 한다(세이브·화면을 바꾸지 않음).

const RUN_ID := "review_forest"
const MIN := 3
const MAX := 8
const SIZE := 32
const LINE_Z := 16
const TEMPLATES := ["숲길", "언덕 숲", "연못 숲"]


## 오늘 숲 계획. due_keys: 오늘 복습할 항목 열쇠(오래된 것부터), played_topics: 지금까지 푼 주제(채우기용).
## 돌려주는 값 {day, template, review_keys(최대 MAX), filler_topics, enemies(MIN~MAX)}
static func plan(day: String, due_keys: Array, played_topics: Array) -> Dictionary:
	var keys: Array = due_keys.slice(0, MAX)
	var n := clampi(keys.size(), MIN, MAX)
	var filler: Array = []
	for t in played_topics:
		if not filler.has(t):
			filler.append(t)
	return {"day": day, "template": template_of(day), "review_keys": keys, "filler_topics": filler, "enemies": n}


## 날짜로 고르는 지형(같은 날은 늘 같은 섬)
static func template_of(day: String) -> int:
	return absi(hash(day)) % TEMPLATES.size()


## 흐림이 자리(시작 → 도착 길을 따라 고르게, 위아래로 조금씩 엇갈림)
static func enemy_cells(n: int) -> Array:
	var out: Array = []
	var cnt := clampi(n, 1, MAX)
	for i in cnt:
		var x := 7 + int(round(float(i) * 19.0 / maxf(1.0, float(cnt - 1)))) if cnt > 1 else 16
		var z: int = LINE_Z + int([0, -2, 2, -1, 1, -3, 3, 0][i % 8])
		out.append(Vector2i(x, z))
	return out


## 공방 섬 형식의 지도. 지형·나무·시작·도착·흐림이(n마리)를 놓는다.
static func build_map(day: String, n: int, types: BlockTypes) -> MakerMap:
	var t := template_of(day)
	var m := MakerMap.blank(SIZE, MakerCatalog.GROUND_HILLS if t == 1 else MakerCatalog.GROUND_FLAT, types)
	m.subject = 3
	m.cleared = true
	var leaves := types.num_of("leaves")
	var log := types.num_of("log")
	var flower := types.num_of("flower_pink")
	var flower2 := types.num_of("flower_yellow")
	if t == 2:
		MakerMap._pond(m, Vector2i(16, 7), 4, types)
		MakerMap._pond(m, Vector2i(18, 26), 3, types)
	# 길 양옆 나무(길 줄에서 5칸 이상 떨어진 곳)
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(hash(day + "trees"))
	for i in 14:
		var x := rng.randi_range(2, SIZE - 3)
		var z := rng.randi_range(2, SIZE - 3)
		if absi(z - LINE_Z) < 5:
			continue
		var land := m.to_land(types)
		var y := land.top_y(x, z, MakerCatalog.HEIGHT)
		if y <= 1 or m.get_block(Vector3i(x, y - 1, z)) != types.num_of("grass"):
			continue   # 잔디 위에만(물·다른 나무 잎 위에는 심지 않음)
		for h in 3:
			m.set_block(Vector3i(x, y + h, z), log)
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				for dy in range(3, 5):
					if m.get_block(Vector3i(x + dx, y + dy, z + dz)) == 0:
						m.set_block(Vector3i(x + dx, y + dy, z + dz), leaves)
	for i in 10:
		var fx := rng.randi_range(3, SIZE - 4)
		var fz := LINE_Z + (rng.randi_range(3, 5) * (1 if rng.randf() < 0.5 else -1))
		var fl := m.to_land(types)
		var fy := fl.top_y(fx, fz, MakerCatalog.HEIGHT)
		if fy > 1 and m.get_block(Vector3i(fx, fy, fz)) == 0 and m.get_block(Vector3i(fx, fy - 1, fz)) == types.num_of("grass"):
			m.set_block(Vector3i(fx, fy, fz), flower if i % 2 == 0 else flower2)
	var land2 := m.to_land(types)
	var pieces: Array = []
	pieces.append({"k": MakerCatalog.P_START, "a": [3, land2.top_y(3, LINE_Z, MakerCatalog.HEIGHT), LINE_Z]})
	var cells := enemy_cells(n)
	for i in cells.size():
		var c: Vector2i = cells[i]
		var y := land2.top_y(c.x, c.y, MakerCatalog.HEIGHT)
		pieces.append({"k": MakerCatalog.P_ENEMY, "n": i % MakerCatalog.ENEMY_KINDS.size(), "a": [c.x, y, c.y], "b": [c.x, y, c.y]})
	pieces.append({"k": MakerCatalog.P_GOAL, "a": [29, land2.top_y(29, LINE_Z, MakerCatalog.HEIGHT), LINE_Z]})
	m.pieces = pieces
	return m
