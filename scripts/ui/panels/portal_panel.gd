class_name PortalPanel
extends ModalPanel
## 순간이동 문 고르기(W3, OD-W03). 내 땅에 놓은 다른 순간이동 문으로 바로 간다.

var region: HomeRegion
var from_cell := Vector3i.ZERO


func _ready() -> void:
	title_text = "순간이동 문"
	# 문이 적으면 창도 작게(빈 칸만 큰 창이 되지 않게)
	var n: int = region.session.portal_targets(from_cell).size() if region and region.session else 0
	panel_size = Vector2(760, clampf(230.0 + n * 58.0, 260.0, 560.0))
	super._ready()


func _build() -> void:
	var targets: Array = region.session.portal_targets(from_cell)
	if targets.is_empty():
		var l := UiTheme.label("갈 수 있는 다른 문이 없어요. 순간이동 문을 하나 더 놓으면 이어져요.", 0, "ink_soft")
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(l)
		return
	var list := UiTheme.vbox(8)
	body.add_child(UiTheme.scroll(list, mini(400, targets.size() * 58)))
	var i := 1
	for p in targets:
		var dist := Vector2(p.x - from_cell.x, p.z - from_cell.z).length()
		var row := UiTheme.hbox(12)
		var l := UiTheme.label("문 %d   ·   여기서 %d칸" % [i, roundi(dist)], 0, "ink")
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		row.add_child(UiTheme.button("가기", _go.bind(p), -2))
		list.add_child(row)
		i += 1


func _go(p: Vector3i) -> void:
	region.teleport_to_portal(p)
	request_close()
