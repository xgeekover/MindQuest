extends SceneTree
## 그래픽 개편 V2 확인 캡처(꾸미기 화면·캐릭터 만들기·상점·펫). 게임 코드는 바꾸지 않는다.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 \
##   --path . -s res://tools/capture_v2.gd -- <출력폴더>


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var r: Node = load("res://tools/capture_v2_runner.gd").new()
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		r.out_dir = args[0]
	root.add_child(r)
	r.run()
