extends SceneTree
## 모험 모드 A2 시험 스테이지(흐림이와 문제) 화면 캡처와 드로우콜·노드·메모리 측정. 실제 작업은 capture_a2_runner.gd.
## xvfb-run -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . -s res://tools/adventure/capture_a2.gd -- <출력폴더>
## 출력 폴더를 주지 않으면 캡처 없이 측정만 한다(PERF/MEM 줄). 디버그 실행이어야 숨은 스테이지가 등록된다.


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var r: Node = load("res://tools/adventure/capture_a2_runner.gd").new()
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		r.out_dir = args[0]
	root.add_child(r)
	r.run()
