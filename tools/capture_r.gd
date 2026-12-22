extends SceneTree
## R(3.5.0 회관 확장) 촬영: 영어 회관 건물·안 화면·지도·도감과 새 주제 퀴즈를 찍는다.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 --path . -s res://tools/capture_r.gd -- /tmp/rshots


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var r: Node = load("res://tools/capture_r_runner.gd").new()
	root.add_child(r)
	r.run()
