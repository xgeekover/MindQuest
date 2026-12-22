class_name ProgressPanel
extends ModalPanel
## 학습 기록: 시설별 별·정답률, 더 연습하면 좋은 주제, 보호자용 요약.
## 숫자는 아이를 평가하려는 것이 아니라 다음에 무엇을 하면 좋을지 알려 주려는 것이다.

const WEAK_MIN_ATTEMPTS := 4
const WEAK_RATE := 0.6


func _ready() -> void:
	title_text = "학습 기록"
	super._ready()


func _build() -> void:
	var content := UiTheme.vbox(10)
	body.add_child(UiTheme.scroll(content, 500))
	var band := Game.band()
	content.add_child(UiTheme.label("%d~%d학년 과정 기준" % [band * 2 - 1, band * 2], -2, "ink_soft"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	content.add_child(grid)
	var weak: Array = []
	for f in Content.facilities():
		var fid := String(f["id"])
		var att := 0
		var cor := 0
		for t in Content.topics_for(fid, band):
			var tid := String(t["id"])
			if not Game.has_topic_progress(tid):
				continue
			var p := Game.topic_progress(tid)
			att += int(p.get("attempts", 0))
			cor += int(p.get("correct", 0))
			if int(p.get("attempts", 0)) >= WEAK_MIN_ATTEMPTS and float(p.get("correct", 0)) / float(p["attempts"]) < WEAK_RATE:
				weak.append("%s (%s)" % [t["name"], f["name"]])
		var card := UiTheme.card("bg2", 12)
		card.custom_minimum_size = Vector2(480, 0)
		var v := UiTheme.vbox(4)
		card.add_child(v)
		v.add_child(UiTheme.label(String(f["name"]), 2, "ink", "bold"))
		var stars := Progression.facility_star_sum(fid, band)
		var mx := Progression.facility_max_stars(fid, band)
		var bar := UiTheme.progress(stars, maxi(mx, 1))
		bar.custom_minimum_size = Vector2(300, 14)
		v.add_child(bar)
		var rate := "아직 안 풀었어요" if att == 0 else "정답률 %d%% (%d문제)" % [roundi(100.0 * cor / att), att]
		# Q2: 다시 배우기 — 튼튼해요(간격 두고 3번 맞혀 숙달) · 연습 중(복습 상자에 있음)
		var strong := 0
		var practice := 0
		for t2 in Content.topics_for(fid, band):
			strong += Game.state.review.mastered(String(t2["id"]))
			practice += Game.state.review.practicing(String(t2["id"]))
		if strong + practice > 0:
			v.add_child(UiTheme.label("튼튼해요 %d · 연습 중 %d" % [strong, practice], -4, "success", "bold"))
		# Q1: "복구 0단계" 대신 아이 말(불 밝힌 단계)
		v.add_child(UiTheme.label("별 %d / %d · %s · 불빛 %d/3단계" % [stars, mx, rate, Progression.facility_stage(fid)], -4, "ink_soft"))
		grid.add_child(card)
	content.add_child(UiTheme.label("조금 더 연습하면 좋은 주제", 2, "ink", "bold"))
	if weak.is_empty():
		content.add_child(UiTheme.label("지금은 특별히 어려워하는 주제가 없어요. 새로운 주제에 도전해 보세요!", 0, "ink_soft"))
	else:
		var w := UiTheme.label(", ".join(weak) + "\n틀려도 괜찮아요. 힌트를 쓰면서 천천히 다시 풀어 보면 금방 늘어요.", 0, "ink")
		w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content.add_child(w)
	content.add_child(UiTheme.label("보호자용 요약", 2, "ink", "bold"))
	var secs := int(Game.profile().get("play_seconds", 0))
	var total := Game.stat("answers")
	var correct := Game.stat("correct")
	var lines := [
		"총 플레이 시간: %d시간 %d분" % [secs / 3600, (secs / 60) % 60],
		"푼 문제: %d개 (정답 %d개%s)" % [total, correct, "" if total == 0 else ", %d%%" % roundi(100.0 * correct / total)],
		"학습 세션 %d번 · 미니게임 %d번 · 힌트 사용 %d번 · 만든 작품 %d개" % [Game.stat("sessions"), Game.stat("minigames"), Game.stat("hints"), Game.stat("creations")],
		"문제는 2022 개정 교육과정의 교과·영역·학년군을 따라요(문제 화면에서는 이 표시를 빼고 여기에만 적어요).",
		"기록은 이 컴퓨터에만 저장되고, 밖으로 보내지 않아요.",
	]
	var card2 := UiTheme.card("bg2", 12)
	var v2 := UiTheme.vbox(4)
	card2.add_child(v2)
	for l in lines:
		v2.add_child(UiTheme.label(l, -2, "ink"))
	content.add_child(card2)
	content.add_child(_project_records())


## 보호자용: 프로젝트 기록(E4, OD-10 B 보기만). 단계, 엮은 공부, 끝낸 날, 아이가 스스로 고른 별.
## 스스로 고른 별은 점수가 아니라 아이의 돌아보기 기록이다.
static func project_lines() -> Array:
	var out: Array = []
	for p in Content.projects():
		var s := Projects.summary(String(p["id"]))
		if s.is_empty() or not (bool(s["done"]) or bool(s["active"])):
			continue
		var topics: Array = []
		for r in s["research"]:
			topics.append(String(r["name"]))
		var state := ""
		if bool(s["done"]):
			var self_text := "고르지 않음" if int(s["self"]) == 0 else "별 %d개" % int(s["self"])
			state = "끝냄 %s, 스스로 고른 별: %s" % [String(s["at"]).substr(0, 10), self_text]
		else:
			state = "진행 중 (%s 단계)" % String(s["phase_label"])
		out.append("%s: %s. 엮은 공부: %s. %s" % [String(s["title"]), state, ", ".join(PackedStringArray(topics)),
			Content.review_label(Content.project_review(String(p["id"])))])
	return out


func _project_records() -> Control:
	var card := UiTheme.card("bg2", 12)
	var v := UiTheme.vbox(4)
	card.add_child(v)
	v.add_child(UiTheme.label("프로젝트 기록", 0, "ink", "bold"))
	var lines := project_lines()
	if lines.is_empty():
		v.add_child(UiTheme.label("아직 시작한 프로젝트가 없어요. 마을 광장의 프로젝트 게시판에서 시작할 수 있어요.", -2, "ink_soft"))
	for l in lines:
		var lb := UiTheme.label(String(l), -2, "ink")
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(lb)
	v.add_child(UiTheme.label("스스로 고른 별은 아이가 자기 활동을 돌아본 기록이며 점수나 보상에 쓰지 않아요.", -4, "ink_soft"))
	return card
