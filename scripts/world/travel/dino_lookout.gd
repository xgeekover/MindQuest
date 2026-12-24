class_name DinoLookout
extends Node3D
## J2: 쥐라기 마을 가장자리 관찰대(PLAN_J §3). 나무 마루·난간·망원경과 "○○ 관찰대" 표지가 마을 밖 공룡 쪽을 본다.
## 누르면 그 공룡 이야기(DinoKit.FACTS)가 알림으로 뜨고, 처음 본 공룡은 "꼬마 공룡 박사" 업적에 센다(DinoCreature와 같은 길).
## 3.12.2: 누르면 카메라가 망원경처럼 그 공룡 쪽으로 가서 몸 전체를 몇 초 보여 준다(움직이면 바로 돌아온다).

var index := 0
var species := "brachio"
## 3.12.4: 이름표(겹치면 지역이 잠깐 숨긴다)
var tag: Label3D


func setup(i: int, pos: Vector3, p_species: String) -> void:
	index = i
	species = p_species
	name = "Lookout_%d" % i
	position = pos
	rotation.y = atan2(pos.x, pos.z)   # 앞(+z)이 마을 밖(공룡 쪽)을 본다
	add_to_group("interactable")


func _ready() -> void:
	var n := Node3D.new()
	var wood := Color("#9b7653")
	n.add_child(MeshKit.box(Vector3(3.2, 0.3, 2.4), wood, Vector3(0, 0.15, 0)))
	for k in 6:   # 마루 널
		n.add_child(MeshKit.box(Vector3(0.48, 0.04, 2.3), wood.lightened(0.08 * float(k % 2)), Vector3(-1.3 + 0.52 * float(k), 0.32, 0)))
	for sx in [-1.5, 1.5]:
		for sz in [-1.1, 1.1]:
			n.add_child(MeshKit.box(Vector3(0.14, 1.1, 0.14), wood.darkened(0.15), Vector3(sx, 0.85, sz)))
	n.add_child(MeshKit.box(Vector3(3.2, 0.1, 0.1), wood.darkened(0.1), Vector3(0, 1.35, 1.1)))
	for sx in [-1.5, 1.5]:
		n.add_child(MeshKit.box(Vector3(0.1, 0.1, 2.3), wood.darkened(0.1), Vector3(sx, 1.35, 0)))
	# 망원경(세발 받침 + 통)
	for k in 3:
		var a := TAU * float(k) / 3.0
		var leg := MeshKit.box(Vector3(0.05, 1.1, 0.05), Color("#5d4c40"), Vector3(sin(a) * 0.2, 0.85, 0.5 + cos(a) * 0.2))
		leg.rotation.x = cos(a) * 0.2
		leg.rotation.z = -sin(a) * 0.2
		n.add_child(leg)
	var tube := MeshKit.cylinder(0.08, 0.7, TimeMachineKit.BRASS, Vector3(0, 1.45, 0.6), 0.11, 10)
	tube.rotation.x = PI / 2.0 - 0.15
	n.add_child(tube)
	# 표지판(뒤쪽 마을 안을 보게)
	n.add_child(MeshKit.box(Vector3(0.12, 1.6, 0.12), wood.darkened(0.2), Vector3(-1.2, 0.8, -1.6)))
	n.add_child(MeshKit.box(Vector3(1.3, 0.55, 0.08), Color("#efe3c4"), Vector3(-1.2, 1.55, -1.6)))
	add_child(BlockKit.bake_blocks(n))
	MeshKit.static_box(self, Vector3(3.2, 0.4, 2.4), Vector3(0, 0.2, 0))
	var era := String(DinoKit.PERIOD.get(species, ""))
	tag = MeshKit.name_tag("%s 관찰대%s" % [String(DinoKit.NAMES.get(species, "공룡")), (" · " + era) if era != "" else ""], 32, Color.WHITE, Color("#8a4b2a") if species in DinoKit.CRETACEOUS else Color("#5d4c40"))
	tag.position = Vector3(0, 2.4, 0)
	add_child(tag)


func fact() -> String:
	return "%s: %s" % [String(DinoKit.NAMES.get(species, "공룡")), String(DinoKit.FACTS.get(species, ""))]


func interact_point() -> Vector3:
	return global_position


func interact_radius() -> float:
	return 2.8


func interact_info() -> Dictionary:
	return {"kind": "play", "id": "lookout", "label": "%s 관찰하기" % String(DinoKit.NAMES.get(species, "공룡"))}


func interact() -> void:
	EventBus.toast.emit(fact(), "info")
	var reg := get_parent()
	if reg and reg.has_method("watch"):
		reg.watch(species, global_position)   # 3.12.2: 망원경처럼 그 공룡을 잠깐 화면 가득 보여 준다
	Audio.play_sfx("pop", 0.7)
	if Game.has_profile() and not Game.read_only and TownTravel.mark("dino_town", "dino_" + species):
		Game.add_stat("dino_watch")
