extends SceneTree
## N1 미니맵 촬영: 마을·숲·바닷가·탐험 섬의 작은 지도와 확대 지도, 카메라를 돌린 지도, 고대비·큰 글자.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 --path . -s res://tools/capture_o.gd -- /tmp/nshots


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var r: Node = load("res://tools/capture_n_runner.gd").new()
	root.add_child(r)
	r.run()
