class_name MinigameHost
extends ModalPanel
## 미니게임·활동을 띄우고 결과(점수·보상)를 보여 준다. 보상은 Learning.record_minigame / record_creation.
## project_id를 주면 프로젝트 만들기 활동으로 띄운다(E4): 정보는 Projects.activity_info에서 오고,
## 결과는 Projects.record_make로 보낸다(이때는 코인·EXP를 주지 않는다. 보상은 프로젝트를 끝낼 때 한 번).

var minigame_id := ""
var project_id := ""
var _info: Dictionary
var _game: MinigameBase
var _result: Dictionary = {}
var _color := Color("#3B6FE0")
## 창작 활동이 끝났을 때의 작품(E5). 결과 화면에서 '보관함에 저장'을 누르면 저장한다.
var _doc: Dictionary = {}
var _saved_id := ""
var _save_msg := ""


func _ready() -> void:
	if project_id != "":
		_info = Projects.activity_info(project_id)
		minigame_id = String(_info.get("id", ""))
		_color = Color("#2E9B57")
	else:
		_info = Content.minigame(minigame_id)
		var f := Content.facility(String(_info.get("facility", "")))
		_color = Color(String(f.get("color", "#3B6FE0")))
	accent = _color
	title_text = String(_info.get("name", "미니게임"))
	panel_size = Vector2(1180, 660)
	super._ready()


func close() -> void:
	Tts.stop()
	super.close()


func _build() -> void:
	if not _result.is_empty():
		_build_result()
		return
	body.add_child(UiTheme.label(String(_info.get("desc", "")), -2, "ink_soft"))
	var holder := Control.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.custom_minimum_size = Vector2(1100, 540)
	holder.clip_contents = true
	body.add_child(holder)
	var script: Script = load(String(_info.get("script", "")))
	if script == null:
		body.add_child(UiTheme.label("이 놀이를 불러오지 못했어요.", 0, "warn"))
		return
	_game = script.new()
	_game.setup(_info, Game.band())
	_game.finished.connect(_on_finished)
	_game.created.connect(_on_created)
	holder.add_child(_game)


func _on_finished(score: int, max_score: int) -> void:
	if project_id != "":
		_result = Projects.record_make(project_id, score, max_score)
		_result["kind"] = "project"
	else:
		_result = Learning.record_minigame(minigame_id, score, max_score)
		_result["kind"] = "minigame"
	_show_result_later()


func _on_created() -> void:
	_doc = {}
	_saved_id = ""
	_save_msg = ""
	if _game and _game.has_method("export_data"):
		var d = _game.export_data()
		if d is Dictionary and CreationCodec.validate(d).is_empty():
			_doc = d
	_result = Learning.record_creation(minigame_id)
	_result["kind"] = "creation"
	_show_result_later()


func _show_result_later() -> void:
	await get_tree().create_timer(0.8 if not Settings.reduce_motion else 0.1).timeout
	if is_inside_tree():
		rebuild()


func _build_result() -> void:
	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(center)
	var v := UiTheme.vbox(14)
	v.custom_minimum_size = Vector2(640, 0)
	center.add_child(v)
	if String(_result.get("kind", "")) == "project":
		_build_project_result(v)
		return
	var head: Label
	if String(_result.get("kind", "")) == "creation":
		head = UiTheme.title("멋진 작품이 완성됐어요!", 44)
	else:
		head = UiTheme.title("%d점 / %d점" % [int(_result.get("score", 0)), int(_result.get("max", 0))], 48)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	if _result.get("new_best", false):
		var nb := UiTheme.label("최고 기록이에요!", 4, "success", "bold")
		nb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(nb)
	var g := UiTheme.label("EXP +%d · 코인 +%d" % [int(_result.get("exp", 0)), int(_result.get("coins", 0))], 2)
	g.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(g)
	if String(_result.get("kind", "")) == "creation" and not _doc.is_empty():
		_build_save_row(v)
	var row := UiTheme.hbox(16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	row.add_child(UiTheme.color_button("다시 하기", _color, func():
		_result = {}
		_doc = {}
		rebuild(), 2))
	row.add_child(UiTheme.ghost_button("시설로 돌아가기", close, 2))
	if _save_msg == "":
		Audio.play_sfx("coin")


## 작품을 보관함에 저장하는 줄(E5, ADR-012). 제목은 넣지 않아도 되고, 넣으면 낱말 걸러 내기를 거친다.
func _build_save_row(v: VBoxContainer) -> void:
	var kind := String(_doc.get("kind", ""))
	var card := UiTheme.card("bg2", 12)
	v.add_child(card)
	var cv := UiTheme.vbox(8)
	card.add_child(cv)
	if _saved_id != "":
		var done := UiTheme.label("보관함에 저장했어요! 작품 보관함에서 '같이 다니기'를 누르면 같이 다녀요." if kind == "figure"
				else "보관함에 저장했어요! 작품 보관함과 내 집에서 볼 수 있어요.", 0, "success", "bold")
		done.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(done)
		return
	if not Studio.can_save(kind):
		var full := UiTheme.label("%s 보관함이 가득 찼어요(%d개). 보관함에서 하나를 지우면 저장할 수 있어요." % [
				CreationCodec.KIND_NAMES.get(kind, ""), Studio.PER_KIND_MAX], -2, "ink_soft")
		full.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(full)
		return
	cv.add_child(UiTheme.label("작품 이름(안 써도 돼요)", -2, "ink_soft", "bold"))
	var row := UiTheme.hbox(8)
	cv.add_child(row)
	var le := LineEdit.new()
	le.placeholder_text = Studio.next_title(kind)
	le.max_length = NicknamePolicy.TITLE_MAX_LEN
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(le)
	row.add_child(UiTheme.button("보관함에 저장", func(): _save_creation(kind, le.text)))
	if _save_msg != "":
		var m := UiTheme.label(_save_msg, -2, "primary", "bold")
		m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(m)


func _save_creation(kind: String, title: String) -> void:
	var res := Studio.save_creation(kind, _doc, title)
	_save_msg = String(res["message"])
	if res["ok"]:
		_saved_id = String(res["id"])
		Audio.play_sfx("pop")
	rebuild()


func _build_project_result(v: VBoxContainer) -> void:
	var head := UiTheme.title("만들기 완성!", 48)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	var sc := UiTheme.label("한 번에 맞힌 라운드 %d개 / %d개" % [int(_result.get("score", 0)), int(_result.get("max", 0))], 2)
	sc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sc)
	var s := Projects.summary(project_id)
	var nxt := "이제 %s에게 가서 '발표하기'를 눌러요." % String(s.get("present_npc_name", "")) \
		if String(s.get("phase", "")) == "present" else "프로젝트 게시판에서 다음 단계를 확인해요."
	var g := UiTheme.label(nxt, 2, "ink", "bold")
	g.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	g.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(g)
	var row := UiTheme.hbox(16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	row.add_child(UiTheme.color_button("프로젝트로 돌아가기", _color, close, 2))
	Audio.play_sfx("pop")
