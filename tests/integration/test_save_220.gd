extends "res://tests/test_case.gd"
## 2.2.0 저장 호환(V5): 2.2.0에서 산 옷 무늬·새 장식을 2.1.0이 읽고 저장한 파일(실제 2.1.0 빌드가 만듦)을
## 다시 2.2.0으로 열면 물건과 입은 칸이 그대로다.

const FIX := "res://tests/fixtures/saves"
const DIR := "user://test_save_220"
var _old_repo


func before_all() -> void:
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new(DIR)


func after_all() -> void:
	if Game.has_profile():
		Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo


func test_210_keeps_new_wear() -> void:
	var repo: JsonFileRepository = Game.repository
	repo.delete_slot(2)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var src := FileAccess.get_file_as_string(FIX + "/v2_look_v2_after_210.json")
	var f := FileAccess.open(repo.path_for(2), FileAccess.WRITE)
	f.store_string(src)
	f.close()
	ok(Game.load_profile(2), "2.1.0이 저장한 파일을 2.2.0이 읽음")
	for iid in ["pattern_dots", "acc_star_glasses", "acc_headband", "acc_bowtie"]:
		ok(Game.has_item(iid), "가방에 그대로 " + iid)
	var av := Game.avatar()
	eq(String(av.get("pattern", "")), "pattern_dots", "입은 무늬 그대로")
	eq(String(av.get("acc_face", "")), "acc_star_glasses")
	ok(Character.can_wear("pattern", "pattern_dots"))
	var look := AvatarLook.resolve(av, BlockAvatarBuilder.legacy_slot(av))
	eq(String(look["acc_head"]), "acc_headband")
	var a := AvatarBuilder.build(av)
	ok(a.has_node("Body/Trunk"), "무늬·장식을 입은 캐릭터를 만듦")
	a.free()
	Game.unload()
