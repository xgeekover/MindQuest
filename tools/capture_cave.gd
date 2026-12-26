extends SceneTree
## 3.15.0 촬영: 마인드 타운 지하철역, 지하터널 열차 장면, 땅속 마을(처음·축제), 꾸미기 창, 친구들.
## GALLIUM_OVERRIDE_CPU_CAPS=avx xvfb-run -a -s "-screen 0 1600x900x24" godot --rendering-driver opengl3 --resolution 1600x900 --path . -s res://tools/capture_cave.gd -- /tmp/cave_shots [--only=station|ride|up|town|fest|folk|ui]


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var r: Node = load("res://tools/capture_cave_runner.gd").new()
	root.add_child(r)
	r.run()
