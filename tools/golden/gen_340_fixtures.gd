extends SceneTree
## 3.4.0 세이브 호환 고정 샘플(Q7, PLAN_Q). 세 번 돌린다(3.3.0 사본 → 지금 코드 → 3.3.0 사본).
##   mkdir -p /tmp/wt330 && git archive 88717a4 | tar -x -C /tmp/wt330
##   cp tools/golden/gen_340_fixtures.gd tools/golden/gen_340_impl.gd /tmp/wt330/tools/golden/
##   godot --headless --path /tmp/wt330 --import
##   1) godot --headless --path /tmp/wt330 -s res://tools/golden/gen_340_fixtures.gd -- make330 <out_dir>
##      → v2_330_mid.json: 3.3.0이 만든 중간 진행(퀴즈·탐험·공방 섬 목록)
##   2) godot --headless --path . -s res://tools/golden/gen_340_fixtures.gd -- make340 <out_dir>
##      → v2_340_new.json: 지금 코드가 v2_330_mid를 읽고 학년·복습 상자·복습 숲 날짜·설계 과제·공방 연습 주제를 더해 저장
##   3) godot --headless --path /tmp/wt330 -s res://tools/golden/gen_340_fixtures.gd -- reread330 <out_dir>
##      → v2_340_after_330.json: 3.3.0이 v2_340_new를 읽고 코인 5를 더해 저장(새 키를 지우지 않는지)

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	await process_frame
	var impl = load(get_script().resource_path.get_base_dir() + "/gen_340_impl.gd").new()
	var args := OS.get_cmdline_user_args()
	impl.run(args[0], args[1])
	quit(0)
