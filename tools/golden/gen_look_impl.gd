extends RefCounted
## gen_look_fixtures.gd가 2.1.0 사본에서 부르는 본체(VT-02). 자동 로드(Game 등)를 쓰려고 따로 둔다.

const NEW_KEYS := {
	"hair_style": "pigtails", "eyes": "big", "brows": "thin", "mouth": "open", "eye_color": "#8a5ac8",
	"face_marks": "blush,lashes", "top_style": "hoodie", "bottom_style": "skirt", "bottom": "#5c6bc0",
	"onepiece": "none", "acc_head": "acc_ribbon", "acc_face": "none", "acc_body": "none",
}

var out_dir := ""


func run(dir: String, src: String) -> void:
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir + "/repo")
	Game.repository = JsonFileRepository.new(out_dir + "/repo")
	var doc = JsonUtil.normalize(JSON.parse_string(FileAccess.get_file_as_string(src)))
	assert(int(doc["schema_version"]) == 2)
	for k in NEW_KEYS.keys():
		doc["avatar"][k] = NEW_KEYS[k]
	doc["inventory"]["acc_ribbon"] = 1
	_write("v2_look_v1.json", doc)
	var repo: JsonFileRepository = Game.repository
	Game.repository.delete_slot(3)
	DirAccess.copy_absolute(out_dir + "/v2_look_v1.json", repo.path_for(3))
	var ok := Game.load_profile(3)
	assert(ok, "2.1.0이 읽음")
	var before := Game.coins()
	Progression.grant_coins(5)
	Game.set_avatar_value("hair", "#1f1f1f")
	assert(Game.save_now(), "2.1.0이 저장함")
	Game.unload()
	DirAccess.copy_absolute(repo.path_for(3), out_dir + "/v2_look_v1_after_210.json")
	var after = JSON.parse_string(FileAccess.get_file_as_string(out_dir + "/v2_look_v1_after_210.json"))
	var kept := true
	for k in NEW_KEYS.keys():
		if String(after["avatar"].get(k, "")) != String(NEW_KEYS[k]):
			kept = false
	print("LOOK written_by ", after["app"]["written_by"], " kept ", kept, " coins ", before, "->", int(after["profile"]["coins"]), " hair ", after["avatar"]["hair"])


func _write(name: String, d: Dictionary) -> void:
	var f := FileAccess.open(out_dir + "/" + name, FileAccess.WRITE)
	f.store_string(JSON.stringify(d, "\t"))
	f.close()
