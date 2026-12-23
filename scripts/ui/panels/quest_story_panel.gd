class_name QuestStoryPanel
extends ModalPanel
## 퀘스트 이야기 대사(E3): 퀘스트를 시작하거나 끝낼 때, 또는 보상 행동 show_dialogue가 준 대사를 한 줄씩 보여 준다.
## story = {"title", "speaker"(npc id), "lines"}. 마지막 줄에서 "알겠어!"를 누르면 닫힌다.

var story: Dictionary = {}
var _page := 0
var _lines: Array = []


func _ready() -> void:
	add_to_group(ToastLayer.TALK_GROUP)   # 3.10.1: 이야기하는 동안 알림은 모아 두었다가 닫으면 보인다
	_lines = story.get("lines", [])
	if _lines.is_empty():
		_lines = [""]
	var npc := Content.npc(String(story.get("speaker", "")))
	var who := String(npc.get("name", ""))
	var t := String(story.get("title", ""))
	title_text = "%s: %s" % [who, t] if who != "" and t != "" else (t if t != "" else who)
	if not npc.is_empty():
		accent = Color(String(npc.get("color", "#888888")))
	panel_size = Vector2(1120, 280)
	dock_bottom = true   # Y4: 대화처럼 화면 아래 띠
	super._ready()


func _build() -> void:
	var text := String(_lines[_page])
	# X4: 말하는 주민 얼굴 + 말풍선
	var npc := Content.npc(String(story.get("speaker", "")))
	var sp := GameCard.speech(npc, text, accent if accent.a > 0.0 else UiTheme.c("primary"), DialoguePanel.FACE_PX)
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(sp)
	if Tts.active():
		Tts.speak(text)
	var row := UiTheme.hbox(12)
	body.add_child(row)
	if _lines.size() > 1:
		row.add_child(GameCard.page_dots(_page, _lines.size(), accent if accent.a > 0.0 else UiTheme.c("primary")))
	row.add_child(UiTheme.spacer())
	if _page < _lines.size() - 1:
		row.add_child(UiTheme.button("다음", _next, 2))
	else:
		row.add_child(UiTheme.button("알겠어!", close, 2))


func _next() -> void:
	_page += 1
	rebuild()
