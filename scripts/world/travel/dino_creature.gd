class_name DinoCreature
extends Node3D
## J2: 쥐라기 마을에 사는 공룡 한 마리(PLAN_J §3). DinoKit 모형의 받침(목·머리·꼬리·다리·날개)을 돌려 살아 있는 것처럼 움직인다.
## 움직임(mode):
## - "graze": 제자리에 서서 고개를 숙였다 들며 풀(양치식물)을 뜯고 꼬리를 흔든다.
## - "walk": 마을 둘레 호(arc)를 따라 천천히 걸었다가 돌아선다(다리를 번갈아 뻗는다).
## - "loop": 작은 원을 따라 빙글빙글 달린다(콤프소그나투스 무리).
## - "fly": 하늘 높이 원을 그리며 날갯짓한다(익룡·시조새).
## - "perch": 나뭇가지에 앉아 고개를 갸웃거리고 가끔 날개를 턴다.
## "움직임 줄이기"면 모두 제자리에 멈춘다. 가까이 가면 이름표가 보이고, interactive면 눌러서 설명(DinoKit.FACTS)을 본다.
## 부딪힘은 없다(아이가 공룡 사이를 지나가도 막히지 않는다).

var species := "stego"
var mode := "graze"
var center := Vector3.ZERO
var radius := 0.0
## walk: 호의 시작·끝 각도(라디안, x=cos·z=sin), loop·fly: 시작 각도
var arc_from := 0.0
var arc_to := 1.0
## 걷는 빠르기(m/초)
var speed := 0.6
var fly_height := 0.0
var interactive := false
var model_scale := 1.0
## 몸 색(투명이면 종마다 기본 색)
var body_color := Color(0, 0, 0, 0)
var parts: Dictionary = {}
## 3.12.2: 모형 전체를 감싸는 상자(이 공룡 기준 좌표, 크기 배율 포함). 카메라가 큰 공룡을 다 담을 때 쓴다.
var local_box := AABB()
var _tag: Label3D
## 3.12.4: 다른 이름표와 화면에서 겹치면 지역이 이 값을 켜서 숨긴다
var tag_hidden := false
var _t := 0.0
var _u := 0.0
var _dir := 1.0
var _seed := 0.0


func setup(p_species: String, p_mode: String, opts := {}) -> void:
	species = p_species
	mode = p_mode
	center = opts.get("center", Vector3.ZERO)
	radius = float(opts.get("radius", 0.0))
	arc_from = float(opts.get("from", 0.0))
	arc_to = float(opts.get("to", 1.0))
	speed = float(opts.get("speed", 0.6))
	fly_height = float(opts.get("height", 0.0))
	interactive = bool(opts.get("interactive", false))
	model_scale = float(opts.get("scale", 1.0))
	body_color = opts.get("col", Color(0, 0, 0, 0))
	_seed = float(opts.get("seed", 0.0))
	_u = float(opts.get("start", 0.0))
	name = String(opts.get("name", "Dino_" + species))
	position = opts.get("pos", center)
	rotation.y = float(opts.get("face", 0.0))
	if interactive:
		add_to_group("interactable")


func _ready() -> void:
	parts = DinoKit.build(species, body_color)
	var root: Node3D = parts["root"]
	root.scale = Vector3.ONE * model_scale
	add_child(root)
	local_box = _measure(root)
	_tag = MeshKit.name_tag(tag_text(), 34, Color.WHITE, Color("#8a4b2a") if species in DinoKit.CRETACEOUS else Color("#4e6b2f"))
	_tag.position = Vector3(0, float(parts["height"]) * model_scale + 0.5, 0)
	_tag.visible = false
	add_child(_tag)
	_place(0.0)


func _process(delta: float) -> void:
	if _tag:
		_tag.visible = tag_wanted() and not tag_hidden
	if Settings.reduce_motion:
		return
	_t += delta
	_place(delta)


## 모형의 모든 그림 상자를 합친다(이 노드 기준). 처음 한 번만 잰다.
func _measure(root: Node3D) -> AABB:
	var box := AABB()
	var first := true
	var to_self := Transform3D.IDENTITY
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var tr := Transform3D.IDENTITY
		var nd: Node = m
		while nd != null and nd != self:
			if nd is Node3D:
				tr = (nd as Node3D).transform * tr
			nd = nd.get_parent()
		var b := tr * m.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first:
		var h := float(parts.get("height", 2.0)) * model_scale
		box = AABB(Vector3(-h * 0.4, 0, -h * 0.6), Vector3(h * 0.8, h, h * 1.2))
	return box


## 카메라가 담을 점(월드): 감싸는 상자의 꼭짓점 여덟
func frame_points() -> Array:
	var out: Array = []
	for i in 8:
		out.append(global_transform * local_box.get_endpoint(i))
	return out


## 이 공룡의 키(감싸는 상자 높이)
func box_height() -> float:
	return local_box.size.y


## 이름표를 보여 줄 만큼 아이가 가까운지(겹침은 따로 본다)
func tag_wanted() -> bool:
	return near_player(10.0 + float(parts.get("height", 2.0)) * model_scale)


func tag_node() -> Label3D:
	return _tag


## 이 공룡 가까이(dist 안)에 아이가 있는지
func near_player(dist: float) -> bool:
	if not is_inside_tree():
		return false
	for p in get_tree().get_nodes_in_group("player"):
		if p is Node3D and (p as Node3D).is_visible_in_tree() and (p as Node3D).global_position.distance_to(global_position) <= dist:
			return true
	return false


func _place(delta: float) -> void:
	match mode:
		"walk":
			var arc_len := absf(arc_to - arc_from) * maxf(radius, 0.1)
			_u += _dir * delta * speed / maxf(arc_len, 0.1)
			if _u >= 1.0:
				_u = 1.0
				_dir = -1.0
			elif _u <= 0.0:
				_u = 0.0
				_dir = 1.0
			var th := lerpf(arc_from, arc_to, _u)
			position = center + Vector3(cos(th), 0, sin(th)) * radius
			var tangent := Vector3(-sin(th), 0, cos(th)) * signf(arc_to - arc_from) * _dir
			rotation.y = lerp_angle(rotation.y, atan2(tangent.x, tangent.z), clampf(delta * 3.0, 0.0, 1.0))
			_gait(_t * speed * 2.2, 0.32)
			_wag(0.6, 0.12)
		"loop":
			var th2 := arc_from + _t * speed / maxf(radius, 0.1)
			position = center + Vector3(cos(th2), 0, sin(th2)) * radius
			position.y = absf(sin(_t * 9.0 + _seed)) * 0.08 * model_scale
			var tg := Vector3(-sin(th2), 0, cos(th2))
			rotation.y = atan2(tg.x, tg.z)
			_gait(_t * 9.0 + _seed, 0.6)
			_wag(4.0, 0.2)
		"fly":
			var th3 := arc_from + _t * speed / maxf(radius, 0.1)
			position = center + Vector3(cos(th3), 0, sin(th3)) * radius + Vector3(0, fly_height + sin(_t * 0.7 + _seed) * 0.8, 0)
			var tg2 := Vector3(-sin(th3), 0, cos(th3))
			rotation.y = atan2(tg2.x, tg2.z)
			rotation.z = -0.22
			_flap(sin(_t * 4.2 + _seed) * 0.55, 0.0)
		"perch":
			var head: Node3D = parts.get("head")
			if head:
				head.rotation.y = sin(_t * 0.6 + _seed) * 0.6 * float(int(_t * 0.5 + _seed) % 2)
			var flick := maxf(0.0, sin(_t * 0.9 + _seed) - 0.92) * 8.0
			_flap(flick * 0.6, -0.05)
		_:
			_graze()


## 풀 뜯기: 몇 초마다 목을 숙였다 든다. 꼬리는 천천히 흔들린다.
func _graze() -> void:
	var neck: Node3D = parts.get("neck")
	var cyc := fmod(_t + _seed, 9.0)
	var dip := 0.0
	if cyc > 5.0:
		dip = sin((cyc - 5.0) / 4.0 * PI)
	if neck:
		neck.rotation.x = dip * (0.55 if species in ["brachio", "diplo"] else 0.35)
	var head: Node3D = parts.get("head")
	if head:
		head.rotation.y = sin(_t * 0.4 + _seed) * 0.25 * (1.0 - dip)
	_wag(0.5, 0.1)
	var body: Node3D = parts.get("body")
	if body:
		body.position.y = sin(_t * 1.1 + _seed) * 0.02 * model_scale


## 다리를 번갈아 앞뒤로(네 발이면 대각선끼리 같이)
func _gait(ph: float, amp: float) -> void:
	var legs: Array = parts.get("legs", [])
	for i in legs.size():
		var s := 1.0 if (i == 0 or i == 3) else -1.0
		if legs.size() == 2:
			s = 1.0 if i == 0 else -1.0
		(legs[i] as Node3D).rotation.x = sin(ph) * amp * s
	var body: Node3D = parts.get("body")
	if body:
		body.position.y = absf(sin(ph)) * 0.04 * model_scale


func _wag(freq: float, amp: float) -> void:
	var tail: Node3D = parts.get("tail")
	if tail:
		tail.rotation.y = sin(_t * freq + _seed) * amp


func _flap(a: float, base: float) -> void:
	var wings: Array = parts.get("wings", [])
	for i in wings.size():
		(wings[i] as Node3D).rotation.z = (base + a) * (1.0 if i == 0 else -1.0)


## 이름표 글: 이름과 살던 시대(3.12.1, "트리케라톱스 · 백악기")
func tag_text() -> String:
	var nm := String(DinoKit.NAMES.get(species, species))
	var era := String(DinoKit.PERIOD.get(species, ""))
	return nm if era == "" else "%s · %s" % [nm, era]


func fact() -> String:
	return String(DinoKit.FACTS.get(species, ""))


func interact_point() -> Vector3:
	return global_position


func interact_radius() -> float:
	return 2.6 + float(parts.get("height", 2.0)) * model_scale * 0.3


func interact_info() -> Dictionary:
	return {"kind": "play", "id": "dino", "label": "%s 살펴보기" % String(DinoKit.NAMES.get(species, "공룡"))}


func interact() -> void:
	EventBus.toast.emit(fact(), "info")
	Audio.play_sfx("pop", 0.7)
	if Game.has_profile() and not Game.read_only and TownTravel.mark("dino_town", "dino_" + species):
		Game.add_stat("dino_watch")   # 처음 살펴본 공룡 종류만 센다(업적 "꼬마 공룡 박사")
