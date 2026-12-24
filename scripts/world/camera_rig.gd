class_name CameraRig
extends Node3D
## 아이소메트릭(직교) 카메라. 대상(플레이어)을 부드럽게 따라간다.
## 회전(90도씩)과 확대는 HUD의 화면 버튼이 rotate_by/zoom_by를 부른다. 마우스 휠 확대도 된다.
## W3(OD-W01): allow_modes가 켜진 지역(내 땅)에서는 설정의 보기 방식을 따른다.
##   iso = 비스듬한 위(기본), third = 캐릭터 뒤(원근), first = 캐릭터 눈(원근, 캐릭터 숨김).
##   원근 보기에서는 마우스 오른쪽 단추를 누른 채 끌면 둘러본다(화면 회전 버튼도 그대로). 확대 버튼은 거리를 바꾼다.
##   far_view(멀리 보기)는 잠시 위에서 아주 넓게 본다(눌러 바로 가기, OD-W03).
## X9(Joon 2026-12-20 "마인크래프트의 사용자가 조작하는 것을 벤치마킹", "1번으로 진행"): 마우스로 바로 둘러보기.
##   뒤에서·내 눈으로 보기에서 화면을 누르면 마우스가 잡히고(첫 누름은 잡기만), 마우스를 움직이면 버튼 없이 시점이 돈다.
##   화면 가운데 조준점이 가리키는 곳에 놓기·빼기(지역이 aim()으로 가리킨 자리를 쓴다). Esc·창 열기·창 밖으로 나가기면 풀린다.
##   설정 "마우스로 바로 둘러보기"(Settings.mouse_look, 기본 켬)를 끄면 예전처럼 오른쪽 단추를 누른 채 끈다.
##   보기 바꾸기 키(처음 F5)로 위에서 → 뒤에서 → 내 눈으로를 돌아가며 바꾼다(설정에 저장).

const PITCH_DEG := -35.0
const DIST := 40.0
## V1(ADR-019, OD-V02 A): 캐릭터가 FHD에서 또렷하게 보이도록 더 가깝게. 2.1.0은 기본 20·최소 12·최대 34였다.
const ZOOM_DEFAULT := 14.0
const ZOOM_MIN := 8.0
const ZOOM_MAX := 30.0

var target: Node3D
var camera: Camera3D
var yaw_deg := 45.0
var _yaw_current := 45.0
var zoom := ZOOM_DEFAULT
var _zoom_current := ZOOM_DEFAULT
## 3.12.2: 큰 것(공룡 등)이 화면에 다 들어오게 지역이 잠깐 정하는 보기(내려다보기 전용). 비우면 아이가 고른 확대 그대로.
## focus_offset: 바라보는 곳을 주인공에서 옮기는 거리(월드), auto_zoom_min: 이보다 가깝게 당기지 않는 확대.
var focus_offset := Vector3.ZERO
var auto_zoom_min := 0.0
var _focus_current := Vector3.ZERO
## 화면 위아래·옆에서 글과 단추가 차지하지 않는 몫(위 HUD·아래 단추 줄·옆 작은 지도를 비켜 담는다)
const FRAME_USABLE_V := 0.62
const FRAME_USABLE_H := 0.72
var input_enabled := true
## W3: 보기 방식을 바꿀 수 있는 지역인가(내 땅)
var allow_modes := false
var mode := "iso"
var far_view := false
const FAR_ZOOM := 64.0
const THIRD_DIST_MIN := 3.5
const THIRD_DIST_MAX := 14.0
const FIRST_EYE := 1.55
var third_dist := 7.0
var look_pitch := -22.0       # 원근 보기 위아래(도)
var _dragging := false
## X9: 마우스를 잡아 둘러보는 중인가(실제 마우스 모양과 별개로 이 값으로 판단한다. 시험에서도 같은 값)
var captured := false
const LOOK_YAW := 0.22        # 마우스 1픽셀에 도는 각도(도)
const LOOK_PITCH := 0.18
const SHOULDER := 0.9         # 뒤에서 보기 카메라를 오른쪽으로 옮기는 거리
var _hud: CanvasLayer
var _cross: Control
var _hint: Label
var _hint_left := 0.0         # 잡은 뒤 안내 글을 보여 줄 남은 시간(초)


func _ready() -> void:
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = zoom
	camera.near = 0.5
	camera.far = 200.0
	add_child(camera)
	camera.current = true
	_apply(1.0)
	_build_hud()
	EventBus.ui_modal_changed.connect(func(open: bool): if open: release())
	EventBus.settings_changed.connect(_refresh_hud)


func _exit_tree() -> void:
	if captured:
		captured = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		release()


# ---------------------------------------------------------------- X9 마우스로 둘러보기

## 마우스로 바로 둘러보기를 쓸 수 있는 때: 보기 방식을 바꿀 수 있는 지역의 뒤에서·내 눈으로 보기, 설정이 켜져 있을 때
func mouse_look_on() -> bool:
	return allow_modes and Settings.mouse_look and current_mode() != "iso" and input_enabled and is_visible_in_tree()


## 마우스를 잡는다(첫 누름). 잡았으면 true.
func capture() -> bool:
	if not mouse_look_on():
		return false
	captured = true
	_dragging = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_refresh_hud()
	return true


func release() -> void:
	if not captured:
		return
	captured = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_hud()


## 지역이 쓸 "가리킨 화면 자리": 마우스를 잡았으면 화면 가운데(조준점), 아니면 마우스 자리.
func aim(screen_pos: Vector2) -> Vector2:
	if captured:
		return get_viewport().get_visible_rect().size * 0.5
	return screen_pos


## 뒤에서 보기로 마우스를 잡았을 때 광선을 캐릭터 눈 쪽에서 시작한다(마인크래프트처럼 눈에서 쏘기).
## 카메라와 캐릭터 사이 벽이나 등 뒤 블록을 건드리지 않게. from·dir·eye는 같은 좌표계.
func ray_start(from: Vector3, dir: Vector3, eye: Vector3) -> Vector3:
	if not captured or current_mode() != "third":
		return from
	var t0 := (eye - from).dot(dir.normalized())
	return from + dir.normalized() * maxf(t0, 0.0)


## 보기 바꾸기(위에서 → 뒤에서 → 내 눈으로). 설정에 저장한다.
func cycle_mode() -> void:
	if not allow_modes:
		return
	var modes: Array = Settings.CAMERA_MODES
	var i := modes.find(Settings.camera_mode)
	Settings.camera_mode = String(modes[(i + 1) % modes.size()])
	set_mode(Settings.camera_mode)
	Settings.save_settings()   # settings_changed도 보낸다(지역이 보기를 다시 맞춘다. 보스 마당은 내 눈으로 → 뒤에서)
	var shown := mode if allow_modes else "iso"
	var text := "보기: %s" % String(Settings.CAMERA_MODE_NAMES[maxi(0, modes.find(shown))])
	if far_view:
		text += " (멀리 보기를 그만두면 바뀌어요)"
	EventBus.toast.emit(text, "info")


func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 3
	add_child(_hud)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(root)
	_cross = Control.new()
	_cross.name = "Crosshair"
	_cross.anchor_left = 0.5
	_cross.anchor_right = 0.5
	_cross.anchor_top = 0.5
	_cross.anchor_bottom = 0.5
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_cross)
	for r in [Rect2(-11, -2, 22, 4), Rect2(-2, -11, 4, 22)]:
		var back := ColorRect.new()
		back.color = Color(0, 0, 0, 0.55)
		back.position = (r as Rect2).position - Vector2(1, 1)
		back.size = (r as Rect2).size + Vector2(2, 2)
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cross.add_child(back)
	for r in [Rect2(-10, -1, 20, 2), Rect2(-1, -10, 2, 20)]:
		var line := ColorRect.new()
		line.color = Color(1, 1, 1, 0.95)
		line.position = (r as Rect2).position
		line.size = (r as Rect2).size
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cross.add_child(line)
	_hint = Label.new()
	_hint.name = "LookHint"
	_hint.anchor_left = 0.5
	_hint.anchor_right = 0.5
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_top = -112    # 아래 메뉴 줄 바로 위(캐릭터·위쪽 목표 칸을 가리지 않게)
	_hint.offset_bottom = -88
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_theme_font_override("font", UiTheme.font("bold"))
	_hint.add_theme_font_size_override("font_size", maxi(14, UiTheme.body_size() - 4))
	_hint.add_theme_color_override("font_color", Color.WHITE)
	_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_hint.add_theme_constant_override("outline_size", 6)
	root.add_child(_hint)
	_refresh_hud()


func _refresh_hud() -> void:
	if _cross == null:
		return
	var on := mouse_look_on()
	if not on and captured:
		release()
		return
	_cross.visible = captured
	if captured:
		_hint_left = 5.0
	_hint.visible = on
	_hint.text = "마우스로 둘러보는 중 · Esc를 누르면 마우스가 풀려요" if captured else "화면을 누르면 마우스로 둘러봐요"


func _input(event: InputEvent) -> void:
	# X9: Esc는 다른 곳보다 먼저 받아 마우스만 푼다
	if captured and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		release()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if allow_modes and event.is_action_pressed("key_view"):
		cycle_mode()
		get_viewport().set_input_as_handled()
		return
	# X9: 마우스로 바로 둘러보기
	if mouse_look_on():
		# 터치를 흉내 낸 누르기는 잡지 않는다(Esc를 누를 수 없는 터치 화면에서 갇히지 않게)
		if not captured and event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT] \
				and event.device != InputEvent.DEVICE_ID_EMULATION:
			capture()   # 첫 누름은 잡기만 한다(블록을 놓지 않음)
			get_viewport().set_input_as_handled()
			return
		if captured and event is InputEventMouseMotion:
			# 화면 늘리기 배율과 상관없이 같은 손 움직임에 같은 만큼 돌게 화면 픽셀 기준
			var rel: Vector2 = event.screen_relative if event.screen_relative != Vector2.ZERO else event.relative
			yaw_deg = wrapf(yaw_deg - rel.x * LOOK_YAW, -180.0, 180.0)
			_yaw_current = yaw_deg
			tilt_by(-rel.y * LOOK_PITCH)
			return
	elif captured:
		release()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(-1.5)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(1.5)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_dragging = event.pressed and current_mode() != "iso" and not captured
	elif event is InputEventMouseMotion and _dragging:
		yaw_deg = wrapf(yaw_deg - event.relative.x * 0.3, -180.0, 180.0)
		_yaw_current = yaw_deg
		tilt_by(-event.relative.y * 0.25)


## 지금 쓰는 보기 방식(멀리 보기 중에는 늘 위에서)
func current_mode() -> String:
	if far_view or not allow_modes:
		return "iso"
	return mode


func set_mode(m: String) -> void:
	var nm := m if m in ["iso", "third", "first"] else "iso"
	if nm != mode:
		look_pitch = -10.0 if nm == "first" else -22.0
	mode = nm
	_apply(1.0)
	_refresh_hud()


## 원근 보기에서 위아래로 기울이기(도)
func tilt_by(deg: float) -> void:
	look_pitch = clampf(look_pitch + deg, -70.0, 45.0)


func set_far_view(on: bool) -> void:
	far_view = on
	_apply(1.0)
	_refresh_hud()


func rotate_by(deg: float) -> void:
	yaw_deg = wrapf(yaw_deg + deg, -180.0, 180.0)


func zoom_by(d: float) -> void:
	if current_mode() == "third":
		third_dist = clampf(third_dist + d * 0.5, THIRD_DIST_MIN, THIRD_DIST_MAX)
		return
	zoom = clampf(zoom + d, ZOOM_MIN, ZOOM_MAX)


## 화면 기준 이동 방향을 월드 방향으로 바꾸는 데 쓰는 현재 회전각(라디안)
func yaw_radians() -> float:
	return deg_to_rad(_yaw_current)


func _process(delta: float) -> void:
	if captured and _hint and _hint.visible:
		_hint_left -= delta
		if _hint_left <= 0.0:
			_hint.visible = false   # 잡은 뒤 안내는 5초만
	var k := 1.0 if Settings.reduce_motion else clampf(delta * 6.0, 0.0, 1.0)
	_apply(k)


func _apply(k: float) -> void:
	var diff := wrapf(yaw_deg - _yaw_current, -180.0, 180.0)
	_yaw_current = wrapf(_yaw_current + diff * k, -180.0, 180.0)
	var want_zoom := maxf(zoom, auto_zoom_min) if current_mode() == "iso" else zoom
	_zoom_current = lerpf(_zoom_current, want_zoom, k * 0.6 if want_zoom > _zoom_current else k)
	var want_focus := focus_offset if current_mode() == "iso" else Vector3.ZERO
	_focus_current = _focus_current.lerp(want_focus, k * 0.6)
	if target and is_instance_valid(target):
		var goal := target.global_position + _focus_current
		global_position = global_position.lerp(goal, k) if k < 1.0 else goal
	rotation_degrees = Vector3(0, _yaw_current, 0)
	if camera == null:
		return
	var m := current_mode()
	if m == "iso":
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.near = 0.5
		camera.far = 200.0 if not far_view else 400.0
		var pitch := deg_to_rad(PITCH_DEG)
		var dist := DIST if not far_view else 160.0
		camera.position = Vector3(0, -sin(pitch) * dist, cos(pitch) * dist)
		camera.rotation = Vector3(pitch, 0, 0)
		camera.size = _zoom_current if not far_view else FAR_ZOOM
		return
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 65.0
	camera.near = 0.1
	camera.far = 300.0
	var lp := deg_to_rad(look_pitch)
	if m == "first":
		camera.position = Vector3(0, FIRST_EYE, 0)
		camera.rotation = Vector3(lp, 0, 0)
	else:
		var head := Vector3(0, 1.4, 0)
		# X9: 어깨 너머(오른쪽으로 조금)에서 본다. 가운데 조준점이 캐릭터 머리에 가리지 않고 앞 땅을 가리킨다.
		camera.position = head + Vector3(SHOULDER, -sin(lp) * third_dist, cos(lp) * third_dist)
		camera.rotation = Vector3(lp, 0, 0)


## 3.12.2: 내려다보기에서 points(월드 좌표)가 위 HUD·아래 단추 줄에 가리지 않고 다 보이게 바라보는 곳과 확대를 정한다.
## 해마다 부르면 부드럽게 따라간다. 아이가 더 멀리 본 확대는 그대로 둔다(auto_zoom_min은 최소값).
func frame_points(points: Array) -> void:
	if points.is_empty() or target == null or not is_instance_valid(target):
		clear_frame()
		return
	var res := frame_for(points, target.global_position, _yaw_current)
	focus_offset = res["offset"]
	auto_zoom_min = res["zoom"]


func clear_frame() -> void:
	focus_offset = Vector3.ZERO
	auto_zoom_min = 0.0


## 순수 계산: 주인공 자리 origin, 회전 yaw(도)에서 points를 다 담는 {"offset": 바라보는 곳 이동, "zoom": 확대}.
## 내려다보기 카메라는 직교 투영이고 35° 내려다본다. 화면 위쪽 = (0, cos35, -sin35), 오른쪽 = +x(회전 전).
static func frame_for(points: Array, origin: Vector3, yaw: float) -> Dictionary:
	var pitch := deg_to_rad(-PITCH_DEG)
	var up := Vector3(0, cos(pitch), -sin(pitch))
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	var inv := b.inverse()
	var vmin := INF
	var vmax := -INF
	var hmin := INF
	var hmax := -INF
	for q in points:
		var l: Vector3 = inv * ((q as Vector3) - origin)
		var v := l.dot(up)
		vmin = minf(vmin, v)
		vmax = maxf(vmax, v)
		hmin = minf(hmin, l.x)
		hmax = maxf(hmax, l.x)
	var vc := (vmin + vmax) * 0.5
	var hc := (hmin + hmax) * 0.5
	var need := maxf((vmax - vmin) / FRAME_USABLE_V, (hmax - hmin) / FRAME_USABLE_H * 9.0 / 16.0)
	var off_local := Vector3(hc, 0, 0) + up * vc
	# 바라보는 곳은 땅 높이에서 옮긴다(같은 화면 자리, 위아래 대신 앞뒤로)
	off_local = Vector3(off_local.x, 0, off_local.z - off_local.y * cos(pitch) / maxf(sin(pitch), 0.01))
	return {"offset": b * off_local, "zoom": clampf(need, 0.0, ZOOM_MAX)}
