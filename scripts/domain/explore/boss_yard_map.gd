class_name BossYardMap
extends RefCounted
## 3D 보스 마당 땅(W5, docs/world3d/03 §10). 섬 콘텐츠의 boss_yard(바닥·밑·둘레·장식 블록)로 둥근 마당을 메모리에 짓는다.
## 둥근 바닥(반지름 R) + 두 칸 높이 둘레 담 + 그 바깥 보이지 않는 벽(뛰어넘어 나가지 못하게). 무작위 없음, 저장 안 함.
## 보스는 북쪽(z 작은 쪽), 주인공은 남쪽에서 시작한다.

const R := 9
const CENTER := Vector2i(12, 12)
const WALK_Y := 2
const WALL_H := 8
## 보스 둘레 보이지 않는 벽(W5 리뷰): 보스 몸에 붙어 서면 굴러오는 공이 나타나자마자 닿는 것을 막는다.
const BOSS_BLOCK_R := 2.9
const BOSS_BLOCK_H := 5


static func build(yard: Dictionary, types: BlockTypes) -> LandData:
	var land := LandData.new(types)
	var under := types.num_of(String(yard.get("under", "dirt")))
	var floor_b := types.num_of(String(yard.get("floor", "grass")))
	var rim := types.num_of(String(yard.get("rim", "leaves")))
	var deco: Array = []
	for d in yard.get("deco", []):
		var n := types.num_of(String(d))
		if n != 0:
			deco.append(n)
	var k := 0
	for x in range(CENTER.x - R - 2, CENTER.x + R + 3):
		for z in range(CENTER.y - R - 2, CENTER.y + R + 3):
			var d := Vector2(x - CENTER.x, z - CENTER.y).length()
			if d <= R + 0.5:
				land.set_block(Vector3i(x, 0, z), under)
				land.set_block(Vector3i(x, 1, z), floor_b)
			elif d <= R + 1.5:
				land.set_block(Vector3i(x, 0, z), under)
				land.set_block(Vector3i(x, 1, z), rim)
				land.set_block(Vector3i(x, 2, z), rim)
				land.set_block(Vector3i(x, 3, z), rim)
				# 둘레 담 위 장식(정해진 차례로 몇 칸마다)
				if not deco.is_empty() and (x + 2 * z) % 5 == 0:
					var b: int = deco[k % deco.size()]
					k += 1
					land.set_block(Vector3i(x, 4, z), b)
			if d > R + 0.5 and d <= R + 2.5:
				for y in range(WALK_Y - 1, WALK_Y - 1 + WALL_H):
					if land.get_block(Vector3i(x, y, z)) == 0:
						land.blockers[Vector3i(x, y, z)] = true
	var bxz := boss_xz()
	for x in range(CENTER.x - 4, CENTER.x + 5):
		for z in range(CENTER.y - 7, CENTER.y + 2):
			if Vector2(x + 0.5, z + 0.5).distance_to(bxz) <= BOSS_BLOCK_R:
				for y in range(WALK_Y, WALK_Y + BOSS_BLOCK_H):
					land.blockers[Vector3i(x, y, z)] = true
	return land


## 보스 자리(x, z 가운데) — 북쪽
static func boss_xz() -> Vector2:
	return Vector2(CENTER.x + 0.5, CENTER.y - 3 + 0.5)


## 주인공 시작 자리(발) — 남쪽
static func spawn() -> Vector3:
	return Vector3(CENTER.x + 0.5, WALK_Y, CENTER.y + 3 + 0.5)


static func center_xz() -> Vector2:
	return Vector2(CENTER.x + 0.5, CENTER.y + 0.5)
