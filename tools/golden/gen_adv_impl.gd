extends RefCounted
## gen_adv_fixtures.gd가 2.0.0 사본에서 부르는 본체(T-A4-02). 자동 로드(Game 등)를 쓰려고 따로 둔다.

const ADV := {
	"worlds": ["w1"],
	"stages": {"w1_s1": {"clear": true, "clears": 2, "stars": [true, false, true], "best_shards": 14, "codex": false}},
	"bosses": [],
	"assist": null,
}

var out_dir := ""


func run(dir: String) -> void:
	out_dir = dir
	var impl = load(get_script().resource_path.get_base_dir() + "/gen_impl.gd").new()
	impl.out_dir = out_dir
	DirAccess.make_dir_recursive_absolute(out_dir + "/repo")
	Game.repository = JsonFileRepository.new(out_dir + "/repo")
	impl._mid("v2_200_mid")
	print("ADV made v2_200_mid")
	var doc = JsonUtil.normalize(JSON.parse_string(FileAccess.get_file_as_string(out_dir + "/v2_200_mid.json")))
	assert(int(doc["schema_version"]) == 2, "2.0.0이 쓴 세이브는 v2")
	assert(not doc.has("adventure"), "2.0.0 세이브에는 모험 키가 없음")
	doc["adventure"] = ADV.duplicate(true)
	_write("v2_adventure_partial.json", doc)
	# 2.0.0 코드로 읽고 → 바꾸고 → 저장
	var repo: JsonFileRepository = Game.repository
	Game.repository.delete_slot(3)
	DirAccess.copy_absolute(out_dir + "/v2_adventure_partial.json", repo.path_for(3))
	var ok := Game.load_profile(3)
	assert(ok, "2.0.0이 읽음")
	var before := Game.coins()
	Progression.grant_coins(5)
	assert(Game.coins() == before + 5)
	assert(Game.save_now(), "2.0.0이 저장함")
	Game.unload()
	DirAccess.copy_absolute(repo.path_for(3), out_dir + "/v2_adventure_partial_after_200.json")
	var after = JSON.parse_string(FileAccess.get_file_as_string(out_dir + "/v2_adventure_partial_after_200.json"))
	print("ADV after has adventure: ", after.has("adventure"), " same: ", JSON.stringify(JsonUtil.normalize(after.get("adventure"))) == JSON.stringify(ADV), " coins ", before, "->", int(after["profile"]["coins"]))


func _write(name: String, d: Dictionary) -> void:
	var f := FileAccess.open(out_dir + "/" + name, FileAccess.WRITE)
	f.store_string(JSON.stringify(d, "\t"))
	f.close()
