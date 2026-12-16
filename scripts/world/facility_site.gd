class_name FacilitySite
extends Node3D
## 학습 시설 건물. 복구 단계(0~3)에 따라 모습이 바뀐다.
## 0: 불 꺼짐(회색) / 1: 불 켜짐(시설 색) / 2: 꽃과 깃발 / 3: 지붕 장식이 빛나는 완전 복구

var facility: Dictionary = {}
var stage := -1
var _color := Color.WHITE
var _shell: Node3D
var _extras: Node3D
var _sign: Label3D
var _stage_label: Label3D
var _light: OmniLight3D
var _door_dir := Vector3.FORWARD


func setup(f: Dictionary) -> void:
	facility = f
	name = "Facility_%s" % f["id"]
	_color = Color(String(f.get("color", "#888888")))
	var p: Array = f.get("pos", [0, 0])
	position = Vector3(float(p[0]), 0, float(p[1]))
	# 입구는 광장(원점)을 향한다.
	var to_center := -position
	to_center.y = 0
	_door_dir = to_center.normalized() if to_center.length() > 0.01 else Vector3.FORWARD
	rotation.y = atan2(_door_dir.x, _door_dir.z)
	add_to_group("interactable")


func _ready() -> void:
	_build()
	set_stage(Progression.facility_stage(String(facility["id"])) if Game.has_profile() else 0, false)


func _build() -> void:
	_shell = Node3D.new()
	add_child(_shell)
	MeshKit.static_box(self, Vector3(8.4, 5, 6.4), Vector3(0, 2.5, -0.2))
	_extras = Node3D.new()
	add_child(_extras)
	_sign = MeshKit.text3d(String(facility.get("name", "")), 72, Color.WHITE, _color.darkened(0.45))
	_sign.position = Vector3(0, 7.4, 0)
	add_child(_sign)
	_stage_label = MeshKit.text3d("", 44, Color("#fff8ec"), Color("#2b2b3a"))
	_stage_label.position = Vector3(0, 6.6, 0)
	add_child(_stage_label)
	_light = OmniLight3D.new()
	_light.position = Vector3(0, 6.5, 2)
	_light.omni_range = 9.0
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	add_child(_light)


func _rebuild_shell(lit: bool) -> void:
	UiTheme.clear(_shell)
	var base := _color if lit else Color("#8a8a8a")
	var wall := base.lightened(0.55) if lit else Color("#9e9e9e")
	var body := Node3D.new()
	body.add_child(MeshKit.box(Vector3(8, 0.4, 6), Color("#d7ccc8") if lit else Color("#8d8d8d"), Vector3(0, 0.2, 0)))
	body.add_child(MeshKit.box(Vector3(7.6, 4.2, 5.6), wall, Vector3(0, 2.5, -0.2)))
	body.add_child(MeshKit.prism(Vector3(8.4, 1.8, 6.2), base, Vector3(0, 5.5, -0.2)))
	# 문
	body.add_child(MeshKit.box(Vector3(1.6, 2.4, 0.2), base.darkened(0.35), Vector3(0, 1.6, 2.65)))
	body.add_child(MeshKit.box(Vector3(2.4, 0.25, 1.4), Color("#bcaaa4"), Vector3(0, 0.12, 3.3)))
	# 창문
	for x in [-2.6, 2.6]:
		for y in [1.9, 3.5]:
			var w := MeshKit.box(Vector3(1.3, 0.9, 0.1), Color("#fff3b0") if lit else Color("#455a64"), Vector3(x, y, 2.62), 0.9 if lit else 0.0)
			body.add_child(w)
	# 벽·지붕·문·창은 한 메시로 굽는다(빛나는 창은 따로 남는다, NFR-02)
	_shell.add_child(MeshKit.bake(body))
	# 시설마다 다른 지붕 장식
	var orn := _ornament(String(facility["id"]), base, lit)
	orn.position = Vector3(0, 6.4, -0.2)
	orn.name = "Ornament"
	_shell.add_child(orn)


func _ornament(id: String, color: Color, lit: bool) -> Node3D:
	var n := Node3D.new()
	var glow := 0.0
	var accent := color.lightened(0.3)
	match id:
		"math":
			n.add_child(MeshKit.box(Vector3(1.4, 0.35, 0.35), accent, Vector3(0, 0.5, 0), glow))
			n.add_child(MeshKit.box(Vector3(0.35, 1.4, 0.35), accent, Vector3(0, 0.5, 0), glow))
		"science":
			n.add_child(MeshKit.cylinder(0.25, 0.8, accent, Vector3(0, 0.4, 0), 0.25, 12))
			n.add_child(MeshKit.sphere(0.55, accent, Vector3(0, 1.1, 0), glow))
		"library":
			for i in 3:
				n.add_child(MeshKit.box(Vector3(1.4 - i * 0.2, 0.28, 1.0), [Color("#e57373"), Color("#64b5f6"), Color("#81c784")][i] if lit else Color("#9e9e9e"), Vector3(0, 0.15 + i * 0.3, 0)))
		"museum":
			for x in [-0.8, 0.0, 0.8]:
				n.add_child(MeshKit.cylinder(0.16, 1.0, Color("#eeeeee") if lit else Color("#9e9e9e"), Vector3(x, 0.5, 0), -1.0, 10))
			n.add_child(MeshKit.prism(Vector3(2.2, 0.5, 0.8), accent, Vector3(0, 1.25, 0)))
		"digital":
			n.add_child(MeshKit.box(Vector3(1.6, 1.0, 0.15), Color("#263238"), Vector3(0, 0.7, 0)))
			n.add_child(MeshKit.box(Vector3(1.4, 0.8, 0.05), accent if lit else Color("#37474f"), Vector3(0, 0.7, 0.09)))
			n.add_child(MeshKit.cylinder(0.04, 0.8, Color("#90a4ae"), Vector3(0.6, 1.6, 0), -1.0, 6))
		"workshop":
			var pal := MeshKit.cylinder(0.8, 0.12, Color("#ffe0b2") if lit else Color("#9e9e9e"), Vector3(0, 0.6, 0), -1.0, 20)
			pal.rotation_degrees = Vector3(70, 0, 0)
			n.add_child(pal)
			if lit:
				var dots := [Color("#e53935"), Color("#fdd835"), Color("#1e88e5"), Color("#43a047")]
				for i in 4:
					var a := TAU * float(i) / 4.0 + 0.4
					n.add_child(MeshKit.sphere(0.13, dots[i], Vector3(cos(a) * 0.45, 0.6 + sin(a) * 0.42, 0.25), 0.0, 8))
		_:
			n.add_child(MeshKit.sphere(0.5, accent))
	return n


func set_stage(new_stage: int, animate: bool = true) -> void:
	new_stage = clampi(new_stage, 0, 3)
	if new_stage == stage:
		return
	var was := stage
	stage = new_stage
	_rebuild_shell(stage >= 1)
	UiTheme.clear(_extras)
	if stage >= 2:
		var deco := Node3D.new()
		for side in [-1.0, 1.0]:
			deco.add_child(MeshKit.flower_patch(Vector3(side * 2.4, 0, 3.6), [Color("#ff6f91"), Color("#ffd54f"), Color("#ffffff")]))
			var pole := MeshKit.cylinder(0.05, 3.0, Color("#eceff1"), Vector3(side * 4.4, 1.5, 3.0), -1.0, 6)
			deco.add_child(pole)
			deco.add_child(MeshKit.box(Vector3(0.9, 0.55, 0.04), _color, Vector3(side * 4.4 + 0.47 * side, 2.7, 3.0)))
		_extras.add_child(MeshKit.bake(deco))
	if stage >= 3:
		var orn := _shell.get_node_or_null("Ornament")
		if orn:
			for ch in orn.get_children():
				if ch is MeshInstance3D:
					var m: StandardMaterial3D = (ch as MeshInstance3D).material_override
					ch.material_override = MeshKit.mat(m.albedo_color, 1.2)
		_extras.add_child(MeshKit.torus(0.9, 1.05, Color("#ffd54f"), Vector3(0, 7.0, -0.2), 1.5))
	_light.light_color = _color.lightened(0.4)
	_light.light_energy = [0.0, 0.6, 1.0, 1.6][stage]
	_stage_label.text = ["불 꺼짐", "복구 1단계", "복구 2단계", "완전 복구"][stage]
	if animate and was >= 0 and stage > was and not Settings.reduce_motion:
		var tw := create_tween()
		_shell.scale = Vector3(0.92, 0.92, 0.92)
		tw.tween_property(_shell, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


# ------------------------------------------------------------ interactable

func interact_point() -> Vector3:
	return global_position + _door_dir * 4.6


func interact_radius() -> float:
	return 2.6


func interact_info() -> Dictionary:
	return {"kind": "facility", "id": facility["id"], "label": "%s 들어가기" % facility["name"]}


func interact() -> void:
	EventBus.open_facility.emit(String(facility["id"]))
