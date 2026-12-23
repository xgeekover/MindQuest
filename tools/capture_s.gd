extends SceneTree
## S 눈꽃 마을·기차 촬영: 마인드 타운 기차역, 어디로 갈까요? 창, 기차 타기 장면(타기·옆·앞·도착), 눈꽃 마을, 돌아오는 기차.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 --path . -s res://tools/capture_s.gd -- /tmp/sshots


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var r: Node = load("res://tools/capture_s_runner.gd").new()
	root.add_child(r)
	r.run()
