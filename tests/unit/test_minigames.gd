extends "res://tests/test_case.gd"
## 미니게임 14종: 학년군(1~3)마다 만들고, 자동 진행으로 끝까지 풀어 만점/완성 신호가 나오는지 확인한다.
## 스크립트가 아직 없는 항목은 실패로 센다.

var _result := {}


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(n: int) -> void:
	for i in n:
		await _tree().process_frame


func _on_finished(score: int, max_score: int) -> void:
	_result = {"kind": "score", "score": score, "max": max_score}


func _on_created() -> void:
	_result = {"kind": "created"}


func _count_controls(node: Node) -> int:
	var n := 0
	for ch in node.get_children():
		if ch is Control:
			n += 1
		n += _count_controls(ch)
	return n


func test_all_minigames_play_through() -> void:
	var host := Control.new()
	host.size = Vector2(1100, 560)
	_tree().root.add_child(host)
	var games: Array = Content.minigames()
	ok(games.size() >= 14, "미니게임·활동 14종 이상")
	for info in games:
		var path := String(info["script"])
		ok(ResourceLoader.exists(path), "스크립트 존재: " + path)
		if not ResourceLoader.exists(path):
			continue
		var script: GDScript = load(path)
		ok(script != null and script.can_instantiate(), "인스턴스 가능: " + path)
		if script == null or not script.can_instantiate():
			continue
		for b in [1, 2, 3]:
			var label := "%s(%d)" % [info["id"], b]
			var mg = script.new()
			ok(mg is MinigameBase, label + " MinigameBase 상속")
			mg.setup(info, b, 1234 + b)
			mg.finished.connect(_on_finished)
			mg.created.connect(_on_created)
			_result = {}
			host.add_child(mg)
			await _frames(2)
			ok(_count_controls(mg) > 0, label + " UI를 만든다")
			mg.auto_play_for_test()
			await _frames(3)
			ok(not _result.is_empty(), label + " 끝 신호")
			if String(info["kind"]) == "creation":
				eq(_result.get("kind", ""), "created", label + " 완성 신호")
			else:
				eq(_result.get("kind", ""), "score", label + " 점수 신호")
				ok(int(_result.get("max", 0)) > 0, label + " 만점 > 0")
				eq(int(_result.get("score", -1)), int(_result.get("max", -2)), label + " 자동 진행은 만점")
			ok(mg.done, label + " done 플래그")
			mg.queue_free()
			await _frames(1)
	host.queue_free()
	await _frames(1)


## E4 프로젝트 만들기 활동: 틀린 카드는 놓이지 않고, 틀린 라운드는 점수에서 빠지며, 끝까지 하면 끝난다.
func test_project_builder_rules() -> void:
	var host := Control.new()
	host.size = Vector2(1100, 560)
	_tree().root.add_child(host)
	var script: GDScript = load("res://scripts/ui/activities/project_builder.gd")
	for pid in ["p_garden", "p_newspaper", "p_festival"]:
		var info := Projects.activity_info(pid)
		ok(not info.is_empty(), pid + " 활동 정보")
		var mg = script.new()
		mg.setup(info, 1, 77)
		mg.finished.connect(_on_finished)
		_result = {}
		host.add_child(mg)
		await _frames(2)
		var n: int = mg.round_count()
		ok(n >= 3 and n <= 8, pid + " 라운드 3~8개")
		# 첫 라운드는 일부러 틀린다.
		var r: Dictionary = mg.current_round()
		if String(r["kind"]) == "order":
			var cards: Array = r["cards"]
			mg.tap_card_text(String(cards[cards.size() - 1]))
			ok(not mg._placed.has(String(cards[cards.size() - 1])) or cards.size() == 1, pid + " 순서가 틀린 카드는 놓이지 않음")
			for c in cards:
				mg.tap_card_text(String(c))
			eq(mg._placed.size(), cards.size(), pid + " 바른 순서로 다 놓음")
		else:
			mg.pick((int(r["answer"]) + 1) % Array(r["options"]).size())
		eq(mg.score(), 0, pid + " 틀린 라운드는 점수에 안 들어감")
		mg.next_round()
		mg.auto_play_for_test()
		await _frames(2)
		eq(_result.get("kind", ""), "score", pid + " 끝까지 하면 finished")
		eq(int(_result.get("max", -1)), n, pid + " 최대 = 라운드 수")
		eq(int(_result.get("score", -1)), n - 1, pid + " 점수 = 한 번에 맞힌 라운드 수")
		mg.queue_free()
		await _frames(1)
	host.queue_free()
