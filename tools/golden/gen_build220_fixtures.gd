extends SceneTree
## W2 내 땅 저장 호환 고정 샘플(ADR-020 3항). 지금 코드가 아니라 2.2.0(09cf613) 사본에서 돌린다.
##   mkdir -p /tmp/wt220 && git -C <저장소 사본> archive 09cf613 | tar -x -C /tmp/wt220
##   cp tools/golden/gen_build220_fixtures.gd tools/golden/gen_build220_impl.gd /tmp/wt220/tools/golden/
##   godot --headless --path /tmp/wt220 --import
##   godot --headless --path /tmp/wt220 -s res://tools/golden/gen_build220_fixtures.gd -- <out_dir> <입력 세이브> <land 폴더>
## 입력 세이브는 tests/fixtures/saves/v2_look_v2_after_210.json, land 폴더는 gen_build_land.gd가 만든 것.
## 만드는 것:
##  - v2_build_w2.json: 입력 세이브에 build 칸(땅 id·가방·연 종류·마지막 자리·묘목)을 더한 것
##  - v2_build_w2_after_220.json: 2.2.0이 위 파일과 land/ 폴더가 있는 슬롯을 읽고 코인을 받고 다시 저장한 결과
##  - land 폴더가 2.2.0 저장 뒤에도 바이트 그대로인지 출력(LAND kept true)

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	await process_frame
	var impl = load(get_script().resource_path.get_base_dir() + "/gen_build220_impl.gd").new()
	var args := OS.get_cmdline_user_args()
	impl.run(args[0], args[1], args[2])
	quit(0)
