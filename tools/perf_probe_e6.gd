extends SceneTree
## 성능 측정: 마을(초기·최대 복구) 화면의 드로우콜·노드 수·메모리·프레임 시간.
## xvfb-run -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . -s res://tools/perf_probe.gd
## 주의: 소프트웨어 렌더러(llvmpipe)에서는 프레임 시간이 실제 GPU보다 훨씬 길다. 드로우콜·노드·메모리만 기준으로 본다.


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var r: Node = load("res://tools/perf_probe_e6_runner.gd").new()
	root.add_child(r)
	r.run()
