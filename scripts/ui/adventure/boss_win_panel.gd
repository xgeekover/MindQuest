class_name BossWinPanel
extends ModalPanel
## 보스를 이겼을 때 (T-A3-01, docs/adventure/01 §7.4). 보스가 웃으며 친구가 된다(이름·한 줄은 보스 데이터, A5).
## 맞힌 특별 문제 수와 미미가 도운 칸 수만 보여 준다. 걸린 시간·틀린 수는 보여 주지 않는다(CP-12).
## A4: 받은 보상(경험치·코인, 처음이면 도감 카드·도구)을 한 줄로 보여 준다. 마을 장식은 A5.
## 버튼: "한 번 더", "마을로"(콘텐츠 보스 방은 "모험 지도로"). summary: {total, right, helped, reward, back}

signal chose(action: String)   # "again" | "town"

var summary: Dictionary = {}


func _init(s: Dictionary = {}) -> void:
	summary = s


func _ready() -> void:
	closable = false
	var rw0: Dictionary = summary.get("reward", {})
	panel_size = Vector2(820, (380 if not (rw0.get("blocks", []) as Array).is_empty() else 340) if summary.has("reward") else 300)
	accent = Color("#ffe27a")
	title_text = Josa.i(Adventure.boss_name()) + " 친구가 됐어요!"
	super._ready()
	# 웃는 보스가 보이게: 창은 화면 아래쪽에, 뒤 화면은 살짝만 어둡게
	for ch in get_children():
		if ch is CenterContainer:
			(ch as CenterContainer).anchor_top = 0.45
		elif ch is ColorRect:
			(ch as ColorRect).color.a = minf((ch as ColorRect).color.a, 0.25)


func _build() -> void:
	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(center)
	var v := UiTheme.vbox(10)
	# A6: 700이면 부엉이 한 줄(36자)이 "불렀어 / 요."처럼 한 글자만 다음 줄로 넘어갔다. 창(820) 안쪽에 맞춰 넓힌다.
	v.custom_minimum_size = Vector2(760, 0)
	center.add_child(v)
	var t := UiTheme.label(Adventure.boss_win_line(), 2, "ink", "bold")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)
	var total := int(summary.get("total", 0))
	var right := int(summary.get("right", 0))
	var helped := int(summary.get("helped", 0))
	var l1 := UiTheme.label("안개 %d칸을 모두 걷었어요" % total, 0, "ink")
	l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l1)
	var line := "특별 문제 %d개를 맞혔어요" % right
	if helped > 0:
		line += " · 미미와 함께 %d칸" % helped
	var l2 := UiTheme.label(line, 0, "ink_soft")
	l2.name = "Summary"
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l2)
	var rw: Dictionary = summary.get("reward", {})
	if not rw.is_empty():
		var parts: Array = ["경험치 %d" % int(rw.get("exp", 0))]
		if int(rw.get("coins", 0)) > 0:
			parts.append("코인 %d" % int(rw.get("coins", 0)))
		if String(rw.get("codex", "")) != "":
			parts.append("도감 카드")
		var tool := String(rw.get("tool", ""))
		if tool != "":
			parts.append(String(Content.item(tool).get("name", tool)))
		var blocks: Array = rw.get("blocks", [])
		if not blocks.is_empty():
			parts.append("모양 블록 %d종" % blocks.size())
		var l3 := UiTheme.label("받은 것: " + " · ".join(parts), 0, "ink", "bold")
		l3.name = "Reward"
		l3.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l3)
		if tool != "":
			var l4 := UiTheme.label(String(Content.item(tool).get("desc", "")), -2, "ink_soft")
			l4.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l4.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(l4)
		if not blocks.is_empty():
			var l5 := UiTheme.label("내 땅 가방에: " + ", ".join(blocks), -2, "ink_soft")
			l5.name = "Blocks"
			l5.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l5.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(l5)
	var row := UiTheme.hbox(16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var again := UiTheme.color_button("한 번 더", Color("#8d86ad"), func(): _choose("again"), 2)
	again.custom_minimum_size = Vector2(220, 64)
	row.add_child(again)
	var town := UiTheme.ghost_button(String(summary.get("back", "마을로")), func(): _choose("town"), 2)
	town.custom_minimum_size = Vector2(200, 64)
	row.add_child(town)
	Audio.play_sfx("achievement")


func _choose(action: String) -> void:
	chose.emit(action)
	close()
