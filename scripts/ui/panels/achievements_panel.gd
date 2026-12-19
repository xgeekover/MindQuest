class_name AchievementsPanel
extends ModalPanel
## 업적: 달성한 것과 진행 중인 것. 받은 업적은 위로.


func _ready() -> void:
	title_text = "업적"
	super._ready()


func _build() -> void:
	var list: Array = []
	for a in Content.achievements():
		if Achievements.visible(a):
			list.append(a)
	var got := 0
	for a in list:
		if Game.has_achievement(String(a["id"])):
			got += 1
	# X4: 위에 달성 막대, 카드마다 트로피(받은 것은 금색)·진행 막대·보상 칩
	var top := UiTheme.hbox(12)
	top.add_child(GameCard.section("달성 %d / %d" % [got, list.size()], "achievement"))
	var tp := GameCard.progress(got, list.size(), "achievement")
	tp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tp)
	body.add_child(top)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	body.add_child(UiTheme.scroll(grid, 470))
	var ordered: Array = []
	for a in list:
		if Game.has_achievement(String(a["id"])):
			ordered.append(a)
	for a in list:
		if not Game.has_achievement(String(a["id"])):
			ordered.append(a)
	var cards: Array = []
	for a in ordered:
		var c := _card(a)
		grid.add_child(c)
		cards.append(c)
	GameCard.appear(cards)


func _card(a: Dictionary) -> Control:
	var done := Game.has_achievement(String(a["id"]))
	var c := GameCard.make("achievement" if done else "achievement_off", String(a["name"]), "", 52)
	c["root"].custom_minimum_size = Vector2(480, 0)
	c["root"].name = "Ach_" + String(a["id"])
	var d := UiTheme.label(String(a.get("desc", "")), -2, "ink_soft")
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c["body"].add_child(d)
	var goal := int(a.get("goal", 1))
	var p := mini(Achievements.progress(a), goal)
	if done:
		c["body"].add_child(GameCard.chip("달성했어요", "check", "good", Color.WHITE))
	else:
		c["body"].add_child(GameCard.progress(p, goal, "achievement"))
		if int(a.get("coins", 0)) > 0:
			c["body"].add_child(GameCard.rewards(0, int(a.get("coins", 0))))
	return c["root"]
