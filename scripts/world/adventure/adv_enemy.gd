class_name AdvEnemy
extends Node3D
## 흐림이(보통)·큰 흐림이(문지기) (T-A2-04, docs/adventure/01 §7, 07 지침).
## 모습은 MIND QUEST 고유: 회색 솜구름 세 덩이에 졸린 눈. 맞히면 노란 반짝이로 바뀌어 위로 살짝 떠오르고,
## 지나가기를 하면 반투명해져 눈을 감는다. 움직임은 위아래로 천천히 숨쉬기("움직임 줄이기"면 멈춤).
## 이 노드는 그리기만 한다. 만남 규칙은 EncounterRules, 닿았는지는 StageRegion이 본다.
## A5 세계별 무늬(look): number(셈셈 들판: 배에 숫자 하나), dots(반짝 회로 동굴: 이마에 깜빡이는 점 셋),
## leaf(새싹 탐구 숲: 머리에 나뭇잎 한 장). 무늬가 없으면 A2 모습 그대로.

## Q6: 돌·바위와 헷갈리지 않게 보랏빛 회색 + 진한 외곽선(뒤집은 껍데기)
const GREY := Color("#a9a2cf")
const GREY_DARK := Color("#8d86ad")
const OUTLINE := Color("#3d3766")
const OUTLINE_FRIEND := Color("#a0711c")
const OUTLINE_W := 0.045
const FRIEND := Color("#ffe27a")
const FRIEND_GLOW := Color("#fff3b8")
const EYE := Color("#2b2b3a")
## 몸 크기(칸). 닿음 판정에도 쓴다. 문지기는 2배.
const HALF_W := 0.42
const BODY_H := 0.9

var enemy_id := ""
var role := EncounterRules.NORMAL
var feet := Vector2.ZERO
var status := EncounterRules.ACTIVE
var look := ""
var _dots: Array = []
var _body: Node3D
var _mat: StandardMaterial3D
var _outline_mat: StandardMaterial3D
var _eyes: Array = []
var _sparkles: Node3D
var _t := 0.0
var _float := 0.0


func setup(id: String, role_: String, feet_: Vector2, look_: String = "") -> AdvEnemy:
	enemy_id = id
	role = role_
	feet = feet_
	look = look_
	name = "Enemy_" + id
	return self


func size_scale() -> float:
	return 2.0 if role == EncounterRules.GATE else 1.0


func half_w() -> float:
	return HALF_W * size_scale()


func body_h() -> float:
	return BODY_H * size_scale()


func _ready() -> void:
	position = Vector3(feet.x, feet.y, 0.0)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = GREY
	_mat.roughness = BlockKit.PLASTIC_ROUGH + 0.12   # V4(OD-V09 A): 모양은 그대로, 재질만 마을과 같은 플라스틱(안개라 조금 더 무르게)
	_mat.metallic_specular = BlockKit.PLASTIC_SPEC
	_body = Node3D.new()
	_body.name = "Body"
	_body.scale = Vector3.ONE * size_scale()
	add_child(_body)
	_outline_mat = StandardMaterial3D.new()
	_outline_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_outline_mat.cull_mode = BaseMaterial3D.CULL_FRONT
	_outline_mat.albedo_color = OUTLINE
	for p in [[Vector3(0, 0.45, 0), 0.42], [Vector3(-0.3, 0.32, 0.05), 0.28], [Vector3(0.3, 0.34, 0.05), 0.3]]:
		var s := MeshKit.sphere(float(p[1]), GREY, p[0], 0.0, 12)
		s.material_override = _mat
		_body.add_child(s)
		var o := MeshKit.sphere(float(p[1]) + OUTLINE_W, OUTLINE, p[0], 0.0, 12)
		o.name = "Outline%d" % _body.get_child_count()
		o.material_override = _outline_mat
		o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_body.add_child(o)
	for x in [-0.13, 0.13]:
		var e := MeshKit.sphere(0.09, EYE, Vector3(x, 0.52, 0.38), 0.0, 8)
		e.scale = Vector3(1.0, 0.7, 1.0)   # 졸린 눈(Q7 재검토: 섬에서 바위처럼 보인다는 지적에 조금 크게)
		_body.add_child(e)
		_eyes.append(e)
	_add_pattern()
	_sparkles = Node3D.new()
	_sparkles.name = "Sparkles"
	_sparkles.visible = false
	for i in 4:
		var a := TAU * float(i) / 4.0
		_sparkles.add_child(MeshKit.sphere(0.07, FRIEND_GLOW, Vector3(cos(a) * 0.6, 0.5 + sin(a) * 0.45, 0.2), 2.0, 6))
	_body.add_child(_sparkles)
	apply_status(status, false)


const DOT := Color("#5fd4ff")
const LEAF := Color("#5fae4f")
const NUMBER_INK := Color("#5a5280")


## 세계별 무늬(A5). id로 숫자를 정하므로 같은 지도면 늘 같은 숫자다.
func _add_pattern() -> void:
	match look:
		"number":
			var digit := str(1 + (enemy_id.hash() & 0x7fffffff) % 9)
			var l := MeshKit.text3d(digit, 64, Color("#ffffff"), NUMBER_INK)
			l.name = "Digit"
			l.pixel_size = 0.006
			l.position = Vector3(0, 0.3, 0.46)
			_body.add_child(l)
		"dots":
			for i in 3:
				var d := MeshKit.sphere(0.05, DOT, Vector3(-0.12 + 0.12 * i, 0.72, 0.3), 1.2, 6)
				d.name = "Dot%d" % i
				_body.add_child(d)
				_dots.append(d)
		"leaf":
			var stem := MeshKit.cylinder(0.025, 0.16, Color("#6b4a2f"), Vector3(0.02, 0.9, 0.05), -1.0, 5)
			_body.add_child(stem)
			var leaf := MeshKit.sphere(0.16, LEAF, Vector3(0.12, 0.98, 0.05), 0.0, 8)
			leaf.name = "Leaf"
			leaf.scale = Vector3(1.0, 0.4, 0.6)
			leaf.rotation_degrees = Vector3(0, 0, 25)
			_body.add_child(leaf)


## 상태에 맞게 모습을 바꾼다. animate가 참이면 반짝이로 바뀔 때 떠오르고 빛난다.
func apply_status(s: String, animate: bool = true) -> void:
	status = s
	if _mat == null:
		return
	match s:
		EncounterRules.FRIEND:
			_outline_mat.albedo_color = OUTLINE_FRIEND
			_outline_mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
			_mat.albedo_color = FRIEND
			_mat.emission_enabled = true
			_mat.emission = FRIEND
			_mat.emission_energy_multiplier = 0.35
			_mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
			_sparkles.visible = true
			for e in _eyes:
				(e as Node3D).scale = Vector3(1.0, 1.0, 1.0)   # 눈을 뜬다
			if animate and not Settings.reduce_motion:
				var tw := create_tween()
				tw.tween_property(self, "_float", 0.6, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			else:
				_float = 0.6
		EncounterRules.PASSED:
			_outline_mat.albedo_color = Color(OUTLINE.r, OUTLINE.g, OUTLINE.b, 0.25)
			_outline_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_mat.albedo_color = Color(GREY_DARK.r, GREY_DARK.g, GREY_DARK.b, 0.35)
			_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_mat.emission_enabled = false
			_sparkles.visible = false
			for e in _eyes:
				(e as Node3D).scale = Vector3(1.0, 0.12, 1.0)   # 눈을 감고 존다
		_:
			_outline_mat.albedo_color = OUTLINE
			_outline_mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
			_mat.albedo_color = GREY
			_mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
			_mat.emission_enabled = false
			_sparkles.visible = false
			_float = 0.0
			for e in _eyes:
				(e as Node3D).scale = Vector3(1.0, 0.55, 1.0)


## 주인공 몸(발 가운데 x, 발 y, 반폭, 키)과 맞닿았는지. margin만큼 넉넉히 본다(문지기는 벽처럼 막으므로 넉넉히).
func touches(px: float, py: float, phw: float, ph: float, margin: float = 0.0) -> bool:
	var ox := minf(px + phw, feet.x + half_w()) - maxf(px - phw, feet.x - half_w())
	var oy := minf(py + ph, feet.y + body_h()) - maxf(py, feet.y)
	return ox > -margin and oy > 0.0


func _process(delta: float) -> void:
	if _body == null:
		return
	if Settings.reduce_motion:
		_body.position.y = _float * size_scale()
		return
	_t += delta
	var bob := sin(_t * (3.2 if status == EncounterRules.FRIEND else 1.6)) * 0.05
	_body.position.y = (_float + bob) * size_scale()
	if status == EncounterRules.FRIEND:
		_sparkles.rotation.z = _t * 1.5
	# 깜빡이는 점: 하나씩 차례로 꺼졌다 켜진다(친구가 되면 셋 다 켜짐)
	for i in _dots.size():
		(_dots[i] as Node3D).visible = status == EncounterRules.FRIEND or int(_t * 3.0) % 3 != i
