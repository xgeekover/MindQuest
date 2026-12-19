class_name WardrobeSlice
extends StateSlice
## wardrobe (E6 옷장). sets = 세트 3칸 [{skin, hair, outfit, hat, accessory, shoes} 또는 빈 사전].
## 세트 이름은 "세트 1·2·3"으로 정해져 있다(자유 입력 없음, CP-02).

const SET_COUNT := 3
## V1(ADR-019): 블록 캐릭터 꾸미기 키도 함께 담는다. 옛 세트에는 없으므로 입을 때 건너뛴다.
const SET_KEYS := ["skin", "hair", "outfit", "hat", "accessory", "shoes", "hair_style", "eyes", "brows", "mouth",
	"eye_color", "face_marks", "top_style", "bottom_style", "bottom", "onepiece", "acc_head", "acc_face", "acc_body", "pattern"]


func _sets() -> Array:
	var w := _sec("wardrobe")
	if typeof(w.get("sets")) != TYPE_ARRAY:
		w["sets"] = []
	return w["sets"]


## i번째 세트(0부터). 비었거나 모양이 이상하면 빈 사전.
func get_set(i: int) -> Dictionary:
	if i < 0 or i >= SET_COUNT:
		return {}
	var sets := _sets()
	if i >= sets.size() or typeof(sets[i]) != TYPE_DICTIONARY:
		return {}
	return sets[i]


func put_set(i: int, look: Dictionary) -> void:
	if i < 0 or i >= SET_COUNT:
		return
	var sets := _sets()
	while sets.size() <= i:
		sets.append({})
	var clean := {}
	for k in SET_KEYS:
		if look.has(k):
			clean[k] = String(look[k])
	sets[i] = clean
