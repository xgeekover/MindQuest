extends SceneTree
## V4 지역·모험 배경 확인 캡처: 내 집·숲·바닷가·모험 지도 셋·스테이지 셋·보스 방 하나를 FHD로 찍고
## 드로우콜·삼각형·노드를 <출력폴더>/v4_stats.json에 남긴다.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 --path . -s res://tools/capture_v4.gd -- /tmp/v4shots


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var r: Node = load("res://tools/capture_v4_runner.gd").new()
	root.add_child(r)
	r.run()
