extends SceneTree
## C 구름 마을 촬영: 정류장 창(마을 넷·열기구), 열기구 올라가기 장면, 구름 마을, 무지개 등급, 꾸미기, 축제, 내려가기.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 --path . -s res://tools/capture_c.gd -- /tmp/cshots [--only=ride|town|decor|fest|a11y|down]


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var r: Node = load("res://tools/capture_c_runner.gd").new()
	root.add_child(r)
	r.run()
