class_name ProjectBoard
extends Node3D
## 프로젝트 게시판(확장 E4). 광장 서쪽에 서 있고, 누르면 프로젝트 게시판 창을 연다.
## 머리 위 표시: 시작할 수 있는 프로젝트가 있으면 "!", 진행 중이면 "?", 없으면 숨긴다.
## '마을 신문' 프로젝트를 끝내면 게시판에 마을 신문이 붙는다(T-E4-04 마을 결과물).

const NEWSPAPER := "b_newspaper"

var _mark: Label3D
var _paper: Node3D
var _t := 0.0


func setup(pos: Vector3) -> void:
	name = "ProjectBoard"
	position = pos
	var to_center := -pos
	to_center.y = 0
	rotation.y = atan2(to_center.x, to_center.z)   # 앞면이 광장을 본다
	add_to_group("interactable")


func _ready() -> void:
	var n := Node3D.new()
	for x in [-1.25, 1.25]:
		n.add_child(MeshKit.box(Vector3(0.2, 2.4, 0.2), Color("#5d7f4f"), Vector3(x, 1.2, 0)))
	n.add_child(MeshKit.box(Vector3(2.9, 1.7, 0.14), Color("#3f6b3a"), Vector3(0, 1.65, 0)))
	n.add_child(MeshKit.box(Vector3(2.65, 1.45, 0.04), Color("#f1ead2"), Vector3(0, 1.65, 0.08)))
	n.add_child(MeshKit.prism(Vector3(3.2, 0.5, 0.7), Color("#2e7d32"), Vector3(0, 2.7, 0)))
	# 단계 네 칸(준비·조사·만들기·발표)을 뜻하는 색 띠
	var cols := [Color("#ffd54f"), Color("#4fc3f7"), Color("#ff8a65"), Color("#81c784")]
	for i in cols.size():
		n.add_child(MeshKit.box(Vector3(0.55, 0.9, 0.02), cols[i], Vector3(-0.96 + i * 0.64, 1.6, 0.11)))
	add_child(BlockKit.bake_blocks(n))
	MeshKit.static_box(self, Vector3(2.9, 2.4, 0.4), Vector3(0, 1.2, 0))
	var label := MeshKit.text3d("프로젝트 게시판", 40, Color.WHITE, Color("#1b5e20"))
	label.add_to_group(TownWorld.NEAR_LABEL)
	label.position = Vector3(0, 3.65, 0)
	add_child(label)
	_mark = MeshKit.text3d("!", 64, Color("#ffd54f"), Color("#2b2b3a"))
	_mark.position = Vector3(0, 4.45, 0)
	add_child(_mark)
	refresh()


func _build_paper() -> void:
	var n := Node3D.new()
	n.add_child(MeshKit.box(Vector3(1.5, 1.1, 0.02), Color("#fafafa"), Vector3(0.45, 1.75, 0.14)))
	n.add_child(MeshKit.box(Vector3(1.3, 0.16, 0.01), Color("#37474f"), Vector3(0.45, 2.15, 0.155)))
	for i in 4:
		n.add_child(MeshKit.box(Vector3(0.6, 0.05, 0.01), Color("#90a4ae"), Vector3(0.12, 1.9 - i * 0.14, 0.155)))
	n.add_child(MeshKit.box(Vector3(0.55, 0.5, 0.01), Color("#ffcc80"), Vector3(0.82, 1.68, 0.155)))
	_paper = BlockKit.bake_blocks(n)
	_paper.name = "TownNewspaper"
	add_child(_paper)


func refresh() -> void:
	if _mark == null:
		return
	var mark := ""
	if Game.has_profile():
		if not Projects.active_ids().is_empty():
			mark = "?"
		elif not Projects.available_ids().is_empty():
			mark = "!"
	_mark.text = mark
	_mark.visible = mark != ""
	var paper := Game.has_profile() and Game.state.world.building_unlocked(NEWSPAPER)
	if paper and _paper == null:
		_build_paper()
	if _paper:
		_paper.visible = paper


func _process(delta: float) -> void:
	_t += delta
	if _mark and _mark.visible and not Settings.reduce_motion:
		_mark.position.y = 4.45 + sin(_t * 3.0) * 0.1


func interact_point() -> Vector3:
	return global_position + global_transform.basis.z * 1.0


func interact_radius() -> float:
	return 2.4


func interact_info() -> Dictionary:
	return {"kind": "board", "id": "projects", "label": "프로젝트 게시판 보기"}


func interact() -> void:
	EventBus.request_screen.emit("projects")
