extends SceneTree
## W3 블록 땅 짓기 화면 캡처: 내 땅·블록 짓기·가게·뒤에서·내 눈으로·위층 가리기·멀리 보기·순간이동 문을 FHD로 찍고
## 드로우콜·삼각형·노드를 <출력폴더>/w3_stats.json에 남긴다.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 --path . -s res://tools/capture_w3.gd -- /tmp/w3shots


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var s = load("res://tools/capture_w3_runner.gd")
	if s == null:
		quit(1)
		return
	var r: Node = s.new()
	root.add_child(r)
	r.run()
