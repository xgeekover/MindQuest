class_name CodexPanel
extends ModalPanel
## 지식 도감: 시설별로 모은 지식 카드. 주제에서 별 1개를 받으면 열린다.

var facility_id := ""
var selected := ""


func _ready() -> void:
	title_text = "지식 도감"
	super._ready()


func _build() -> void:
	var facs := Content.facilities()
	if facility_id == "" and facs.size() > 0:
		facility_id = String(facs[0]["id"])
	var total := Content.codex_entries().size()
	var got := 0
	for e in Content.codex_entries():
		if Game.has_codex(String(e["id"])):
			got += 1
	body.add_child(UiTheme.label("모은 지식 %d / %d" % [got, total], 0, "ink_soft", "bold"))
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", 8)
	body.add_child(tabs)
	for f in facs:
		var fid := String(f["id"])
		tabs.add_child(UiTheme.button(String(f["name"]), _set_facility.bind(fid), -4) if fid == facility_id else UiTheme.ghost_button(String(f["name"]), _set_facility.bind(fid), -4))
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
			var b := UiTheme.ghost_button("잠김 · %s" % ("'%s' 주제에서 별 1개" % t.get("name", "") if not t.is_empty() else "더 탐험하기"), Callable(), -4)
			b.disabled = true
			list.add_child(b)
	var dv := UiTheme.vbox(10)
	detail.add_child(dv)
	if selected != "" and Game.has_codex(selected):
		var e := Content.codex_entry(selected)
		dv.add_child(UiTheme.title(String(e["title"]), 30))
		var body_l := UiTheme.label(String(e["body"]), 2, "ink")
		body_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dv.add_child(body_l)
		dv.add_child(UiTheme.ghost_button("읽어 주기", func(): Tts.speak(String(e["title"]) + ". " + String(e["body"]), true), -2))
	else:
		dv.add_child(UiTheme.label("왼쪽에서 열린 지식 카드를 골라 보세요.", 0, "ink_soft"))


func _set_facility(fid: String) -> void:
	facility_id = fid
	selected = ""
	rebuild()


func _select(cid: String) -> void:
	selected = cid
	Audio.play_sfx("pop")
	rebuild()
