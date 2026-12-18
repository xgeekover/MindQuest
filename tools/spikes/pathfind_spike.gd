extends SceneTree
## E1 경로찾기 스파이크 (T-E1-12, OD-05). 결과는 docs/expansion/spikes/E1_PATHFINDING_SPIKE.md.
## godot --headless --path . -s res://tools/spikes/pathfind_spike.gd
## 게임 코드에는 들어가지 않는다(tools/는 내보내기에서 빠진다).


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var r: Node = load("res://tools/spikes/pathfind_spike_runner.gd").new()
	root.add_child(r)
	r.run()
