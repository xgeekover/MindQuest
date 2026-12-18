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
	body.add_child(UiTheme.label("달성 %d / %d" % [got, list.size()], 0, "ink_soft", "bold"))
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
	for a in ordered:
		grid.add_child(_card(a))


func _card(a: Dictionary) -> Control:
	var done := Game.has_achievement(String(a["id"]))
	var card := UiTheme.card("bg2", 12)
	card.custom_minimum_size = Vector2(480, 0)
	var v := UiTheme.vbox(4)
	card.add_child(v)
	v.add_child(UiTheme.label(("★ " if done else "☆ ") + String(a["name"]), 2, "success" if done else "ink", "bold"))
	var d := UiTheme.label(String(a.get("desc", "")), -2, "ink_soft")
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(d)
	var goal := int(a.get("goal", 1))
	var p := mini(Achievements.progress(a), goal)
	if not done:
		var bar := UiTheme.progress(p, goal)
		bar.custom_minimum_size = Vector2(300, 14)
		v.add_child(bar)
		v.add_child(UiTheme.label("%d / %d · 보상 코인 %d" % [p, goal, int(a.get("coins", 0))], -4, "ink_soft"))
	return card
