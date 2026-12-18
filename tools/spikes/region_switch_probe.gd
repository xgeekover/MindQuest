extends SceneTree
## 지역 전환 시간 측정(마을 ↔ 시험용 빈 지역). 디버그 실행에서만 시험 지역이 있다.
## xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . -s res://tools/spikes/region_switch_probe.gd


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var r: Node = load("res://tools/spikes/region_switch_probe_runner.gd").new()
	root.add_child(r)
	r.run()
