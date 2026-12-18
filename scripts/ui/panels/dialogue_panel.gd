class_name DialoguePanel
extends ModalPanel
## 주민과 대화. 안내 로봇 미미는 첫 만남에 튜토리얼(조작법·시설·메뉴)을 차례로 알려 준다.
## 선생님은 맡은 시설로 바로 들어가는 버튼을 준다.

const TUTORIAL := [
	"안녕! 나는 안내 로봇 미미야. 마인드 타운에 온 걸 환영해!",
	"마을의 배움터 여섯 곳이 불이 꺼져 있어. 공부해서 별을 모으면 다시 불이 켜져!",
	"움직일 때는 W·A·S·D나 방향키를 써. 가고 싶은 곳을 마우스로 눌러도 걸어가!",
	"건물이나 친구를 클릭하거나, 가까이 가면 화면 아래에 뜨는 버튼을 눌러 들어가거나 이야기할 수 있어.",
	"화면 왼쪽 버튼으로 카메라를 돌리거나 크게·작게 볼 수 있어. 마우스 휠로도 가까이·멀리 볼 수 있어.",
	"화면 아래 메뉴에서 가방·상점·미션·도감·업적·학습 기록·설정을 열 수 있어.",
	"틀려도 괜찮아! 코인은 줄지 않고, 해설을 보며 배우면 돼. 힌트도 마음껏 써!",
	"이제 머리 위에 느낌표(!)가 있는 셈 선생님을 찾아가 봐. 수학 아카데미 앞에 있어! 오래 했다면 잠깐 쉬는 것도 잊지 마.",
]

var npc_id := ""
var _npc: Dictionary = {}
var _page := 0
var _tutorial := false
var _line := ""
var _prepared_id := ""


func _ready() -> void:
	for n in Content.npcs():
		if n["id"] == npc_id:
			_npc = n
	title_text = "%s · %s" % [_npc.get("name", ""), _npc.get("role", "")]
	accent = Color(String(_npc.get("color", "#888888")))
	panel_size = Vector2(900, 460)
	_tutorial = npc_id == "npc_mimi" and not Game.tutorial_done()
	# 친밀도 하트에 맞는 대사(E2). 하트가 없거나 대사 묶음이 없으면 기본 대사.
	var lines: Array = TownLife.dialogue_lines(npc_id, Game.band())
	_line = String(lines[randi() % lines.size()]) if not lines.is_empty() else "안녕!"
	super._ready()


func _build() -> void:
	var text: String = TUTORIAL[_page] if _tutorial else _line
	var card := UiTheme.card("bg2", 18)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(card)
	var l := UiTheme.label(text, 4, "ink")
	card.add_child(l)
	if not _tutorial:
		_add_project_rows()
		_add_bond_rows()
		_add_quest_rows()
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


## 친밀도 하트와 이 주민의 오늘 부탁(E2). 하트는 내려가지 않는다.
func _add_bond_rows() -> void:
	if TownLife.has_bond(npc_id):
		var h := TownLife.hearts(npc_id)
		var row := UiTheme.hbox(10)
		var hearts := ""
		for i in BondRules.MAX_HEARTS:
			hearts += "♥" if i < h else "♡"
		row.add_child(UiTheme.label(hearts, 2, "warn", "bold"))
		var need := BondRules.need_for_next(TownLife.heart_points(npc_id))
		var tip := "친밀도 %d / %d" % [h, BondRules.MAX_HEARTS]
		if need > 0:
			tip += " · 매일 이야기하거나 부탁을 들어주면 올라요"
		var tl := UiTheme.label(tip, -2, "ink_soft")
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(tl)
		body.add_child(row)
	for e in TownLife.request_list():
		if e["npc"] != npc_id or e["claimed"]:
			continue
		var card := UiTheme.card("bg2", 10)
		var r := UiTheme.hbox(10)
		card.add_child(r)
		var v := UiTheme.label(("부탁 해결! " if e["done"] else "부탁: ") + String(e["text"]), 0,
			"success" if e["done"] else "primary", "bold")
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		r.add_child(v)
		if e["done"]:
			r.add_child(UiTheme.button("보상 받기", _claim_request.bind(String(e["id"])), -2))
		body.add_child(card)


## 이 주민이 주는 퀘스트(E3). 받기를 누르면 창을 닫고 시작 대사를 보여 준다. 한 번에 하나만 보인다.
func _add_quest_rows() -> void:
	var offers := Quests.available_ids(npc_id)
	if offers.is_empty():
		return
	var id := String(offers[0])
	var q := Quests.definition(id)
	var card := UiTheme.card("bg2", 10)
	var r := UiTheme.hbox(10)
	card.add_child(r)
	var v := UiTheme.label("퀘스트: %s" % q.get("title", id), 0, "primary", "bold")
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.add_child(v)
	r.add_child(UiTheme.button("받기", _accept_quest.bind(id), -2))
	body.add_child(card)


## 통합 프로젝트(E4): 방금 준비 단계를 끝냈으면 계획(조사 안내)을, 발표 차례면 "발표하기" 버튼을 보여 준다.
func _add_project_rows() -> void:
	if _prepared_id == "":
		_prepared_id = Projects.take_prepared(npc_id)
	if _prepared_id != "":
		var s := Projects.summary(_prepared_id)
		var names: Array = []
		for r in s.get("research", []):
			names.append(String(r["name"]))
		var card := UiTheme.card("bg2", 10)
		var l := UiTheme.label("프로젝트 '%s' 계획: %s 공부부터 해 보자! 프로젝트 게시판에서 바로 공부할 수 있어." % [
			String(s.get("title", "")), ", ".join(PackedStringArray(names))], 0, "primary", "bold")
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(l)
		body.add_child(card)
	for pid in Projects.presentable_for(npc_id):
		var p := Projects.definition(String(pid))
		var card2 := UiTheme.card("bg2", 10)
		var r := UiTheme.hbox(10)
		card2.add_child(r)
		var v := UiTheme.label("프로젝트 발표: %s" % p.get("title", pid), 0, "success", "bold")
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		r.add_child(v)
		r.add_child(UiTheme.button("발표하기", present_project.bind(String(pid)), -2))
		body.add_child(card2)


## 발표하기. 끝나면 창을 닫고, 발표 대사와 자기 평가 창이 이어서 뜬다.
func present_project(pid: String) -> void:
	if Projects.present(pid):
		Audio.play_sfx("levelup")
		close()
	else:
		rebuild()


func _accept_quest(quest_id: String) -> void:
	if Quests.accept(quest_id):
		Audio.play_sfx("pop")
		close()
	else:
		rebuild()


func _claim_request(req_id: String) -> void:
	if TownLife.claim_request(req_id):
		Audio.play_sfx("coin")
	rebuild()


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
