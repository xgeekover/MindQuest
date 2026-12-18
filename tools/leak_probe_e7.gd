extends SceneTree
## E7 지역 드나들기 메모리 확인: 숲·바닷가를 여러 번 드나들며 정적 메모리·객체 수가 계속 늘어나는지 본다.
## xvfb-run -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . -s res://tools/leak_probe_e7.gd


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var r: Node = load("res://tools/leak_probe_e7_runner.gd").new()
	root.add_child(r)
	r.run()
