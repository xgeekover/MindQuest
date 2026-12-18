extends SceneTree
## 문제 화면 떼기 전·후 비교용 캡처(T-A2-02). 같은 문항·같은 씨앗으로 유형별 화면을 찍는다.
## xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . -s res://tools/adventure/capture_quiz_compare.gd -- <출력폴더>


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var r: Node = load("res://tools/adventure/capture_quiz_compare_runner.gd").new()
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		r.out_dir = args[0]
	root.add_child(r)
	r.run()
