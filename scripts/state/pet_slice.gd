class_name PetSlice
extends StateSlice
## pets (E6 펫 성장, ADR-013). 지금 데리고 다니는 펫은 avatar.pet 그대로다.
## pets.<펫 아이템 id> = {pts, stage, affinity, places} (PetRules 기록 모양). 점수·단계는 내려가지 않는다.


## 저장된 기록 그대로(없으면 빈 사전). 읽기만 하고 새 키를 만들지 않는다.
func growth(item_id: String) -> Dictionary:
	var v = _sec("pets").get(item_id, {})
	return v if typeof(v) == TYPE_DICTIONARY else {}


func set_growth(item_id: String, rec: Dictionary) -> void:
	_sec("pets")[item_id] = rec


func ids() -> Array:
	return _sec("pets").keys()
