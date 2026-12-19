extends SceneTree
## V2 옷 무늬·새 장식 저장 호환 고정 샘플(V5, 2.2.0). 지금 코드가 아니라 2.1.0(a6cd3cc) 사본에서 돌린다.
##   git -C <저장소 사본> archive a6cd3cc | tar -x -C /tmp/wt210
##   cp tools/golden/gen_look220_fixtures.gd tools/golden/gen_look220_impl.gd /tmp/wt210/tools/golden/
##   cp tests/fixtures/saves/v2_adventure_partial.json /tmp/lookfx_in.json
##   godot --headless --path /tmp/wt210 --import
##   godot --headless --path /tmp/wt210 -s res://tools/golden/gen_look220_fixtures.gd -- <out_dir> /tmp/lookfx_in.json
## 만드는 것:
##  - v2_look_v2.json: v2_adventure_partial에 옷 무늬·새 장식(아바타 칸과 가방)을 더한 것
##  - v2_look_v2_after_210.json: 2.1.0 코드가 위 파일을 읽고 코인을 받고 다시 저장한 결과

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	await process_frame
	var impl = load(get_script().resource_path.get_base_dir() + "/gen_look220_impl.gd").new()
	var args := OS.get_cmdline_user_args()
	impl.run(args[0], args[1])
	quit(0)
