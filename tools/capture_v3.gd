extends SceneTree
## V3 마을 배경 확인 캡처: 처음 마을·다 자란 마을을 확대 값별로 찍고 드로우콜을 <출력폴더>/v3_stats.json에 남긴다.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 --path . -s res://tools/capture_v3.gd -- /tmp/v3shots


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var r: Node = load("res://tools/capture_v3_runner.gd").new()
	root.add_child(r)
	r.run()
