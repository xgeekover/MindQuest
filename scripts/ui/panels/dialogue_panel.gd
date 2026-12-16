class_name DialoguePanel
extends ModalPanel
## 주민과 대화. 안내 로봇 미미는 첫 만남에 튜토리얼(조작법·시설·메뉴)을 차례로 알려 준다.
## 선생님은 맡은 시설로 바로 들어가는 버튼을 준다.

const TUTORIAL := [
	"안녕! 나는 안내 로봇 미미야. 마인드 타운에 온 걸 환영해!",
	"마을의 배움터 여섯 곳이 불이 꺼져 있어. 공부해서 별을 모으면 다시 불이 켜져!",
	"움직일 때는 W·A·S·D나 방향키를 써. 가고 싶은 곳을 마우스로 눌러도 걸어가!",
	"건물 입구나 친구 가까이에서 E 키를 누르거나 화면 아래 버튼을 누르면 들어가거나 이야기할 수 있어.",
	"Q·R 키로 카메라를 돌리고, 마우스 휠로 가까이·멀리 볼 수 있어.",
	"화면 아래 메뉴에서 가방·상점·미션·도감·업적·학습 기록·설정을 열 수 있어.",
	"틀려도 괜찮아! 코인은 줄지 않고, 해설을 보며 배우면 돼. 힌트도 마음껏 써!",
	"이제 머리 위에 느낌표(!)가 있는 셈 선생님을 찾아가 봐. 수학 아카데미 앞에 있어! 오래 했다면 잠깐 쉬는 것도 잊지 마.",
]

var npc_id := ""
var _npc: Dictionary = {}
var _page := 0
var _tutorial := false
var _line := ""


func _ready() -> void:
	for n in Content.npcs():
		if n["id"] == npc_id:
			_npc = n
	title_text = "%s · %s" % [_npc.get("name", ""), _npc.get("role", "")]
	accent = Color(String(_npc.get("color", "#888888")))
	panel_size = Vector2(900, 380)
	_tutorial = npc_id == "npc_mimi" and not Game.tutorial_done()
	var lines: Array = _npc.get("lines", {}).get(str(Game.band()), [])
	_line = String(lines[randi() % lines.size()]) if not lines.is_empty() else "안녕!"
	super._ready()


func _build() -> void:
	var text: String = TUTORIAL[_page] if _tutorial else _line
	var card := UiTheme.card("bg2", 18)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(card)
	var l := UiTheme.label(text, 4, "ink")
	card.add_child(l)
	if Tts.active():
		Tts.speak(text)
	var row := UiTheme.hbox(12)
	body.add_child(row)
	if _tutorial:
		row.add_child(UiTheme.label("%d / %d" % [_page + 1, TUTORIAL.size()], -2, "ink_soft"))
	if Tts.is_available():
		row.add_child(UiTheme.ghost_button("읽어 주기", func(): Tts.speak(text, true), -4))
	row.add_child(UiTheme.spacer())
	if _tutorial:
		if _page < TUTORIAL.size() - 1:
			row.add_child(UiTheme.button("다음", _next_page, 2))
		else:
			row.add_child(UiTheme.button("알겠어!", _finish_tutorial, 2))
		return
	var fid := _facility_of_teacher()
	if fid != "":
		row.add_child(UiTheme.button("%s 들어가기" % Content.facility(fid).get("name", ""), func():
			close()
			EventBus.request_screen.emit.call_deferred("facility:%s" % fid), 0))
	if npc_id == "npc_mimi":
		row.add_child(UiTheme.ghost_button("조작법 다시 듣기", func():
			_tutorial = true
			_page = 0
			rebuild()))
	row.add_child(UiTheme.ghost_button("고마워!", close))


func _next_page() -> void:
	_page += 1
	rebuild()


func _finish_tutorial() -> void:
	_tutorial = false
	Game.complete_tutorial()
	close()


func _facility_of_teacher() -> String:
	for f in Content.facilities():
		if String(f.get("teacher", "")) == npc_id:
			return String(f["id"])
	return ""
