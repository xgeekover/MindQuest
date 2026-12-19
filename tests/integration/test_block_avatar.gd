extends "res://tests/test_case.gd"
## 블록 캐릭터(그래픽 개편 V1, ADR-019). VT-01·02·04·07 일부.
## - 모든 머리 모양 × 아래옷·원피스 × 모자 조합이 오류 없이 만들어지고 구조·예산을 지킨다.
## - 2.1.0 세이브가 그대로 열리고, 새 키가 있는 세이브를 2.1.0이 저장해도 키가 남는다(실제 2.1.0이 만든 고정 파일).

const FIX := "res://tests/fixtures/saves"
const HATS := ["none", "hat_cap", "hat_beanie", "hat_flower", "hat_helmet", "hat_wizard", "hat_crown", "hat_grad"]
const ACCS := ["acc_glasses", "acc_ribbon", "acc_scarf", "acc_backpack", "acc_headphones", "acc_badge",
	"acc_hairpin", "acc_headband", "acc_headscarf", "acc_star_glasses", "acc_bowtie"]   # 뒤 다섯은 V2
const SHOES := ["none", "shoes_sneaker_red", "shoes_sneaker_blue", "shoes_boot", "shoes_rain", "shoes_star"]
const TRI_BUDGET := 6000          # VP-03(보통)
const DRAW_BUDGET := 9            # 몸통·얼굴·팔다리 4·그림자 + 빛나는 조각 여유

var _old_segs := 3


func before_all() -> void:
	_old_segs = BlockKit.segs
	BlockKit.apply_quality(1)


func after_all() -> void:
	BlockKit.segs = _old_segs


func _geoms(n: Node, out: Array = []) -> Array:
	if n is GeometryInstance3D:
		out.append(n)
	for ch in n.get_children():
		_geoms(ch, out)
	return out


func _tris(n: Node) -> int:
	var t := 0
	for g in _geoms(n):
		var mi := g as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s)
			t += ((a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if a[Mesh.ARRAY_INDEX] != null \
				else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return t


## 몸통 메시의 가장 높은 곳(모자 포함)
func _top_y(n: Node3D) -> float:
	var top := -INF
	for g in _geoms(n):
		var mi := g as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var xf := (n as Node3D).global_transform.affine_inverse() * mi.global_transform if n.is_inside_tree() else _local_xf(n, mi)
		var aabb: AABB = xf * mi.mesh.get_aabb()
		top = maxf(top, aabb.end.y)
	return top


func _local_xf(root: Node3D, n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _structure_ok(a: Node3D, label: String) -> void:
	var body := a.get_node_or_null("Body")
	ok(body != null, label + " Body")
	if body == null:
		return
	for n in ["Trunk", "LegL", "LegR", "ArmL", "ArmR"]:
		ok(body.has_node(n), "%s %s" % [label, n])
	ok(a.find_child("Face", true, false) != null, label + " 얼굴 판")


func test_all_hair_bottom_hat_combinations() -> void:
	var count := 0
	var max_tris := 0
	var max_draw := 0
	var max_top := 0.0
	var max_top_bare := 0.0
	var fails: Array = []
	var bottoms := [["pants", "none"], ["shorts", "none"], ["skirt", "none"], ["overalls", "none"],
		["pants", "dress"], ["pants", "jumpsuit"]]
	for hs in AvatarLook.HAIR_STYLES:
		for b in bottoms:
			for h in HATS:
				var av := {"hair_style": hs, "bottom_style": b[0], "onepiece": b[1], "hat": h}
				var a := AvatarBuilder.build(av)
				count += 1
				var g := _geoms(a).size()
				var t := _tris(a)
				var top := _top_y(a)
				max_tris = maxi(max_tris, t)
				max_draw = maxi(max_draw, g)
				max_top = maxf(max_top, top)
				if h == "none":
					max_top_bare = maxf(max_top_bare, top)
				if g > DRAW_BUDGET or t > TRI_BUDGET or a.get_node_or_null("Body/Trunk") == null:
					fails.append("%s/%s/%s/%s g%d t%d" % [hs, b[0], b[1], h, g, t])
				a.free()
	eq(count, 12 * 6 * 8, "조합 수")
	eq(fails, [], "모든 조합이 구조·예산 안(그리기 %d 이하, 삼각형 %d 이하)" % [DRAW_BUDGET, TRI_BUDGET])
	ok(max_top_bare < 2.05, "모자 없는 머리 맨 위가 마을 사람 이름표(2.05) 아래: %.2f" % max_top_bare)
	ok(max_top < 2.3, "모자 맨 위 2.3 아래(2.1.0 마법사 모자 약 2.2): %.2f" % max_top)
	print("  조합 %d개, 그리기 최대 %d, 삼각형 최대 %d, 높이 최대 %.2f" % [count, max_draw, max_tris, max_top])


func test_accessories_and_shoes_build() -> void:
	for acc in ACCS:
		for hs in AvatarLook.HAIR_STYLES:
			var a := AvatarBuilder.build({"accessory": acc, "hair_style": hs})
			_structure_ok(a, "%s+%s" % [acc, hs])
			a.free()
	# 장식 3칸을 함께
	var a2 := AvatarBuilder.build({"acc_head": "acc_ribbon", "acc_face": "acc_glasses", "acc_body": "acc_backpack"})
	_structure_ok(a2, "장식 3칸")
	ok(_geoms(a2).size() <= DRAW_BUDGET, "장식 3칸도 그리기 예산 안")
	a2.free()
	for s in SHOES:
		var a3 := AvatarBuilder.build({"shoes": s})
		var leg := a3.get_node("Body/LegL")
		ok(_geoms(leg).size() == 1, "신발은 다리와 함께 구움: " + s)
		a3.free()


func test_faces_and_marks() -> void:
	var mats := {}
	for e in AvatarLook.EYES:
		for m in AvatarLook.MOUTHS:
			var a := AvatarBuilder.build({"eyes": e, "mouth": m, "face_marks": "blush,lashes,freckles"})
			var face := a.find_child("Face", true, false) as MeshInstance3D
			ok(face != null and face.material_override is ShaderMaterial, "얼굴 셰이더 %s/%s" % [e, m])
			if face:
				var sm := face.material_override as ShaderMaterial
				ok(sm.get_shader_parameter("eyes_tex") != null, "눈 그림 " + e)
				ok(sm.get_shader_parameter("mouth_tex") != null, "입 그림 " + m)
				ok(sm.get_shader_parameter("lashes_tex") != null, "속눈썹 그림 " + e)
				eq(float(sm.get_shader_parameter("use_freckles")), 1.0)
				mats[sm] = true
			a.free()
	eq(mats.size(), 36, "조합마다 재질 하나(같은 조합은 공유)")
	var a1 := AvatarBuilder.build({"eyes": "big"})
	var a2 := AvatarBuilder.build({"eyes": "big"})
	eq((a1.find_child("Face", true, false) as MeshInstance3D).material_override,
		(a2.find_child("Face", true, false) as MeshInstance3D).material_override, "같은 얼굴은 재질 공유")
	a1.free()
	a2.free()
	# 얼굴 그림은 밉맵을 갖고 들어온다(멀리서 지글거리지 않게, VR-02)
	var tex: Texture2D = load("res://assets/faces/eyes_round.png")
	ok(tex != null and tex.get_image().has_mipmaps(), "얼굴 그림 밉맵")


func test_walk_pose_and_quality_levels() -> void:
	var a := AvatarBuilder.build({"hair_style": "long", "onepiece": "dress"})
	var body := a.get_node("Body") as Node3D
	AvatarBuilder.pose_walk(body, PI * 0.5, 1.0)
	ok(absf((body.get_node("LegL") as Node3D).rotation.x) > 0.3, "걷기 자세가 다리를 돌림")
	ok(body.position.y > 0.0, "걸을 때 들썩임")
	a.free()
	var tris := []
	for q in [0, 1, 2]:
		BlockKit.apply_quality(q)
		var b := AvatarBuilder.build({"hair_style": "curly"})
		tris.append(_tris(b))
		b.free()
	BlockKit.apply_quality(1)
	ok(tris[0] < tris[1] and tris[1] < tris[2], "품질 낮음 < 보통 < 높음 삼각형: %s" % [tris])
	ok(int(tris[0]) <= 3000, "낮음은 가볍다 %d" % tris[0])


func test_classic_builder_still_available() -> void:
	AvatarBuilder.use_classic = true
	var a := AvatarBuilder.build({})
	ok(a.find_child("Face", true, false) == null, "옛 모양(얼굴 판 없음)으로 되돌릴 수 있음")
	_structure_ok_classic(a)
	a.free()
	AvatarBuilder.use_classic = false


func _structure_ok_classic(a: Node3D) -> void:
	for n in ["Body/Trunk", "Body/LegL", "Body/ArmR"]:
		ok(a.has_node(n), "옛 구조 " + n)


func test_npc_avatars_are_varied() -> void:
	var styles := {}
	var skins := {}
	var dresses := 0
	for i in 60:
		var av := BlockAvatarBuilder.npc_avatar(i * 7919 + 13, "#4f8ef7")
		styles[av["hair_style"]] = true
		skins[av["skin"]] = true
		if av["onepiece"] == "dress" or av["bottom_style"] == "skirt":
			dresses += 1
		eq(BlockAvatarBuilder.npc_avatar(i * 7919 + 13, "#4f8ef7"), av, "같은 사람은 같은 모습")
	ok(styles.size() >= 10, "마을 사람 머리 모양 %d종" % styles.size())
	ok(skins.size() >= 6, "마을 사람 피부 %d색" % skins.size())
	ok(dresses >= 10, "치마·원피스도 나옴 %d" % dresses)


# ---------------------------------------------------------------- 저장 호환(VT-01·02)

func _fixture(name: String) -> Dictionary:
	return JsonUtil.normalize(JSON.parse_string(FileAccess.get_file_as_string("%s/%s.json" % [FIX, name])))


func test_210_save_looks_the_same_kind() -> void:
	for name in ["v2_200_mid", "v2_adventure_partial"]:
		var d := _fixture(name)
		var av: Dictionary = d["avatar"]
		ok(not av.has("hair_style"), name + " 은 새 키가 없는 옛 세이브")
		var look := AvatarLook.resolve(av, BlockAvatarBuilder.legacy_slot(av))
		eq(look["skin"], String(av["skin"]), name + " 피부")
		eq(look["hair"], String(av["hair"]), name + " 머리색")
		eq(look["outfit"], String(av["outfit"]), name + " 옷색")
		eq(look["hat"], String(av.get("hat", "none")), name + " 모자")
		eq(look["hair_style"], "short", name + " 짧은 머리")
		var a := AvatarBuilder.build(av)
		ok(a.has_node("Body/Trunk"), name + " 새 모양으로 만들어짐")
		a.free()


func test_new_keys_survive_210_save() -> void:
	# v2_look_v1_after_210.json은 실제 2.1.0(a6cd3cc)이 v2_look_v1.json을 읽고 코인·머리색을 바꿔 저장한 파일이다.
	var before := _fixture("v2_look_v1")
	var after := _fixture("v2_look_v1_after_210")
	eq(String(after["app"]["written_by"]), "2.1.0", "2.1.0이 쓴 파일")
	for k in AvatarLook.DEFAULTS.keys():
		eq(after["avatar"].get(k), before["avatar"].get(k), "2.1.0 저장 뒤에도 남음: " + k)
	eq(String(after["avatar"]["hair"]), "#1f1f1f", "2.1.0이 바꾼 머리색")
	eq(int(after["profile"]["coins"]), int(before["profile"]["coins"]) + 5, "2.1.0이 준 코인")
	# 지금 버전이 그 파일을 읽어 그 모습 그대로 만든다
	var look := AvatarLook.resolve(after["avatar"], BlockAvatarBuilder.legacy_slot(after["avatar"]))
	eq(look["hair_style"], "pigtails")
	eq(look["acc_head"], "acc_ribbon")
	eq(look["bottom_style"], "skirt")
	ok(SaveSchema.validate(after).is_empty(), "지금 검증 통과 %s" % [SaveSchema.validate(after)])


# ---------------------------------------------------------------- 옷장 규칙(Character)

func test_wardrobe_rules_for_new_keys() -> void:
	var old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_block_avatar")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	ok(Game.new_profile(1, "블록", 2, {}), "새 프로필")
	# 무료 부품은 누구나, 성별 구분 없이 고를 수 있다
	for k in ["hair_style", "top_style", "bottom_style", "onepiece", "eyes", "brows", "mouth"]:
		for v in AvatarLook.CHOICES[k]:
			ok(Character.can_wear(k, String(v)), "%s=%s 고를 수 있음" % [k, v])
	ok(Character.can_wear("skin", "#4f3222"), "새 피부색")
	ok(not Character.can_wear("hair_style", "nope"), "모르는 머리 모양은 안 됨")
	# 장식 칸: 가진 물건이고 칸이 맞아야 한다
	ok(not Character.can_wear("acc_face", "acc_glasses"), "안 가진 안경")
	Game.add_item("acc_glasses")
	ok(Character.can_wear("acc_face", "acc_glasses"), "가진 안경은 얼굴 칸")
	ok(not Character.can_wear("acc_head", "acc_glasses"), "안경은 머리 칸이 아님")
	ok(Character.can_wear("acc_body", "none"))
	# 세트에 새 키가 함께 담기고 입힌다
	Game.set_avatar_value("hair_style", "buns")
	Game.set_avatar_value("onepiece", "dress")
	Game.set_avatar_value("acc_face", "acc_glasses")
	ok(Character.save_set(0), "세트 담기")
	eq(String(Character.get_set(0)["hair_style"]), "buns", "세트에 머리 모양")
	Game.set_avatar_value("hair_style", "short")
	Game.set_avatar_value("onepiece", "none")
	Game.set_avatar_value("acc_face", "none")
	ok(Character.wear_set(0), "세트 입기")
	eq(String(Game.avatar()["hair_style"]), "buns")
	eq(String(Game.avatar()["onepiece"]), "dress")
	eq(String(Game.avatar()["acc_face"]), "acc_glasses")
	ok(Game.save_now(), "저장")
	Game.unload()
	ok(Game.load_profile(1), "다시 열기")
	eq(String(Game.avatar()["hair_style"]), "buns", "새 키 저장됨")
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = old_repo


func test_settings_quality_applies() -> void:
	var old_q := Settings.graphics_quality
	var tree := Engine.get_main_loop() as SceneTree
	for q in [0, 1, 2]:
		Settings.graphics_quality = q
		Settings.apply_quality()
		eq(BlockKit.segs, int(BlockKit.SEGS_BY_QUALITY[q]), "품질 %d 나눔" % q)
		eq(tree.root.msaa_3d, Settings.QUALITY_MSAA[q], "품질 %d 안티에일리어싱" % q)
	Settings.graphics_quality = old_q
	Settings.apply_quality()
	eq(Settings.QUALITY_MSAA[1], Viewport.MSAA_4X, "보통은 4배(OD-V03 A)")
	eq(CameraRig.ZOOM_DEFAULT, 14.0, "기본 확대 14(OD-V02 A)")
	eq(CameraRig.ZOOM_MIN, 8.0)
	eq(CameraRig.ZOOM_MAX, 30.0)
