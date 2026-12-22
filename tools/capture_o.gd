extends SceneTree
## O(3.6.0 오르골) 촬영: 학년군별 오르골 만들기 화면, 예제 곡을 불러와 태엽으로 돌리는 중, 고대비·큰 글자.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 --path . -s res://tools/capture_o.gd -- /tmp/oshots


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var r: Node = load("res://tools/capture_o_runner.gd").new()
	root.add_child(r)
	r.run()
