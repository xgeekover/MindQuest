extends SceneTree
## 화면 캡처(겉모습 확인용). Xvfb 같은 가상 화면에서 실행:
## xvfb-run -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . -s res://tools/capture.gd -- <출력폴더>
## 실제 작업은 capture_runner.gd(autoload가 준비된 뒤 실행)가 한다.


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var r: Node = load("res://tools/capture_runner.gd").new()
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		r.out_dir = args[0]
	root.add_child(r)
	r.run()
