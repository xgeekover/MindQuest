extends SceneTree
## 시험 스테이지 완주 입력을 만들어 녹화 파일로 저장한다 (T-A1-06).
## godot --headless --path . -s res://tools/adventure/record_test_replay.gd -- [출력 경로]
## 방법: Reachability가 찾은 길을 따라, 지금 상태에서 다음 칸에 닿는 입력 묶음을 골라 차례로 이어 붙인다.
## 맞는 묶음이 없으면 칸 가운데 쪽으로 한 걸음 걷고 다시 찾는다. 마지막에 큰 등불까지 걷는다.
## 저장할 때 기대 마지막 상태(expect_final)와 도착 걸음(expect_reached)도 함께 적는다.

func _initialize() -> void:
	var out_path := "res://tests/fixtures/adventure/adv_test_clear.inputs.json"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_path = args[0]
	var d := AdvTestStage.data()
	var grid := StageGrid.parse(d["rows"])
	var start := grid.cell_to_feet(int(d["spawn"][0]), int(d["spawn"][1]))
	var goal := grid.cell_to_feet(int(d["goal"][0]), int(d["goal"][1]))
	var s_cell := Vector2i(floori(start.x), roundi(start.y))
	var g_cell := Vector2i(floori(goal.x), roundi(goal.y))
	var r := Reachability.check(grid, s_cell, g_cell, false, 0)
	if not r["ok"]:
		printerr("길 없음")
		quit(1)
		return
	var motor := PlatformerMotor.new(grid, start)
	var frames := PackedInt32Array()
	var ms := Reachability.macros(false)
	var path: Array = r["path"]
	for i in range(1, path.size()):
		var target: Vector2i = path[i]
		var done := false
		for attempt in 40:
			for m in ms:
				var trial := motor.copy()
				var res := Reachability.run_macro(trial, m)
				if res["cell"] != null and res["cell"] == target:
					for k in int(res["frames"]):
						var b := Reachability.macro_input(m, k)
						motor.step(b)
						frames.append(b)
					done = true
					break
			if done:
				break
			# 칸 가운데 쪽으로 한 걸음
			var cx := Reachability.landing_cell(motor).x + 0.5
			var b2 := PlatformerMotor.IN_RIGHT if motor.pos.x < cx else PlatformerMotor.IN_LEFT
			motor.step(b2)
			frames.append(b2)
		if not done:
			printerr("칸 %s에 닿는 입력을 못 찾음(지금 %s)" % [str(target), str(motor.pos)])
			quit(1)
			return
	for k in 120:
		if InputReplay.is_at_goal(motor.pos, goal):
			break
		var b3 := PlatformerMotor.IN_RIGHT if motor.pos.x < goal.x else PlatformerMotor.IN_LEFT
		motor.step(b3)
		frames.append(b3)
	var check := InputReplay.run(grid, start, frames, false, goal)
	var doc := InputReplay.to_doc(AdvTestStage.ID, false, frames)
	doc["expect_final"] = check["final"]
	doc["expect_reached"] = check["reached"]
	doc["note"] = "tools/adventure/record_test_replay.gd로 만듦. 모터 수치를 바꾸면 다시 만든다."
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(doc, "  "))
	f.close()
	print("걸음 %d, 도착 %d, 길 %d칸, 저장 %s" % [frames.size(), check["reached"], path.size(), out_path])
	quit(0 if int(check["reached"]) > 0 else 1)
