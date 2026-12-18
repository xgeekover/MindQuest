class_name TownNpc
extends Node3D
## 마을 주민·선생님. 정해진 반경 안을 천천히 걸어 다니고, 플레이어가 가까이 오면 바라본다.

var npc: Dictionary = {}
var home := Vector3.ZERO
var wander_radius := 0.0
var _target := Vector3.ZERO
var _wait := 0.0
var _model: Node3D
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _player: Node3D
var _mark: Label3D
var _moving := false
var _walk_t := 0.0
var _walk_amp := 0.0
var _main_target := false
var _request_mark := ""


func setup(data: Dictionary) -> void:
	npc = data
	name = "Npc_%s" % data["id"]
	var p: Array = data.get("pos", [0, 0])
	home = Vector3(float(p[0]), 0, float(p[1]))
	position = home
	wander_radius = float(data.get("wander", 0))
	_target = home
	_rng.seed = hash(String(data["id"]))
	add_to_group("interactable")


func _ready() -> void:
	var color := Color(String(npc.get("color", "#888888")))
	if String(npc.get("kind", "person")) == "robot":
		_model = AvatarBuilder.robot_npc(color)
	else:
		var seed_i := absi(hash(String(npc["id"])))
		_model = AvatarBuilder.build({
			"skin": AvatarBuilder.SKINS[seed_i % AvatarBuilder.SKINS.size()],
			"hair": AvatarBuilder.HAIRS[(seed_i / 7) % AvatarBuilder.HAIRS.size()],
			"outfit": "#" + color.to_html(false), "hat": "none"})
	add_child(_model)
	var tag := MeshKit.text3d(String(npc.get("name", "")), 40, Color.WHITE, Color("#2b2b3a"))
	tag.position = Vector3(0, 2.05, 0)
	add_child(tag)
	_mark = MeshKit.text3d("!", 64, Color("#ffd54f"), Color("#2b2b3a"))
	_mark.position = Vector3(0, 2.55, 0)
	_mark.visible = false
	add_child(_mark)
	_update_mark()
	_wait = _rng.randf_range(0.5, 3.0)


## 메인 미션의 대상이면 머리 위에 느낌표를 띄운다.
func set_highlight(on: bool) -> void:
	_main_target = on
	_update_mark()


## 주민 부탁 표시(E2): "!" 오늘 부탁이 있음, "★" 해결해서 보상 대기, "" 없음. 메인 미션 표시가 먼저다.
func set_request_mark(mark: String) -> void:
	_request_mark = mark
	_update_mark()


func _update_mark() -> void:
	if _mark == null:
		return
	if _main_target:
		_mark.text = "!"
		_mark.modulate = Color("#ffd54f")
	elif _request_mark != "":
		_mark.text = _request_mark
		_mark.modulate = Color("#ffd54f") if _request_mark == "★" else Color("#80deea")
	_mark.visible = _main_target or _request_mark != ""


## 마을 발전도가 모자라 아직 이사 오지 않은 주민은 숨긴다(숨긴 대상은 상호작용에서도 빠진다).
func set_present(on: bool) -> void:
	visible = on
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


func _process(delta: float) -> void:
	_t += delta
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node3D
	var near_player := _player != null and _player.global_position.distance_to(global_position) < 3.5
	_moving = false
	if near_player:
		_face(_player.global_position, delta)
	elif wander_radius > 0.0:
		_wander(delta)
	# 걸을 때만 팔다리를 흔든다(예전엔 서 있어도 계속 통통 튀었다, 품질 점검 2026-12-16)
	if _moving:
		_walk_t += delta * 8.0
	_walk_amp = move_toward(_walk_amp, 1.0 if _moving else 0.0, delta * 5.0)
	if _model:
		var body := _model.get_node_or_null("Body") as Node3D
		if Settings.reduce_motion:
			AvatarBuilder.pose_walk(body, 0.0, 0.0)
		elif body:
			AvatarBuilder.pose_walk(body, _walk_t, _walk_amp)
		else:
			_model.position.y = absf(sin(_walk_t)) * 0.05 * _walk_amp   # 로봇: 굴러가듯 살짝 들썩임
	if _mark and _mark.visible and not Settings.reduce_motion:
		_mark.position.y = 2.55 + sin(_t * 3.0) * 0.1


func _wander(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		return
	var to := _target - position
	to.y = 0
	if to.length() < 0.2:
		var a := _rng.randf() * TAU
		var r := _rng.randf() * wander_radius
		_target = home + Vector3(cos(a) * r, 0, sin(a) * r)
		_wait = _rng.randf_range(1.5, 4.0)
		return
	var step := to.normalized() * 1.2 * delta
	_moving = true
	position += step if step.length() < to.length() else to
	_face(position + to, delta)


func _face(point: Vector3, delta: float) -> void:
	var d := point - global_position
	d.y = 0
	if d.length() < 0.01:
		return
	var yaw := atan2(d.x, d.z)
	rotation.y = lerp_angle(rotation.y, yaw, clampf(delta * 6.0, 0.0, 1.0))


# ------------------------------------------------------------ interactable

func interact_point() -> Vector3:
	return global_position


func interact_radius() -> float:
	return 2.2


func interact_info() -> Dictionary:
	return {"kind": "npc", "id": npc["id"], "label": "%s 이야기하기" % Josa.wa(String(npc["name"]))}


func interact() -> void:
	EventBus.talk_to_npc.emit(String(npc["id"]))
