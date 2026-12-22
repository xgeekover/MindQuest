extends SceneTree
## X6 가린 벽 반투명·흐린 윤곽·길 안내 화살표 화면 캡처(FHD).
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 --path . -s res://tools/capture_x6.gd -- /tmp/x6shots


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var s = load("res://tools/capture_x6_runner.gd")
	if s == null:
		quit(1)
		return
	var r: Node = s.new()
	root.add_child(r)
	r.run()
