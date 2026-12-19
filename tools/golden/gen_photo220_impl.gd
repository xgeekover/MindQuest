extends RefCounted
## gen_photo220_fixtures.gd 본체. 2.2.0 코드에서 돈다(PhotoStore 등 새 클래스를 쓰지 않는다).

func run(out_dir: String, src: String, photo_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir + "/repo")
	Game.repository = JsonFileRepository.new(out_dir + "/repo")
	var repo: JsonFileRepository = Game.repository
	repo.delete_slot(3)
	DirAccess.copy_absolute(src, repo.path_for(3))
	var to := out_dir + "/repo/slot_3/photos"
	DirAccess.make_dir_recursive_absolute(to)
	var before := {}
	var d := DirAccess.open(photo_dir)
	for f in d.get_files():
		DirAccess.copy_absolute(photo_dir + "/" + f, to + "/" + f)
		before[f] = FileAccess.get_md5(to + "/" + f)
	var slots := repo.list_slots()
	print("SLOTS slot3 exists ", slots[2]["exists"], " broken ", slots[2].get("broken", false))
	assert(Game.load_profile(3), "2.2.0이 읽음")
	Progression.grant_coins(5)
	assert(Game.save_now(), "2.2.0이 저장함")
	Game.unload()
	var kept := true
	for f in before.keys():
		if not FileAccess.file_exists(to + "/" + f) or FileAccess.get_md5(to + "/" + f) != before[f]:
			kept = false
			print("LOST photo file ", f)
	var after = JSON.parse_string(FileAccess.get_file_as_string(repo.path_for(3)))
	print("PHOTOS written_by ", after["app"]["written_by"], " land_id ", after["build"]["land_id"], " kept ", kept, " files ", before.size())
	repo.delete_slot(3)
	print("PHOTOS left after delete ", DirAccess.dir_exists_absolute(to), " save left ", FileAccess.file_exists(repo.path_for(3)))
