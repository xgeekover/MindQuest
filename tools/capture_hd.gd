extends SceneTree
## FHD(1920×1080) 화면 캡처: 고해상도 디자인 설계(V0) 근거용. 게임 코드는 바꾸지 않는다.
## xvfb-run -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 --path . -s res://tools/capture_hd.gd -- <출력폴더>


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var r: Node = load("res://tools/capture_hd_runner.gd").new()
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		r.out_dir = args[0]
	root.add_child(r)
	r.run()
