extends SceneTree
## J 쥐라기 마을 촬영: 마인드 타운 타임머신 정류장, 정류장 창(마을 여섯·타임머신), 시간 여행 장면, 쥐라기 마을·공룡·관찰대, 알 둥지 등급, 꾸미기, 축제, 돌아오기.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 --path . -s res://tools/capture_dino.gd -- /tmp/jshots [--only=ride|town|dino|decor|fest|a11y|up]


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var r: Node = load("res://tools/capture_dino_runner.gd").new()
	root.add_child(r)
	r.run()
