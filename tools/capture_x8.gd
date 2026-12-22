extends SceneTree
## X8 블록 친구 화면 캡처(FHD).
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 --path . -s res://tools/capture_x8.gd -- /tmp/x8shots


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var s = load("res://tools/capture_x8_runner.gd")
	if s == null:
		quit(1)
		return
	var r: Node = s.new()
	root.add_child(r)
	r.run()
