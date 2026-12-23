class_name CloudDecorCatalog
extends RefCounted
## C3 구름 마을 꾸미기 소품 목록(콘텐츠 items.json의 kind "cloud_decor"). 규칙(저장 모양)은 CloudDecorRules(Domain)가 맡는다.

const ITEM_KIND := "cloud_decor"


static func is_decor_id(iid: String) -> bool:
	var it := Content.item(iid)
	return not it.is_empty() and String(it.get("kind", "")) == ITEM_KIND and String(it.get("params", {}).get("model", "")) in CloudDecorRules.MODELS


static func model_of(iid: String) -> String:
	return String(Content.item(iid).get("params", {}).get("model", ""))


## 꾸미기 소품 목록(가격 순, 같으면 id 순).
static func items() -> Array:
	var out: Array = []
	for it in Content.items():
		if String(it.get("kind", "")) == ITEM_KIND and String(it.get("params", {}).get("model", "")) in CloudDecorRules.MODELS:
			out.append(it)
	out.sort_custom(func(a, b): return int(a.get("price", 0)) < int(b.get("price", 0)) or (int(a.get("price", 0)) == int(b.get("price", 0)) and String(a["id"]) < String(b["id"])))
	return out
