class_name AdvBoss
extends Node3D
## 보스 뭉게셈 시험판 (T-A3-03, docs/adventure/01 §3·§7.4, 07 지침). MIND QUEST 고유 모습:
## 숫자를 뒤죽박죽 섞어 버린 커다란 보랏빛 회색 뭉게구름. 몸 둘레에 숫자·기호가 엉켜 떠다니고, 눈은 심술 난 듯 반쯤 감겼다.
## 안개 게이지가 걷힐수록 몸 색이 밝아지고, 이기면 노랗게 웃으며 숫자들이 1·2·3·4·5 차례로 줄을 선다.
## 피하기 구간에는 하늘에 떠서 숨쉬고(위아래), 지치면 바닥 가까이 내려앉아 눈을 감는다.
## 그리기만 한다. 규칙은 BossRules, 안개 공 계산은 BossArena, 진행은 BossRegion.
## A5: 모습(look)이 셋이다. 보스마다 몸 색·둘레 글자·친구가 된 뒤 줄 서는 글자가 다르다(07 지침, MIND QUEST 고유).
##  - mungesem(뭉게셈): 위와 같다.
##  - eolkimi(얽힘이): 반짝 회로 동굴의 푸른 회색 구름. 몸에서 엉킨 줄(전선) 네 가닥이 삐져나오고 둘레에 0·1·?·# 기호가 떠다닌다.
##    친구가 되면 줄이 몸 쪽으로 감기고 글자가 가·나·다 차례로 정리된다(파일을 이름 차례로 정리하는 느낌).
##  - owl(졸음 안개 부엉이): 새싹 탐구 숲의 갈색 안개 부엉이. 귀깃 두 개, 큰 둥근 눈, 날개 두 덩이.
##    둘레에 봄·여름·가을·겨울 글자가 뒤섞여 돌고, 친구가 되면 봄 여름 가을 겨울 차례로 선다.

const FRIEND := Color("#ffe27a")
const EYE := Color("#2b2b3a")
const LOOKS := {
	"mungesem": {"fog": Color("#9b95b8"), "clear": Color("#e6e2f5"), "ink": Color("#5a5280"),
		"jumble": ["7", "+", "3", "÷", "5", "×", "2"], "friend": ["1", "2", "3", "4", "5", "6", "7"], "size": 96},
	"eolkimi": {"fog": Color("#7f9bb0"), "clear": Color("#dcebf5"), "ink": Color("#2f5670"),
		"jumble": ["0", "?", "1", "#", "@", "1", "0"], "friend": ["가", "나", "다", "라", "마", "바", "사"], "size": 96},
	"owl": {"fog": Color("#a99c8a"), "clear": Color("#efe6d8"), "ink": Color("#6b4a2f"),
		"jumble": ["겨울", "봄", "가을", "여름"], "friend": ["봄", "여름", "가을", "겨울"], "size": 72},
}
const CORD := Color("#3d5a6e")

var look := "mungesem"
var feet := Vector2.ZERO        # 내려앉았을 때 발 자리(칸)
var hover := 4.6                # 떠 있을 때 발에서 높이
var state := "float"            # float | tired | friend
var clear_ratio := 0.0
var _body: Node3D
var _mat: StandardMaterial3D
var _eyes: Array = []
var _mouth: MeshInstance3D
var _smile: Array = []   # 친구가 되면 보이는 입꼬리 두 개
var _digits: Array = []         # Label3D
var _y := 0.0                   # 지금 높이(발 기준)
var _t := 0.0
var _cords: Array = []          # 얽힘이의 줄(친구가 되면 감긴다)


func setup(feet_: Vector2, look_: String = "mungesem") -> AdvBoss:
	feet = feet_
	look = look_ if LOOKS.has(look_) else "mungesem"
	name = "Boss"
	return self


func _l(key: String) -> Variant:
	return (LOOKS[look] as Dictionary)[key]


func fog_color() -> Color:
	return _l("fog")


## 지금 둘레 글자들(테스트·캡처용)
func glyphs() -> Array:
	var out := []
	for l in _digits:
		out.append((l as Label3D).text)
	return out


func _ready() -> void:
	position = Vector3(feet.x, feet.y, -0.2)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = fog_color()
	_mat.roughness = BlockKit.PLASTIC_ROUGH + 0.12   # V4(OD-V09 A): 모양은 그대로, 재질만 마을과 같은 플라스틱(안개라 조금 더 무르게)
	_mat.metallic_specular = BlockKit.PLASTIC_SPEC
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	if look == "owl":
		_build_owl()
	else:
		_build_cloud()
	_mouth = MeshKit.box(Vector3(0.5, 0.07, 0.05), EYE, Vector3(0, 1.05, 1.2))
	_mouth.rotation_degrees = Vector3(0, 0, -8)    # 삐죽한 입
	_body.add_child(_mouth)
	for sx in [-1.0, 1.0]:
		var c := MeshKit.box(Vector3(0.22, 0.07, 0.05), EYE, Vector3(0.3 * sx, 1.12, 1.2))
		c.rotation_degrees = Vector3(0, 0, 35.0 * sx)
		c.visible = false
		_body.add_child(c)
		_smile.append(c)
	var jumble: Array = _l("jumble")
	for i in jumble.size():
		var l := MeshKit.text3d(String(jumble[i]), int(_l("size")), Color("#ffffff"), _l("ink"))
		l.name = "Digit%d" % i
		l.pixel_size = 0.008
		_body.add_child(l)
		_digits.append(l)
	_y = hover
	_place_digits(0.0)
	_apply_look()


## 뭉게구름 몸(뭉게셈·얽힘이): 큰 덩이 하나와 둘레 덩이들(재질 하나를 같이 써서 색을 한 번에 바꾼다)
func _build_cloud() -> void:
	var fog := fog_color()
	for p in [[Vector3(0, 1.3, 0), 1.25], [Vector3(-1.1, 0.95, 0.1), 0.85], [Vector3(1.15, 1.0, 0.1), 0.9],
			[Vector3(-0.5, 2.1, -0.1), 0.8], [Vector3(0.6, 2.15, -0.1), 0.75], [Vector3(0, 0.55, 0.25), 0.8]]:
		var s := MeshKit.sphere(float(p[1]), fog, p[0], 0.0, 14)
		s.material_override = _mat
		_body.add_child(s)
	for x in [-0.42, 0.42]:
		var e := MeshKit.sphere(0.16, EYE, Vector3(x, 1.5, 1.12), 0.0, 10)
		e.scale = Vector3(1.0, 0.45, 1.0)
		_body.add_child(e)
		_eyes.append(e)
	if look == "eolkimi":
		# 엉킨 줄 네 가닥: 끝에 작은 네모 마개. 친구가 되면 몸 쪽으로 짧아진다(_apply_look).
		for c in [[Vector3(-1.6, 1.8, 0.3), 40.0], [Vector3(1.7, 1.7, 0.3), -50.0], [Vector3(-1.5, 0.2, 0.3), 120.0], [Vector3(1.6, 0.3, 0.3), -125.0]]:
			var cord := Node3D.new()
			cord.name = "Cord%d" % _cords.size()
			cord.position = c[0] * 0.55
			cord.rotation_degrees = Vector3(0, 0, float(c[1]))
			var line := MeshKit.cylinder(0.06, 1.1, CORD, Vector3(0, 0.55, 0), -1.0, 6)
			cord.add_child(line)
			cord.add_child(MeshKit.box(Vector3(0.24, 0.2, 0.18), Color("#e8eef2"), Vector3(0, 1.15, 0)))
			_body.add_child(cord)
			_cords.append(cord)


## 안개 부엉이 몸: 달걀 몸통, 날개 두 덩이, 귀깃 두 개, 큰 둥근 눈(흰자+눈동자), 작은 부리
func _build_owl() -> void:
	var fog := fog_color()
	for p in [[Vector3(0, 1.4, 0), 1.3, Vector3(1.0, 1.25, 0.9)], [Vector3(-1.15, 1.2, 0.0), 0.6, Vector3(0.6, 1.3, 0.8)],
			[Vector3(1.15, 1.2, 0.0), 0.6, Vector3(0.6, 1.3, 0.8)]]:
		var s := MeshKit.sphere(float(p[1]), fog, p[0], 0.0, 14)
		s.scale = p[2]
		s.material_override = _mat
		_body.add_child(s)
	for sx in [-1.0, 1.0]:
		var tuft := MeshKit.cone(0.28, 0.7, fog, Vector3(0.62 * sx, 2.95, 0.1), 8)
		tuft.rotation_degrees = Vector3(0, 0, -18.0 * sx)
		tuft.material_override = _mat
		_body.add_child(tuft)
		var eye := Node3D.new()
		eye.name = "Eye%d" % _eyes.size()
		eye.position = Vector3(0.45 * sx, 1.95, 0.95)
		eye.add_child(MeshKit.sphere(0.34, Color("#fbf6ea"), Vector3.ZERO, 0.0, 12))
		eye.add_child(MeshKit.sphere(0.15, EYE, Vector3(0, 0, 0.26), 0.0, 10))
		eye.scale = Vector3(1.0, 0.45, 1.0)
		_body.add_child(eye)
		_eyes.append(eye)
	var beak := MeshKit.cone(0.12, 0.26, Color("#e0a04a"), Vector3(0, 1.6, 1.2), 6)
	beak.rotation_degrees = Vector3(180, 0, 0)
	_body.add_child(beak)


## 게이지가 걷힌 비율(0~1). 몸 색이 밝아진다.
func set_clear_ratio(r: float) -> void:
	clear_ratio = clampf(r, 0.0, 1.0)
	_apply_look()


## 하늘에 떠서 안개 공을 던진다
func rise() -> void:
	state = "float"
	_apply_look()


## 지쳐서 내려앉음(특별 문제 차례)
func land() -> void:
	state = "tired"
	_apply_look()


## 이김: 친구가 됨
func befriend() -> void:
	state = "friend"
	clear_ratio = 1.0
	_apply_look()


func target_height() -> float:
	return hover if state == "float" or state == "friend" else 0.0   # 친구가 되면 다시 떠올라 웃는다


func height() -> float:
	return _y


func _apply_look() -> void:
	if _mat == null:
		return
	if state == "friend":
		_mat.albedo_color = FRIEND
		_mat.emission_enabled = true
		_mat.emission = FRIEND
		_mat.emission_energy_multiplier = 0.3
	else:
		_mat.albedo_color = fog_color().lerp(_l("clear"), clear_ratio * 0.8)
		_mat.emission_enabled = false
	for e in _eyes:
		match state:
			"tired":
				(e as Node3D).scale = Vector3(1.0, 0.12, 1.0)    # 눈을 감고 헥헥
			"friend":
				(e as Node3D).scale = Vector3(1.0, 1.0, 1.0)
			_:
				(e as Node3D).scale = Vector3(1.0, 0.45, 1.0)
	if _mouth:
		_mouth.rotation_degrees = Vector3(0, 0, 0 if state == "friend" else -8)
		_mouth.scale = Vector3(1.0, 2.0 if state == "friend" else 1.0, 1.0)
	for c in _smile:
		(c as Node3D).visible = state == "friend"
	for c in _cords:
		(c as Node3D).scale = Vector3.ONE * (0.45 if state == "friend" else 1.0)   # 줄이 감긴다
	if Settings.reduce_motion:
		_y = target_height()
		_place_digits(0.0)
	_update_body()


## 글자 배치: 엉켜서 몸 둘레를 돌거나(보스), 친구가 되면 차례로 줄을 선다(1 2 3…, 가 나 다…, 봄 여름 가을 겨울)
const OWL_WORD_SCALE := 0.8
const OWL_CHAR_W := 0.5    # 글자 크기 1일 때 한 글자 너비(칸) 어림값
const OWL_WORD_GAP := 0.22


## 친구가 된 부엉이 머리 위에 계절 이름을 같은 틈으로 늘어놓을 때 i번째 낱말의 가운데 x.
static func _owl_word_x(words: Array, i: int) -> float:
	var cw := OWL_CHAR_W * OWL_WORD_SCALE
	var total := 0.0
	for w in words:
		total += float(String(w).length()) * cw
	total += OWL_WORD_GAP * float(maxi(0, words.size() - 1))
	var x := -total / 2.0
	for j in i:
		x += float(String(words[j]).length()) * cw + OWL_WORD_GAP
	return x + float(String(words[i]).length()) * cw / 2.0


func _place_digits(t: float) -> void:
	var friend: Array = _l("friend")
	var jumble: Array = _l("jumble")
	var gap := 3.0 / maxf(1.0, float(_digits.size() - 1)) if _digits.size() > 1 else 0.0
	for i in _digits.size():
		var l: Label3D = _digits[i]
		if state == "friend":
			l.text = String(friend[i])
			if look == "owl":
				# A6: 계절 이름은 글자 수가 달라("봄"·"여름") 같은 간격으로 놓으면 띄어쓰기가 들쭉날쭉했다.
				# 글자 수로 너비를 어림해 같은 틈으로 늘어놓고, 조금 작게 해서 전체 너비는 예전과 비슷하게 둔다.
				l.scale = Vector3.ONE * OWL_WORD_SCALE
				l.position = Vector3(_owl_word_x(friend, i), 3.6, 0.6)
			else:
				l.position = Vector3(-1.5 + float(i) * gap, 3.4, 0.6)
			l.rotation = Vector3.ZERO
		else:
			l.text = String(jumble[i])
			l.scale = Vector3.ONE
			var a := TAU * float(i) / float(_digits.size()) + t * 0.6
			if look == "owl":
				# A6: 부엉이는 몸이 커서(지름 2.6칸) 뭉게셈처럼 돌면 글자가 얼굴을 가린다. 몸 둘레를 크게 도는 고리로 바꾼다.
				l.position = Vector3(cos(a) * 2.55, 1.45 + sin(a) * 2.05, 0.9)
			else:
				l.position = Vector3(cos(a) * 2.0, 1.4 + sin(a * 1.7) * 1.1, 0.9)
			l.rotation = Vector3(0, 0, sin(a * 2.0) * 0.5)


func _update_body() -> void:
	if _body:
		_body.position.y = _y


func _process(delta: float) -> void:
	if _body == null:
		return
	var target := target_height()
	if Settings.reduce_motion:
		_y = target
		_update_body()
		return
	_t += delta
	_y = move_toward(_y, target, delta * 4.0)
	var bob := sin(_t * 1.8) * 0.12 if state == "float" else 0.0
	_body.position.y = _y + bob
	_place_digits(_t)


## 마을 모험 문 옆에 서는 작은 친구 모형(A5, 보스와 친구가 된 뒤). 노랗게 웃는 모습만, 글자 없음(굽기용).
static func friend_figure(look_: String, pos: Vector3, scale: float = 0.34) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.scale = Vector3.ONE * scale
	var body := FRIEND
	if look_ == "owl":
		var egg := MeshKit.sphere(1.3, body, Vector3(0, 1.4, 0), 0.25, 12)
		egg.scale = Vector3(1.0, 1.25, 0.9)
		n.add_child(egg)
		for sx in [-1.0, 1.0]:
			var tuft := MeshKit.cone(0.28, 0.7, body, Vector3(0.62 * sx, 2.95, 0.1), 8)
			tuft.rotation_degrees = Vector3(0, 0, -18.0 * sx)
			n.add_child(tuft)
			n.add_child(MeshKit.sphere(0.34, Color("#fbf6ea"), Vector3(0.45 * sx, 1.95, 0.95), 0.0, 10))
			n.add_child(MeshKit.sphere(0.15, EYE, Vector3(0.45 * sx, 1.95, 1.22), 0.0, 8))
		var beak := MeshKit.cone(0.12, 0.26, Color("#e0a04a"), Vector3(0, 1.6, 1.2), 6)
		beak.rotation_degrees = Vector3(180, 0, 0)
		n.add_child(beak)
	else:
		for p in [[Vector3(0, 1.3, 0), 1.25], [Vector3(-1.1, 0.95, 0.1), 0.85], [Vector3(1.15, 1.0, 0.1), 0.9],
				[Vector3(-0.5, 2.1, -0.1), 0.8], [Vector3(0.6, 2.15, -0.1), 0.75]]:
			n.add_child(MeshKit.sphere(float(p[1]), body, p[0], 0.25, 10))
		for x in [-0.42, 0.42]:
			n.add_child(MeshKit.sphere(0.16, EYE, Vector3(x, 1.5, 1.12), 0.0, 8))
		if look_ == "eolkimi":
			for sx in [-1.0, 1.0]:   # 감긴 줄 두 가닥
				var cord := MeshKit.cylinder(0.06, 0.5, CORD, Vector3(1.35 * sx, 1.6, 0.3), -1.0, 6)
				cord.rotation_degrees = Vector3(0, 0, -45.0 * sx)
				n.add_child(cord)
	for sx in [-1.0, 1.0]:   # 웃는 입꼬리
		var c := MeshKit.box(Vector3(0.22, 0.07, 0.05), EYE, Vector3(0.18 * sx, 1.0 if look_ != "owl" else 1.35, 1.2 if look_ != "owl" else 1.12))
		c.rotation_degrees = Vector3(0, 0, 35.0 * sx)
		n.add_child(c)
	return n
