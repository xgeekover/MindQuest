class_name ResidentPanel
extends ModalPanel
## S2: 다른 마을 사람(towns.json people)과 짧은 이야기. 학년군(1·2·3)에 맞는 말 두 개를 차례로 보여 준다.
## 배움터 선생님이면(S3) 그 배움터로 바로 들어가는 버튼을 단다.
## story_key를 주면(S5) 그 사람의 이야기(people[].story[key])를 차례로 들려준다(처음 온 날·축제).

var town_id := ""
var person_id := ""
var story_key := ""
var _person: Dictionary = {}
var _i := 0


static func find_person(p_town_id: String, p_person_id: String) -> Dictionary:
	for p in Content.town(p_town_id).get("people", []):
		if String(p.get("id", "")) == p_person_id:
			return p
	return {}


func _ready() -> void:
	add_to_group(ToastLayer.TALK_GROUP)   # 3.10.1: 이야기하는 동안 알림은 모아 두었다가 닫으면 보인다
	_person = find_person(town_id, person_id).duplicate()
	var is_person := String(_person.get("kind", "person")) == "person"
	var th := String(Content.town(town_id).get("theme", ""))
	_person["winter_hat"] = is_person and th == "snow"   # 얼굴 그림도 털모자를 쓴 모습
	_person["sun_hat"] = is_person and th == "desert"    # D2 사막 마을: 햇볕 모자
	_person["cloud_cap"] = is_person and th == "cloud"   # C2 구름 마을: 구름 모자
	_person["sea_cap"] = is_person and th == "sea"   # O2 바닷속 마을: 물안경 수영모
	_person["explorer_hat"] = is_person and th == "dino"   # J2 쥐라기 마을: 탐험 모자
	title_text = "%s · %s" % [_person.get("name", ""), _person.get("role", "")]
	accent = Color(String(_person.get("color", "#888888")))
	panel_size = Vector2(1120, 300)
	dock_bottom = true
	super._ready()


func lines() -> Array:
	if story_key != "":
		var st: Array = _person.get("story", {}).get(story_key, [])
		if not st.is_empty():
			return st
	var band := str(Game.band() if Game.has_profile() else 1)
	var by: Dictionary = _person.get("lines", {})
	var out: Array = by.get(band, by.get("1", []))
	return out if not out.is_empty() else ["안녕!"]


func current_line() -> String:
	var ls := lines()
	return String(ls[_i % ls.size()])


func _build() -> void:
	var sp := GameCard.speech(_person, current_line(), accent, 150)
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(sp)
	var row := UiTheme.hbox(12)
	body.add_child(row)
	row.add_child(UiTheme.spacer())
	var fid := String(_person.get("facility", ""))
	if fid != "" and not Content.facility(fid).is_empty():
		row.add_child(UiTheme.button("%s 들어가기" % Content.facility(fid).get("name", ""), func():
			close()
			EventBus.open_facility.emit.call_deferred(fid), 0))
	if story_key != "":
		if _i < lines().size() - 1:
			row.add_child(UiTheme.color_button("다음 이야기", accent, func():
				_i += 1
				rebuild(), 0))
		else:
			row.add_child(UiTheme.color_button("좋아!", accent, close, 0))
		return
	if lines().size() > 1:
		row.add_child(UiTheme.ghost_button("다른 이야기", func():
			_i += 1
			rebuild()))
	row.add_child(UiTheme.ghost_button("고마워!", close))
