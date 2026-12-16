extends SceneTree
## README용 움직이는 화면(GIF 원본 프레임) 녹화. 시간 간격을 고정해(--fixed-fps) 프레임마다 저장한다.
## xvfb-run -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --fixed-fps 12 --path . -s res://tools/gif_capture.gd -- <출력폴더>
## 프레임을 GIF로 묶는 것은 tools/make_gifs.sh.


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var r: Node = load("res://tools/gif_runner.gd").new()
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		r.out_dir = args[0]
	root.add_child(r)
	r.run()
