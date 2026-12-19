class_name BuildShop
extends RefCounted
## 블록 가게 목록(W3·W4·W5). 콘텐츠 shop.json의 물건 + 탐험으로 연 블록(OD-W14 기본안 A: 연 블록은 가게에서도 산다).
## kind "explored_colors" 한 줄은 탐험(색·빛·자연)·보스(모양)로 연 블록마다 kind "blocks" 한 줄로 펼친다(연 것이 없으면 보이지 않음).
## 이름은 W4 그대로 둔다(세이브·콘텐츠 호환).

static func entries(shop: Array, types: BlockTypes, unlocked: Array) -> Array:
	var out: Array = []
	for e in shop:
		if String(e.get("kind", "")) != "explored_colors":
			out.append(e)
			continue
		for n in 256:
			var id := types.ids[n]
			if id == "" or not unlocked.has(id):
				continue
			var d: Dictionary = types.defs[n]
			if not String(d.get("unlock", "")) in ["explore", "boss"]:
				continue
			out.append({"id": "%s_%s" % [String(e.get("id", "shop")), id], "kind": "blocks", "block": id,
				"count": int(e.get("count", 16)), "price": int(e.get("price", 10))})
	return out
