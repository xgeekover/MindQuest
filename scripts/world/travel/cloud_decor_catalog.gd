class_name CloudDecorCatalog
extends RefCounted
## C3 구름 마을 꾸미기 소품 목록(콘텐츠 items.json의 kind "cloud_decor"). 규칙(저장 모양)은 CloudDecorRules(Domain)가 맡는다.
## O3: 바닷속 마을은 kind "sea_decor". 마을 id로 고른다(기본은 구름 마을).

const ITEM_KIND := "cloud_decor"
const SEA_KIND := "sea_decor"
## J3 쥐라기 마을
const DINO_KIND := "dino_decor"
## U3 땅속 마을
const CAVE_KIND := "cave_decor"


static func kind_of(town: String = "cloud_town") -> String:
	match town:
		CloudDecorRules.SEA_TOWN:
			return SEA_KIND
		CloudDecorRules.DINO_TOWN:
			return DINO_KIND
		CloudDecorRules.CAVE_TOWN:
			return CAVE_KIND
	return ITEM_KIND


static func is_decor_id(iid: String, town: String = "cloud_town") -> bool:
	var it := Content.item(iid)
	return not it.is_empty() and String(it.get("kind", "")) == kind_of(town) and String(it.get("params", {}).get("model", "")) in CloudDecorRules.models(town)


static func model_of(iid: String) -> String:
	return String(Content.item(iid).get("params", {}).get("model", ""))


## 꾸미기 소품 목록(가격 순, 같으면 id 순).
static func items(town: String = "cloud_town") -> Array:
	var out: Array = []
	var kind := kind_of(town)
	var ms := CloudDecorRules.models(town)
	for it in Content.items():
		if String(it.get("kind", "")) == kind and String(it.get("params", {}).get("model", "")) in ms:
			out.append(it)
	out.sort_custom(func(a, b): return int(a.get("price", 0)) < int(b.get("price", 0)) or (int(a.get("price", 0)) == int(b.get("price", 0)) and String(a["id"]) < String(b["id"])))
	return out
