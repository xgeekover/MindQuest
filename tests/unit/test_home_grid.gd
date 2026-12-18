extends "res://tests/test_case.gd"
## E5 내 집 격자 규칙(HomeRules)과 격자 A* 길찾기(GridPath) (T-E5-01, OD-05 B).
## 순수 규칙이라 화면·세이브 없이 본다. 아이템 정의는 실제 콘텐츠(studio 팩)를 쓴다.

var items: Dictionary


func before_all() -> void:
	items = Content.item_map()


func _cells(list: Array) -> Dictionary:
	# list: [[item, x, z, rot], ...]
	var out := {}
	for e in list:
		var sp := HomeRules.spec(items[e[0]])
		out[HomeRules.key(sp["layer"], e[1], e[2])] = {"item": e[0], "rot": e[3]}
	return out


func test_spec_and_rotation() -> void:
	var bed := HomeRules.spec(items["furn_bed"])
	eq(bed["size"], Vector2i(1, 2), "침대 1×2")
	eq(bed["layer"], "o")
	ok(bed["solid"], "침대는 막힘")
	eq(HomeRules.rotated_size(bed["size"], 1), Vector2i(2, 1), "90도 돌리면 2×1")
	eq(HomeRules.rotated_size(bed["size"], 2), Vector2i(1, 2), "180도는 그대로")
	var rug := HomeRules.spec(items["furn_rug"])
	ok(not rug["solid"], "깔개는 지나갈 수 있음")
	var floor := HomeRules.spec(items["floor_wood"])
	eq(floor["layer"], "f", "바닥은 아래층")
	ok(not floor["solid"])
	eq(HomeRules.spec(items["furn_frame"])["display"], "paint", "액자는 그림")
	eq(HomeRules.spec(items["furn_musicbox"])["display"], "music")
	eq(HomeRules.spec(items["furn_projector"])["display"], "flipbook")
	# 광장 장식은 집에도 놓을 수 있고 2×2
	var decor_id := ""
	for id in items.keys():
		if String(items[id].get("kind", "")) == "decor":
			decor_id = id
			break
	eq(HomeRules.spec(items[decor_id])["size"], Vector2i(2, 2), "광장 장식은 2×2")
	eq(HomeRules.spec(items.get("hat_cap", {"kind": "hat"})), {}, "모자는 집에 놓지 않음")


func test_keys() -> void:
	eq(HomeRules.key("o", 3, 4), "o:3,4")
	eq(HomeRules.parse_key("f:11,0"), {"layer": "f", "x": 11, "z": 0})
	eq(HomeRules.parse_key("x:1,2"), {}, "모르는 층")
	eq(HomeRules.parse_key("o:1"), {}, "형식 틀림")
	eq(HomeRules.parse_key("o:a,b"), {}, "숫자 아님")
	eq(HomeRules.cell_at(Vector2(0.2, 11.9)), Vector2i(0, 11))
	eq(HomeRules.cell_at(Vector2(-0.1, 3)), Vector2i(-1, -1), "집 밖")
	eq(HomeRules.cell_at(Vector2(12.0, 3)), Vector2i(-1, -1), "집 밖")
	eq(HomeRules.center_of(HomeRules.spec(items["furn_desk"]), 2, 3, 0), Vector2(3.0, 3.5), "2×1 책상 가운데")
	eq(HomeRules.center_of(HomeRules.spec(items["furn_desk"]), 2, 3, 1), Vector2(2.5, 4.0), "돌린 책상 가운데")


func test_check_place() -> void:
	var cells := {}
	eq(HomeRules.check_place(cells, items, "furn_bed", 0, 0, 0, 1), "", "빈 집에 놓기")
	eq(HomeRules.check_place(cells, items, "furn_bed", 11, 11, 0, 1), HomeRules.ERR_OUT, "1×2가 아래로 넘침")
	eq(HomeRules.check_place(cells, items, "furn_bed", 11, 10, 0, 1), "", "끝 칸 딱 맞게")
	eq(HomeRules.check_place(cells, items, "furn_bed", 10, 11, 1, 1), "", "돌리면 가로로 들어감")
	eq(HomeRules.check_place(cells, items, "furn_bed", -1, 0, 0, 1), HomeRules.ERR_OUT)
	eq(HomeRules.check_place(cells, items, "furn_bed", 0, 0, 0, 0), HomeRules.ERR_NONE_LEFT, "가진 것 없음")
	eq(HomeRules.check_place(cells, items, "nope", 0, 0, 0, 1), HomeRules.ERR_UNKNOWN)
	eq(HomeRules.check_place(cells, items, "furn_chair", 5, 11, 0, 1), HomeRules.ERR_DOOR, "문 앞은 막는 물건 금지")
	eq(HomeRules.check_place(cells, items, "furn_rug", 5, 10, 0, 1), "", "깔개는 문 앞에도 됨")
	eq(HomeRules.check_place(cells, items, "floor_wood", 5, 11, 0, 1), "", "바닥도 문 앞에 됨")
	cells = _cells([["furn_bed", 0, 0, 0], ["floor_wood", 0, 0, 0]])
	eq(HomeRules.check_place(cells, items, "furn_chair", 0, 1, 0, 2), HomeRules.ERR_OVERLAP, "침대 아래 칸과 겹침")
	eq(HomeRules.check_place(cells, items, "furn_chair", 1, 1, 0, 2), "", "옆 칸은 됨")
	eq(HomeRules.check_place(cells, items, "floor_wood", 0, 0, 0, 5), HomeRules.ERR_OVERLAP, "바닥끼리 겹침")
	eq(HomeRules.check_place(cells, items, "floor_wood", 0, 1, 0, 5), "", "가구 아래(다른 층)에는 바닥을 깔 수 있음")
	eq(HomeRules.check_place(cells, items, "furn_bed", 0, 0, 0, 2), HomeRules.ERR_OVERLAP)
	eq(HomeRules.check_place(cells, items, "furn_bed", 0, 0, 1, 1, 0, "o:0,0"), "", "옮기는 중인 자기 자신은 무시")
	eq(HomeRules.check_place(cells, items, "furn_bed", 4, 4, 0, 1), HomeRules.ERR_NONE_LEFT, "하나뿐인 침대는 이미 놓음")
	eq(HomeRules.check_place(cells, items, "furn_bed", 4, 4, 0, 2), "", "두 개 가졌으면 하나 더")
	eq(HomeRules.check_place({}, items, "furn_chair", 4, 4, 0, 2, 2), HomeRules.ERR_NONE_LEFT, "광장에 놓은 것도 셈")


func test_max_objects() -> void:
	var list: Array = []
	for i in HomeRules.MAX_OBJECTS:
		list.append(["furn_plant", i % 12, floori(i / 12.0), 0])
	var cells := _cells(list)
	eq(HomeRules.object_count(cells), HomeRules.MAX_OBJECTS)
	eq(HomeRules.check_place(cells, items, "furn_plant", 0, 8, 0, 99), HomeRules.ERR_MAX, "40개 상한")
	eq(HomeRules.check_place(cells, items, "floor_wood", 0, 8, 0, 99), "", "바닥은 상한에 안 셈")
	eq(HomeRules.count_item(cells, "furn_plant"), HomeRules.MAX_OBJECTS)


func test_blocked_and_valid_entries() -> void:
	var cells := _cells([["furn_desk", 2, 2, 1], ["furn_rug", 6, 6, 0], ["floor_tile", 0, 0, 0]])
	var b := HomeRules.blocked_cells(cells, items)
	eq(b.size(), 2, "돌린 책상 1×2만 막힘")
	ok(Vector2i(2, 2) in b and Vector2i(2, 3) in b)
	# 잘못된 기록은 화면에서만 빠진다(원본은 그대로)
	var bad := cells.duplicate(true)
	bad["o:11,11"] = {"item": "furn_bed", "rot": 0}          # 집 밖으로 넘침
	bad["o:2,3"] = {"item": "furn_chair", "rot": 0}          # 책상과 겹침
	bad["o:9,9"] = {"item": "no_such_item", "rot": 0}        # 모르는 아이템
	bad["f:4,4"] = {"item": "furn_chair", "rot": 0}          # 층이 틀림
	bad["zz"] = {"item": "furn_chair"}                        # 키 형식 틀림
	bad["o:8,8"] = "망가진 값"                                  # 사전이 아님
	var v := HomeRules.valid_entries(bad, items)
	eq(v.size(), 3, "올바른 3개만 남음")
	ok(v.has("o:2,2") and v.has("o:6,6") and v.has("f:0,0"))
	eq(bad.size(), 9, "원본은 지우지 않음")
	eq(HomeRules.count_item(bad, "furn_chair"), 3, "사전이 아닌 값은 세지 않음")
	for code in [HomeRules.ERR_OUT, HomeRules.ERR_OVERLAP, HomeRules.ERR_DOOR, HomeRules.ERR_MAX,
			HomeRules.ERR_NONE_LEFT, HomeRules.ERR_UNKNOWN]:
		ok(HomeRules.reason_text(code) != "", "까닭 문구 %s" % code)


func test_grid_path_goes_around() -> void:
	# 집 12m = 작은 칸 24×24. 가운데 세로 벽(x=6, z=0..9)을 막고 왼쪽 → 오른쪽으로 간다.
	var g := GridPath.new(24, 24, 0.5, Vector2.ZERO)
	var wall: Array = []
	for z in 10:
		wall.append(Vector2i(6, z))
	g.set_blocked_big(wall, 1.0)
	ok(g.is_solid(Vector2i(12, 0)) and g.is_solid(Vector2i(13, 19)), "큰 칸 하나 = 작은 칸 2×2")
	ok(not g.is_solid(Vector2i(12, 20)), "벽 아래는 트임")
	var from := Vector2(2, 2)
	var to := Vector2(10, 2)
	var path := g.find(from, to)
	ok(path.size() >= 2, "꺾어 돌아가는 길")
	eq(path[path.size() - 1], to, "마지막은 도착점")
	# 줄 당기기는 몸 반지름 0.3m로 보지만, A* 이웃 칸끼리는 칸 가운데를 잇는다(벽에서 0.25m).
	# 그래서 구간이 막힌 칸을 지나지 않는지는 반지름 0.2m로 본다. 가구 충돌 상자는 칸보다 0.15m씩
	# 작게 만들어(HomeRegion) 몸(0.35m)이 벽에 걸리지 않는다.
	g.agent_radius = 0.2
	var prev := from
	for p in path:
		ok(g.line_clear(prev, p), "구간마다 막힌 칸 없음")
		prev = p
	g.agent_radius = 0.3
	ok(GridPath.path_length(from, path) > from.distance_to(to) + 8.0, "벽을 돌아 더 길다")
	ok(not g.line_clear(from, to), "곧장 가면 벽에 막힘")


func test_grid_path_edges() -> void:
	var g := GridPath.new(24, 24, 0.5, Vector2(-6, -6))
	eq(g.to_cell(Vector2(-6, -6)), Vector2i(0, 0), "원점 모서리")
	eq(g.cell_center(Vector2i(0, 0)), Vector2(-5.75, -5.75))
	var straight := g.find(Vector2(-4, -4), Vector2(4, 4))
	eq(straight.size(), 1, "막힌 것 없으면 한 번에")
	# 도착 칸이 막혀 있으면 가장 가까운 빈 칸으로
	g.set_blocked_big([Vector2i(9, 9)], 1.0)
	var p := g.find(Vector2(-4, -4), Vector2(3.5, 3.5))
	ok(not p.is_empty(), "막힌 곳 옆까지")
	ok(not g.is_solid(g.to_cell(p[p.size() - 1])), "도착점은 빈 칸")
	# 완전히 둘러싸인 곳은 길이 없음
	var box := GridPath.new(10, 10, 1.0, Vector2.ZERO)
	for i in 10:
		box.set_solid(Vector2i(i, 3))
	eq(box.find(Vector2(1, 1), Vector2(5, 8)).size(), 0, "벽으로 막혀 길 없음")
	eq(box.nearest_free(Vector2i(4, 3)), Vector2i(4, 2), "막힌 칸 옆 빈 칸")
