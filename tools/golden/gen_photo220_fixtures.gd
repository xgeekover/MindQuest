extends SceneTree
## W6 내 땅 사진 폴더의 2.2.0 호환 확인. 지금 코드가 아니라 2.2.0(09cf613) 사본에서 돌린다.
##   mkdir -p /tmp/wt220 && git -C <저장소 사본> archive 09cf613 | tar -x -C /tmp/wt220
##   cp tools/golden/gen_photo220_fixtures.gd tools/golden/gen_photo220_impl.gd /tmp/wt220/tools/golden/
##   godot --headless --path /tmp/wt220 --import
##   godot --headless --path /tmp/wt220 -s res://tools/golden/gen_photo220_fixtures.gd -- <out_dir> <입력 세이브> <사진 폴더>
## 입력 세이브는 tests/fixtures/saves/v2_build_w2.json(build.land_id 있음), 사진 폴더는 3.0.0이 찍은 photos/(owner.json + jpg).
## 출력: 2.2.0이 사진 폴더 있는 슬롯을 읽고 저장해도 사진 파일이 바이트 그대로인지(PHOTOS kept),
##       2.2.0이 그 슬롯을 지우면 photos/가 남는지(PHOTOS left after delete) — 3.0.0의 claim()이 다루는 상황.

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	await process_frame
	var impl = load(get_script().resource_path.get_base_dir() + "/gen_photo220_impl.gd").new()
	var args := OS.get_cmdline_user_args()
	impl.run(args[0], args[1], args[2])
	quit(0)
