extends SceneTree
## W4 3D 탐험 섬(셈셈 들판) 캡처: 모험 지도·섬 구역 1~3·흐림이 문제·큰 흐림이·등불·다리·연못·뒤에서 보기·넓게 보기를 FHD로 찍고
## 드로우콜·삼각형·노드를 <출력폴더>/w4_stats.json에 남긴다.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 --path . -s res://tools/capture_w4.gd -- /tmp/w4shots


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var s = load("res://tools/capture_w4_runner.gd")
	if s == null:
		quit(1)
		return
	var r: Node = s.new()
	root.add_child(r)
	r.run()
