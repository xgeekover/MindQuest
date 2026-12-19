extends SceneTree
## 그래픽 개편 V1 확인 캡처(블록 캐릭터 줄 세우기, 마을 FHD·720p, 가방, 모험). 게임 코드는 바꾸지 않는다.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 \
##   --path . -s res://tools/capture_v1.gd -- <출력폴더>


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var r: Node = load("res://tools/capture_v1_runner.gd").new()
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		r.out_dir = args[0]
	root.add_child(r)
	r.run()
