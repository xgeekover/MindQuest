extends SceneTree
## E4 통합 프로젝트 화면 캡처. 실제 작업은 capture_e4_runner.gd.
## xvfb-run -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . -s res://tools/capture_e4.gd -- <출력폴더>


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var r: Node = load("res://tools/capture_e4_runner.gd").new()
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		r.out_dir = args[0]
	root.add_child(r)
	r.run()
