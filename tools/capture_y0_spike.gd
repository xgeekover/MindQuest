extends SceneTree
## Y0 시험 렌더: 빛·하늘·안개를 바꿔 본 모습(FHD, 게임 코드는 그대로).
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 --path . -s res://tools/capture_y0_spike.gd -- /tmp/y0spike


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var s = load("res://tools/capture_y0_spike_runner.gd")
	if s == null:
		quit(1)
		return
	var r: Node = s.new()
	root.add_child(r)
	r.run()
