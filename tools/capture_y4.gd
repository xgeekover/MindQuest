extends SceneTree
## Y4 대화창·퀴즈 캡처(FHD).
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 --path . -s res://tools/capture_y4.gd -- /tmp/y4shots


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var s = load("res://tools/capture_y4_runner.gd")
	if s == null:
		quit(1)
		return
	var r: Node = s.new()
	root.add_child(r)
	r.run()
