class_name RegionMapPanel
extends ModalPanel
## 지역 전체 지도 창(N1). 작은 지도의 "확대"나 가방의 마을 지도 도구로 연다.
## 지금 화면과 같은 방향으로 그린다(화면 위쪽 = 지도 위쪽). 이름표는 겹치지 않게 놓는다(MinimapMath.place_labels).
## 지도는 창이 떠 있는 동안 바뀌지 않으므로 작은 화면에 한 번만 그려 그 그림을 보여 준다(드로우콜, R-15).

const SIZE := Vector2(940, 440)

var region: Object = null       # minimap_info를 주는 지역
var note := ""                  # 지도 위 안내 한 줄에 덧붙일 말
var view: MapCanvas
var upright := false            # true = 반듯하게(돌리지 않음), false = 화면과 같은 방향
var _vp: SubViewport
var _tip: Label
var _turn_btn: Button
var _cam_yaw := 0.0


func _ready() -> void:
	if title_text == "":
		var t := ""
		if region and region.has_method("minimap_info"):
			t = String(region.minimap_info().get("title", ""))
		title_text = (t + " 지도") if t != "" else "지도"
	freeze_world = true
	super._ready()


func _build() -> void:
	var top := UiTheme.hbox(10)
	body.add_child(top)
	_tip = UiTheme.label("", -2, "ink_soft")
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_tip)
	# 섬처럼 긴 곳은 반듯하게 놓으면 더 크게 보인다. 화면 방향과 반듯한 방향을 오간다.
	_turn_btn = UiTheme.ghost_button("반듯하게 보기", toggle_upright, -4)
	_turn_btn.name = "MapTurn"
	_turn_btn.focus_mode = Control.FOCUS_NONE
	top.add_child(_turn_btn)
	view = MapCanvas.new()
	view.name = "RegionMap"
	view.mode = "full"
	view.custom_minimum_size = SIZE
	view.size = SIZE
	if region and region.has_method("minimap_info"):
		var pl: Dictionary = region.minimap_player()
		view.me = pl.get("pos", Vector2.ZERO)
		view.me_face = float(pl.get("face", 0.0))
		view.show_me = bool(pl.get("here", true))
		_cam_yaw = region.minimap_yaw()
		view.yaw = _cam_yaw
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE)
	vp.disable_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.add_child(view)
	_vp = vp
	# 이름표 글꼴·색을 창과 같게(SubViewport 안은 바깥 테마를 물려받지 않는다)
	view.theme = UiTheme.build()
	# SubViewportContainer는 SubViewport를 '항상 그리기'로 바꾸므로 TextureRect로 보여 준다.
	var holder := TextureRect.new()
	holder.name = "RegionMapHolder"
	holder.custom_minimum_size = SIZE
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(vp)
	holder.texture = vp.get_texture()
	var c := CenterContainer.new()
	c.add_child(holder)
	body.add_child(c)
	# 이름표 크기는 글꼴이 정해진 뒤(나무에 붙은 뒤)에야 바르게 재므로 여기서 놓는다.
	if region and region.has_method("minimap_info"):
		view.set_info(_adjust_info(region.minimap_info()))
	_apply_turn()
	var legend: String = String(region.minimap_info().get("legend", "")) if region and region.has_method("minimap_info") else ""
	if legend != "":
		body.add_child(UiTheme.label(legend, -4, "ink_soft"))


func toggle_upright() -> void:
	upright = not upright
	_apply_turn()
	if region and region.has_method("minimap_info"):
		view.set_info(_adjust_info(region.minimap_info()))
	if _vp:
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _apply_turn() -> void:
	view.yaw = 0.0 if upright else _cam_yaw
	_turn_btn.text = "화면 방향으로 보기" if upright else "반듯하게 보기"
	var tip := "반듯하게 놓은 지도예요. 화면과 방향이 다를 수 있어요." if upright else "지금 화면과 같은 방향의 지도예요."
	tip += " 빨간 화살표가 내 자리, 노란 별이 지금 목표예요."
	if note != "":
		tip += " " + note
	_tip.text = tip


## 하위 창이 표시·이름표를 고칠 자리(마을 지도: 펫과 와 본 곳).
func _adjust_info(i: Dictionary) -> Dictionary:
	return i
