class_name ProjectPresentPanel
extends ModalPanel
## 프로젝트 발표와 자기 평가 (확장 E4). 발표하기를 누른 뒤(보상은 이미 반영됨) 한 번 뜬다.
## 1) 발표 대사(present_lines)와 마무리 대사(outro)를 한 줄씩 보여 주고 받은 것을 알려 준다.
## 2) 마지막에 "스스로 별 고르기(1~3)"를 묻는다. 고르지 않고 닫아도 된다.
##    고른 별은 기록만 하고 보상·점수·마을 발전도를 바꾸지 않는다(OD-08). 화면에도 그렇게 적는다.

const SELF_TEXT := {1: "조금 아쉬워요", 2: "잘했어요", 3: "아주 잘했어요"}

var project_id := ""
var _p: Dictionary = {}
var _lines: Array = []
var _page := 0
var _rated := 0


func _ready() -> void:
	_p = Projects.definition(project_id)
	_lines = Array(_p.get("present_lines", [])) + Array(_p.get("outro", []))
	if _lines.is_empty():
		_lines = ["프로젝트를 완성했어요!"]
	title_text = "발표: %s" % String(_p.get("title", ""))
	accent = Color("#2E9B57")
	panel_size = Vector2(960, 500)
	super._ready()


func _speaker_id() -> String:
	var steps: Array = _p.get("steps", [])
	return String(steps[steps.size() - 1].get("npc", "")) if not steps.is_empty() else ""


func _build() -> void:
	if _page < _lines.size():
		_build_line()
	else:
		_build_rating()


func _build_line() -> void:
	var text := String(_lines[_page])
	var who := String(Content.npc(_speaker_id()).get("name", ""))
	if who != "":
		body.add_child(UiTheme.label(who, 0, "primary", "bold"))
	var card := UiTheme.card("bg2", 18)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(card)
	var l := UiTheme.label(text, 4, "ink")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_child(l)
	if Tts.active():
		Tts.speak(text)
	if _page == _lines.size() - 1:
		var got := UiTheme.label("받은 것: " + reward_text(_p), -2, "success", "bold")
		got.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(got)
	var row := UiTheme.hbox(12)
	body.add_child(row)
	row.add_child(UiTheme.label("%d / %d" % [_page + 1, _lines.size()], -2, "ink_soft"))
	if Tts.is_available():
		row.add_child(UiTheme.ghost_button("읽어 주기", func(): Tts.speak(text, true), -4))
	row.add_child(UiTheme.spacer())
	row.add_child(UiTheme.button("다음", _next, 2))


func _build_rating() -> void:
	var card := UiTheme.card("bg2", 18)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(card)
	var v := UiTheme.vbox(14)
	card.add_child(v)
	if _rated > 0:
		v.add_child(UiTheme.label("스스로 고른 별 %s, 기록했어요!" % UiTheme.stars_text(_rated), 4, "ink", "bold"))
		v.add_child(UiTheme.label("프로젝트 게시판과 학습 기록에서 다시 볼 수 있어요.", 0, "ink_soft"))
		var row0 := UiTheme.hbox(12)
		row0.add_child(UiTheme.spacer())
		row0.add_child(UiTheme.button("알겠어!", close, 2))
		body.add_child(row0)
		return
	v.add_child(UiTheme.label("이번 프로젝트, 스스로 생각하기에 어땠나요?", 4, "ink", "bold"))
	var note := UiTheme.label("고른 별은 나를 돌아보는 기록이에요. 보상은 이미 받았고, 몇 개를 골라도 달라지지 않아요.", 0, "ink_soft")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(note)
	var row := UiTheme.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	for k in [1, 2, 3]:
		var b := UiTheme.button("별 %d개: %s" % [k, SELF_TEXT[k]], rate.bind(k), 0)
		b.custom_minimum_size = Vector2(250, 64)
		row.add_child(b)
	var foot := UiTheme.hbox(12)
	foot.add_child(UiTheme.spacer())
	foot.add_child(UiTheme.ghost_button("다음에 고를래요", close, 0))
	body.add_child(foot)


func _next() -> void:
	_page += 1
	rebuild()


## 자기 평가 고르기(테스트도 부른다).
func rate(n: int) -> void:
	if Projects.set_self_rating(project_id, n):
		_rated = ProjectRules.clamp_self(n)
		Audio.play_sfx("pop")
	_page = _lines.size()
	rebuild()


## 보상 행동을 사람이 읽는 글로(화면 전용).
static func reward_text(p: Dictionary) -> String:
	var parts: Array = []
	for a in p.get("rewards", []):
		match String(a.get("type", "")):
			"give_coins":
				parts.append("코인 %d" % int(a["amount"]))
			"give_exp":
				parts.append("EXP %d" % int(a["amount"]))
			"add_td":
				parts.append("마을 발전도 %d" % int(a["amount"]))
			"unlock_building":
				parts.append(String(p.get("result", "마을 건물")))
			"unlock_codex":
				parts.append("도감 카드 '%s'" % String(Content.codex_entry(String(a["id"])).get("title", "")))
			"give_item":
				parts.append(String(Content.item(String(a["id"])).get("name", "선물")))
	return ", ".join(PackedStringArray(parts))
