extends SceneTree
## W2 블록 땅 측정(ADR-020): 지금 게임 코드(LandData·LandView·LandStore)로 장면을 지어 드로우콜·메시 만들기·
## 블록 하나 바꾸기·저장 크기를 재고 그림을 남긴다.
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 \
##     --path . -s res://tools/build/land_perf.gd -- <출력폴더>

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	await process_frame
	var scr = load(get_script().resource_path.get_base_dir() + "/land_perf_impl.gd")
	if scr == null or not scr.can_instantiate():
		push_error("land_perf_impl.gd를 읽지 못함")
		quit(1)
		return
	var impl = scr.new()
	var args := OS.get_cmdline_user_args()
	await impl.run(self, args[0] if args.size() > 0 else "/tmp/w2perf")
	quit(0)
