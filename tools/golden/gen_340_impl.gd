extends RefCounted
## gen_340_fixtures.gd 본체. make330·reread330은 3.3.0 코드에서, make340은 지금 코드에서 돈다.
## 3.3.0에 없는 클래스·함수는 make340 안에서만 부른다(문자열 call로).

var out_dir := ""


func run(mode: String, dir: String) -> void:
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir + "/repo")
	Game.repository = JsonFileRepository.new(out_dir + "/repo")
	var repo: JsonFileRepository = Game.repository
	repo.delete_slot(2)
	match mode:
		"make330":
			pass
			assert(Game.new_profile(2, "삼삼공", 2, {}), "새 캐릭터")
			Game.complete_tutorial()
			var qs: Array = Content.questions_for("m2_muldiv")
			if qs.is_empty():
				qs = Content.questions_for("s2_states")
			for i in 4:
				var q: Dictionary = qs[i % qs.size()] if not qs.is_empty() else {}
				if not q.is_empty():
					Learning.submit_one(String(q.get("topic", "s2_states")), q, q.get("answer"))
			Game.state.adventure.open_world("w1")
			Game.state.adventure.record_clear("w1_s1", {"stars": 2})
			Maker.create(0, 1, 0, [1, 2, 3])
			assert(Game.save_now(), "3.3.0 저장")
			Game.unload()
			DirAccess.copy_absolute(repo.path_for(2), out_dir + "/v2_330_mid.json")
			print("MADE v2_330_mid.json")
		"make340":
			DirAccess.copy_absolute(out_dir + "/v2_330_mid.json", repo.path_for(2))
			assert(Game.load_profile(2), "지금 코드가 3.3.0 세이브를 읽음")
			Learning.set("today_override", "2026-12-21")
			Game.call("set_grade", 4)
			var qs: Array = Content.questions_for("s2_states")
			for i in 3:
				var q: Dictionary = Learning.call("prepare_question", qs[i])
				var oracle = load("res://tests/fixtures/answer_oracle.gd")
				Learning.submit_one("s2_states", q, oracle.wrong(q))
			var rv = Game.state.get("review")
			rv.call("set_forest_day", "2026-12-21")
			Game.state.build.call("set_design_now", "fence16")
			Game.state.build.call("mark_design_done", "area12")
			var maps: Array = Game.state.maker.maps()
			if not maps.is_empty():
				Game.state.maker.update_map(String(maps[0]["id"]), {"topic": "m2_muldiv"})
			assert(Game.save_now(), "3.4.0 저장")
			Game.unload()
			DirAccess.copy_absolute(repo.path_for(2), out_dir + "/v2_340_new.json")
			print("MADE v2_340_new.json")
		"reread330":
			DirAccess.copy_absolute(out_dir + "/v2_340_new.json", repo.path_for(2))
			assert(Game.load_profile(2), "3.3.0이 3.4.0 세이브를 읽음")
			var coins := Game.coins()
			Progression.grant_coins(5)
			assert(Game.save_now(), "3.3.0 저장")
			Game.unload()
			DirAccess.copy_absolute(repo.path_for(2), out_dir + "/v2_340_after_330.json")
			var a = JSON.parse_string(FileAccess.get_file_as_string(out_dir + "/v2_340_new.json"))
			var b = JSON.parse_string(FileAccess.get_file_as_string(out_dir + "/v2_340_after_330.json"))
			print("KEPT review ", JSON.stringify(a.get("review")) == JSON.stringify(b.get("review")), " items ", (a.get("review", {}).get("items", {}) as Dictionary).size())
			print("KEPT build.design ", JSON.stringify(a["build"].get("design")) == JSON.stringify(b.get("build", {}).get("design")))
			print("KEPT profile.grade ", a["profile"].get("grade") == b["profile"].get("grade"))
			print("KEPT maker topic ", JSON.stringify(a["maker"]["maps"][0].get("topic")) == JSON.stringify(b["maker"]["maps"][0].get("topic")))
			print("COINS ", coins, " -> ", int(b["profile"]["coins"]), " written_by ", b["app"]["written_by"])
