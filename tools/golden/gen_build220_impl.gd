extends RefCounted
## gen_build220_fixtures.gd 본체. 2.2.0 코드에서 돈다(새 클래스 LandStore 등을 쓰지 않는다).

const BUILD := {
	"land_id": "l20261219_w2fix",
	"bag": {"plank": 30, "glass": 4, "dirt": 12, "grass": 3, "future_block": 2},
	"unlocked": ["plank", "glass", "brick", "white", "roof", "water", "sapling", "campfire", "dirt", "grass"],
	"last_pos": [3, 4, 2],
	"saplings": [[12, 0, 3, 120]],
	"future_sub_key": {"x": 1},
}

var out_dir := ""


func run(dir: String, src: String, land_dir: String) -> void:
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir + "/repo")
	Game.repository = JsonFileRepository.new(out_dir + "/repo")
	var doc = JsonUtil.normalize(JSON.parse_string(FileAccess.get_file_as_string(src)))
	doc["build"] = BUILD.duplicate(true)
	_write("v2_build_w2.json", doc)
	var repo: JsonFileRepository = Game.repository
	repo.delete_slot(3)
	DirAccess.copy_absolute(out_dir + "/v2_build_w2.json", repo.path_for(3))
	var land_to := out_dir + "/repo/slot_3/land"
	DirAccess.make_dir_recursive_absolute(land_to)
	var before := {}
	var d := DirAccess.open(land_dir)
	for f in d.get_files():
		DirAccess.copy_absolute(land_dir + "/" + f, land_to + "/" + f)
		before[f] = FileAccess.get_md5(land_to + "/" + f)
	var ok := Game.load_profile(3)
	assert(ok, "2.2.0이 읽음")
	var coins := Game.coins()
	Progression.grant_coins(5)
	assert(Game.save_now(), "2.2.0이 저장함")
	Game.unload()
	DirAccess.copy_absolute(repo.path_for(3), out_dir + "/v2_build_w2_after_220.json")
	var after = JSON.parse_string(FileAccess.get_file_as_string(out_dir + "/v2_build_w2_after_220.json"))
	var kept_build := JSON.stringify(JsonUtil.normalize(after.get("build"))) == JSON.stringify(JsonUtil.normalize(BUILD.duplicate(true)))
	var kept_land := true
	for f in before.keys():
		if not FileAccess.file_exists(land_to + "/" + f) or FileAccess.get_md5(land_to + "/" + f) != before[f]:
			kept_land = false
			print("LOST land file ", f)
	print("BUILD written_by ", after["app"]["written_by"], " build kept ", kept_build, " LAND kept ", kept_land,
		" files ", before.size(), " coins ", coins, "->", int(after["profile"]["coins"]))
	if not kept_build:
		print("BUILD after = ", JSON.stringify(after.get("build")))


func _write(name: String, dd: Dictionary) -> void:
	var f := FileAccess.open(out_dir + "/" + name, FileAccess.WRITE)
	f.store_string(JSON.stringify(dd, "\t"))
	f.close()
