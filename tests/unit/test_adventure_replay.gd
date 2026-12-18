extends "res://tests/test_case.gd"
## 모험 모드 A1: 입력 녹화 재생(InputReplay)과 도달 검사(Reachability) (T-A1-06).
## 녹화 파일 tests/fixtures/adventure/adv_test_clear.inputs.json은 시험 스테이지를 끝까지 가는 입력이다.

const FIXTURE := "res://tests/fixtures/adventure/adv_test_clear.inputs.json"

var grid: StageGrid
var start: Vector2
var goal: Vector2


func before_all() -> void:
	var d := AdvTestStage.data()
	grid = StageGrid.parse(d["rows"])
	start = grid.cell_to_feet(int(d["spawn"][0]), int(d["spawn"][1]))
	goal = grid.cell_to_feet(int(d["goal"][0]), int(d["goal"][1]))


func _fixture() -> Dictionary:
	var txt := FileAccess.get_file_as_string(FIXTURE)
	var doc = JSON.parse_string(txt)
	return doc if doc is Dictionary else {}


func test_test_stage_is_valid() -> void:
	ok(grid.is_valid(), str(grid.errors))
	ok(grid.width <= StageGrid.MAX_W and grid.height <= StageGrid.MAX_H, "크기 한도")
	var d := AdvTestStage.data()
	var s: Vector2i = Vector2i(int(d["spawn"][0]), int(d["spawn"][1]))
	eq(grid.tile_at(s.x, grid.height - 1 - s.y), StageGrid.EMPTY, "시작 칸은 빈칸")
	ok(grid.is_standable_top(s.x, grid.height - 2 - s.y), "시작 칸 바로 아래는 땅")
	var gl: Vector2i = Vector2i(int(d["goal"][0]), int(d["goal"][1]))
	ok(grid.is_standable_top(gl.x, grid.height - 2 - gl.y), "목표 칸 바로 아래는 땅")


## JSON은 숫자를 모두 소수로 읽으므로 값마다 비교한다.
func _same_state(a: Dictionary, b: Dictionary) -> bool:
	if a.size() != b.size():
		return false
	for k in a.keys():
		if not b.has(k):
			return false
		if typeof(a[k]) == TYPE_BOOL or typeof(b[k]) == TYPE_BOOL:
			if bool(a[k]) != bool(b[k]):
				return false
		elif absf(float(a[k]) - float(b[k])) > 0.00011:
			return false
	return true


func test_encode_decode_roundtrip() -> void:
	var f := PackedInt32Array([0, 0, 2, 2, 2, 14, 6, 6, 0])
	var runs := InputReplay.encode(f)
	eq(runs, [[0, 2], [2, 3], [14, 1], [6, 2], [0, 1]], "같은 입력을 묶음")
	eq(InputReplay.decode(runs), f, "풀면 원래대로")
	eq(InputReplay.encode(PackedInt32Array()), [], "빈 녹화")


func test_replay_is_deterministic() -> void:
	var doc := _fixture()
	ok(not doc.is_empty(), "녹화 파일을 읽음")
	if doc.is_empty():
		return
	eq(int(doc["format"]), InputReplay.FORMAT)
	eq(String(doc["stage"]), AdvTestStage.ID)
	var frames := InputReplay.decode(doc["inputs"])
	ok(frames.size() > 300, "녹화 걸음 %d" % frames.size())
	var a := InputReplay.run(grid, start, frames, bool(doc["assist"]), goal)
	var b := InputReplay.run(grid, start, frames, bool(doc["assist"]), goal)
	eq(a["final"], b["final"], "두 번 돌려도 같은 마지막 상태")
	eq(a["trace"], b["trace"], "걸음마다 같은 궤적")
	eq(a["events"], b["events"], "같은 일들")
	ok(int(a["reached"]) > 0, "녹화대로 가면 큰 등불에 닿음(걸음 %d)" % int(a["reached"]))
	# 녹화 파일에 적힌 기대값과도 같아야 한다(모터 수치를 바꾸면 여기서 드러남)
	ok(_same_state(a["final"], doc.get("expect_final", {})), "녹화 파일의 기대 마지막 상태: %s / %s" % [str(a["final"]), str(doc.get("expect_final", {}))])
	eq(int(a["reached"]), int(doc.get("expect_reached", -2)), "녹화 파일의 기대 도착 걸음")


func test_replay_detects_change() -> void:
	var doc := _fixture()
	if doc.is_empty():
		return
	var frames := InputReplay.decode(doc["inputs"])
	var base := InputReplay.run(grid, start, frames, false, goal)
	frames[40] = frames[40] ^ PlatformerMotor.IN_RIGHT
	var changed := InputReplay.run(grid, start, frames, false, goal)
	ok(base["trace"] != changed["trace"], "입력 한 걸음만 바꿔도 궤적 지문이 달라짐")


func test_test_stage_reachable() -> void:
	var s := grid.feet_to_cell(start)
	var gcell := Vector2i(floori(goal.x), roundi(goal.y))
	var s_motor := Vector2i(floori(start.x), roundi(start.y))
	ok(s.x >= 0, "시작 칸")
	for assist in [false, true]:
		var t0 := Time.get_ticks_msec()
		var r := Reachability.check(grid, s_motor, gcell, assist)
		ok(r["ok"], "도달 검사 통과(도움 %s): 방문 %d칸, %dms" % [assist, r["visited"], Time.get_ticks_msec() - t0])
		ok(r["path"].size() >= 5, "길 %d칸" % r["path"].size())


func test_reachability_catches_blocked_stage() -> void:
	# 3칸 높은 벽, 4칸 낭떠러지는 못 넘는다
	var wall := StageGrid.parse([".......", "...#...", "...#...", "...#...", "#######"])
	ok(not Reachability.check(wall, Vector2i(1, 1), Vector2i(5, 1))["ok"], "3칸 벽은 막힘")
	var pit := StageGrid.parse(["............", "............", "####....####"])
	ok(not Reachability.check(pit, Vector2i(1, 1), Vector2i(10, 1))["ok"], "4칸 낭떠러지는 막힘")
	var pit3 := StageGrid.parse(["...........", "...........", "####...####"])
	ok(Reachability.check(pit3, Vector2i(1, 1), Vector2i(9, 1), false)["ok"], "3칸 낭떠러지는 보통 모드로 넘음")
	ok(not Reachability.check(pit3, Vector2i(1, 1), Vector2i(9, 1), true)["ok"], "도움 모드로는 3칸을 못 넘음(필수 구멍 ≤2칸 규칙의 근거)")
	var pit2 := StageGrid.parse(["..........", "..........", "####..####"])
	ok(Reachability.check(pit2, Vector2i(1, 1), Vector2i(8, 1), true)["ok"], "2칸은 도움 모드로도 넘음")
	var thorn := StageGrid.parse(["..........", "..........", "###^^^^###"])
	ok(not Reachability.check(thorn, Vector2i(1, 1), Vector2i(8, 1), true)["ok"], "가시덤불 4칸은 길로 치지 않음")


func test_standable_cells() -> void:
	var g := StageGrid.parse(["....", ".=..", "#..#"])
	var cells := Reachability.standable_cells(g)
	ok(Vector2i(0, 1) in cells and Vector2i(3, 1) in cells, "땅 위 칸")
	ok(Vector2i(1, 2) in cells, "얇은 발판 위 칸")
	ok(not (Vector2i(1, 1) in cells), "아래가 비면 못 섬")
