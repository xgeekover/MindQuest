extends SceneTree
## 3.12.1 촬영: 탈것별 정류장 창(기차·열기구·잠수함·타임머신), 마인드 타운 열기구 정류장, 쥐라기 마을 시간의 문과 백악기 공룡.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 --path . -s res://tools/capture_trip_k1.gd -- /tmp/k1


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var r: Node = load("res://tools/capture_trip_k1_runner.gd").new()
	root.add_child(r)
	r.run()
