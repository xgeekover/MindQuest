extends SceneTree
## Y0 지금 화면 모음 캡처(FHD).
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 --path . -s res://tools/capture_y0.gd -- /tmp/y0shots


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var s = load("res://tools/capture_y0_runner.gd")
	if s == null:
		quit(1)
		return
	var r: Node = s.new()
	root.add_child(r)
	r.run()
