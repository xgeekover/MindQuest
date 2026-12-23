class_name CloudSite
extends Node3D
## C2: 구름 마을 배움터 건물. 0단계는 무지개 색이 빠져 잿빛이고(빛바랜 벽·꺼진 창·처진 깃발),
## 단계가 오를수록 제 색이 돌아오고 창에 불이 켜진다. 2단계부터 화분·풍선, 3단계는 무지개 깃발 줄과 불빛.
## 누르면 그 배움터 창(FacilityPanel)이 열린다. 모양은 새로 만든 블록 건물이다(07_ORIGINALITY_GUIDE).
## 건물은 구름 받침 위에 서고, 앞면(+z, 문)이 광장을 보게 돌려 세운다.

var facility: Dictionary = {}
var facility_id := ""
var stage := -1
var _body: Node3D
var _stage_label: Label3D

const STAGE_WORDS := ["색이 빠졌어요", "색이 돌아왔어요", "풍선이 떴어요", "무지개로 빛나요"]
const RAINBOW := ["#ef5350", "#ffa726", "#ffee58", "#66bb6a", "#42a5f5", "#5c6bc0", "#ab47bc"]


func setup(f: Dictionary) -> void:
	facility = f
	facility_id = String(f["id"])
	name = "CloudSite_" + facility_id
	var p: Array = f.get("pos", [0, 0])
	position = Vector3(float(p[0]), 0, float(p[1]))
	rotation.y = atan2(-position.x, -position.z)
	add_to_group("interactable")


func _ready() -> void:
	var tag := MeshKit.name_tag(String(facility.get("name", "")), 44, Color.WHITE, Color(String(facility.get("color", "#888888"))).darkened(0.35))
	tag.position = Vector3(0, 7.1, 0)
	add_child(tag)
	# 3.10.1: 단계 글자도 어두운 알약 바탕을 깔고 키운다(밝은 땅 위에서도 읽히게)
	_stage_label = MeshKit.name_tag("", 32, Color.WHITE, Color("#2b2b3a"))
	_stage_label.position = Vector3(0, 6.35, 0)
	add_child(_stage_label)
	MeshKit.static_box(self, Vector3(5.2, 3.0, 4.2), Vector3(0, 1.5, -0.4))
	set_stage(Progression.facility_stage(facility_id) if Game.has_profile() else 0)


func set_stage(s: int) -> void:
	s = clampi(s, 0, 3)
	if s == stage:
		return
	stage = s
	if _body:
		_body.queue_free()
	_body = build_body(facility_id, Color(String(facility.get("color", "#888888"))), s)
	add_child(_body)
	if _stage_label:
		_stage_label.text = "%d단계 · %s" % [s, STAGE_WORDS[s]]
		MeshKit.fit_pill(_stage_label)


## 색을 단계에 맞춰 바랜다(0단계 잿빛 → 3단계 제 색)
static func tint(c: Color, s: int) -> Color:
	return c.lerp(Color("#b9bcc6"), [0.75, 0.15, 0.0, 0.0][clampi(s, 0, 3)])


## 건물 한 채(굽기). stage 0~3에 따라 색·창 불빛·풍선·깃발이 바뀐다.
static func build_body(fid: String, accent: Color, s: int) -> Node3D:
	var n := Node3D.new()
	var wall := tint(Color("#fdfbff"), s)
	var acc := tint(accent, s)
	var win_col: Color = [Color("#8a8f9c"), Color("#ffe39a"), Color("#ffe08a"), Color("#fff1a8")][s]
	var win_glow: float = [0.0, 0.5, 0.9, 1.2][s]
	# 구름 받침(모든 건물 공통)
	for k in 7:
		var a := TAU * float(k) / 7.0
		var c := MeshKit.sphere(1.3, Color("#ffffff"), Vector3(cos(a) * 2.4, 0.05, sin(a) * 2.0 - 0.4), 0.0, 12)
		c.scale = Vector3(1.4, 0.45, 1.1)
		n.add_child(c)
	match fid:
		"cloud_science":
			# 둥근 탑 + 큰 바람개비
			n.add_child(MeshKit.cylinder(1.9, 3.0, wall, Vector3(0, 1.5, -0.4), 1.7, 16))
			n.add_child(MeshKit.cone(2.1, 1.4, acc, Vector3(0, 3.7, -0.4), 16))
			for k in 4:
				var blade := MeshKit.box(Vector3(1.6, 0.36, 0.06), Color(RAINBOW[k * 2 % 7]).lerp(Color("#b9bcc6"), 0.7 if s == 0 else 0.0), Vector3(0, 2.6, 1.42))
				blade.rotation.z = PI / 2.0 * float(k) + PI / 4.0
				blade.position += Vector3(cos(blade.rotation.z) * 0.8, sin(blade.rotation.z) * 0.8, 0)
				n.add_child(blade)
			n.add_child(MeshKit.sphere(0.18, Color("#fff8e1"), Vector3(0, 2.6, 1.48), 0.0, 8))
		"cloud_math":
			# 정육면체를 층층이 쌓은 탑
			var sizes := [3.6, 2.8, 2.0]
			var y := 0.0
			for i in 3:
				var sz: float = sizes[i]
				var col := wall if i % 2 == 0 else acc.lightened(0.25)
				n.add_child(MeshKit.box(Vector3(sz, 1.15, sz), col, Vector3(0, y + 0.58, -0.4)))
				y += 1.15
			n.add_child(MeshKit.box(Vector3(0.9, 0.9, 0.9), acc, Vector3(0, y + 0.45, -0.4)))
		"cloud_post":
			# 우체국 집 + 편지 간판 + 우체통
			n.add_child(MeshKit.box(Vector3(5.0, 2.6, 3.8), wall, Vector3(0, 1.3, -0.4)))
			n.add_child(MeshKit.prism(Vector3(5.4, 1.5, 4.2), acc, Vector3(0, 3.35, -0.4)))
			n.add_child(MeshKit.box(Vector3(1.2, 0.8, 0.08), Color("#fff8e1"), Vector3(1.4, 2.45, 1.52)))
			n.add_child(MeshKit.prism(Vector3(1.2, 0.4, 0.06), acc.darkened(0.15), Vector3(1.4, 2.65, 1.56)))
			n.add_child(MeshKit.box(Vector3(0.5, 0.8, 0.45), tint(Color("#ef5350"), s), Vector3(-2.0, 0.75, 1.9)))
			n.add_child(MeshKit.box(Vector3(0.1, 0.4, 0.1), Color("#6d4c41"), Vector3(-2.0, 0.2, 1.9)))
		_:
			# 이야기 극장: 둥근 지붕 + 무대 막 아치
			n.add_child(MeshKit.box(Vector3(5.2, 2.8, 3.8), wall, Vector3(0, 1.4, -0.6)))
			n.add_child(MeshKit.cylinder(2.7, 0.9, acc, Vector3(0, 3.2, -0.6), 2.2, 16))
			n.add_child(MeshKit.sphere(0.4, Color("#ffd54f").lerp(Color("#b9bcc6"), 0.7 if s == 0 else 0.0), Vector3(0, 3.9, -0.6), 0.0, 10))
			for sx in [-1.0, 1.0]:
				n.add_child(MeshKit.box(Vector3(0.9, 2.2, 0.1), tint(Color("#c62828"), s), Vector3(sx * 0.95, 1.2, 1.36)))
	# 문과 창
	n.add_child(MeshKit.box(Vector3(1.1, 1.9, 0.14), Color("#8d6e63").lerp(Color("#9ea2ad"), 0.6 if s == 0 else 0.0), Vector3(0, 0.95, 1.55)))
	if fid != "cloud_math":
		for wx in [-1.6, 1.6]:
			n.add_child(MeshKit.box(Vector3(0.8, 0.8, 0.1), win_col, Vector3(wx, 1.7, 1.56), win_glow))
	else:
		for wy in [0.6, 1.75]:
			n.add_child(MeshKit.box(Vector3(0.7, 0.5, 0.1), win_col, Vector3(-1.1, wy, 1.42 - (0.4 if wy > 1.0 else 0.0)), win_glow))
	# 0단계: 처진 잿빛 깃발 / 2단계부터 풍선과 화분
	if s == 0:
		var droop := MeshKit.box(Vector3(0.5, 0.7, 0.04), Color("#9ea2ad"), Vector3(2.4, 2.6, 1.2))
		droop.rotation.z = 0.25
		n.add_child(droop)
		n.add_child(MeshKit.box(Vector3(0.08, 3.0, 0.08), Color("#9ea2ad"), Vector3(2.7, 1.5, 1.2)))
	if s >= 2:
		for k in 3:
			var bx := -2.3 + 0.35 * float(k)
			n.add_child(MeshKit.box(Vector3(0.02, 1.2, 0.02), Color("#ffffff"), Vector3(bx, 2.1, 1.9)))
			n.add_child(MeshKit.sphere(0.3, Color(RAINBOW[(k * 2 + 1) % 7]), Vector3(bx, 2.9 + 0.15 * float(k % 2), 1.9), 0.2, 10))
		for px in [1.4, 2.1]:
			n.add_child(MeshKit.cylinder(0.26, 0.4, Color("#ce93d8"), Vector3(px, 0.2, 2.0), 0.3, 8))
			n.add_child(MeshKit.sphere(0.3, Color("#81c784"), Vector3(px, 0.6, 2.0), 0.0, 8))
	# 3단계: 무지개 깃발 줄
	if s >= 3:
		for k in 9:
			var c: Color = Color(RAINBOW[k % 7])
			n.add_child(MeshKit.box(Vector3(0.28, 0.32, 0.04), c, Vector3(-2.4 + 0.6 * float(k), 3.0 - 0.12 * absf(sin(float(k) * 0.7)), 2.0), 0.4))
	# 앞마당 길(구름 돌)
	n.add_child(MeshKit.box(Vector3(1.6, 0.04, 2.0), Color("#e8e4f4"), Vector3(0, 0.02, 2.7)))
	return BlockKit.bake_blocks(n)


func interact_point() -> Vector3:
	return global_transform * Vector3(0, 0, 2.6)


func interact_radius() -> float:
	return 2.6


func interact_info() -> Dictionary:
	return {"kind": "facility", "id": facility_id, "label": "%s 들어가기" % String(facility.get("name", ""))}


func interact() -> void:
	EventBus.open_facility.emit(facility_id)
