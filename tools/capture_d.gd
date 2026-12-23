extends SceneTree
## D 사막 마을 촬영: 기차역 창(마을 셋), 눈꽃 마을 → 사막 마을 기차 장면, 사막 마을, 물길 등급, 놀이, 축제.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 --path . -s res://tools/capture_d.gd -- /tmp/dshots [--only=ride|town|play|fest|a11y]


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var r: Node = load("res://tools/capture_d_runner.gd").new()
	root.add_child(r)
	r.run()
