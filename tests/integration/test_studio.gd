extends "res://tests/test_case.gd"
## E5 창작 스튜디오 통합: 작품 저장(종류별 12개)·제목 걸러 내기·지우기(걸어 둔 곳에서도 내림)·망가진 파일,
## 내 집 배치(놓기·돌리기·옮기기·치우기·되돌리기)와 광장 장식 개수 함께 세기(T-E5-06),
## 가구 상점(묶음 사기·배움 잠금), 저장·불러오기, 메인 세이브 300KB 이하, 슬롯 지우기 = 작품 폴더 지우기.

const DIR := "user://test_studio"
var _old_repo
var _old_cfg := ""


func before_all() -> void:
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new(DIR)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_studio_settings.cfg"
	Missions.day_override = "2026-12-17"


func after_all() -> void:
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo
	Settings.config_path = _old_cfg
	Missions.day_override = ""


func _paint(n: int = 1) -> Dictionary:
	var strokes: Array = []
	for i in n:
		strokes.append({"c": "#43a047", "w": 6, "p": [100 + i, 100, 400, 300 + i]})
	return {"v": 1, "kind": "paint", "strokes": strokes}


func _music() -> Dictionary:
	return {"v": 1, "kind": "music", "rows": ["도", "레", "미"], "steps": 8, "notes": [[0, 0], [2, 4]]}


func _flip() -> Dictionary:
	return {"v": 1, "kind": "flipbook", "fps": 4.0, "frames": [_paint(1)["strokes"], [], _paint(2)["strokes"]]}


func test_01_save_list_titles() -> void:
	ok(Game.new_profile(1, "스튜디오", 2, {}), "새 프로필")
	eq(Studio.list(), [], "처음엔 작품 없음")
	eq(Studio.next_title("paint"), "그림 1")
	var r := Studio.save_creation("paint", _paint(), "")
	ok(r["ok"], "그림 저장")
	eq(r["id"], "paint_001")
	eq(Studio.title_of(Studio.entry(r["id"])), "그림 1", "기본 제목")
	eq(Game.stat("creations_saved"), 1, "통계")
	ok(Studio.save_creation("music", _music(), "봄 노래")["ok"])
	ok(Studio.save_creation("flipbook", _flip(), "")["ok"])
	eq(Studio.count("paint"), 1)
	eq(Studio.list().size(), 3)
	ok(not Studio.save_creation("paint", _music(), "")["ok"], "종류가 다르면 거부")
	ok(not Studio.save_creation("paint", {"v": 1, "kind": "paint", "strokes": "x"}, "")["ok"], "틀린 문서 거부")
	eq(Studio.next_title("paint"), "그림 2", "실패한 저장은 번호를 쓰지 않음")
	# 제목 걸러 내기: 연락처·주소·기호
	for bad in ["010-1234-5678", "a@b.kr", "www.test.com", "<b>", "가".repeat(17)]:
		var res := Studio.save_creation("paint", _paint(), bad)
		ok(not res["ok"] and String(res["message"]) != "", "제목 거부: %s" % bad)
	eq(Studio.count("paint"), 1, "거부된 것은 저장 안 함")
	eq(Studio.rename("paint_001", "우리 집 고양이"), "", "이름 바꾸기")
	eq(Studio.title_of(Studio.entry("paint_001")), "우리 집 고양이")
	ne(Studio.rename("paint_001", "http://x"), "", "나쁜 제목으로는 못 바꿈")
	eq(Studio.title_of(Studio.entry("paint_001")), "우리 집 고양이", "그대로")
	var loaded := Studio.load_creation("flipbook_001")
	ok(loaded["ok"])
	# JSON을 거치면 정수·실수 구분이 바뀔 수 있어 값으로 견준다.
	eq(float(loaded["data"]["fps"]), 4.0, "파일에서 같은 fps")
	eq(JSON.stringify(loaded["data"]["frames"], "", true), JSON.stringify(_flip()["frames"], "", true), "파일에서 같은 장면")


func test_02_per_kind_limit() -> void:
	while Studio.count("paint") < Studio.PER_KIND_MAX:
		ok(Studio.save_creation("paint", _paint(2), "")["ok"])
	eq(Studio.count("paint"), 12)
	ok(not Studio.can_save("paint"), "12개면 더 못 저장")
	var r := Studio.save_creation("paint", _paint(), "")
	ok(not r["ok"] and String(r["message"]).contains("12개"), "상한 안내: %s" % r["message"])
	ok(Studio.can_save("music"), "다른 종류는 따로 셈")
	ok(Studio.delete_creation("paint_005"), "하나 지우면")
	ok(Studio.can_save("paint"), "다시 저장 가능")
	var again := Studio.save_creation("paint", _paint(), "")
	ok(again["ok"])
	ne(again["id"], "paint_005", "지운 번호를 다시 쓰지 않음")
	eq(Studio.title_of(Studio.entry(again["id"])), "그림 13", "기본 제목은 계속 늘어남")


func test_03_shop_furniture() -> void:
	Progression.grant_coins(2000)
	var c0 := Game.coins()
	eq(Progression.buy_item("floor_wood", 10), "", "바닥 10개 묶음")
	eq(Game.item_qty("floor_wood"), 10)
	eq(Game.coins(), c0 - int(Content.item("floor_wood")["price"]) * 10, "값 = 개수 × 가격")
	eq(Progression.buy_item("floor_wood", 50), "", "한 번에 10개까지만")
	eq(Game.item_qty("floor_wood"), 20)
	for id in ["furn_bed", "furn_desk", "furn_chair", "furn_frame", "furn_musicbox", "furn_projector"]:
		eq(Progression.buy_item(id), "", "사기 " + id)
	eq(Progression.buy_item("furn_chair"), "", "가구는 여러 개 살 수 있음")
	eq(Game.item_qty("furn_chair"), 2)
	var lock := Progression.buy_item("furn_globe")
	ok(lock.contains("역사 박물관"), "배움 잠금: %s" % lock)
	eq(Game.item_qty("furn_globe"), 0)
	Game.state.learning.set_facility_stage("museum", 2)
	eq(Progression.buy_item("furn_globe"), "", "박물관 2단계면 풀림")
	ok(Content.item("furn_globe").get("price", 0) > 0, "고정 가격(확률 없음)")


func test_04_home_place_rotate_move_undo() -> void:
	eq(Studio.place("furn_bed", 0, 0, 0), "", "침대 놓기")
	eq(Studio.place("furn_bed", 4, 4, 0), HomeRules.ERR_NONE_LEFT, "하나뿐")
	eq(Studio.place("furn_chair", 5, 11, 0), HomeRules.ERR_DOOR, "문 앞 금지")
	eq(Studio.place("furn_chair", 0, 1, 0), HomeRules.ERR_OVERLAP, "겹침 금지")
	eq(Studio.place("furn_desk", 3, 0, 0), "")
	eq(Studio.place("floor_wood", 0, 0, 0), "", "가구 아래 바닥")
	eq(Studio.left_count("floor_wood"), 19)
	eq(Studio.key_at(Vector2i(0, 1)), "o:0,0", "가구 칸을 먼저 고름")
	eq(Studio.rotate("o:3,0"), "", "책상 돌리기")
	eq(int(Studio.entry_at("o:3,0")["rot"]), 1)
	eq(Studio.move("o:3,0", 8, 8, 0), "", "옮기기")
	ok(Studio.entry_at("o:3,0").is_empty() and not Studio.entry_at("o:8,8").is_empty(), "자리 바뀜")
	eq(int(Studio.entry_at("o:8,8")["rot"]), 1, "돌린 것 유지")
	ok(Studio.can_undo())
	ok(Studio.undo(), "되돌리기")
	ok(not Studio.entry_at("o:3,0").is_empty(), "옮기기 전으로")
	ok(Studio.remove("o:3,0"), "치우기")
	eq(Studio.left_count("furn_desk"), 1, "치우면 다시 놓을 수 있음")
	ok(Studio.undo(), "치우기 되돌리기")
	eq(Studio.left_count("furn_desk"), 0)
	for i in Studio.UNDO_MAX + 5:
		Studio.rotate("o:3,0")
	var n := 0
	while Studio.undo():
		n += 1
	ok(n <= Studio.UNDO_MAX, "되돌리기는 %d번까지 (실제 %d)" % [Studio.UNDO_MAX, n])


func test_05_plaza_and_home_share_count() -> void:
	# 광장 장식 8자리는 그대로이고, 같은 장식을 집과 광장에 함께 놓으면 개수를 같이 센다(T-E5-06).
	var decor := ""
	for it in Content.items():
		if String(it["kind"]) == "decor":
			decor = String(it["id"])
			break
	Game.add_item(decor, 1)
	ok(Game.place_decor(0, decor), "광장에 놓기")
	eq(Studio.left_count(decor), 0, "광장에 놓았으면 집에는 남은 것 없음")
	eq(Studio.place(decor, 8, 2, 0), HomeRules.ERR_NONE_LEFT)
	ok(Game.place_decor(0, decor), "같은 자리에 다시 놓기는 됨")
	ok(Game.place_decor(0, ""), "광장에서 치우기")
	eq(Studio.place(decor, 8, 2, 0), "", "그러면 집에 놓을 수 있음")
	ok(not Game.place_decor(1, decor), "집에 놓은 것은 광장에 또 못 놓음")
	eq(Game.placed_count(decor), 1)
	eq(Game.decor().size(), 0, "광장 기록과 집 기록은 따로")
	ok(Studio.home_cells().has("o:8,2"))


func test_06_display_and_gallery() -> void:
	eq(Studio.place("furn_frame", 10, 0, 0), "")
	eq(Studio.place("furn_musicbox", 10, 3, 0), "")
	ok(not Studio.set_display("o:10,0", "music_001"), "액자에는 노래 못 걺")
	ok(Studio.set_display("o:10,0", "paint_001"), "액자에 그림")
	ok(Studio.set_display("o:10,3", "music_001"), "음악 상자에 노래")
	ok(Studio.toggle_gallery("paint_001"), "마을에 걸기")
	ok(Studio.toggle_gallery("flipbook_001"), "플립북도")
	ok(not Studio.toggle_gallery("music_001"), "노래는 게시판에 안 걺")
	ok(Studio.toggle_gallery("paint_002"))
	ok(not Studio.toggle_gallery("paint_003"), "게시판은 3개까지")
	eq(Studio.gallery_ids().size(), 3)
	ok(Studio.delete_creation("paint_001"), "걸어 둔 그림 지우기")
	ok(not Studio.gallery_ids().has("paint_001"), "게시판에서도 내림")
	eq(String(Studio.entry_at("o:10,0").get("show", "")), "", "액자에서도 내림")
	eq(String(Studio.entry_at("o:10,3").get("show", "")), "music_001", "다른 전시는 그대로")
	ok(not Game.repository.creation_store().exists(Game.slot, "paint_001"), "파일도 지움")


func test_07_broken_file_and_reload() -> void:
	var store: CreationStore = Game.repository.creation_store()
	var f := FileAccess.open(store.path_for(Game.slot, "paint_002"), FileAccess.WRITE)
	f.store_string("{망가짐")
	f.close()
	ok(Studio.is_broken("paint_002"), "망가진 작품")
	ok(not Studio.is_broken("paint_003"), "다른 작품은 그대로")
	ok(not Studio.is_broken("music_001"))
	ok(Studio.delete_creation("paint_002"), "망가진 작품도 지울 수 있음")
	var cells_before := Studio.home_cells().duplicate(true)
	var list_before := Studio.list()
	var gal_before := Studio.gallery_ids()
	ok(Game.save_now())
	Game.unload()
	ok(Game.load_profile(1), "다시 불러오기")
	eq(Studio.home_cells(), cells_before, "집 배치 그대로")
	eq(Studio.list(), list_before, "작품 목록 그대로")
	eq(Studio.gallery_ids(), gal_before, "게시판 그대로")
	ok(not Studio.can_undo(), "불러오면 되돌리기 기록은 비움")


func test_08_full_home_save_size_and_slot_delete() -> void:
	ok(Game.new_profile(2, "가득", 3, {}), "새 프로필")
	Game.add_item("floor_tile", 144)
	Game.add_item("furn_plant", 40)
	var floors := 0
	for z in 12:
		for x in 12:
			if Studio.place("floor_tile", x, z, 0) == "":
				floors += 1
	eq(floors, 144, "바닥 144칸")
	var placed := 0
	for z in 12:
		for x in 12:
			if placed >= HomeRules.MAX_OBJECTS:
				break
			if Studio.place("furn_plant", x, z, 0) == "":
				placed += 1
	eq(placed, HomeRules.MAX_OBJECTS, "물건 40개(상한)")
	eq(HomeRules.object_count(Studio.home_cells()), 40)
	eq(Studio.home_cells().size(), 144 + 40, "바닥 144 + 물건 40")
	for k in CreationCodec.KINDS:
		for i in Studio.PER_KIND_MAX:
			var doc: Dictionary = {"paint": _paint(3), "music": _music(), "flipbook": _flip(),
					"figure": FigureData.to_doc(FigureData.template("robot"))}[k]
			ok(Studio.save_creation(k, doc, "작품 제목 %d" % i)["ok"], "%s %d 저장" % [k, i])
	eq(Studio.list().size(), 12 * CreationCodec.KINDS.size(), "작품 종류마다 12개(X8: 블록 친구 포함 48개)")
	ok(Game.save_now())
	var f := FileAccess.open(Game.repository.path_for(2), FileAccess.READ)
	var bytes := f.get_length()
	f.close()
	print("    메인 세이브(바닥 144 + 물건 40 + 작품 %d): %d바이트" % [Studio.list().size(), bytes])
	ok(bytes <= 300 * 1024, "메인 세이브 %d바이트 ≤ 300KB" % bytes)
	var store: CreationStore = Game.repository.creation_store()
	eq(store.list_ids(2).size(), 12 * CreationCodec.KINDS.size(), "작품 파일은 따로")
	var slots: Array = Game.repository.list_slots()
	eq(int(slots[1].get("creations", -1)), 12 * CreationCodec.KINDS.size(), "슬롯 목록에 작품 수")
	Game.unload()
	Game.repository.delete_slot(2)
	ok(not DirAccess.dir_exists_absolute(store.dir_for(2)), "슬롯 지우기 = 작품 폴더도 지움")
	ok(not Game.repository.slot_exists(2))


## E1 형식(작품 목록·집 배치만 있고 counters·gallery 없음)의 studio 칸을 그대로 읽는다.
func test_09_old_studio_shape_loads() -> void:
	ok(Game.new_profile(3, "옛모양", 2, {}), "새 프로필")
	ok(Game.save_now())
	Game.unload()
	var path: String = Game.repository.path_for(3)
	var doc = JSON.parse_string(FileAccess.get_file_as_string(path))
	ok(typeof(doc) == TYPE_DICTIONARY, "세이브 읽기")
	doc["studio"] = {"home": {"cells": {}}, "creations": []}
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(doc))
	f.close()
	ok(Game.load_profile(3), "옛 모양 studio로 불러오기")
	eq(Studio.list(), [], "작품 없음")
	eq(Studio.next_title("paint"), "그림 1", "번호는 1부터")
	eq(Studio.gallery_ids(), [], "게시판 비어 있음")
	eq(Studio.home_cells(), {}, "집 배치 비어 있음")
	ok(Studio.save_creation("paint", _paint(), "")["ok"], "옛 모양에서도 저장")
	eq(Studio.next_title("paint"), "그림 2")
	Game.unload()


func ne(actual, unexpected, msg: String = "") -> void:
	ok(actual != unexpected, "%s (값 %s)" % [msg, str(actual)])
