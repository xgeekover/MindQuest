extends "res://tests/test_case.gd"
## ContentRegistry: manifest 순서, 팩 폴더, id 충돌은 덮어쓰지 않고 오류 (ADR-009).

const DIR := "user://test_registry"


func after_all() -> void:
	_rm(DIR)


func _rm(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	for sub in d.get_directories():
		_rm(path + "/" + sub)
	for f in d.get_files():
		d.remove(f)
	DirAccess.remove_absolute(path)


func _w(rel: String, v) -> void:
	var p := DIR + "/" + rel
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(JSON.stringify(v))
	f.close()


func test_real_manifest_matches_110_content() -> void:
	var reg := ContentRegistry.new().load_all()
	eq(reg.errors.size(), 0, "실제 콘텐츠 오류 없음 %s" % str(reg.errors))
	eq(reg.packs, ["core", "town_life", "quest_world", "projects", "studio", "character", "knowledge_world", "english", "adventure", "build", "snow_town", "desert_town", "cloud_town", "sea_town", "dino_town", "cave_town"], "E2 town_life, E3 quest_world, E4 projects, E5 studio, E6 character, E7 knowledge_world, R1 english, A4 adventure, W2 build, S1 snow_town, D1 desert_town, C1 cloud_town, O1 sea_town, J1 dino_town, U1 cave_town 팩 추가")
	eq(reg.data["facilities"].size(), 33, "E7 지역 학습소 2곳 + R1 영어 회관 + S3 눈꽃 마을 배움터 4곳 + D1 사막 마을 배움터 4곳 + C1 구름 마을 배움터 4곳 + O2 바닷속 마을 배움터 4곳 + J2 쥐라기 마을 배움터 4곳 + U2 땅속 마을 배움터 4곳(town_life 등은 시설을 더하지 않음)")
	ok(reg.data["requests"].size() >= 9, "주민 부탁 템플릿")
	eq(reg.data["questions"].size(), 1304 + 160 + 12 + 220 + 160 + 240 + 240 + 240 + 240 + 240 + 240, "E7 지역 문항 160개 + Q3 듣기 문항 12개 + R2 국어·과학·역사 220개 + R1 영어 160개 + S3 눈꽃 마을 240개 + D1 사막 마을 240개 + C1 구름 마을 240개 + O2 바닷속 마을 240개 + J2 쥐라기 마을 240개 + U2 땅속 마을 240개")
	eq(reg.data["regions"].size(), 2)
	eq(reg.data["sources"].size(), 7)
	eq(reg.data["missions"]["main"].size(), 10)
	eq(Content.core_facilities().size(), 6, "core 시설 6곳")


func test_pack_merge_and_collision() -> void:
	_rm(DIR)
	_w("manifest.json", {"format": 1, "load_order": ["core", "extra", "bad"],
		"packs": {"core": {"requires": [], "files": {"items": ["items.json"], "missions": ["missions.json"]}}}})
	_w("items.json", [{"id": "a"}, {"id": "b"}])
	_w("missions.json", {"main": [{"id": "m1"}], "daily_pool": []})
	_w("packs/extra/manifest.json", {"requires": ["core"], "files": {"items": ["more.json"], "missions": ["m.json"]}})
	_w("packs/extra/more.json", [{"id": "c"}, {"id": "a", "note": "겹침"}])
	_w("packs/extra/m.json", {"main": [{"id": "m2"}]})
	_w("packs/bad/manifest.json", {"requires": ["nope"], "files": {"secrets": ["x.json"]}})
	var reg := ContentRegistry.new(DIR).load_all()
	var ids: Array = []
	for it in reg.data["items"]:
		ids.append(it["id"])
	eq(ids, ["a", "b", "c"], "순서대로 합치고 겹친 항목은 버림")
	ok(not reg.data["items"][0].has("note"), "앞 팩 항목이 덮어써지지 않음")
	eq(reg.data["missions"]["main"].size(), 2)
	var joined := " | ".join(PackedStringArray(reg.errors))
	ok(joined.contains("items id a in pack extra already defined by pack core"), "충돌 오류")
	ok(joined.contains("requires nope"), "필요 팩 누락 오류")
	ok(joined.contains("unknown kind secrets"), "모르는 종류 오류")


func test_optional_pack_missing_is_skipped() -> void:
	# 2.0.0: optional 팩은 폴더가 없으면 오류 없이 건너뛴다(검수 전 지역 팩을 뺀 빌드). optional이 아니면 오류.
	_rm(DIR)
	_w("manifest.json", {"format": 1, "load_order": ["base", "ghost", "lost"], "optional": ["ghost"],
		"packs": {"base": {"files": {"facilities": ["f.json"]}}}})
	_w("f.json", [{"id": "f1", "name": "시설"}])
	var reg := ContentRegistry.new(DIR).load_all()
	eq(reg.packs, ["base"], "읽은 팩은 base만")
	eq(reg.skipped, ["ghost"], "선택 팩은 건너뜀")
	ok(not reg.errors.is_empty() and reg.errors.all(func(e): return String(e).contains("lost")), "선택이 아닌 빠진 팩만 오류 %s" % str(reg.errors))
	var real := ContentRegistry.new().load_all()
	eq(real.skipped, [], "실제 콘텐츠는 지역 팩이 들어 있음")
	ok(Content.has_pack("knowledge_world") and not Content.has_pack("ghost"), "Content.has_pack")

