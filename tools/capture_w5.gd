extends SceneTree
## W5 섬 2·3·3D 보스 마당·새 블록 캡처: 회로 동굴·숲 섬 구역, 도구 발판, 보스 마당 피하기·문제·친구, 내 땅 새 블록을 FHD로 찍고
## 드로우콜·삼각형·노드를 <출력폴더>/w5_stats.json에 남긴다.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 --path . -s res://tools/capture_w5.gd -- /tmp/w5shots


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var s = load("res://tools/capture_w5_runner.gd")
	if s == null:
		quit(1)
		return
	var r: Node = s.new()
	root.add_child(r)
	r.run()
