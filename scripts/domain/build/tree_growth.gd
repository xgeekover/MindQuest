class_name TreeGrowth
extends RefCounted
## 묘목이 자라 나무가 되는 모양(W2, OD-W06). 시간에 따라 자라게 하는 것은 W3(build.saplings).
## 모양: 줄기(통나무) height칸, 맨 위 두 층은 5×5 잎(네 모서리 빼고), 그 위 3×3 잎, 꼭대기 십자 잎.
## 잎은 빈 칸에만 놓는다(지어 둔 블록을 덮지 않는다). 줄기 자리 위가 막혀 있으면 자라지 않는다.
## 무작위 없음: 같은 자리 같은 땅이면 늘 같은 나무.


static func shape(base: Vector3i, height: int) -> Dictionary:
	var trunk: Array = []
	for i in height:
		trunk.append(base + Vector3i(0, i, 0))
	var leaves: Array = []
	var top := base.y + height
	for dy in [-2, -1]:
		for dx in range(-2, 3):
			for dz in range(-2, 3):
				if absi(dx) == 2 and absi(dz) == 2:
					continue
				if dx == 0 and dz == 0:
					continue
				leaves.append(Vector3i(base.x + dx, top + dy, base.z + dz))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			leaves.append(Vector3i(base.x + dx, top, base.z + dz))
	for v in [Vector3i(0, 1, 0), Vector3i(1, 1, 0), Vector3i(-1, 1, 0), Vector3i(0, 1, 1), Vector3i(0, 1, -1)]:
		leaves.append(Vector3i(base.x, top, base.z) + v)
	return {"trunk": trunk, "leaves": leaves}


## p의 묘목을 나무로. 자랐으면 true.
static func grow(land: LandData, p: Vector3i) -> bool:
	var t := land.types
	var cur := land.get_block(p)
	if cur == 0:
		return false
	var g = t.defs[cur].get("grows")
	if typeof(g) != TYPE_DICTIONARY:
		return false
	var log_num := t.num_of(String(g.get("trunk", "")))
	var leaf_num := t.num_of(String(g.get("leaves", "")))
	var h := int(g.get("height", 4))
	var s := shape(p, h)
	for i in range(1, s["trunk"].size()):
		var q: Vector3i = s["trunk"][i]
		if not land.can_edit(q) or land.get_block(q) != 0:
			return false
	if not land.can_edit(p):
		return false
	for q in s["trunk"]:
		land.set_block(q, log_num)
	for q in s["leaves"]:
		if land.can_edit(q) and land.get_block(q) == 0:
			land.set_block(q, leaf_num)
	return true
