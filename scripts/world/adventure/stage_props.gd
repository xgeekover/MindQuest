class_name StageProps
extends Node3D
## 스테이지 소품 그리기 (T-A2-05·06): 빛 조각(MultiMesh 하나), 등불 기둥, 등불 열매, 힌트 깃털, 통통 꽃, 책 발판.
## A4: 모험 도감 카드(C, 높은 곳에 숨은 카드).
## A5: 무너지는 구름 발판(MultiMesh 하나, 꺼지면 크기 0), 저울 발판(접시 두 개), 바람 구멍 바람 줄(MultiMesh 하나).
## V4: 열매·깃털·카드·통통 꽃·책·저울 접시는 둥근 블록으로 바꿔 한 메시로 굽는다(BlockKit.bake_blocks). 크기·자리는 그대로.
## 주웠는지·켰는지는 AdventureRun이 들고, 이 노드는 그 결과를 보여 주기만 한다. 드로우콜을 아끼려고
## 빛 조각은 모두 MultiMesh 하나로 그리고, 주운 것은 크기를 0으로 만든다.

const SHARD := Color("#ffd75e")
const POST := Color("#6b4a2f")
const LANTERN_OFF := Color("#c9c2a8")
const LANTERN_ON := Color("#ffcf4a")
const FRUIT := Color("#ff9f43")
const LEAF := Color("#5fae4f")
const FEATHER := Color("#8fd3ff")
const FLOWER := Color("#ff7eb6")
const FLOWER_CORE := Color("#ffe27a")
const BOOK := Color("#5b7fd6")
const PAGE := Color("#fff8e6")
const CARD := Color("#fffdf5")
const CARD_EDGE := Color("#7a6fd6")
const CLOUD_TILE := Color("#f4f6ff")
const CLOUD_SHADE := Color("#d8dcf0")
const PAN := Color("#c98d4a")
const PAN_RIM := Color("#8a5a2f")
const WIND_STREAK := Color(1.0, 1.0, 1.0, 0.55)
const WIND_PER_CELL := 2

## [{id, feet: Vector2}] (StageRegion이 지도 표시에서 만든다)
var shards: Array = []
var lanterns: Array = []
var fruits: Array = []
var feathers: Array = []
var flowers: Array = []
var cards: Array = []
## 책 발판 [{id, x, y, w, base_y, rise, period}]
var movers: Array = []
## A5 무너지는 구름 칸 [Vector2i(모터 좌표)]
var clouds: Array = []
## A5 저울 발판 접시 [{id, x, base_y, w}] (모터 movers에서 책 발판 다음 차례)
var scale_pans: Array = []
## A5 바람 구멍 칸 [Vector2i]
var winds: Array = []

var _shard_mm: MultiMeshInstance3D
var _shard_xf: Array = []
var _shard_on: Array = []   # 빛 조각마다 보이는가(숨긴 것은 크기 0)
var _lantern_nodes := {}
var _item_nodes := {}
var _mover_nodes := {}
var _cloud_mm: MultiMeshInstance3D
var _cloud_xf: Array = []
var _wind_mm: MultiMeshInstance3D
var _t := 0.0


func _ready() -> void:
	name = "Props"
	_build_shards()
	for l in lanterns:
		var n := _lantern(l["feet"])
		n.name = "Lantern_" + String(l["id"])
		add_child(n)
		_lantern_nodes[l["id"]] = n
	for f in fruits:
		var parts := Node3D.new()
		parts.add_child(MeshKit.sphere(0.28, FRUIT, Vector3.ZERO, 0.4, 12))
		parts.add_child(MeshKit.box(Vector3(0.18, 0.08, 0.1), LEAF, Vector3(0.08, 0.3, 0)))
		var n := BlockKit.bake_blocks(parts)
		n.name = "Fruit_" + String(f["id"])
		n.position = Vector3(f["feet"].x, f["feet"].y + 0.45, 0)
		add_child(n)
		_item_nodes[f["id"]] = n
	for h in feathers:
		var parts := Node3D.new()
		var blade := MeshKit.sphere(0.32, FEATHER, Vector3.ZERO, 0.3, 10)
		blade.scale = Vector3(0.35, 1.0, 0.2)
		blade.rotation_degrees = Vector3(0, 0, -25)
		parts.add_child(blade)
		var n := BlockKit.bake_blocks(parts)
		n.name = "Feather_" + String(h["id"])
		n.position = Vector3(h["feet"].x, h["feet"].y + 0.55, 0)
		add_child(n)
		_item_nodes[h["id"]] = n
	for c in cards:
		var parts := Node3D.new()
		parts.add_child(MeshKit.box(Vector3(0.62, 0.82, 0.06), CARD_EDGE, Vector3.ZERO))
		parts.add_child(MeshKit.box(Vector3(0.5, 0.7, 0.08), CARD, Vector3.ZERO))
		parts.add_child(MeshKit.sphere(0.12, SHARD, Vector3(0, 0.08, 0.05), 0.5, 8))
		var n := BlockKit.bake_blocks(parts)
		n.name = "Card_" + String(c["id"])
		n.position = Vector3(c["feet"].x, c["feet"].y + 0.6, 0)
		add_child(n)
		_item_nodes[c["id"]] = n
	for b in flowers:
		var n := Node3D.new()
		# 잎 두 장 위 줄기, 넓은 꽃받침(밟는 곳), 꽃잎 다섯 장, 노란 가운데. 멀리서도 "밟으면 튀는 꽃"으로 보이게 크게.
		n.add_child(MeshKit.cylinder(0.07, 0.42, LEAF, Vector3(0, 0.21, 0), -1.0, 6))
		for sx in [-1.0, 1.0]:
			var leaf := MeshKit.sphere(0.16, LEAF, Vector3(0.16 * sx, 0.16, 0), 0.0, 8)
			leaf.scale = Vector3(1.0, 0.45, 0.6)
			n.add_child(leaf)
		n.add_child(MeshKit.cylinder(0.2, 0.18, FLOWER, Vector3(0, 0.5, 0), 0.46, 12))
		for i in 5:
			var a := TAU * float(i) / 5.0 + PI * 0.5
			var petal := MeshKit.sphere(0.17, FLOWER, Vector3(cos(a) * 0.36, 0.6 + sin(a) * 0.08, sin(a) * 0.2), 0.25, 8)
			petal.scale = Vector3(1.0, 0.55, 1.0)
			n.add_child(petal)
		n.add_child(MeshKit.sphere(0.17, FLOWER_CORE, Vector3(0, 0.64, 0), 0.5, 8))
		n = BlockKit.bake_blocks(n)
		n.name = "Flower_" + String(b["id"])
		n.position = Vector3(b["feet"].x, b["feet"].y, 0)
		add_child(n)
		_item_nodes[b["id"]] = n
	for m in movers:
		var n := _book(float(m["w"]))
		n.name = "Book_" + String(m["id"])
		add_child(n)
		_mover_nodes[m["id"]] = n
	for sp in scale_pans:
		var n := _pan(float(sp["w"]))
		n.name = "Pan_" + String(sp["id"])
		add_child(n)
		_mover_nodes[sp["id"]] = n
	_build_clouds()
	_build_winds()
	update_movers_visual()


func _build_shards() -> void:
	if shards.is_empty():
		return
	var cs: Array = []
	for s in shards:
		var p: Vector2 = s["feet"]
		var b := Basis().rotated(Vector3(0, 0, 1), PI * 0.25).scaled(Vector3(0.22, 0.22, 0.22))
		_shard_xf.append(Transform3D(b, Vector3(p.x, p.y + 0.5, 0)))
		_shard_on.append(true)
		cs.append(SHARD)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1, 1, 1)
	_shard_mm = MeshKit.multimesh(mesh, _shard_xf, cs, false, true)
	_shard_mm.name = "Shards"
	add_child(_shard_mm)


## 무너지는 구름: 칸마다 뭉게 덩이 두 개(MultiMesh 하나)
func _build_clouds() -> void:
	if clouds.is_empty():
		return
	var cs: Array = []
	for c in clouds:
		for k in 2:
			var b := Basis().scaled(Vector3(0.42 if k == 0 else 0.32, 0.2, 0.55))
			_cloud_xf.append(Transform3D(b, Vector3(c.x + 0.36 + 0.3 * k, c.y + 0.86, 0)))
			cs.append(CLOUD_TILE if k == 0 else CLOUD_SHADE)
	var mesh := BlockKit.edge_box_mesh(Vector3(2.0, 2.0, 2.0), 0.7)   # V4: 둥근 블록 구름
	_cloud_mm = MeshKit.multimesh(mesh, _cloud_xf, cs)
	_cloud_mm.material_override = BlockKit.plastic_glow_vc()
	_cloud_mm.name = "CloudTiles"
	add_child(_cloud_mm)


## 구름 칸 하나의 모습. left: 무너질 때까지 남은 비율(1=그대로, 0=사라짐). 줄어들며 살짝 내려앉는다.
func set_cloud(index: int, left: float) -> void:
	if _cloud_mm == null:
		return
	for k in 2:
		var i := index * 2 + k
		if i >= _cloud_xf.size():
			return
		var xf: Transform3D = _cloud_xf[i]
		var sc := clampf(left, 0.0, 1.0)
		var s2 := 0.0 if sc <= 0.0 else 0.55 + 0.45 * sc
		_cloud_mm.multimesh.set_instance_transform(i, Transform3D(xf.basis.scaled(Vector3(s2, s2, s2)), xf.origin - Vector3(0, (1.0 - sc) * 0.15, 0)))


func cloud_shown(index: int) -> bool:
	if _cloud_mm == null or index * 2 >= _cloud_xf.size():
		return false
	return _cloud_mm.multimesh.get_instance_transform(index * 2).basis.get_scale().x > 0.0


## 바람 구멍: 칸마다 위로 흐르는 바람 줄(MultiMesh 하나)
func _build_winds() -> void:
	if winds.is_empty():
		return
	var xs: Array = []
	var cs: Array = []
	for c in winds:
		for k in WIND_PER_CELL:
			xs.append(_wind_xf(c, k, 0.0))
			cs.append(WIND_STREAK)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.05, 0.4, 0.05)
	_wind_mm = MeshKit.multimesh(mesh, xs, cs, true, true)
	_wind_mm.name = "WindStreaks"
	add_child(_wind_mm)


func _wind_xf(c: Vector2i, k: int, t: float) -> Transform3D:
	var ph := fmod(t * 1.6 + float(k) * 0.5 + float((c.x * 3 + c.y) % 5) * 0.13, 1.0)
	return Transform3D(Basis(), Vector3(c.x + 0.3 + 0.4 * float(k), c.y + ph, 0.5 - 0.6 * float(k)))


func _pan(w: float) -> Node3D:
	var g := Node3D.new()
	g.add_child(MeshKit.box(Vector3(w, 0.22, 1.3), PAN, Vector3(w * 0.5, -0.11, 0)))
	for sx in [0.06, w - 0.06]:
		g.add_child(MeshKit.box(Vector3(0.1, 0.3, 1.3), PAN_RIM, Vector3(sx, 0.02, 0)))
	# 접시를 매단 줄
	g.add_child(MeshKit.cylinder(0.03, 2.4, PAN_RIM, Vector3(w * 0.5, 1.2, -0.5), -1.0, 6))
	return BlockKit.bake_blocks(g)


func _lantern(feet: Vector2) -> Node3D:
	var g := Node3D.new()
	g.position = Vector3(feet.x, feet.y, -0.4)
	var post := Node3D.new()
	post.add_child(MeshKit.cylinder(0.08, 1.6, POST, Vector3(0, 0.8, 0), -1.0, 8))
	g.add_child(BlockKit.bake_blocks(post))
	var lamp := MeshInstance3D.new()   # 켜고 끌 때 재질만 바꾼다(V4: 둥근 블록 등)
	lamp.mesh = BlockKit.edge_box_mesh(Vector3(0.46, 0.46, 0.46), 0.14)
	lamp.position = Vector3(0, 1.8, 0)
	lamp.material_override = MeshKit.mat(LANTERN_OFF)
	lamp.name = "Lamp"
	g.add_child(lamp)
	return g


func _book(w: float) -> Node3D:
	var g := Node3D.new()
	g.add_child(MeshKit.box(Vector3(w, 0.28, 1.4), BOOK, Vector3(w * 0.5, -0.14, 0)))
	g.add_child(MeshKit.box(Vector3(w - 0.12, 0.1, 1.3), PAGE, Vector3(w * 0.5, -0.02, 0.0)))
	return BlockKit.bake_blocks(g)


## 모두 처음 모습으로(판을 다시 시작할 때)
func reset_all() -> void:
	for i in _shard_xf.size():
		_shard_on[i] = true
		if _shard_mm:
			_shard_mm.multimesh.set_instance_transform(i, _shard_xf[i])
	for id in _lantern_nodes:
		set_lantern(id, false)
	for id in _item_nodes:
		(_item_nodes[id] as Node3D).visible = true
	for i in clouds.size():
		set_cloud(i, 1.0)


func hide_shard(index: int) -> void:
	if index >= 0 and index < _shard_on.size():
		_shard_on[index] = false
	if _shard_mm and index >= 0 and index < _shard_xf.size():
		var xf: Transform3D = _shard_xf[index]
		_shard_mm.multimesh.set_instance_transform(index, Transform3D(Basis().scaled(Vector3.ZERO), xf.origin))


func shard_visible(index: int) -> bool:
	return index >= 0 and index < _shard_on.size() and bool(_shard_on[index])


func set_lantern(id: String, on: bool) -> void:
	var n: Node3D = _lantern_nodes.get(id)
	if n == null:
		return
	var lamp := n.get_node("Lamp") as MeshInstance3D
	lamp.material_override = MeshKit.mat(LANTERN_ON if on else LANTERN_OFF, 1.4 if on else 0.0)


func hide_item(id: String) -> void:
	if _item_nodes.has(id):
		(_item_nodes[id] as Node3D).visible = false


func item_visible(id: String) -> bool:
	return _item_nodes.has(id) and (_item_nodes[id] as Node3D).visible


## 책 발판 자리: frame(걸음 수)에서 정한다(같은 걸음이면 늘 같은 자리). 돌려주는 값은 모터용 [{x,y,w,dx,dy}]
## 책 발판 자리(걸음 수로만 정함). 한 바퀴: 아래에서 쉼(15%) → 오름(35%) → 위에서 쉼(15%) → 내림(35%).
## 위·아래에서 잠깐 멈춰서 올라타기 쉽고, 꼭대기가 옆 선반 윗면과 딱 맞아 걸어서 건너간다.
static func mover_state(m: Dictionary, frame: int) -> Dictionary:
	var period := maxf(0.5, float(m["period"])) * float(PlatformerMotor.HZ)
	var ph := fmod(float(frame), period) / period
	var tri := 0.0
	if ph < 0.15:
		tri = 0.0
	elif ph < 0.5:
		tri = (ph - 0.15) / 0.35
	elif ph < 0.65:
		tri = 1.0
	else:
		tri = 1.0 - (ph - 0.65) / 0.35
	var eased := tri * tri * (3.0 - 2.0 * tri)
	return {"x": float(m["x"]), "y": float(m["base_y"]) + float(m["rise"]) * eased, "w": float(m["w"])}


func update_movers_visual(motor_movers: Array = []) -> void:
	for i in movers.size():
		var n: Node3D = _mover_nodes.get(movers[i]["id"])
		if n == null:
			continue
		var y := float(movers[i]["base_y"])
		if i < motor_movers.size():
			y = float(motor_movers[i]["y"])
		n.position = Vector3(float(movers[i]["x"]), y, 0)
	for j in scale_pans.size():
		var n: Node3D = _mover_nodes.get(scale_pans[j]["id"])
		if n == null:
			continue
		var k := movers.size() + j
		var y := float(scale_pans[j]["base_y"])
		if k < motor_movers.size():
			y = float(motor_movers[k]["y"])
		n.position = Vector3(float(scale_pans[j]["x"]), y, 0)


func _process(delta: float) -> void:
	if Settings.reduce_motion:
		return
	_t += delta
	if _wind_mm:
		var i := 0
		for c in winds:
			for k in WIND_PER_CELL:
				_wind_mm.multimesh.set_instance_transform(i, _wind_xf(c, k, _t))
				i += 1
	for id in _item_nodes:
		var n: Node3D = _item_nodes[id]
		if String(id).begins_with("feather") or String(id).begins_with("fruit") or String(id).begins_with("codex"):
			n.rotation.y = _t * 1.6
