extends "res://tests/test_case.gd"
## Q5(PLAN_Q): 내 땅 설계 과제 판정(칸 세기)과 세이브 기록.

const K := 5   # 지은 블록 번호(땅은 1)

var blocks := {}


func _block(p: Vector3i) -> int:
	if blocks.has(p):
		return int(blocks[p])
	return 1 if p.y < 0 else 0


func _put(cells: Array, kind: int = K) -> void:
	for c in cells:
		blocks[c] = kind


func _rect(w: int, d: int, y: int = 0) -> Array:
	var out: Array = []
	for x in w:
		for z in d:
			out.append(Vector3i(x, y, z))
	return out


func _judge(id: String, start) -> Dictionary:
	return DesignTasks.judge(id, _block, start)


func test_task_table() -> void:
	eq(DesignTasks.TASKS.size(), 6, "과제 6가지")
	for t in DesignTasks.TASKS:
		ok(not Content.codex_entry(String(t["codex"])).is_empty(), "도감 카드 있음: " + String(t["codex"]))
		ok(not Content.topic(String(t["topic"])).is_empty(), "같이 배우는 주제 있음: " + String(t["topic"]))
	ok(DesignTasks.task("없음").is_empty(), "모르는 id")


func test_guards() -> void:
	blocks = {}
	ok(not bool(_judge("area12", null)["ok"]), "놓은 블록이 없으면 안 됨")
	ok(not bool(_judge("없는과제", Vector3i.ZERO)["ok"]), "모르는 과제")
	ok(String(_judge("area12", Vector3i(0, 0, 0))["text"]).contains("없어졌"), "빈 칸이면 다시 놓으라고")
	var big := _judge("area12", Vector3i(0, -1, 0))
	ok(not bool(big["ok"]) and String(big["text"]).contains("땅과 이어진"), "땅 블록은 셀 수 없음")


func test_area12() -> void:
	blocks = {}
	_put(_rect(4, 3))
	var r := _judge("area12", Vector3i(1, 0, 1))
	ok(bool(r["ok"]), String(r["text"]))
	ok(String(r["text"]).contains("4 × 세로 3"), "가로·세로 곱을 보여 줌")
	blocks = {}
	_put(_rect(3, 3))
	r = _judge("area12", Vector3i(0, 0, 0))
	ok(not bool(r["ok"]) and String(r["text"]).contains("9칸"), "3 × 3 = 9: " + String(r["text"]))
	blocks = {}
	_put(_rect(4, 3))
	blocks.erase(Vector3i(1, 0, 1))
	r = _judge("area12", Vector3i(0, 0, 0))
	ok(not bool(r["ok"]) and String(r["text"]).contains("빈 칸이 1개"), "빈 칸: " + String(r["text"]))


func test_fence16() -> void:
	blocks = {}
	var ring: Array = []
	for c in _rect(5, 5):
		var p: Vector3i = c
		if p.x == 0 or p.z == 0 or p.x == 4 or p.z == 4:
			ring.append(p)
	_put(ring)
	var r := _judge("fence16", Vector3i(0, 0, 0))
	ok(bool(r["ok"]), String(r["text"]))
	blocks[Vector3i(1, 0, 2)] = K
	r = _judge("fence16", Vector3i(0, 0, 0))
	ok(not bool(r["ok"]) and String(r["text"]).contains("안에"), "안을 채우면 안 됨")
	blocks.erase(Vector3i(1, 0, 2))
	blocks.erase(Vector3i(2, 0, 0))
	r = _judge("fence16", Vector3i(0, 0, 4))
	ok(not bool(r["ok"]) and String(r["text"]).contains("빈 곳"), "끊긴 울타리: " + String(r["text"]))


func test_tower20() -> void:
	blocks = {}
	for y in 5:
		_put(_rect(2, 2, y))
	var r := _judge("tower20", Vector3i(0, 4, 0))
	ok(bool(r["ok"]), String(r["text"]))
	blocks = {}
	for y in 2:
		_put(_rect(5, 2, y))
	r = _judge("tower20", Vector3i(0, 0, 0))
	ok(not bool(r["ok"]) and String(r["text"]).contains("높이가 2칸"), "낮은 탑: " + String(r["text"]))


func test_box24() -> void:
	blocks = {}
	for y in 4:
		_put(_rect(2, 3, y))
	var r := _judge("box24", Vector3i(1, 2, 1))
	ok(bool(r["ok"]), String(r["text"]))
	blocks.erase(Vector3i(0, 0, 0))
	r = _judge("box24", Vector3i(1, 2, 1))
	ok(not bool(r["ok"]) and String(r["text"]).contains("빈 칸이 1개"), "꽉 차지 않음: " + String(r["text"]))


func test_stairs5() -> void:
	blocks = {}
	for x in 5:
		for y in x + 1:
			blocks[Vector3i(x, y, 0)] = K
	var r := _judge("stairs5", Vector3i(4, 4, 0))
	ok(bool(r["ok"]), String(r["text"]))
	ok(String(r["text"]).contains("15개"), "블록 수 15")
	blocks.erase(Vector3i(2, 2, 0))
	r = _judge("stairs5", Vector3i(4, 4, 0))
	ok(not bool(r["ok"]) and String(r["text"]).contains("1, 2, 2, 4, 5"), "규칙이 깨짐: " + String(r["text"]))
	# 폭이 넓은 계단(z 방향으로 오르고 x 방향으로 5칸, 6칸 넓이)도 통과(리뷰)
	for wide in [5, 6]:
		blocks = {}
		for z in 5:
			for y in z + 1:
				for x in wide:
					blocks[Vector3i(x, y, z)] = K
		r = _judge("stairs5", Vector3i(0, 0, 0))
		ok(bool(r["ok"]), "폭 %d 계단: %s" % [wide, String(r["text"])])


func test_mirror() -> void:
	blocks = {}
	for x in 5:
		for y in 3:
			if not (x == 2 and y < 2):
				blocks[Vector3i(x, y, 0)] = K
	var r := _judge("mirror", Vector3i(0, 2, 0))
	ok(bool(r["ok"]), String(r["text"]))
	blocks.erase(Vector3i(0, 2, 0))
	r = _judge("mirror", Vector3i(4, 2, 0))
	ok(not bool(r["ok"]) and String(r["text"]).contains("3번째 줄"), "좌우가 다름: " + String(r["text"]))
	blocks[Vector3i(0, 2, 0)] = K
	blocks[Vector3i(2, 0, 0)] = K
	blocks[Vector3i(2, 1, 0)] = K
	r = _judge("mirror", Vector3i(4, 2, 0))
	ok(not bool(r["ok"]) and String(r["text"]).contains("문"), "문이 없음: " + String(r["text"]))
	# 양 끝 열 아래가 빈 것은 문이 아니다(리뷰)
	blocks = {}
	for x in 5:
		for y in 3:
			if not ((x == 0 or x == 4) and y < 2):
				blocks[Vector3i(x, y, 0)] = K
	r = _judge("mirror", Vector3i(2, 2, 0))
	ok(not bool(r["ok"]) and String(r["text"]).contains("문"), "끝 열 구멍은 문이 아님: " + String(r["text"]))
	# z 방향 벽도 된다
	blocks = {}
	for z in 5:
		for y in 3:
			if not (z == 2 and y < 2):
				blocks[Vector3i(0, y, z)] = K
	ok(bool(_judge("mirror", Vector3i(0, 2, 0))["ok"]), "z 방향 벽")


func test_slice_design_state() -> void:
	var old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_design_q5")
	Game.repository.delete_slot(1)
	Game.new_profile(1, "설계", 1, {}, 1)
	var b := Game.state.build
	eq(b.design_now(), "", "처음엔 고른 과제 없음")
	eq(b.design_done(), [], "끝낸 과제 없음")
	ok(not Game.state.doc.has("build") or not (Game.state.doc["build"] as Dictionary).has("design"), "읽기만으로 키를 만들지 않음")
	b.set_design_now("tower20")
	eq(b.design_now(), "tower20", "고름")
	ok(b.mark_design_done("tower20"), "처음 끝냄")
	ok(not b.mark_design_done("tower20"), "두 번째는 처음이 아님")
	eq(b.design_done(), ["tower20"], "끝낸 과제")
	# 망가진 값
	Game.state.doc["build"]["design"] = {"now": 7, "done": [1, "box24", "box24", null]}
	eq(b.design_now(), "", "글자가 아니면 없음으로")
	eq(b.design_done(), ["box24"], "글자만, 한 번씩")
	Game.state.doc["build"]["design"] = "망가짐"
	eq(b.design_now(), "", "사전이 아니면 없음으로")
	ok(b.mark_design_done("area12"), "망가진 값 위에도 다시 적음")
	eq(b.design_done(), ["area12"], "다시 적힘")
	Game.state.doc["build"]["design"]["done"].append({"new": 1})
	ok(b.mark_design_done("box24"), "새로 끝냄")
	eq((Game.state.doc["build"]["design"]["done"] as Array).size(), 3, "새 버전 값도 지우지 않고 덧붙임")
	eq(b.design_done(), ["area12", "box24"], "읽을 때는 글자만")
	Game.state.doc["build"]["design"]["later"] = {"x": 1}
	b.set_design_now("mirror")
	ok((Game.state.doc["build"]["design"] as Dictionary).has("later"), "모르는 하위 키는 지우지 않음")
	ok(Game.save_now(), "저장")
	Game.unload()
	ok(Game.load_profile(1), "다시 읽기")
	eq(Game.state.build.design_now(), "mirror", "저장 뒤 고른 과제")
	eq(Game.state.build.design_done(), ["area12", "box24"], "저장 뒤 끝낸 과제")
	Game.unload()
	Game.repository.delete_slot(1)
	Game.repository = old_repo
