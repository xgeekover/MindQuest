class_name DialoguePanel
extends ModalPanel
## 주민과 대화. 안내 로봇 미미는 첫 만남에 튜토리얼(조작법·시설·메뉴)을 차례로 알려 준다.
## 선생님은 맡은 시설로 바로 들어가는 버튼을 준다.

## Q4: 첫 만남은 3쪽(인사·움직이기·첫 시설). 나머지는 화살표·목표 띠로 해 보며 배운다.
const TUTORIAL := [
	"안녕! 나는 안내 로봇 미미야. 마을 배움터 여섯 곳의 불이 꺼져 있어. 공부해서 별을 모으면 다시 켜져!",
	"W·A·S·D나 방향키로 걸어. 가고 싶은 곳을 마우스로 눌러도 돼. 건물이나 친구를 누르면 들어가거나 이야기할 수 있어.",
	"이제 머리 위에 느낌표(!)가 있는 셈 선생님을 찾아가 봐. 노란 화살표가 길을 알려 줘. 틀려도 괜찮아, 해설을 보며 배우면 돼!",
]

## "조작법 다시 듣기"(미미)·설정 "안내 다시 보기"에서 보는 전체 안내
const TUTORIAL_FULL := [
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
## true면 전체 안내(TUTORIAL_FULL)를 다시 본다. 첫 만남이 아니므로 끝내도 기록을 바꾸지 않는다.
var replay := false
var _line := ""
var _prepared_id := ""
## Y4: 화면 아래 띠 + 큰 얼굴 + 한 글자씩 나오는 말(움직임 줄이기면 바로 전체)
const FACE_PX := 150
const TYPE_CPS := 40.0        # 1초에 나오는 글자 수
const TYPE_MAX_SECS := 2.0
var _speech_label: Label
var _type_tween: Tween


func _ready() -> void:
	add_to_group(ToastLayer.TALK_GROUP)   # 3.10.1: 이야기하는 동안 알림은 모아 두었다가 닫으면 보인다
	for n in Content.npcs():
		if n["id"] == npc_id:
			_npc = n
	title_text = "%s · %s" % [_npc.get("name", ""), _npc.get("role", "")]
	accent = Color(String(_npc.get("color", "#888888")))
	panel_size = Vector2(1120, 300)
	dock_bottom = true
	_tutorial = npc_id == "npc_mimi" and (replay or not Game.tutorial_done())
	# 친밀도 하트에 맞는 대사(E2). 하트가 없거나 대사 묶음이 없으면 기본 대사.
	var lines: Array = TownLife.dialogue_lines(npc_id, Game.band())
	_line = String(lines[randi() % lines.size()]) if not lines.is_empty() else "안녕!"
	super._ready()


func _build() -> void:
	var text: String = pages()[_page] if _tutorial else _line
	# X4: 주민 얼굴 + 이름표 + 말풍선(최신 캐주얼 게임처럼 읽기 쉽게, 화면은 베끼지 않음)
	var sp := GameCard.speech(_npc, text, accent if accent.a > 0.0 else UiTheme.c("primary"), FACE_PX)
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(sp)
	_start_typing(sp)
	if not _tutorial:
		_add_project_rows()
		_add_bond_rows()
		_add_quest_rows()
	if Tts.active():
		Tts.speak(text)
	var row := UiTheme.hbox(12)
	body.add_child(row)
	if _tutorial:
		row.add_child(GameCard.page_dots(_page, pages().size(), accent if accent.a > 0.0 else UiTheme.c("primary")))
	row.add_child(UiTheme.spacer())
	if _tutorial:
		if _page < pages().size() - 1:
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
			replay = true
			_page = 0
			rebuild()))
	row.add_child(UiTheme.ghost_button("고마워!", close))


## Y4: 말을 한 글자씩 보여 준다. 말풍선을 누르면 바로 다 보인다. "다음" 버튼은 언제든 다음 쪽으로 간다.
func _start_typing(sp: Control) -> void:
	_speech_label = sp.find_child("SpeechText", true, false) as Label
	if _type_tween and _type_tween.is_valid():
		_type_tween.kill()
	if _speech_label == null:
		return
	var bubble := sp.find_child("Bubble", true, false) as Control
	if bubble:
		bubble.mouse_filter = Control.MOUSE_FILTER_STOP
		bubble.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
				finish_typing())
	if Settings.reduce_motion or _speech_label.text.length() <= 1:
		_speech_label.visible_ratio = 1.0
		return
	_speech_label.visible_ratio = 0.0
	var secs := minf(_speech_label.text.length() / TYPE_CPS, TYPE_MAX_SECS)
	_type_tween = create_tween()
	_type_tween.tween_property(_speech_label, "visible_ratio", 1.0, secs)


func is_typing() -> bool:
	return _speech_label != null and is_instance_valid(_speech_label) and _speech_label.visible_ratio < 1.0


func finish_typing() -> void:
	if _type_tween and _type_tween.is_valid():
		_type_tween.kill()
	if _speech_label and is_instance_valid(_speech_label):
		_speech_label.visible_ratio = 1.0


## 친밀도 하트와 이 주민의 오늘 부탁(E2). 하트는 내려가지 않는다.
func _add_bond_rows() -> void:
	if TownLife.has_bond(npc_id):
		var h := TownLife.hearts(npc_id)
		var row := UiTheme.hbox(10)
		# X4: 하트 그림(찬 하트는 분홍, 빈 하트는 옅은 회색). 글자 하트도 이름으로 남긴다(읽기·시험용).
		var hrow := UiTheme.hbox(2)
		hrow.name = "Hearts"
		hrow.tooltip_text = "친밀도 하트 %d개" % h
		for i in BondRules.MAX_HEARTS:
			var hc := Color("#e8708f") if i < h else Color("#d6d0c8")
			if Settings.high_contrast:
				hc = UiTheme.c("primary") if i < h else UiTheme.c("disabled")
			var ic := ItemIcon.for_art("heart", 32, hc)
			ic.name = "Heart%d_%s" % [i, "on" if i < h else "off"]
			hrow.add_child(ic)
		row.add_child(hrow)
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
		var c := GameCard.make("request", ("부탁 해결! " if e["done"] else "부탁: ") + String(e["text"]), "", 44)
		if e["done"]:
			c["side"].add_child(UiTheme.button("보상 받기", _claim_request.bind(String(e["id"])), -2))
		body.add_child(c["root"])


## 이 주민이 주는 퀘스트(E3). 받기를 누르면 창을 닫고 시작 대사를 보여 준다. 한 번에 하나만 보인다.
func _add_quest_rows() -> void:
	var offers := Quests.available_ids(npc_id)
	if offers.is_empty():
		return
	var id := String(offers[0])
	var q := Quests.definition(id)
	var c := GameCard.make("npc", "퀘스트: %s" % q.get("title", id), "", 44)
	c["side"].add_child(UiTheme.button("받기", _accept_quest.bind(id), -2))
	body.add_child(c["root"])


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
		var c2 := GameCard.make("explore", "프로젝트 발표: %s" % p.get("title", pid), "", 44)
		c2["side"].add_child(UiTheme.button("발표하기", present_project.bind(String(pid)), -2))
		body.add_child(c2["root"])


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


func pages() -> Array:
	return TUTORIAL_FULL if replay else TUTORIAL


func _finish_tutorial() -> void:
	_tutorial = false
	if not replay:
		Game.complete_tutorial()
	close()


func _facility_of_teacher() -> String:
	for f in Content.facilities():
		if String(f.get("teacher", "")) == npc_id:
			return String(f["id"])
	return ""
