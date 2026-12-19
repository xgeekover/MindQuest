extends SceneTree
## X4 창 꾸미기 화면 캡처(FHD): 미션·퀘스트·업적·대화·퀘스트 이야기·공부 결과·스테이지 결과, 고대비.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 --path . -s res://tools/capture_x4.gd -- /tmp/x4shots


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var s = load("res://tools/capture_x4_runner.gd")
	if s == null:
		quit(1)
		return
	var r: Node = s.new()
	root.add_child(r)
	r.run()
