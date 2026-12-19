class_name IslandRewards
extends RefCounted
## 섬 보상(W4, docs/world3d/03 §4·§9, OD-W04 B 주운 만큼만). 무작위 없음(CP-03).
## - 흐림이를 반짝이로 만들 때마다 블록 조각 1개. 조각 pieces_per_block개 = piece_order의 다음 색 블록이 열리고 unlock_give개를 가방에.
##   다 열었으면 조각은 하나에 piece_coins 코인.
## - 상자: 정해진 색 블록이 열리고 unlock_give개(한 번만).
## 순수 규칙: 기록(Explore3dSlice·BuildSlice)만 고친다. 코인은 부르는 쪽이 준다(돌려주는 coins).

## 반짝이 하나. 돌려주는 값 {pieces: 지금 모은 조각, opened: 새로 연 블록 id 또는 "", give: 가방에 넣은 수, coins: 줄 코인}
static func on_friend(def: Dictionary, ex: Explore3dSlice, build: BuildSlice) -> Dictionary:
	var iid := String(def.get("id", ""))
	var per := maxi(1, int(def.get("pieces_per_block", 3)))
	var next := next_piece_block(def, ex)
	if next == "":
		return {"pieces": ex.pieces(iid), "opened": "", "give": 0, "coins": int(def.get("piece_coins", 0))}
	var n := ex.pieces(iid) + 1
	if n < per:
		ex.set_pieces(iid, n)
		return {"pieces": n, "opened": "", "give": 0, "coins": 0}
	ex.set_pieces(iid, n - per)
	ex.add_opened(iid, next)
	var give := _give(def, build, next)
	return {"pieces": n - per, "opened": next, "give": give, "coins": 0}


## 조각으로 다음에 열릴 블록(다 열었으면 "")
static func next_piece_block(def: Dictionary, ex: Explore3dSlice) -> String:
	var done := ex.opened(String(def.get("id", "")))
	for b in def.get("piece_order", []):
		if not done.has(String(b)):
			return String(b)
	return ""


## 상자 열기. 처음이면 {opened, give}, 이미 열었으면 {}
static func open_chest(def: Dictionary, chest: Dictionary, ex: Explore3dSlice, build: BuildSlice) -> Dictionary:
	var iid := String(def.get("id", ""))
	if not ex.open_chest(iid, String(chest.get("id", ""))):
		return {}
	var b := String(chest.get("block", ""))
	return {"opened": b, "give": _give(def, build, b)}


static func _give(def: Dictionary, build: BuildSlice, block_id: String) -> int:
	var want := int(def.get("unlock_give", 16))
	var bag := build.bag_for_write()
	var got := BuildBag.add(bag, block_id, want)
	build.note_got({block_id: got})
	return got


## 보스와 친구가 됨(W5): 섬의 모양 블록 묶음(boss_blocks) 가운데 아직 안 연 것을 열고 하나마다 unlock_give개를 가방에.
## 옆 시점 보스 방에서 이긴 기록도 섬에 들어오면 이것으로 맞춘다(같은 세계 보스 기록). 돌려주는 값 [{opened, give}] (이미 다 열었으면 []).
static func on_boss(def: Dictionary, ex: Explore3dSlice, build: BuildSlice) -> Array:
	var iid := String(def.get("id", ""))
	var out: Array = []
	var done := ex.opened(iid)
	for b in def.get("boss_blocks", []):
		var id := String(b)
		if done.has(id):
			continue
		ex.add_opened(iid, id)
		out.append({"opened": id, "give": _give(def, build, id)})
	return out


## 섬에서 연 블록 모두(조각 + 상자 + 보스, 지금 기록)
static func opened_blocks(def: Dictionary, ex: Explore3dSlice) -> Array:
	var iid := String(def.get("id", ""))
	var out := ex.opened(iid)
	for z in def.get("zones", []):
		var ch = z.get("chest")
		if typeof(ch) == TYPE_DICTIONARY and ex.chest_open(iid, String(ch.get("id", ""))):
			out.append(String(ch.get("block", "")))
	return out
