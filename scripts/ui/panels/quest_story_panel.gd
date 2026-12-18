class_name QuestStoryPanel
extends ModalPanel
## 퀘스트 이야기 대사(E3): 퀘스트를 시작하거나 끝낼 때, 또는 보상 행동 show_dialogue가 준 대사를 한 줄씩 보여 준다.
## story = {"title", "speaker"(npc id), "lines"}. 마지막 줄에서 "알겠어!"를 누르면 닫힌다.

var story: Dictionary = {}
var _page := 0
var _lines: Array = []


func _ready() -> void:
	_lines = story.get("lines", [])
	if _lines.is_empty():
		_lines = [""]
	var npc := Content.npc(String(story.get("speaker", "")))
	var who := String(npc.get("name", ""))
	var t := String(story.get("title", ""))
	title_text = "%s: %s" % [who, t] if who != "" and t != "" else (t if t != "" else who)
	if not npc.is_empty():
		accent = Color(String(npc.get("color", "#888888")))
	panel_size = Vector2(900, 420)
	super._ready()


func _build() -> void:
	var text := String(_lines[_page])
	var card := UiTheme.card("bg2", 18)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(card)
	var l := UiTheme.label(text, 4, "ink")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_child(l)
	if Tts.active():
		Tts.speak(text)
	var row := UiTheme.hbox(12)
	body.add_child(row)
	if _lines.size() > 1:
		row.add_child(UiTheme.label("%d / %d" % [_page + 1, _lines.size()], -2, "ink_soft"))
	if Tts.is_available():
		row.add_child(UiTheme.ghost_button("읽어 주기", func(): Tts.speak(text, true), -4))
	row.add_child(UiTheme.spacer())
	if _page < _lines.size() - 1:
		row.add_child(UiTheme.button("다음", _next, 2))
	else:
		row.add_child(UiTheme.button("알겠어!", close, 2))


func _next() -> void:
	_page += 1
	rebuild()
