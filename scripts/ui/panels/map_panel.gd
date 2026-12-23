class_name MapPanel
extends RegionMapPanel
## 마을 지도(E6 탐험 도구 '마을 지도', 가방에서 연다). N1부터 작은 지도의 큰 지도와 같은 그림(RegionMapPanel)을 쓴다.
## 데리고 다니는 펫과 가 본 배움터에는 "펫과 와 본 곳"을 붙인다. 보기만 하고 이동은 하지 않는다.
## 탐험 지역(E7)으로 가는 길 입구도 그린다. 아직 닫힌 길에는 열리는 발전 단계를 적는다.

var _pet_places := {}


func _ready() -> void:
	title_text = "마을 지도"
	if region == null:
		region = _town_region()
	var pid := Character.current_pet()
	if pid != "":
		_pet_places = Character.pet_record(pid)["places"]
		note = "'펫과 와 본 곳'은 %s 함께 가 본 곳이에요." % Josa.wa(String(Content.item(pid).get("name", "펫")))
	super._ready()


func _town_region() -> Object:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group("town_region")


func _adjust_info(i: Dictionary) -> Dictionary:
	if _pet_places.is_empty():
		return i
	var out := i.duplicate(true)
	for p in out.get("points", []):
		var key := String(p.get("id", ""))
		if key != "" and _pet_places.has(key):
			p["label"] = String(p.get("label", "")) + "\n펫과 와 본 곳"
	return out
