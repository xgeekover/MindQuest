class_name ToastLayer
extends Control
## 짧은 알림(레벨 업·업적·저장 복구 등). 오른쪽 아래에서 쌓였다가 사라진다. 최대 4개.

const MAX := 4
const LIFE := 4.0

var _box: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box = VBoxContainer.new()
	add_child(_box)
	_box.custom_minimum_size = Vector2(420, 0)
	_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE)
	_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_box.offset_right = -16
	_box.offset_left = -436
	_box.offset_top = 120
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_constant_override("separation", 8)
	EventBus.toast.connect(show_toast)


func show_toast(text: String, kind: String = "info") -> void:
	while _box.get_child_count() >= MAX:
		var old := _box.get_child(0)
		_box.remove_child(old)
		old.queue_free()
	var color_key := "primary"
	match kind:
		"achievement", "level":
			color_key = "accent"
		"codex", "mission":
			color_key = "success"
		"warn":
			color_key = "warn"
	var pc := PanelContainer.new()
	var sb := UiTheme.box(UiTheme.c("bg"), UiTheme.c(color_key), 12, 4, 12)
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UiTheme.label(text, -2, "ink", "bold")
	l.custom_minimum_size = Vector2(390, 0)
	pc.add_child(l)
	_box.add_child(pc)
	if kind == "achievement":
		Audio.play_sfx("achievement")
	elif kind in ["codex", "mission"]:
		Audio.play_sfx("pop")
	var tw := pc.create_tween()
	if not Settings.reduce_motion:
		pc.modulate.a = 0.0
		tw.tween_property(pc, "modulate:a", 1.0, 0.2)
	tw.tween_interval(LIFE + text.length() * 0.03)
	tw.tween_property(pc, "modulate:a", 0.0, 0.4)
	tw.tween_callback(pc.queue_free)
