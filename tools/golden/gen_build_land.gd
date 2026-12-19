extends SceneTree
## W2 내 땅 고정 샘플: 지금 코드(LandStore)로 slot_N/land/ 폴더를 만든다. 2.2.0 오가기 시험의 재료.
##   godot --headless --path . -s res://tools/golden/gen_build_land.gd -- <out_dir>
## 만드는 것: <out_dir>/land/(meta.json + 기둥 파일), <out_dir>/land_blocks.json(놓은 자리 목록: 시험 기대값)

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	await process_frame
	var impl = load(get_script().resource_path.get_base_dir() + "/gen_build_land_impl.gd").new()
	impl.run(OS.get_cmdline_user_args()[0])
	quit(0)
