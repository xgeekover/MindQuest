class_name CodexPanel
extends ModalPanel
## 지식 도감: 시설별로 모은 지식 카드. 주제에서 별 1개를 받으면 열린다.

const PROJECT_TAB := "project"
const ADV_TAB := "adventure"

var facility_id := ""
var selected := ""


func _ready() -> void:
	title_text = "지식 도감"
	super._ready()


func _build() -> void:
	var facs := Content.facilities()
	if facility_id == "" and facs.size() > 0:
		facility_id = String(facs[0]["id"])
	# 모험 카드(A4)는 모험 모드가 열린 판에서만 센다.
	var total := 0
	var got := 0
	for e in Content.codex_entries():
		if not _counts(e):
			continue
		total += 1
		if Game.has_codex(String(e["id"])):
			got += 1
	body.add_child(UiTheme.label("모은 지식 %d / %d" % [got, total], 0, "ink_soft", "bold"))
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", 8)
	body.add_child(tabs)
	var tab_list: Array = []
	for f in facs:
		tab_list.append([String(f["id"]), String(f["name"])])
	# 통합 프로젝트(E4)의 "프로젝트 기록" 카드는 따로 한 칸.
	if not Content.projects().is_empty():
		tab_list.append([PROJECT_TAB, "프로젝트 기록"])
	if Adventure.enabled() and not Content.adv_worlds().is_empty():
		tab_list.append([ADV_TAB, "모험 기록"])
	for tb in tab_list:
		var fid := String(tb[0])
		tabs.add_child(UiTheme.button(String(tb[1]), _set_facility.bind(fid), -4) if fid == facility_id else UiTheme.ghost_button(String(tb[1]), _set_facility.bind(fid), -4))
	var split := UiTheme.hbox(14)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(split)
	var list := UiTheme.vbox(6)
	var sc := UiTheme.scroll(list, 380)
	sc.custom_minimum_size.x = 420
	split.add_child(sc)
	var detail := UiTheme.card("bg2", 16)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(detail)
	for e in Content.codex_entries():
		if String(e["facility"]) != facility_id:
			continue
		var cid := String(e["id"])
		if Game.has_codex(cid):
			list.add_child(UiTheme.ghost_button(String(e["title"]), _select.bind(cid), -2) if cid != selected else UiTheme.button(String(e["title"]), _select.bind(cid), -2))
		else:
			var t := Content.topic(String(e.get("topic", "")))
			var how := "더 탐험하기"
			if not t.is_empty():
				how = "'%s' 주제에서 별 1개" % t.get("name", "")
			elif e.has("project"):
				how = "'%s' 프로젝트 끝내기" % Content.project(String(e["project"])).get("title", "")
			elif String(e["facility"]) == ADV_TAB:
				how = adventure_how(cid)
			var b := UiTheme.ghost_button("잠김 · %s" % how, Callable(), -4)
			b.disabled = true
			list.add_child(b)
	# 지역 학습소(E7)는 지역에서 찾은 탐험 카드도 함께 보여 준다.
	var region_id := String(Content.facility(facility_id).get("region", "town"))
	if region_id != "town":
		list.add_child(UiTheme.label("탐험 카드 %d / %d" % [Explore.found_count(region_id), Explore.marker_total(region_id)], 0, "ink", "bold"))
		for m in Content.region(region_id).get("markers", []):
			var mkey := "marker:" + String(m["id"])
			if Explore.is_found(region_id, String(m["id"])):
				list.add_child(UiTheme.ghost_button(String(m["title"]), _select.bind(mkey), -2) if mkey != selected else UiTheme.button(String(m["title"]), _select.bind(mkey), -2))
			else:
				var mb := UiTheme.ghost_button("??? · %s에서 돋보기로 찾기" % Content.region(region_id).get("name", ""), Callable(), -4)
				mb.disabled = true
				list.add_child(mb)
	var dv := UiTheme.vbox(10)
	detail.add_child(dv)
	if selected.begins_with("marker:") and region_id != "town" and Explore.is_found(region_id, selected.substr(7)):
		var m := Content.region_marker(region_id, selected.substr(7))
		dv.add_child(UiTheme.title(String(m["title"]), 30))
		var mbody := UiTheme.label(String(m["body"]), 2, "ink")
		mbody.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dv.add_child(mbody)
		dv.add_child(UiTheme.ghost_button("읽어 주기", func(): Tts.speak(String(m["title"]) + ". " + String(m["body"]), true), -2))
	elif selected != "" and Game.has_codex(selected):
		var e := Content.codex_entry(selected)
		dv.add_child(UiTheme.title(String(e["title"]), 30))
		var body_l := UiTheme.label(String(e["body"]), 2, "ink")
		body_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dv.add_child(body_l)
		dv.add_child(UiTheme.ghost_button("읽어 주기", func(): Tts.speak(String(e["title"]) + ". " + String(e["body"]), true), -2))
	else:
		dv.add_child(UiTheme.label("왼쪽에서 열린 지식 카드를 골라 보세요.", 0, "ink_soft"))


func _counts(e: Dictionary) -> bool:
	return String(e.get("facility", "")) != ADV_TAB or Adventure.enabled()


## 잠긴 모험 카드를 어디서 얻는지 알려 주는 말.
static func adventure_how(cid: String) -> String:
	for st in Content.adv_stages():
		if String(st.get("codex", "")) == cid:
			var tool := String(st.get("codex_needs_tool", ""))
			var need := " (%s 필요해요)" % Josa.i(String(Content.item(tool).get("name", "모험 도구"))) if tool != "" else ""
			return "모험 '%s'에서 찾기%s" % [String(st.get("title", "")), need]
	for w in Content.adv_worlds():
		if String(w.get("boss_codex", "")) == cid:
			return "'%s'의 보스와 친구 되기" % String(w.get("title", ""))
	return "모험에서 찾기"


func _set_facility(fid: String) -> void:
	facility_id = fid
	selected = ""
	rebuild()


func _select(cid: String) -> void:
	selected = cid
	Audio.play_sfx("pop")
	rebuild()
