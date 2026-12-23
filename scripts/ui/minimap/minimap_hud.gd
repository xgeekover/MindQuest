class_name MinimapHud
extends Control
## 화면 오른쪽 아래 작은 지도(N1). 마을·숲·바닷가·탐험 섬에서 보인다(지역이 minimap_info를 주는 곳).
## 내 자리가 가운데, 화면과 같은 방향으로 돈다. "확대"를 누르면 지역 전체 지도 창(RegionMapPanel)을 연다.
## "접기"로 작게 접을 수 있다(접은 상태는 이번 실행 동안만 기억).
## 키보드 초점은 받지 않는다(섬에서 스페이스 바 점프가 이 단추를 누르지 않게, X2와 같은 까닭).

signal expand_requested

const MAP := Vector2(176, 176)
const REFRESH := 0.4            # 표시(등불·상자·목표)를 다시 읽는 간격(초)

var source: Callable            # () -> RegionBase 또는 null
var canvas: MapCanvas
var collapsed := false
var _panel: PanelContainer
var _map_box: Control
var _expand_btn: Button
var _fold_btn: Button
var _left := 0.0
var _region: Object = null
var _last := Vector4.INF        # (x, z, 몸 각도, 카메라 각도) 바뀔 때만 다시 그린다


func _ready() -> void:
	name = "MinimapHud"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


func _build() -> void:
	for c in get_children():
		c.queue_free()
	_panel = UiTheme.panel(8)
	_panel.name = "MinimapPanel"
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.offset_right = -14
	_panel.offset_bottom = -14
	add_child(_panel)
	var v := UiTheme.vbox(6)
	_panel.add_child(v)
	canvas = MapCanvas.new()
	canvas.name = "MinimapCanvas"
	canvas.mode = "mini"
	canvas.custom_minimum_size = MAP
	_map_box = canvas
	v.add_child(canvas)
	var row := UiTheme.hbox(6)
	row.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(row)
	_expand_btn = UiTheme.button("확대", func(): expand_requested.emit(), -6)
	_expand_btn.name = "MinimapExpand"
	_expand_btn.tooltip_text = "이 지역 전체 지도를 크게 봐요."
	_expand_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.set_icon(_expand_btn, "zoom_in")
	row.add_child(_expand_btn)
	_fold_btn = UiTheme.ghost_button("접기", toggle_collapsed, -6)
	_fold_btn.name = "MinimapFold"
	row.add_child(_fold_btn)
	for b in [_expand_btn, _fold_btn]:
		(b as Button).focus_mode = Control.FOCUS_NONE
	_apply_collapsed()


func toggle_collapsed() -> void:
	collapsed = not collapsed
	_apply_collapsed()


func _apply_collapsed() -> void:
	if canvas == null:
		return
	canvas.visible = not collapsed
	_expand_btn.visible = not collapsed
	_fold_btn.text = "지도" if collapsed else "접기"
	_fold_btn.tooltip_text = "작은 지도를 다시 펴요." if collapsed else "작은 지도를 접어요."
	_last = Vector4.INF


func current_region() -> Object:
	return source.call() if source.is_valid() else null


## 지금 지역이 지도를 주는가
func available() -> bool:
	var r = current_region()
	return r != null and r.has_method("minimap_info") and not (r.minimap_info() as Dictionary).is_empty()


func refresh_now() -> void:
	_left = 0.0
	_last = Vector4.INF
	_tick(0.0)


func _process(delta: float) -> void:
	if not visible or collapsed:
		return
	_tick(delta)


func _tick(delta: float) -> void:
	var r = current_region()
	if r == null or not r.has_method("minimap_info"):
		return
	_left -= delta
	if r != _region or _left <= 0.0:
		_left = REFRESH
		_region = r
		canvas.set_info(r.minimap_info())
	var pl: Dictionary = r.minimap_player()
	var yaw: float = r.minimap_yaw()
	var key := Vector4(pl.get("pos", Vector2.ZERO).x, pl.get("pos", Vector2.ZERO).y, float(pl.get("face", 0.0)), yaw)
	if key.distance_to(_last) > 0.02:
		_last = key
		canvas.me = pl.get("pos", Vector2.ZERO)
		canvas.me_face = float(pl.get("face", 0.0))
		canvas.show_me = bool(pl.get("here", true))
		canvas.yaw = yaw
		canvas.queue_redraw()
