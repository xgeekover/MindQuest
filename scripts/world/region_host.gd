class_name RegionHost
extends Node
## 지역 전환 (ADR-011, T-E1-11).
## - 활성 지역은 한 번에 하나. 마을(허브)만 상주하고, 나머지 지역은 들어갈 때 짓고 나올 때 없앤다.
## - 전환 순서: 입력 차단 → 페이드 아웃 → 이전 지역 정리 → 새 지역 생성 → 플레이어 배치 → 페이드 인.
## - "움직임 줄이기"가 켜져 있으면 페이드 없이 바로 바꾼다.
## - 시험용(hidden) 지역은 디버그 빌드에서만 등록할 수 있다.

## 지금 지역을 떠나기 직전(이전 지역의 플레이어가 아직 제자리에 있을 때). 이어 하기가 자리를 적는다(3.13.0).
signal leaving

const FADE_TIME := 0.25

## id -> {"factory": Callable, "hidden": bool}
var _defs := {}
## 상주 지역 id -> RegionBase (마을)
var _resident := {}
var current: RegionBase
var busy := false
## 마지막 전환에 걸린 시간(ms, 페이드 제외). 성능 예산 확인용.
var last_build_ms := 0.0
var _layer: CanvasLayer
var _fade: ColorRect


func _ready() -> void:
	name = "RegionHost"
	_layer = CanvasLayer.new()
	_layer.layer = 20
	add_child(_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.05, 0.06, 0.1, 0.0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_fade)


## 시험용 지역을 등록해도 되는지. 배포 빌드(export release)에서는 false.
static func allow_hidden() -> bool:
	return OS.is_debug_build()


## 상주 지역(마을)을 붙이고 활성으로 만든다.
func add_resident(region: RegionBase) -> void:
	_resident[region.region_id] = region
	_defs[region.region_id] = {"factory": Callable(), "hidden": false}
	if region.get_parent() == null:
		add_child(region)
	if current == null:
		current = region


func register(region_id: String, factory: Callable, hidden: bool = false) -> bool:
	if hidden and not allow_hidden():
		return false
	_defs[region_id] = {"factory": factory, "hidden": hidden}
	return true


func has_region(region_id: String) -> bool:
	return _defs.has(region_id)


func region_ids(include_hidden: bool = false) -> Array:
	var out: Array = []
	for k in _defs.keys():
		if include_hidden or not _defs[k]["hidden"]:
			out.append(k)
	return out


func current_id() -> String:
	return current.region_id if current else ""


## 지역을 바꾼다. 같은 지역이거나 전환 중이거나 모르는 지역이면 false(아무것도 안 함).
## 받아들이면 true를 돌려주고 전환을 시작한다. 끝나면 EventBus.region_changed가 온다.
## instant가 true이거나 "움직임 줄이기"면 페이드 없이 이 호출 안에서 끝난다.
func switch_to(region_id: String, gate: String = "", instant: bool = false) -> bool:
	if busy or not _defs.has(region_id) or region_id == current_id():
		return false
	busy = true
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP   # 전환 중 클릭 막기
	var animate := not instant and not Settings.reduce_motion and is_inside_tree()
	_run(region_id, gate, animate)
	return true


func _run(region_id: String, gate: String, animate: bool) -> void:
	if current:
		leaving.emit()
		current.on_exit()
	if animate:
		await _fade_to(1.0)
	var t0 := Time.get_ticks_usec()
	if current and not _resident.has(current.region_id):
		remove_child(current)
		current.queue_free()
	var next: RegionBase = _resident.get(region_id)
	if next == null:
		next = _defs[region_id]["factory"].call()
		add_child(next)
	current = next
	current.on_enter(gate)
	current.set_input_enabled(true)
	last_build_ms = (Time.get_ticks_usec() - t0) / 1000.0
	if animate:
		await _fade_to(0.0)
	else:
		_fade.color.a = 0.0
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	busy = false
	if not _defs[region_id]["hidden"] and Game.has_profile():
		Game.state.world.set_region(region_id)
	EventBus.region_changed.emit(region_id)


func _fade_to(alpha: float) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", alpha, FADE_TIME)
	await tw.finished


func fade_alpha() -> float:
	return _fade.color.a
