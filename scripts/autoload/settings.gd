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
## 그래픽 품질(V1, ADR-019): 0 낮음(안티에일리어싱 2배·블록 나눔 2) · 1 보통(4배·3) · 2 높음(4배·4)
var graphics_quality := 1
## 내 땅 보기 방식(W3, OD-W01): iso 위에서(기본) · third 뒤에서 · first 내 눈으로
var camera_mode := "iso"
var config_path := PATH
const CAMERA_MODES := ["iso", "third", "first"]
const CAMERA_MODE_NAMES := ["위에서", "뒤에서", "내 눈으로"]

const QUALITY_NAMES := ["낮음", "보통", "높음"]
const QUALITY_MSAA := [Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_4X]


func _ready() -> void:
	load_settings()
	_ensure_input_map()
	apply_quality()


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
	graphics_quality = clampi(int(cfg.get_value("display", "graphics_quality", graphics_quality)), 0, 2)
	camera_mode = String(cfg.get_value("display", "camera_mode", camera_mode))
	if not camera_mode in CAMERA_MODES:
		camera_mode = "iso"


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
	cfg.set_value("display", "graphics_quality", graphics_quality)
	cfg.set_value("display", "camera_mode", camera_mode)
	cfg.save(config_path)
	EventBus.settings_changed.emit()


func apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	DisplayServer.window_set_mode(mode)


## 그래픽 품질을 화면(안티에일리어싱)과 블록 나눔 수에 반영한다. 이미 만든 모델은 다시 만들 때 바뀐다.
func apply_quality() -> void:
	graphics_quality = clampi(graphics_quality, 0, 2)
	BlockKit.apply_quality(graphics_quality)
	var tree := get_tree()
	if tree and tree.root:
		tree.root.msaa_3d = QUALITY_MSAA[graphics_quality]


## 1~2학년이고 자동 읽기가 켜져 있으면 읽어주기를 켠 것으로 본다.
func tts_active_for_band(band: int) -> bool:
	return tts_enabled or (band == 1 and tts_auto_for_band1)


## 1.1.0부터 단축키는 없다. 메뉴·카메라·말 걸기는 모두 화면 버튼으로 한다.
## 이동(WASD/방향키)만 남긴다. 클릭 이동과 함께 쓰는 이동 수단이지 단축키가 아니기 때문이다.
func _ensure_input_map() -> void:
	var map := {
		"move_up": [KEY_W, KEY_UP],
		"move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		# 모험 모드(A1, OD-A01 A): 옆에서 보는 스테이지의 달리기·점프. 같은 기능의 화면 버튼이 늘 함께 보인다.
		# 이것도 이동 수단이지 메뉴를 여는 단축키가 아니다(docs/adventure/01 §3).
		"adv_left": [KEY_A, KEY_LEFT],
		"adv_right": [KEY_D, KEY_RIGHT],
		"adv_jump": [KEY_SPACE, KEY_W, KEY_UP],
	}
	for action in map.keys():
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in map[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			if not InputMap.action_has_event(action, ev):
				InputMap.action_add_event(action, ev)
