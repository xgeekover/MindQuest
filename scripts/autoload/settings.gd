extends Node
## 사용자 설정(슬롯과 분리, user://settings.cfg). 접근성 옵션 포함.

const PATH := "user://settings.cfg"
const FONT_SIZES := [20, 24, 28]

var master_volume := 0.8
var music_volume := 0.6
var sfx_volume := 0.8
var font_scale_index := 1
var high_contrast := false
var tts_enabled := false
var tts_auto_for_band1 := true
var tts_rate := 1.0
var no_time_limit := false
var reduce_motion := false
var break_reminder := true
var fullscreen := false
var config_path := PATH


func _ready() -> void:
	load_settings()
	_ensure_input_map()


func body_font_size() -> int:
	return FONT_SIZES[clampi(font_scale_index, 0, 2)]


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(config_path) != OK:
		return
	master_volume = float(cfg.get_value("audio", "master", master_volume))
	music_volume = float(cfg.get_value("audio", "music", music_volume))
	sfx_volume = float(cfg.get_value("audio", "sfx", sfx_volume))
	font_scale_index = int(cfg.get_value("a11y", "font_scale", font_scale_index))
	high_contrast = bool(cfg.get_value("a11y", "high_contrast", high_contrast))
	tts_enabled = bool(cfg.get_value("a11y", "tts", tts_enabled))
	tts_auto_for_band1 = bool(cfg.get_value("a11y", "tts_auto_band1", tts_auto_for_band1))
	tts_rate = float(cfg.get_value("a11y", "tts_rate", tts_rate))
	no_time_limit = bool(cfg.get_value("a11y", "no_time_limit", no_time_limit))
	reduce_motion = bool(cfg.get_value("a11y", "reduce_motion", reduce_motion))
	break_reminder = bool(cfg.get_value("a11y", "break_reminder", break_reminder))
	fullscreen = bool(cfg.get_value("display", "fullscreen", fullscreen))


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("a11y", "font_scale", font_scale_index)
	cfg.set_value("a11y", "high_contrast", high_contrast)
	cfg.set_value("a11y", "tts", tts_enabled)
	cfg.set_value("a11y", "tts_auto_band1", tts_auto_for_band1)
	cfg.set_value("a11y", "tts_rate", tts_rate)
	cfg.set_value("a11y", "no_time_limit", no_time_limit)
	cfg.set_value("a11y", "reduce_motion", reduce_motion)
	cfg.set_value("a11y", "break_reminder", break_reminder)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.save(config_path)
	EventBus.settings_changed.emit()


func apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	DisplayServer.window_set_mode(mode)


## 1~2학년이고 자동 읽기가 켜져 있으면 읽어주기를 켠 것으로 본다.
func tts_active_for_band(band: int) -> bool:
	return tts_enabled or (band == 1 and tts_auto_for_band1)


func _ensure_input_map() -> void:
	var map := {
		"move_up": [KEY_W, KEY_UP],
		"move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"interact": [KEY_E, KEY_ENTER, KEY_SPACE],
		"cam_left": [KEY_Q],
		"cam_right": [KEY_R],
		"zoom_in": [KEY_EQUAL, KEY_KP_ADD],
		"zoom_out": [KEY_MINUS, KEY_KP_SUBTRACT],
		"menu": [KEY_ESCAPE],
		"open_bag": [KEY_TAB],
		"open_progress": [KEY_J],
		"open_codex": [KEY_K],
	}
	for action in map.keys():
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in map[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			if not InputMap.action_has_event(action, ev):
				InputMap.action_add_event(action, ev)
