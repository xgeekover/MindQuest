class_name StageResultPanel
extends ModalPanel
## 스테이지 끝 화면 (T-A2-07, docs/adventure/01 §8). 별 3개와 그 까닭을 보여 준다.
## ① 큰 등불 켜기 ② 빛 조각 80% 이상 ③ 흐림이 모두 반짝이로. 걸린 시간·처음 정답률은 보여 주지 않는다(CP-12).
## 버튼: "한 번 더"(처음부터 다시), "마을로"(콘텐츠 스테이지는 "모험 지도로"). A4: 받은 보상과 처음 켠 등불인지 보여 준다.

signal chose(action: String)   # "again" | "town"

var score: Dictionary = {}
var stage_title := ""
var back_text := "마을로"


func _init(sc: Dictionary = {}, title: String = "", back: String = "마을로") -> void:
	score = sc
	stage_title = title
	back_text = back


func _ready() -> void:
	closable = false
	panel_size = Vector2(900, 560)
	accent = Color("#ffcf4a")
	title_text = "큰 등불을 켰어요!"
	super._ready()


func _build() -> void:
	var s := score
	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(center)
	var v := UiTheme.vbox(12)
	v.custom_minimum_size = Vector2(680, 0)
	center.add_child(v)
	if stage_title != "":
		var t := UiTheme.label(stage_title, 0, "ink_soft")
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(t)
	# Y4: 별 그림 세 개(퀴즈 결과와 같은 모양). 글 별 줄은 기록·읽기용으로 숨겨 둔다.
	v.add_child(QuizPanel.result_stars(int(s.get("stars", 0))))
	var stars := UiTheme.label(UiTheme.stars_text(int(s.get("stars", 0))), 40, "accent", "title")
	stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stars.name = "Stars"
	stars.visible = false
	v.add_child(stars)
	v.add_child(_line(bool(s.get("goal", false)), "큰 등불 켜기"))
	v.add_child(_line(bool(s.get("shards", false)), "빛 조각 %d/%d (별은 %d개부터)" % [int(s.get("shards_got", 0)), int(s.get("shards_total", 0)), int(s.get("shards_need", 0))]))
	v.add_child(_line(bool(s.get("friends", false)), "흐림이 %d/%d 반짝이로" % [int(s.get("friends_got", 0)), int(s.get("friends_total", 0))]))
	if not bool(s.get("friends", true)):
		v.add_child(UiTheme.label("지나간 흐림이도 다음 판에 다시 만나 반짝이로 만들 수 있어요.", -2, "ink_soft"))
	if s.has("reward"):
		var rw: Dictionary = s["reward"]
		var txt := "처음 켠 큰 등불!" if bool(s.get("first", false)) else "다시 켠 큰 등불"
		var r := UiTheme.label(txt, 0, "ink", "bold")
		r.name = "Reward"
		r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(r)
		# X4: 받은 보상을 칩으로
		var chips := GameCard.rewards(int(rw.get("exp", 0)), int(rw.get("coins", 0)))
		chips.alignment = FlowContainer.ALIGNMENT_CENTER
		v.add_child(chips)
		if int(s.get("best_stars", 0)) > int(s.get("stars", 0)):
			var b := UiTheme.label("지금까지 모은 별 %d개는 그대로 남아요." % int(s["best_stars"]), -2, "ink_soft")
			b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(b)
	var row := UiTheme.hbox(16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var again := UiTheme.color_button("한 번 더", Color("#7a6fd6"), func(): _choose("again"), 2)
	again.custom_minimum_size = Vector2(220, 64)
	row.add_child(again)
	var town := UiTheme.ghost_button(back_text, func(): _choose("town"), 2)
	town.custom_minimum_size = Vector2(200, 64)
	row.add_child(town)
	Audio.play_sfx("achievement")


## 별 까닭 한 줄(X4: 이룬 것은 초록 체크 칩 모양, 못 이룬 것은 옅게). 글은 예전처럼 ★/☆로 시작한다.
func _line(done: bool, text: String) -> Control:
	var row := UiTheme.hbox(8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var ic := ItemIcon.for_art("check" if done else "todo", 32, GameCard.color_of("daily"))
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ic)
	var l := UiTheme.label(("★ " if done else "☆ ") + text, 2, "ink" if done else "ink_soft", "bold" if done else "body")
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# 줄바꿈을 켜면 HBox 안에서 너비가 0이 되어 글자가 세로로 쌓인다(X4 화면 확인에서 찾음).
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(l)
	return row


func _choose(action: String) -> void:
	chose.emit(action)
	close()
