class_name MarkerCardPanel
extends ModalPanel
## 탐험 카드 (E7). 지역의 숨은 표식을 돋보기로 살펴봤을 때 여는 작은 지식 카드.
## 찾은 카드는 지식 도감의 그 지역 학습소 칸에 모인다. 코인·경험치 보상은 없다.

var region_id := ""
var marker_id := ""


func _ready() -> void:
	panel_size = Vector2(820, 420)
	var m := Content.region_marker(region_id, marker_id)
	title_text = "탐험 카드 · %s" % m.get("title", "")
	var f := Content.facility(String(Content.region(region_id).get("facility", "")))
	accent = Color(String(f.get("color", "#43A047")))
	super._ready()


func _build() -> void:
	var m := Content.region_marker(region_id, marker_id)
	if m.is_empty():
		body.add_child(UiTheme.label("이 카드를 찾을 수 없어요.", 0, "ink"))
		return
	var card := UiTheme.card("bg2", 18)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(card)
	var v := UiTheme.vbox(10)
	card.add_child(v)
	v.add_child(UiTheme.title(String(m["title"]), 32))
	var text := UiTheme.label(String(m["body"]), 4, "ink")
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = 740
	v.add_child(text)
	var row := UiTheme.hbox(12)
	body.add_child(row)
	var region := Content.region(region_id)
	row.add_child(UiTheme.label("%s 탐험 카드 %d / %d · %s" % [region.get("name", ""), Explore.found_count(region_id), Explore.marker_total(region_id), Content.review_label(Content.pack_review(String(region.get("_pack", ""))))], 0, "ink_soft", "bold"))
	row.add_child(UiTheme.spacer())
	row.add_child(UiTheme.ghost_button("읽어 주기", func(): Tts.speak(String(m["title"]) + ". " + String(m["body"]), true), -2))
	row.add_child(UiTheme.button("확인", close, 0))
