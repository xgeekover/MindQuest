extends SceneTree
## A4 세이브 호환 고정 샘플(T-A4-02). 지금 코드가 아니라 2.0.0(6ce6ed0) 사본에서 돌린다.
##   git archive 6ce6ed0 | tar -x -C /tmp/wt200
##   cp tools/golden/gen_impl.gd tools/golden/gen_adv_fixtures.gd tools/golden/gen_adv_impl.gd /tmp/wt200/tools/golden/
##   godot --headless --path /tmp/wt200 --import
##   godot --headless --path /tmp/wt200 -s res://tools/golden/gen_adv_fixtures.gd -- <out_dir>
## 만드는 것:
##  - v2_200_mid.json: 2.0.0 코드가 새로 만든 v2 세이브(모험 키 없음)
##  - v2_adventure_partial.json: 그 세이브에 모험 기록(adventure)을 더한 것(2.1.0이 쓴 것으로 가정)
##  - v2_adventure_partial_after_200.json: 2.0.0 코드가 위 파일을 읽고, 코인을 받고, 다시 저장한 결과

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	await process_frame
	var impl = load(get_script().resource_path.get_base_dir() + "/gen_adv_impl.gd").new()
	impl.run(OS.get_cmdline_user_args()[0])
	quit(0)
