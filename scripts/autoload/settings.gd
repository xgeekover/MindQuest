extends Node
## 사용자 설정(슬롯과 분리, user://settings.cfg). 접근성 옵션 포함.

const PATH := "user://settings.cfg"
const FONT_SIZES := [20, 24, 30]   # Q7(재검토): 아주 크게를 28 → 30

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
## X2(Joon 2026-12-19): 멀리 짓기. 끄면(기본) 캐릭터 가까이(REACH칸 안)에만 블록을 놓고 판다(마인크래프트처럼).
## 켜면 예전처럼 마우스로 먼 곳에도 놓는다.
var far_build := false
## X6(Joon 2026-12-20): 탐험 섬 길 안내 화살표(기본 켬)
var guide_arrow := true
## X9(Joon 2026-12-20): 뒤에서·내 눈으로 보기에서 마우스로 바로 둘러보기(마인크래프트처럼, 기본 켬).
## 끄면 예전처럼 오른쪽 단추를 누른 채 끌어 둘러본다.
var mouse_look := true
## X8 블록 친구 도움(탐험 섬·보스 마당). 같이 다니는 친구가 있을 때만 쓴다.
var friend_shards := true
var friend_hint := true
var friend_shield := true
## X2: 바꾼 키(동작 id → 물리 키 코드). 비어 있는 동작은 KEY_DEFS의 기본 키.
var keys := {}
## 3.14.0: 처음 화면에서 새 버전이 나왔는지 GitHub에 물어보기(기본 켬, ADR-027)
var update_check := true
var config_path := PATH
const CAMERA_MODES := ["iso", "third", "first"]
const CAMERA_MODE_NAMES := ["위에서", "뒤에서", "내 눈으로"]

## X2(Joon 2026-12-19 "단축키 설정"): 설정에서 바꿀 수 있는 키. [동작 id, 화면 이름, 기본 키].
## 메뉴(가방·진행·도감 등)를 여는 단축키는 여전히 없다. 내 땅의 걷기·점프·날기·블록 짓기 키만 둔다.
## 걷기는 방향키(ARROW_KEYS)도 늘 함께 되며 이것은 바꾸지 않는다.
const KEY_DEFS := [
	["move_up", "앞으로 걷기", KEY_W],
	["move_down", "뒤로 걷기", KEY_S],
	["move_left", "왼쪽으로 걷기", KEY_A],
	["move_right", "오른쪽으로 걷기", KEY_D],
	["key_jump", "점프 · 날 때 위로", KEY_SPACE],
	["key_fly_down", "날 때 아래로", KEY_C],
	["key_place", "앞에 블록 놓기", KEY_F],
	["key_dig", "앞 블록 파기", KEY_R],
	["key_next_block", "다음 블록 고르기", KEY_E],
	["key_prev_block", "이전 블록 고르기", KEY_Q],
	["key_undo", "되돌리기", KEY_Z],
	["key_block_mode", "블록 짓기 켜고 끄기", KEY_B],
	["key_far_view", "멀리 보기", KEY_M],
	["key_fly", "날기 켜고 끄기", KEY_V],
	["key_level_up", "앞에 놓을 높이 올리기", KEY_T],     # X7
	["key_level_down", "앞에 놓을 높이 내리기", KEY_G],   # X7
	["key_view", "보기 바꾸기", KEY_F5],   # X9: 위에서 → 뒤에서 → 내 눈으로
]
const ARROW_KEYS := {"move_up": KEY_UP, "move_down": KEY_DOWN, "move_left": KEY_LEFT, "move_right": KEY_RIGHT}
## 바꿀 수 없는 키: 키 바꾸기 그만에 쓰는 Esc와 방향키, 화면 버튼을 누르는 Enter·Tab,
## Windows 시작 메뉴를 여는 Windows 로고 키, 여러 번 누르면 고정 키 창이 뜨는 Shift(X2 리뷰).
const RESERVED_KEYS := [KEY_ESCAPE, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_ENTER, KEY_KP_ENTER, KEY_TAB, KEY_META, KEY_SHIFT]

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
	far_build = bool(cfg.get_value("build", "far_build", far_build))
	guide_arrow = bool(cfg.get_value("explore", "guide_arrow", guide_arrow))
	mouse_look = bool(cfg.get_value("display", "mouse_look", mouse_look))
	friend_shards = bool(cfg.get_value("friend", "shards", friend_shards))
	friend_hint = bool(cfg.get_value("friend", "hint", friend_hint))
	friend_shield = bool(cfg.get_value("friend", "shield", friend_shield))
	update_check = bool(cfg.get_value("update", "check", update_check))
	keys = {}
	var added: Array = []   # 이 설정 파일에 줄이 없는 동작(새 버전에서 생긴 키, X7)
	for d in KEY_DEFS:
		if cfg.has_section("keys") and not cfg.has_section_key("keys", String(d[0])):
			added.append(String(d[0]))
			continue
		var raw = cfg.get_value("keys", String(d[0]), int(d[2]))
		var k := int(raw) if (raw is int or raw is float) else int(d[2])   # 손으로 고친 이상한 값은 기본 키
		if k > 0 and not k in RESERVED_KEYS:
			keys[String(d[0])] = k
		elif k == 0 and (raw is int or raw is float):
			keys[String(d[0])] = 0   # 키 없음(X7: 새 키가 예전 키와 겹쳐 비워 둔 것)도 그대로 읽는다
	# 새로 생긴 동작의 기본 키를 예전에 다른 동작에 쓰고 있으면, 새 동작은 키 없음(0)으로 둔다.
	# 그렇지 않으면 겹침으로 보고 바꾼 키가 모두 처음대로 돌아간다(X7).
	for a in added:
		var dk := default_key(String(a))
		var used := false
		for d in KEY_DEFS:
			if String(d[0]) != a and not added.has(String(d[0])) and key_of(String(d[0])) == dk:
				used = true
		if used:
			keys[String(a)] = 0
	if not _keys_unique():
		keys = {}   # 겹치는 키가 적혀 있으면(손으로 고친 파일 등) 모두 처음대로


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
	cfg.set_value("build", "far_build", far_build)
	cfg.set_value("explore", "guide_arrow", guide_arrow)
	cfg.set_value("display", "mouse_look", mouse_look)
	cfg.set_value("friend", "shards", friend_shards)
	cfg.set_value("friend", "hint", friend_hint)
	cfg.set_value("friend", "shield", friend_shield)
	cfg.set_value("update", "check", update_check)
	for d in KEY_DEFS:
		cfg.set_value("keys", String(d[0]), key_of(String(d[0])))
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
func tts_active_for_band(_band: int) -> bool:
	return false   # X1: 읽어 주기 뺌


## 1.1.0부터 메뉴를 여는 단축키는 없다. 메뉴·카메라·말 걸기는 모두 화면 버튼으로 한다.
## 걷기(WASD/방향키)와 X2의 내 땅 키(점프·날기·블록 짓기)만 둔다. 같은 일을 하는 화면 버튼이 늘 함께 보인다.
func _ensure_input_map() -> void:
	apply_keys()


## 동작의 지금 키(바꾸지 않았으면 기본 키)
func key_of(action: String) -> int:
	if keys.has(action):
		return int(keys[action])
	for d in KEY_DEFS:
		if String(d[0]) == action:
			return int(d[2])
	return 0


static func default_key(action: String) -> int:
	for d in KEY_DEFS:
		if String(d[0]) == action:
			return int(d[2])
	return 0


static func key_label(action: String) -> String:
	for d in KEY_DEFS:
		if String(d[0]) == action:
			return String(d[1])
	return action


## 화면에 보일 키 이름("스페이스 바", "Shift", "F")
static func key_text(code: int) -> String:
	match code:
		KEY_SPACE: return "스페이스 바"
		0: return "없음"
	var t := OS.get_keycode_string(code)
	return t if t != "" else "?"


## 키 바꾸기. 다른 동작이 이미 그 키를 쓰면 서로 바꾼다. 돌려줌: {ok, swapped(바뀐 다른 동작 id 또는 ""), reason}
func set_key(action: String, code: int) -> Dictionary:
	if default_key(action) == 0:
		return {"ok": false, "swapped": "", "reason": "unknown"}
	if code <= 0 or code in RESERVED_KEYS:
		return {"ok": false, "swapped": "", "reason": "reserved"}
	var old := key_of(action)
	var swapped := ""
	for d in KEY_DEFS:
		var other := String(d[0])
		if other != action and key_of(other) == code:
			keys[other] = old
			swapped = other
	keys[action] = code
	apply_keys()
	return {"ok": true, "swapped": swapped, "reason": ""}


func reset_keys() -> void:
	keys = {}
	apply_keys()


func _keys_unique() -> bool:
	var seen := {}
	for d in KEY_DEFS:
		var k := key_of(String(d[0]))
		if k == 0:
			continue   # 키 없음은 여럿이어도 된다
		if seen.has(k):
			return false
		seen[k] = true
	return true


## 키를 입력 지도에 넣는다. 모험(옆에서 보는 스테이지) 달리기·점프는 걷기·점프 키를 따른다.
func apply_keys() -> void:
	var map := {}
	for d in KEY_DEFS:
		var a := String(d[0])
		var ks := [key_of(a)]
		if ARROW_KEYS.has(a):
			ks.append(ARROW_KEYS[a])
		map[a] = ks
	# 모험 모드(A1, OD-A01 A): 같은 기능의 화면 버튼이 늘 함께 보인다(docs/adventure/01 §3).
	map["adv_left"] = [key_of("move_left"), KEY_LEFT]
	map["adv_right"] = [key_of("move_right"), KEY_RIGHT]
	map["adv_jump"] = [key_of("key_jump"), key_of("move_up"), KEY_UP]
	for action in map.keys():
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		for key in map[action]:
			if int(key) <= 0:
				continue   # 키 없음
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			if not InputMap.action_has_event(action, ev):
				InputMap.action_add_event(action, ev)
