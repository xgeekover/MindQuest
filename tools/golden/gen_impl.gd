extends RefCounted
## 골든 세이브 시나리오. 지금 코드가 아니라 옛 커밋(1.0.0 3c76d34, 1.1.0 c37324f)의 워크트리에서 돌린다.

var out_dir := ""

func run(args: Array) -> void:
	out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir + "/repo")
	Game.repository = JsonFileRepository.new(out_dir + "/repo")
	for sc in args.slice(1):
		call("_sc_" + sc)
		print("GOLDEN done ", sc)

func _answer_correct() -> void:
	var q: Dictionary = Learning.current_question()
	Learning.submit(q["answer"], 0, 1500)

func _play(facility: String, topic: String, wrong_every: int = 0) -> void:
	Learning.start_session(facility, topic)
	var i := 0
	while not Learning.is_finished():
		i += 1
		if wrong_every > 0 and i % wrong_every == 0:
			var q: Dictionary = Learning.current_question()
			var bad = -1 if String(q["type"]) == "choice" else "__wrong__"
			Learning.submit(bad, 1, 4000)
		else:
			_answer_correct()
	Learning.finish_session()

func _raise_facility(fid: String, target_stage: int) -> void:
	var guard := 0
	while Progression.facility_stage(fid) < target_stage and guard < 200:
		guard += 1
		for t in Content.topics_for(fid, Game.band()):
			if Progression.facility_stage(fid) >= target_stage:
				break
			if int(Game.topic_progress(t["id"]).get("stars", 0)) < 3:
				_play(fid, t["id"], 7)

func _copy_slot(slot: int, name: String) -> void:
	var repo: JsonFileRepository = Game.repository
	DirAccess.copy_absolute(repo.path_for(slot), "%s/%s.json" % [out_dir, name])
	if name == "v1_corrupt_main":
		DirAccess.copy_absolute(repo.backup_path_for(slot), "%s/%s.bak.json" % [out_dir, name])

func _new(slot: int, nick: String, band: int) -> void:
	Game.repository.delete_slot(slot)
	Game.new_profile(slot, nick, band, {"hair": "#2b1d14", "outfit": "#e0524f"})

func _sc_fresh() -> void:
	_new(1, "새싹", 1)
	Game.unload()
	_copy_slot(1, "v1_fresh")

func _mid(name: String) -> void:
	_new(2, "중간탐험가", 2)
	Game.complete_tutorial()
	for fid in ["math", "digital", "science"]:
		_raise_facility(fid, 1)
	_play("library", Content.topics_for("library", 2)[0]["id"], 3)
	Progression.grant_coins(600)
	for it in ["decor_bench", "decor_lamp", "decor_tree", "pet_puppy", "hat_cap"]:
		var err := Progression.buy_item(it)
		assert(err == "", err)
	Game.place_decor(0, "decor_bench")
	Game.place_decor(3, "decor_lamp")
	Game.place_decor(5, "decor_tree")
	Game.set_avatar_value("pet", "pet_puppy")
	Game.set_avatar_value("hat", "hat_cap")
	Learning.record_minigame(String(Content.minigames()[0]["id"]), 7, 10)
	Learning.record_creation(String(Content.minigames()[-1]["id"]))
	Missions.ensure_daily()
	Game.unload()
	_copy_slot(2, name)

func _sc_mid() -> void:
	_mid("v1_mid")

func _sc_from100() -> void:
	_mid("v1_from_100")

func _sc_complete() -> void:
	_new(3, "빛나는도시", 3)
	Game.complete_tutorial()
	for stage in [1, 2, 3]:
		for f in Content.core_facilities():
			_raise_facility(String(f["id"]), stage)
	# answer_log을 500건까지 채운다(실제 학습 경로).
	var topics: Array = Content.topics_for("math", 3)
	var k := 0
	while Game.data["answer_log"].size() < 500 or Game.stat("answers") < 520:
		_play("math", topics[k % topics.size()]["id"], 5)
		k += 1
	Progression.grant_coins(3000)
	for it in Content.items():
		if int(it.get("level", 1)) <= Game.level() and String(it["kind"]) in ["decor", "pet", "hat"]:
			Progression.buy_item(String(it["id"]))
	var placed := 0
	for it in Content.items():
		if String(it["kind"]) == "decor" and Game.has_item(String(it["id"])) and placed < 8:
			Game.place_decor(placed, String(it["id"]))
			placed += 1
	for m in Content.minigames():
		Learning.record_minigame(String(m["id"]), 8, 10)
	Game.unload()
	_copy_slot(3, "v1_complete")

func _sc_band_changed() -> void:
	_new(1, "학년바꿈", 1)
	Game.complete_tutorial()
	_raise_facility("math", 1)
	Game.set_band(3)
	_play("science", Content.topics_for("science", 3)[0]["id"], 4)
	Game.unload()
	_copy_slot(1, "v1_band_changed")

func _sc_corrupt() -> void:
	_new(2, "복구할기록", 2)
	Game.complete_tutorial()
	_play("math", Content.topics_for("math", 2)[0]["id"], 0)
	Game.save_now()   # 직전 저장본이 .bak 으로 회전
	Game.unload()
	var f := FileAccess.open(Game.repository.path_for(2), FileAccess.WRITE)
	f.store_string("{\n\t\"schema_version\": 1,\n\t\"profile\": {\"nickname\": \"복구할")   # 쓰다 끊긴 파일
	f.close()
	_copy_slot(2, "v1_corrupt_main")
