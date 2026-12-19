class_name ItemThumbStudio
extends Node
## 상점 카드용 아이템 미리보기 그림을 만든다(품질 점검 2026-12-16: 예전엔 글자 동그라미만 보여 무엇을 사는지 알기 어려웠다).
## 화면 밖 SubViewport에 실제 게임 모델(모자는 내 캐릭터 머리 위, 옷·머리색은 내 캐릭터, 펫·장식은 그 모델)을
## 한 번 그려 그림으로 저장한다. 한 번에 하나씩 차례로 그리고 결과는 캐시해 둔다.
## 그림을 만들지 못하는 환경(헤드리스 테스트 등)에서는 카드가 글자 동그라미를 그대로 보여 준다.

signal thumb_ready(key: String, tex: Texture2D)

## V2(VR-06): 그림을 2배 크기로 굽는다(1.x·2.x는 160). FHD에서 카드 그림이 흐리지 않게.
const SIZE := 256
## 그림들을 큰 그림판(페이지) 한 장에 모아 둔다. 카드마다 다른 그림을 쓰면 그림마다 따로 그려져
## 상점 한 칸에 그림 수만큼 드로우콜이 늘었다(E6 R-15). 같은 페이지 그림은 한 번에 그려진다.
const PAGE := 2048
const PER_ROW := PAGE / SIZE

static var _cache := {}
static var _pages: Array = []
var _queue: Array = []
var _busy := false


static func studio(tree: SceneTree) -> ItemThumbStudio:
	var s := tree.root.get_node_or_null("ItemThumbStudio") as ItemThumbStudio
	if s == null:
		s = ItemThumbStudio.new()
		s.name = "ItemThumbStudio"
		tree.root.add_child(s)
	return s


static func can_render() -> bool:
	return DisplayServer.get_name() != "headless"


## 같은 아이템이라도 내 캐릭터 모습이 바뀌면 다시 그린다.
static func key_for(it: Dictionary) -> String:
	var k := String(it.get("kind", ""))
	if k == "_look":
		return String(it["id"])
	if k in ["hat", "outfit", "hair", "accessory", "shoes", "pattern"]:
		var av := _base_avatar()
		return "%s|%s|%s|%s|%s" % [it["id"], av.get("skin", ""), av.get("hair", ""), av.get("outfit", ""), av.get("hair_style", "")]
	return String(it["id"])


static func cached(it: Dictionary) -> Texture2D:
	return _cache.get(key_for(it), null)


static func _base_avatar() -> Dictionary:
	var av: Dictionary = Game.avatar().duplicate() if Game.has_profile() else {}
	av["hat"] = "none"
	av["pet"] = "none"
	av["accessory"] = "none"
	av["shoes"] = "none"
	for k in ["acc_head", "acc_face", "acc_body", "pattern"]:   # V2: 장식 3칸·무늬도 비운다(보여 줄 물건만 입힘)
		av[k] = "none"
	return av


## V2 꾸미기 화면: 아이템이 아닌 모습(머리 모양·옷 모양·추천 모양) 그림을 같은 방법으로 만든다.
## frame: "head"(머리만 크게) · "body"(몸 전체) · "lower"(아래옷). 그림 색은 고정이라 캐시가 늘지 않는다.
func request_look(key: String, avatar: Dictionary, frame: String = "body") -> void:
	request({"id": key, "kind": "_look", "avatar": avatar, "frame": frame})


static func cached_key(key: String) -> Texture2D:
	return _cache.get(key, null)


func request(it: Dictionary) -> void:
	if not can_render():
		return
	var key := key_for(it)
	if _cache.has(key):
		return
	for q in _queue:
		if String(q[0]) == key:
			return
	_queue.append([key, it])
	if not _busy:
		_pump()


func _pump() -> void:
	_busy = true
	while not _queue.is_empty():
		var q: Array = _queue.pop_front()
		var tex: Texture2D = await _render(q[1])
		if tex:
			_cache[String(q[0])] = tex
			thumb_ready.emit(String(q[0]), tex)
	_busy = false


func _model(it: Dictionary) -> Node3D:
	var p: Dictionary = it.get("params", {})
	match String(it.get("kind", "")):
		"_look":
			return AvatarBuilder.build(it["avatar"])
		"hat", "accessory", "shoes", "pattern":
			var av := _base_avatar()
			av[String(it["kind"])] = String(it["id"])
			return AvatarBuilder.build(av)
		"outfit", "hair":
			var av := _base_avatar()
			av[String(it["kind"])] = String(p.get("color", ""))
			return AvatarBuilder.build(av)
		"pet":
			return AvatarBuilder.pet_model(String(it["id"]))
		"tool":
			return AvatarBuilder.tool_model(String(p.get("model", "")), Color(String(p.get("color", "#bdbdbd"))))
		"decor":
			return MeshKit.decor_model(String(p.get("model", "")))
		"furniture", "floor":
			return HomeKit.model(it)
	return null


func _render(it: Dictionary) -> Texture2D:
	var model := _model(it)
	if model == null:
		return null
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	vp.add_child(model)
	_strip_shadows(model)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_energy = 1.1
	vp.add_child(sun)
	var cam := Camera3D.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.55
	cam.environment = env
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	var box := _bounds(model)
	var kind := String(it.get("kind", ""))
	if kind in ["hat", "hair"]:
		# 머리 부분만 크게
		var bottom := 0.95
		box = AABB(Vector3(box.position.x, bottom, box.position.z), Vector3(box.size.x, maxf(0.5, box.end.y - bottom), box.size.z))
		box = AABB(Vector3(-0.42, box.position.y, -0.42), Vector3(0.84, box.size.y, 0.84))
	elif kind == "shoes":
		box = AABB(Vector3(-0.36, -0.02, -0.3), Vector3(0.72, 0.42, 0.6))   # 발 부분만
	elif kind == "_look" and String(it.get("frame", "")) == "head":
		box = AABB(Vector3(-0.46, 1.0, -0.46), Vector3(0.92, 0.92, 0.92))
	elif kind == "_look" and String(it.get("frame", "")) == "upper":
		box = AABB(Vector3(-0.45, 0.45, -0.45), Vector3(0.9, 1.3, 0.9))
	elif kind == "_look" and String(it.get("frame", "")) == "lower":
		box = AABB(Vector3(-0.42, 0.0, -0.42), Vector3(0.84, 0.95, 0.84))
	elif kind == "pattern":
		box = AABB(Vector3(-0.42, 0.45, -0.42), Vector3(0.84, 0.75, 0.84))
	elif kind == "accessory":
		box = AABB(Vector3(-0.5, 0.55, -0.5), Vector3(1.0, 1.2, 1.0))     # 몸 위쪽(가방은 뒤라 조금 넓게)
	var center := box.get_center()
	var dir := Vector3(0.55, 0.45, 1.0).normalized()
	cam.position = center + dir * 12.0
	cam.look_at(center, Vector3.UP)
	cam.size = maxf(box.size.y, maxf(box.size.x, box.size.z)) * 1.25
	cam.near = 0.1
	cam.far = 40.0
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var tex: Texture2D = null
	var img := vp.get_texture().get_image()
	if img and not img.is_empty():
		tex = _pack(img)
	vp.queue_free()
	return tex


## 그림 하나를 페이지의 빈 칸에 붙이고, 그 칸만 가리키는 그림을 돌려준다.
static func _pack(img: Image) -> Texture2D:
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	if _pages.is_empty() or int(_pages[-1]["used"]) >= PER_ROW * PER_ROW:
		var page_img := Image.create_empty(PAGE, PAGE, false, Image.FORMAT_RGBA8)
		_pages.append({"img": page_img, "tex": ImageTexture.create_from_image(page_img), "used": 0})
	var pg: Dictionary = _pages[-1]
	var i := int(pg["used"])
	pg["used"] = i + 1
	var at := Vector2i((i % PER_ROW) * SIZE, (i / PER_ROW) * SIZE)
	var page_img: Image = pg["img"]
	page_img.blit_rect(img, Rect2i(Vector2i.ZERO, Vector2i(SIZE, SIZE)), at)
	(pg["tex"] as ImageTexture).update(page_img)
	var a := AtlasTexture.new()
	a.atlas = pg["tex"]
	# 가장자리 1px을 빼서 옆 칸 그림이 번져 보이지 않게 한다(V2, 2배 그림에서 위쪽에 가는 선이 보였다).
	a.region = Rect2(Vector2(at) + Vector2.ONE, Vector2(SIZE - 2, SIZE - 2))
	return a


static func page_count() -> int:
	return _pages.size()


func _strip_shadows(n: Node) -> void:
	for ch in n.get_children():
		if ch is MeshInstance3D and (ch as MeshInstance3D).material_override is StandardMaterial3D:
			var m := (ch as MeshInstance3D).material_override as StandardMaterial3D
			if m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
				ch.visible = false   # 발밑 그림자는 미리보기에서 뺀다
		_strip_shadows(ch)


## 모델 전체를 감싸는 상자(모델 기준 좌표).
func _bounds(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for gi in _geoms(root, []):
		if not (gi as Node3D).visible:
			continue
		var xf := root.global_transform.affine_inverse() * (gi as Node3D).global_transform
		var b: AABB = xf * (gi as VisualInstance3D).get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out if not first else AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE)


func _geoms(n: Node, acc: Array) -> Array:
	for ch in n.get_children():
		if ch is GeometryInstance3D:
			acc.append(ch)
		_geoms(ch, acc)
	return acc
