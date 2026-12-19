class_name GalleryBoard
extends Node3D
## 마을 작품 게시판(확장 E5, T-E5-05). 보관함에서 '마을에 걸기'를 고른 그림·플립북 첫 장을
## 3장까지 붙여 보여 준다. 누르면 작품 보관함을 연다. 이름 등 개인 정보는 붙이지 않는다.

const SLOTS := 3
const PIC := Vector2i(120, 88)
var _pics: Array = []   # MeshInstance3D
var _empty: Label3D


func setup(pos: Vector3) -> void:
	name = "GalleryBoard"
	position = pos
	# 기본 카메라(남동쪽 위에서 내려다봄) 쪽으로 앞면을 돌려, 마을에 들어서면 걸린 그림이 바로 보이게 한다.
	rotation.y = atan2(1.0, 1.0)
	add_to_group("interactable")


func _ready() -> void:
	var n := Node3D.new()
	for x in [-1.45, 1.45]:
		n.add_child(MeshKit.box(Vector3(0.2, 2.4, 0.2), Color("#8d6e63"), Vector3(x, 1.2, 0)))
	n.add_child(MeshKit.box(Vector3(3.3, 1.5, 0.14), Color("#6d4c41"), Vector3(0, 1.65, 0)))
	n.add_child(MeshKit.box(Vector3(3.05, 1.28, 0.04), Color("#ffe0b2"), Vector3(0, 1.65, 0.08)))
	n.add_child(MeshKit.prism(Vector3(3.6, 0.45, 0.7), Color("#ef6c00"), Vector3(0, 2.62, 0)))
	add_child(BlockKit.bake_blocks(n))
	MeshKit.static_box(self, Vector3(3.3, 2.4, 0.4), Vector3(0, 1.2, 0))
	var label := MeshKit.text3d("우리 작품 게시판", 40, Color.WHITE, Color("#bf360c"))
	label.add_to_group(TownWorld.NEAR_LABEL)
	label.position = Vector3(0, 3.5, 0)
	add_child(label)
	_empty = MeshKit.text3d("작품을 걸어 주세요", 30, Color("#6d4c41"), Color("#fff8e1"))
	_empty.position = Vector3(0, 1.65, 0.12)
	add_child(_empty)
	for i in SLOTS:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.86, 0.63)
		q.mesh = qm
		q.position = Vector3(-1.0 + i * 1.0, 1.65, 0.11)
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.visible = false
		add_child(q)
		_pics.append(q)
	EventBus.gallery_changed.connect(refresh)
	EventBus.creations_changed.connect(refresh)
	EventBus.profile_loaded.connect(refresh)
	refresh()


func refresh() -> void:
	if _pics.is_empty():
		return
	var ids: Array = Studio.gallery_ids() if Game.has_profile() else []
	var shown := 0
	for i in SLOTS:
		var q: MeshInstance3D = _pics[i]
		q.visible = false
		if i >= ids.size():
			continue
		var res := Studio.load_creation(String(ids[i]))
		if not res["ok"]:
			continue
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = CreationRender.texture(res["data"], PIC)
		q.material_override = mat
		q.visible = true
		shown += 1
	_empty.visible = shown == 0


func interact_point() -> Vector3:
	return global_position + global_transform.basis.z * 1.2


func interact_radius() -> float:
	return 2.6


func interact_info() -> Dictionary:
	return {"kind": "gallery", "id": "gallery", "label": "작품 보관함 열기"}


func interact() -> void:
	EventBus.request_screen.emit("creations")
