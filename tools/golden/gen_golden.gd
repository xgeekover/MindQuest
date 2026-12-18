extends SceneTree
## 골든 세이브 생성기(저장소 밖 임시 도구). godot --headless --path <worktree> -s res://tools/golden/gen_golden.gd -- <out_dir> <scenario...>

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	await process_frame
	await process_frame
	var impl = load(get_script().resource_path.get_base_dir() + "/gen_impl.gd").new()
	impl.run(OS.get_cmdline_user_args())
	quit(0)
