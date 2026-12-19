extends "res://tests/test_case.gd"
## W3 짓기 세션(ADR-020, docs/world3d/02 §6): 열기(처음 집·처음 가방), 놓기·파기·칠하기·끌어 채우기·되돌리기,
## 묘목 자라기, 순간이동 문 목록, 가게, 날기 시간, 가구 칸, 저장 → 다시 열기.

const BASE := "user://test_land_session"
var t: BlockTypes
var _keep: Array = []   # 슬라이스는 GameState를 약하게 잡으므로 시험 동안 붙들어 둔다


func before_all() -> void:
	t = Content.block_types()
	LandStore.new(BASE).remove_all(1)


func after_all() -> void:
	LandStore.new(BASE).remove_all(1)
	DirAccess.remove_absolute(BASE)


func _session(doc: Dictionary = {}) -> LandSession:
	var gs := GameState.new(doc if not doc.is_empty() else {"profile": {}})
	_keep.append(gs)
	var s := LandSession.new()
	s.open(gs.build, null, 1, t, t.starter_bag())
	return s


func test_open_fresh_builds_house() -> void:
	var s := _session()
	ok(s.fresh, "처음 땅")
	ok(s.build.has_land(), "땅 id")
	eq(s.build.count("plank"), 64, "처음 가방")
	eq(s.land.get_block(Vector3i(0, -1, 0)), t.num_of("plank"), "집 터 바닥 나무판")
	eq(s.land.get_block(Vector3i(-7, 0, 0)), t.num_of("white"), "서쪽 벽")
	eq(s.land.get_block(Vector3i(-1, 0, 6)), 0, "문 자리(두 칸)는 비움")
	eq(s.land.get_block(Vector3i(0, 0, 6)), 0)
	eq(s.land.get_block(Vector3i(-2, 1, 6)), t.num_of("plank"), "문틀")
	eq(s.history.size(), 0, "처음 집은 되돌리기 기록에 없음")
	eq(s.build.count("white"), 32, "처음 집은 가방에서 꺼내지 않음")
	eq(LandSession.plot_cell(0, 0), Vector2i(-6, -6))
	eq(LandSession.plot_cell(11, 11), Vector2i(5, 5))


func test_actions_and_undo() -> void:
	var s := _session()
	var p := Vector3i(10, 0, 10)
	ok(s.place(p, "plank")["ok"])
	eq(s.build.count("plank"), 63)
	ok(s.dig(Vector3i(12, -1, 10))["ok"], "잔디 파기")
	eq(s.build.count("grass"), 1)
	ok(s.build.is_unlocked("grass"), "얻은 종류")
	var r := s.paint(p, "brick")
	ok(r["ok"], "칠하기")
	eq(s.land.get_block(p), t.num_of("brick"))
	eq(s.build.count("plank"), 64, "칠한 옛 블록은 가방으로")
	eq(s.build.count("brick"), 31)
	eq(s.paint(p, "brick")["reason"], "same")
	eq(s.paint(Vector3i(10, 5, 10), "brick")["reason"], "not_paintable", "빈 칸은 못 칠함")
	eq(s.paint(p, "sapling")["reason"], "not_paintable", "십자 모양으로는 못 칠함")
	eq(s.history.size(), 3)
	ok(s.undo(), "칠하기 되돌리기")
	eq(s.land.get_block(p), t.num_of("plank"))
	eq(s.build.count("brick"), 32)
	eq(s.build.count("plank"), 63)
	ok(s.undo(), "파기 되돌리기")
	eq(s.land.get_block(Vector3i(12, -1, 10)), LandTerrain.GRASS)
	eq(s.build.count("grass"), 0)
	ok(s.undo(), "놓기 되돌리기")
	eq(s.land.get_block(p), 0)
	eq(s.build.count("plank"), 64)
	ok(not s.undo(), "더 없음")


func test_fill() -> void:
	var s := _session()
	var r := s.fill(Vector3i(20, 0, 20), Vector3i(23, 1, 22), "plank")
	eq(int(r["placed"]), 24, "4×2×3 = 24칸")
	eq(s.build.count("plank"), 40)
	eq(s.history.size(), 1, "한 번의 되돌리기")
	eq(s.fill(Vector3i(0, 0, 30), Vector3i(20, 20, 30), "plank")["reason"], "too_big", "256칸 넘음")
	var r2 := s.fill(Vector3i(30, 0, 30), Vector3i(39, 4, 30), "plank")
	eq(int(r2["placed"]), 40, "가방이 비면 멈춤")
	eq(r2["reason"], "empty_bag")
	ok(s.undo())
	ok(s.undo())
	eq(s.build.count("plank"), 64, "모두 되돌림")


func test_sapling_grows_with_clock() -> void:
	var s := _session()
	ok(s.place(Vector3i(15, 0, 0), "sapling")["ok"])
	eq(s.build.saplings().size(), 1, "심은 묘목 기록")
	eq(s.tick(LandSession.GROW_SECONDS - 1.0), 0, "아직")
	eq(s.tick(2.0), 1, "자람")
	eq(s.land.get_block(Vector3i(15, 0, 0)), t.num_of("log"))
	eq(s.build.saplings().size(), 0, "자란 묘목은 목록에서 빠짐")
	ok(s.dig(Vector3i(15, 0, 0))["ok"], "통나무 캐기")
	eq(s.build.count("log"), 1)


func test_portals_list() -> void:
	var s := _session()
	eq(s.build.count("portal"), 2, "처음 가방 순간이동 문 2개")
	ok(s.place(Vector3i(30, 0, 0), "portal")["ok"])
	ok(s.place(Vector3i(-200, 0, 90), "portal")["ok"])
	eq(s.portal_targets(Vector3i(30, 0, 0)), [Vector3i(-200, 0, 90)], "다른 문")
	ok(s.dig(Vector3i(-200, 0, 90))["ok"])
	eq(s.portal_targets(Vector3i(30, 0, 0)), [], "치운 문은 빠짐")
	ok(s.undo())
	eq(s.portal_targets(Vector3i(30, 0, 0)).size(), 1, "되돌리면 다시")


func test_shop_and_fly() -> void:
	var s := _session()
	var coins := [30]
	var spend := func(n: int) -> bool:
		if coins[0] < n:
			return false
		coins[0] -= n
		return true
	var shop := Content.build_shop()
	var glass: Dictionary = shop.filter(func(e): return e["id"] == "shop_glass")[0]
	var fly: Dictionary = shop.filter(func(e): return e["id"] == "shop_fly")[0]
	ok(s.buy(glass, spend)["ok"], "유리 묶음")
	eq(s.build.count("glass"), 32)
	eq(coins[0], 18)
	ok(s.buy(fly, spend)["ok"], "날기")
	eq(s.build.fly_left(), 180.0)
	eq(s.buy(fly, spend)["reason"], "coins", "코인 모자람")
	eq(s.build.fly_left(), 180.0, "코인이 없으면 그대로")
	ok(s.use_fly(60.0))
	eq(s.build.fly_left(), 120.0)
	ok(not s.use_fly(200.0), "다 씀")
	eq(s.build.fly_left(), 0.0)


func test_blockers() -> void:
	var s := _session()
	s.land.blockers[Vector3i(0, 0, 0)] = true
	s.land.no_dig[Vector3i(0, -1, 0)] = true
	eq(s.place(Vector3i(0, 0, 0), "plank")["reason"], "furniture")
	eq(s.dig(Vector3i(0, -1, 0))["reason"], "furniture_floor")
	var m := VoxelMotor.new(s.land, Vector3(0.5, 0.0, 0.5))
	ok(m.collides(m.pos), "가구 칸은 단단함")
	ok(not VoxelPath.standable(s.land, Vector3i(0, 0, 0)))


func test_save_reopen() -> void:
	var store := LandStore.new(BASE)
	store.remove_all(1)
	var gs := GameState.new({"profile": {}})
	_keep.append(gs)
	var s := LandSession.new()
	s.open(gs.build, store, 1, t, t.starter_bag())
	ok(s.place(Vector3i(40, 0, 40), "glass")["ok"])
	eq(s.save()["errors"], [])
	var s2 := LandSession.new()
	s2.open(gs.build, store, 1, t, t.starter_bag())
	ok(not s2.fresh, "다시 열면 처음 땅 아님")
	eq(s2.moved_stale, "", "내 땅")
	eq(s2.land.get_block(Vector3i(40, 0, 40)), t.num_of("glass"), "놓은 블록")
	eq(s2.land.get_block(Vector3i(-7, 0, 0)), t.num_of("white"), "처음 집 그대로")
	var gs2 := GameState.new({"profile": {}})
	_keep.append(gs2)
	var s3 := LandSession.new()
	s3.open(gs2.build, store, 1, t, t.starter_bag())
	ok(s3.moved_stale != "", "다른 캐릭터면 옛 땅을 옆으로")
	eq(s3.land.get_block(Vector3i(40, 0, 40)), 0)


func test_fly_motor() -> void:
	var land := LandData.new(t)
	var m := VoxelMotor.new(land, Vector3(0.5, 0.0, 0.5))
	m.flying = true
	m.fly_target_y = 10.0
	for i in 180:
		m.tick(Vector3.ZERO, false)
	ok(absf(m.pos.y - 10.0) < 0.05, "날아올라 그 높이에 머묾(%.2f)" % m.pos.y)
	for i in 60:
		m.tick(Vector3(1, 0, 0), false)
	ok(m.pos.x > 7.5, "날 때는 더 빠름(%.2f)" % m.pos.x)
	m.flying = false
	for i in 120:
		m.tick(Vector3.ZERO, false)
	eq(m.pos.y, 0.0, "날기가 끝나면 내려옴")


func test_ray() -> void:
	var land := LandData.new(t)
	land.set_block(Vector3i(3, 2, 3), 6)
	var r := VoxelRay.cast(land, Vector3(3.5, 50, 3.5), Vector3.DOWN)
	ok(r["hit"])
	eq(r["cell"], Vector3i(3, 2, 3))
	eq(r["normal"], Vector3i(0, 1, 0), "윗면")
	r = VoxelRay.cast(land, Vector3(-5, 2.5, 3.5), Vector3.RIGHT)
	eq(r["cell"], Vector3i(3, 2, 3))
	eq(r["normal"], Vector3i(-1, 0, 0), "서쪽 면")
	r = VoxelRay.cast(land, Vector3(20.5, 200, 20.5), Vector3(0.3, -1, 0.2))
	ok(r["hit"] and r["cell"].y == -1, "하늘 멀리서도 땅(잔디)")
	eq(VoxelRay.cast(land, Vector3(0, 5, 0), Vector3.UP)["hit"], false, "하늘로는 안 맞음")


# ---------------------------------------------------------------- W3 코드 리뷰로 고친 것

func test_review_ray_cut_and_start_inside() -> void:
	var land := LandData.new(t)
	land.set_block(Vector3i(3, 4, 3), t.num_of("roof"))
	land.set_block(Vector3i(3, 0, 3), t.num_of("plank"))
	var r := VoxelRay.cast(land, Vector3(3.5, 50, 3.5), Vector3.DOWN, 220.0, 2)
	eq(r["cell"], Vector3i(3, 0, 3), "가린 층(3층 위) 지붕은 지나침")
	r = VoxelRay.cast(land, Vector3(3.5, 50, 3.5), Vector3.DOWN)
	eq(r["cell"], Vector3i(3, 4, 3), "안 가리면 지붕에 맞음")
	# 카메라가 벽 속: 벽을 빠져나온 뒤 처음 블록
	land.set_block(Vector3i(0, 1, 3), t.num_of("white"))
	land.set_block(Vector3i(5, 1, 3), t.num_of("brick"))
	r = VoxelRay.cast(land, Vector3(0.5, 1.5, 3.5), Vector3.RIGHT, 220.0, LandTerrain.MAX_Y, true)
	eq(r["cell"], Vector3i(5, 1, 3), "시작한 벽은 건너뜀")
	eq(r["normal"], Vector3i(-1, 0, 0))
	r = VoxelRay.cast(land, Vector3(0.5, 1.5, 3.5), Vector3.RIGHT)
	eq(r["cell"], Vector3i(0, 1, 3), "건너뛰기 없으면 시작 칸")


func test_review_undo_safety() -> void:
	var s := _session()
	# 나무가 자란 뒤 묘목 심기 되돌리기 → 칸이 바뀌어 버림(묘목·통나무 늘리기 막음)
	ok(s.place(Vector3i(20, 0, 0), "sapling")["ok"])
	var sap := s.build.count("sapling")
	eq(s.tick(LandSession.GROW_SECONDS + 1.0), 1)
	ok(not s.undo(), "자란 나무는 되돌리지 않음")
	eq(s.undo_reason, "undo_changed")
	eq(s.build.count("sapling"), sap, "묘목이 늘지 않음")
	eq(s.land.get_block(Vector3i(20, 0, 0)), t.num_of("log"), "나무 그대로")
	# 판 칸에 가구가 생김 → 되살리지 않음
	s.history.clear()
	ok(s.place(Vector3i(30, 0, 0), "plank")["ok"])
	ok(s.dig(Vector3i(30, 0, 0))["ok"])
	s.land.blockers[Vector3i(30, 0, 0)] = true
	ok(not s.undo(), "가구 칸에 블록을 되살리지 않음")
	eq(s.undo_reason, "undo_furniture")
	s.land.blockers.clear()
	# 캐릭터가 선 칸: 기록은 남기고 멈춤
	ok(s.dig(Vector3i(30, 0, 0))["ok"] == false)   # 이미 빈 칸
	ok(s.place(Vector3i(31, 0, 0), "plank")["ok"])
	ok(s.dig(Vector3i(31, 0, 0))["ok"])
	var n := s.history.size()
	ok(not s.undo([Vector3i(31, 0, 0)]), "캐릭터 칸에는 되살리지 않음")
	eq(s.undo_reason, "player")
	eq(s.history.size(), n, "기록은 남김")
	ok(s.undo([]), "비키면 되돌림")
	eq(s.land.get_block(Vector3i(31, 0, 0)), t.num_of("plank"))
	eq(LandSession.reason_text("undo_changed").is_empty(), false)


func test_review_rug_cell_no_place() -> void:
	var s := _session()
	s.land.no_place[Vector3i(40, 0, 1)] = true
	eq(s.place(Vector3i(40, 0, 1), "plank")["reason"], "furniture", "깔개 칸에는 블록 못 놓음")
	ok(s.place(Vector3i(40, 0, 2), "plank")["ok"], "옆 칸은 됨")


func test_review_fly_and_clock_precision() -> void:
	var s := _session()
	s.build.set_fly_left(180.0)
	for i in 600:
		s.use_fly(1.0 / 60.0)
	ok(absf(s.build.fly_left() - 170.0) < 0.05, "10초 날면 10초 줄어듦(%.2f)" % s.build.fly_left())
	var c0 := s.build.clock()
	for i in 600:
		s.build.set_clock(s.build.clock() + 1.0 / 60.0)
	ok(absf(s.build.clock() - c0 - 10.0) < 0.05, "땅 시계 10초(%.2f)" % (s.build.clock() - c0))


func test_review_broken_numbers_in_save() -> void:
	var gs := GameState.new({"profile": {}, "build": {"land_id": "x", "clock": [1], "fly_left": {"a": 1}}})
	_keep.append(gs)
	eq(gs.build.clock(), 0.0, "숫자가 아닌 시계는 0")
	eq(gs.build.fly_left(), 0.0, "숫자가 아닌 날기 시간은 0")


func test_review_prune_lists_on_open() -> void:
	var gs := GameState.new({"profile": {}, "build": {"land_id": "keep", "bag": {}, "saplings": [[1, 0, 50, 0.0]], "portals": [[2, 0, 50]]}})
	_keep.append(gs)
	var s := LandSession.new()
	s.open(gs.build, null, 1, t, t.starter_bag())
	eq(s.build.saplings().size(), 0, "그 칸에 묘목이 없으면 목록에서 뺌")
	eq(s.build.portals().size(), 0, "그 칸에 문이 없으면 목록에서 뺌")


class _NoClaimStore:
	extends LandStore
	func claim(_slot: int, _land_id: String) -> Dictionary:
		return {"moved": "", "error": "cannot move"}


func test_review_claim_failure_is_read_only() -> void:
	var gs := GameState.new({"profile": {}})
	_keep.append(gs)
	var s := LandSession.new()
	s.open(gs.build, _NoClaimStore.new(BASE), 1, t, t.starter_bag())
	ok(s.read_only, "남의 땅 폴더를 못 치우면 보기만")
	eq(s.claim_error, "cannot move")
	ok(not s.build.has_land(), "남의 땅을 내 땅 id로 덮지 않음")


func test_review_meta_missing_adopts_own_land() -> void:
	var store := LandStore.new(BASE)
	store.remove_all(1)
	var gs := GameState.new({"profile": {}})
	_keep.append(gs)
	var s := LandSession.new()
	s.open(gs.build, store, 1, t, t.starter_bag())
	ok(s.place(Vector3i(44, 0, 44), "glass")["ok"])
	eq(s.save()["errors"], [])
	DirAccess.remove_absolute(store.dir_for(1) + "/meta.json")   # 쓰는 중 꺼진 것처럼
	var s2 := LandSession.new()
	s2.open(gs.build, store, 1, t, t.starter_bag())
	eq(s2.moved_stale, "", "meta가 없어도 내 땅을 옆으로 치우지 않음")
	eq(s2.land.get_block(Vector3i(44, 0, 44)), t.num_of("glass"), "놓은 블록 그대로")
	eq(String(store.meta(1).get("land_id", "")), gs.build.land_id(), "meta 다시 씀")
	ok(not FileAccess.file_exists(store.dir_for(1) + "/meta.json.tmp"), "임시 파일 없음")
	# 망가진 meta(반쯤 씀)도 같음
	var f := FileAccess.open(store.dir_for(1) + "/meta.json", FileAccess.WRITE)
	f.store_string("{\"format\": 1, \"land")
	f.close()
	var s3 := LandSession.new()
	s3.open(gs.build, store, 1, t, t.starter_bag())
	eq(s3.moved_stale, "", "망가진 meta도 내 땅으로")
	eq(s3.land.get_block(Vector3i(44, 0, 44)), t.num_of("glass"))
