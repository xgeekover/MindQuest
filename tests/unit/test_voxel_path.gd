extends "res://tests/test_case.gd"
## W2 3D 칸 길찾기(docs/world3d/02 §7): 평지, 계단 오르기, 벽 돌기, 내려가기, 못 가는 곳, 한도.

var t: BlockTypes


func before_all() -> void:
	t = Content.block_types()


func test_flat_and_wall() -> void:
	var land := LandData.new(t)
	var p := VoxelPath.find(land, Vector3i(0, 0, 0), Vector3i(5, 0, 0))
	eq(p.size(), 6, "평지 곧게")
	for z in range(-3, 4):
		land.set_block(Vector3i(3, 0, z), 6)
		land.set_block(Vector3i(3, 1, z), 6)
	p = VoxelPath.find(land, Vector3i(0, 0, 0), Vector3i(5, 0, 0))
	ok(p.size() > 6, "두 칸 벽은 돌아감(%d칸)" % p.size())
	for c in p:
		ok(VoxelPath.standable(land, c), "모든 칸에 설 수 있음 %s" % c)


func test_stairs_and_drop() -> void:
	var land := LandData.new(t)
	for i in 4:
		for y in i + 1:
			land.set_block(Vector3i(2 + i, y, 0), 6)
	var p := VoxelPath.find(land, Vector3i(0, 0, 0), Vector3i(5, 4, 0))
	ok(not p.is_empty(), "계단으로 오름")
	eq(p[-1], Vector3i(5, 4, 0))
	for i in range(1, p.size()):
		ok(p[i].y - p[i - 1].y <= 1, "한 번에 한 칸만 오름")
	var back := VoxelPath.find(land, Vector3i(5, 4, 0), Vector3i(7, 0, 0))
	ok(not back.is_empty(), "높은 곳에서 내려옴")


func test_unreachable_and_limits() -> void:
	var land := LandData.new(t)
	for x in range(-2, 3):
		for z in range(-2, 3):
			if absi(x) == 2 or absi(z) == 2:
				land.set_block(Vector3i(x, 0, z), 6)
				land.set_block(Vector3i(x, 1, z), 6)
	eq(VoxelPath.find(land, Vector3i(0, 0, 0), Vector3i(6, 0, 0)), [], "두 칸 벽에 둘러싸이면 못 나감")
	eq(VoxelPath.find(land, Vector3i(0, 0, 0), Vector3i(0, 5, 0)), [], "공중은 설 수 없음")
	eq(VoxelPath.find(LandData.new(t), Vector3i(0, 0, 0), Vector3i(300, 0, 0), 100), [], "찾는 칸 한도(100칸)")
	eq(VoxelPath.find(LandData.new(t), Vector3i(1, 0, 1), Vector3i(1, 0, 1)), [Vector3i(1, 0, 1)], "제자리")


func test_water_cells() -> void:
	var land := LandData.new(t)
	for x in range(2, 5):
		land.set_block(Vector3i(x, -1, 0), t.num_of("water"))
	ok(VoxelPath.standable(land, Vector3i(3, -1, 0)), "물 칸은 설 수 있음(헤엄)")
	var p := VoxelPath.find(land, Vector3i(0, 0, 0), Vector3i(6, 0, 0))
	eq(p.size(), 7, "물 웅덩이를 헤엄쳐 지나감")
