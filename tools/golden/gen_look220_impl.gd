extends RefCounted
## 2.2.0 저장 호환(V5): V2에서 생긴 옷 무늬·새 장식(상점 품목)을 2.1.0이 읽고 다시 저장해도 지우지 않는지 본다.
## gen_look_fixtures.gd와 같은 방법으로 2.1.0 사본에서 돌린다(gen_look220_fixtures.gd).

const NEW_AVATAR := {"pattern": "pattern_dots", "acc_face": "acc_star_glasses", "acc_head": "acc_headband", "acc_body": "acc_bowtie"}
const NEW_ITEMS := ["pattern_dots", "acc_star_glasses", "acc_headband", "acc_bowtie"]

var out_dir := ""


func run(dir: String, src: String) -> void:
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir + "/repo")
	Game.repository = JsonFileRepository.new(out_dir + "/repo")
	var doc = JsonUtil.normalize(JSON.parse_string(FileAccess.get_file_as_string(src)))
	for k in NEW_AVATAR.keys():
		doc["avatar"][k] = NEW_AVATAR[k]
	for iid in NEW_ITEMS:
		doc["inventory"][iid] = 1
	_write("v2_look_v2.json", doc)
	var repo: JsonFileRepository = Game.repository
	Game.repository.delete_slot(3)
	DirAccess.copy_absolute(out_dir + "/v2_look_v2.json", repo.path_for(3))
	var ok := Game.load_profile(3)
	assert(ok, "2.1.0이 읽음")
	var before := Game.coins()
	Progression.grant_coins(5)
	assert(Game.save_now(), "2.1.0이 저장함")
	Game.unload()
	DirAccess.copy_absolute(repo.path_for(3), out_dir + "/v2_look_v2_after_210.json")
	var after = JSON.parse_string(FileAccess.get_file_as_string(out_dir + "/v2_look_v2_after_210.json"))
	var kept := true
	for k in NEW_AVATAR.keys():
		if String(after["avatar"].get(k, "")) != String(NEW_AVATAR[k]):
			kept = false
			print("LOST avatar ", k)
	for iid in NEW_ITEMS:
		if int(after["inventory"].get(iid, 0)) != 1:
			kept = false
			print("LOST item ", iid)
	print("LOOK2 written_by ", after["app"]["written_by"], " kept ", kept, " coins ", before, "->", int(after["profile"]["coins"]))


func _write(name: String, d: Dictionary) -> void:
	var f := FileAccess.open(out_dir + "/" + name, FileAccess.WRITE)
	f.store_string(JSON.stringify(d, "\t"))
	f.close()
