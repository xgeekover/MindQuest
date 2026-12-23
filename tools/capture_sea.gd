extends SceneTree
## O 바닷속 마을 촬영: 마인드 타운 잠수함 항구, 항구 창(마을 다섯·잠수함), 잠수함 내려가기 장면, 바닷속 마을, 산호 불빛 등급, 꾸미기, 축제, 올라가기.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 --path . -s res://tools/capture_sea.gd -- /tmp/oshots [--only=ride|town|decor|fest|a11y|up]


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var r: Node = load("res://tools/capture_sea_runner.gd").new()
	root.add_child(r)
	r.run()
