extends SceneTree
## 3.11.1 마인드 타운 배치·바닷속 마을 그래픽 점검 촬영: 위에서 내려다본 전체 배치, 보통 시점 몇 곳, 바닷속 마을.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 --path . -s res://tools/capture_layout.gd -- /tmp/lshots [--only=town|sea]


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var r: Node = load("res://tools/capture_layout_runner.gd").new()
	root.add_child(r)
	r.run()
