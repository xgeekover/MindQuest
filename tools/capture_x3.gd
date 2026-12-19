extends SceneTree
## X3 물건 그림 화면 캡처(FHD): 가방(입기·펫·도구·장식)·상점·블록 가게·블록 짓기 패널, 그리고 3D 그림을 못 만들 때(2D 그림).
## 드로우콜을 <출력폴더>/x3_stats.json에 남긴다.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 --path . -s res://tools/capture_x3.gd -- /tmp/x3shots


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var s = load("res://tools/capture_x3_runner.gd")
	if s == null:
		quit(1)
		return
	var r: Node = s.new()
	root.add_child(r)
	r.run()
