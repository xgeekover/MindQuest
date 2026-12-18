extends SceneTree
## 상점 창 화면 확인(드로우콜 줄이기 뒤 글씨·그림 겹침, 스크롤 잘림 확인용).
## xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . -s res://tools/spikes/shop_shot.gd


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var r: Node = load("res://tools/spikes/shop_shot_runner.gd").new()
	root.add_child(r)
	r.run()
