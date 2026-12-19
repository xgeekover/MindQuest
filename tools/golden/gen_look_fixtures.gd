extends SceneTree
## V1 블록 캐릭터 저장 호환 고정 샘플(VT-02). 지금 코드가 아니라 2.1.0(a6cd3cc) 사본에서 돌린다.
##   git -C <저장소 사본> archive a6cd3cc | tar -x -C /tmp/wt210
##   cp tools/golden/gen_look_fixtures.gd tools/golden/gen_look_impl.gd /tmp/wt210/tools/golden/
##   cp tests/fixtures/saves/v2_adventure_partial.json /tmp/lookfx_in.json
##   godot --headless --path /tmp/wt210 --import
##   godot --headless --path /tmp/wt210 -s res://tools/golden/gen_look_fixtures.gd -- <out_dir> /tmp/lookfx_in.json
## 만드는 것:
##  - v2_look_v1.json: v2_adventure_partial에 블록 캐릭터 새 아바타 키를 더한 것(V1 이후 버전이 쓴 것으로 가정)
##  - v2_look_v1_after_210.json: 2.1.0 코드가 위 파일을 읽고, 코인을 받고, 머리색을 바꾸고, 다시 저장한 결과

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	await process_frame
	var impl = load(get_script().resource_path.get_base_dir() + "/gen_look_impl.gd").new()
	var args := OS.get_cmdline_user_args()
	impl.run(args[0], args[1])
	quit(0)
