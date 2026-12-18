class_name AdvPlayer
extends Node3D
## 모험 스테이지의 주인공 (T-A1-04). 움직임은 PlatformerMotor가 정하고, 이 노드는 그 결과를 그리기만 한다.
## 모습은 마을과 같은 아바타(AvatarBuilder)를 쓴다. 키보드(adv_left/right/jump)와 화면 버튼(TouchControls)을
## "또는"으로 합쳐 입력 비트를 만든다. 녹화를 켜면 걸음마다 입력 비트를 모은다(InputReplay 형식).

signal stepped(events: Array)

const SCALE := 0.88          # 아바타 키 약 1.6 → 몸 상자 1.4칸에 맞춤
const FACE_DEG := 68.0       # 옆을 보되 얼굴이 조금 보이게

var motor: PlatformerMotor
var touch: TouchControls
var input_enabled := true
var recording := false
var recorded := PackedInt32Array()
## 테스트·도구가 키보드 대신 넣는 입력(-1이면 쓰지 않음)
var forced_bits := -1
## 걸음 직전에 부르는 일(스테이지가 움직이는 발판을 옮긴다). 비어 있으면 안 부른다.
var pre_step: Callable
var _prev_jump := false
var _avatar: Node3D
var _body: Node3D
var _walk_t := 0.0
var _walk_amp := 0.0
var _squash := 0.0


func setup(grid: StageGrid, start: Vector2, assist: bool) -> void:
	motor = PlatformerMotor.new(grid, start)
	motor.assist = assist
	_apply_position()


func _ready() -> void:
	name = "AdvPlayer"
	rebuild_avatar()


func rebuild_avatar() -> void:
	if _avatar:
		_avatar.queue_free()
	var av := Game.avatar() if Game.has_profile() else {}
	_avatar = AvatarBuilder.build(av)
	_avatar.scale = Vector3.ONE * SCALE
	add_child(_avatar)
	_body = _avatar.get_node_or_null("Body")
	_face()


## 키보드와 화면 버튼을 합친 이번 걸음의 입력 비트
func read_input_bits() -> int:
	if forced_bits >= 0:
		return forced_bits
	var left := Input.is_action_pressed("adv_left") or (touch != null and touch.is_held("adv_left"))
	var right := Input.is_action_pressed("adv_right") or (touch != null and touch.is_held("adv_right"))
	var jump := Input.is_action_pressed("adv_jump") or (touch != null and touch.is_held("adv_jump"))
	var pressed := jump and not _prev_jump
	_prev_jump = jump
	return PlatformerMotor.bits(left, right, pressed, jump)


func set_input_enabled(on: bool) -> void:
	input_enabled = on
	_prev_jump = true   # 다시 켤 때 이미 누르고 있던 점프가 새 점프로 잡히지 않게


func _physics_process(_delta: float) -> void:
	if motor == null or not input_enabled:
		return
	step_once(read_input_bits())


## 한 걸음 진행(테스트는 이것을 직접 부른다)
func step_once(bits: int) -> void:
	if pre_step.is_valid():
		pre_step.call()
	motor.step(bits)
	if recording:
		recorded.append(bits)
	if "land" in motor.events:
		_squash = 1.0
	_apply_position()
	stepped.emit(motor.events.duplicate())


func respawn(p: Vector2) -> void:
	motor.respawn(p)
	_apply_position()


func _apply_position() -> void:
	if motor == null:
		return
	position = Vector3(motor.pos.x, motor.pos.y, 0)
	_face()


func _face() -> void:
	if _avatar and motor:
		_avatar.rotation.y = deg_to_rad(FACE_DEG) * float(motor.facing)


func _process(delta: float) -> void:
	if motor == null or _body == null:
		return
	var moving := motor.on_ground and absf(motor.vel.x) > 0.01 and input_enabled
	if moving:
		_walk_t += delta * 12.0
	_walk_amp = move_toward(_walk_amp, 1.0 if moving else 0.0, delta * 6.0)
	AvatarBuilder.pose_walk(_body, _walk_t, _walk_amp)
	# 공중에서는 팔다리를 조금 벌리고, 착지하면 살짝 눌렸다 돌아온다("움직임 줄이기"면 생략)
	if not motor.on_ground:
		AvatarBuilder.pose_walk(_body, PI * 0.5, 0.6)
	if Settings.reduce_motion:
		_squash = 0.0
	_squash = move_toward(_squash, 0.0, delta * 6.0)
	_avatar.scale = Vector3(SCALE * (1.0 + 0.12 * _squash), SCALE * (1.0 - 0.15 * _squash), SCALE * (1.0 + 0.12 * _squash))
