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
