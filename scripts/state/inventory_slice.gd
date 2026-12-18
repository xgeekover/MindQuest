class_name InventorySlice
extends StateSlice
## inventory · decor (옷장 세트는 WardrobeSlice)


func has_item(item_id: String) -> bool:
	return _sec("inventory").has(item_id)


func add_item(item_id: String, qty: int = 1) -> void:
	var inv := _sec("inventory")
	if inv.has(item_id):
		inv[item_id]["qty"] = int(inv[item_id]["qty"]) + qty
	else:
		inv[item_id] = {"qty": qty}


func item_qty(item_id: String) -> int:
	return int(_sec("inventory").get(item_id, {}).get("qty", 0))


func item_count() -> int:
	return _sec("inventory").size()


func item_ids() -> Array:
	return _sec("inventory").keys()


func decor() -> Dictionary:
	return _sec("decor")


## 광장 장식 자리에 놓은 수.
func plaza_count(item_id: String) -> int:
	var n := 0
	for k in decor().keys():
		if decor()[k] == item_id:
			n += 1
	return n


## 놓은 수 합계: 광장 장식 자리 + 내 집(E5). 같은 물건을 두 곳에 겹쳐 놓지 못하게 한다.
func placed_count(item_id: String) -> int:
	return plaza_count(item_id) + _state().studio.home_count(item_id)


## 가진 개수보다 많이 놓으려 하면 false.
func place_decor(plot: int, item_id: String) -> bool:
	if item_id != "" and placed_count(item_id) >= item_qty(item_id):
		# 이미 같은 자리에 같은 물건이 있으면 그대로 둔다(개수 변화 없음).
		if String(decor().get(str(plot), "")) != item_id:
			return false
	if item_id == "":
		decor().erase(str(plot))
	else:
		decor()[str(plot)] = item_id
	return true
