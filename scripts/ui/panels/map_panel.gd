class_name MapPanel
extends ModalPanel
## 마을 지도(E6 탐험 도구 '마을 지도'). 마을을 위에서 본 그림: 광장·길·배움터·내 집과 지금 내 자리.
## 데리고 다니는 펫과 가 본 배움터에는 발자국 표시를 붙인다. 보기만 하고 이동은 하지 않는다.
## 탐험 지역(E7)으로 가는 길 입구도 그린다. 아직 닫힌 길에는 열리는 발전 단계를 적는다.


func _ready() -> void:
	title_text = "마을 지도"
	super._ready()


func _build() -> void:
	var pid := Character.current_pet()
	var tip := "위쪽이 수학 아카데미, 아래쪽이 지식 도서관이에요. 빨간 점이 지금 내 자리예요."
	if pid != "":
		tip += " '펫과 와 본 곳'은 %s 함께 가 본 곳이에요." % Josa.wa(String(Content.item(pid).get("name", "펫")))
	var t := UiTheme.label(tip, -2, "ink_soft")
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(t)
	var view := MapView.new()
	view.pet_places = Character.pet_record(pid)["places"] if pid != "" else {}
	var me = get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	view.me = Vector2(me.global_position.x, me.global_position.z) if me is Node3D else Vector2(0, 6)
	# 지도는 바뀌지 않는 그림이라 작은 화면에 한 번만 그려 두고 그 그림만 보여 준다.
	# 도형·글씨를 매 프레임 따로 그리면 드로우콜이 80개쯤 늘어(R-15 300 한도) 이렇게 묶었다.
	var vp := SubViewport.new()
	vp.size = Vector2i(MapView.SIZE)
	vp.disable_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.add_child(view)
	# SubViewportContainer는 SubViewport를 '항상 그리기'로 바꾸므로 TextureRect로 보여 준다.
	var holder := TextureRect.new()
	holder.custom_minimum_size = MapView.SIZE
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(vp)
	holder.texture = vp.get_texture()
	var c := CenterContainer.new()
	c.add_child(holder)
	body.add_child(c)


class MapView extends Control:
	const SIZE := Vector2(940, 440)
	const WORLD_MIN := Vector2(-27, -27)
	const WORLD_MAX := Vector2(33, 27)
	const HOME := Vector2(28.0, 1.5)
	var pet_places := {}
	var me := Vector2.ZERO

	func _ready() -> void:
		custom_minimum_size = SIZE
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		for f in Content.core_facilities():
			var p: Array = f.get("pos", [0, 0])
			var at := _to_map(Vector2(float(p[0]), float(p[1])))
			var name_l := _tag(String(f["name"]), at + Vector2(0, 26))
			if pet_places.has(String(f["id"])):
				name_l.text += "\n펫과 와 본 곳"
		_tag("광장", _to_map(Vector2.ZERO) + Vector2(0, 30))
		_tag("내 집", _to_map(HOME) + Vector2(0, 26))
		if pet_places.has("region:home"):
			_tag("펫과 와 본 곳", _to_map(HOME) + Vector2(0, 50))
		for r in Content.regions():
			var rid := String(r["id"])
			var g := _gate(rid)
			var txt := "%s 길" % r.get("name", rid)
			if not Explore.is_open(rid):
				txt += "\n발전 %d단계에 열려요" % int(r.get("unlock", {}).get("n", 1))
			# 위쪽 입구는 아래에, 아래쪽 입구는 다른 이름과 겹치지 않게 오른쪽 아래에 적는다.
			_tag(txt, _to_map(g) + (Vector2(0, 18) if g.y < 0 else Vector2(112, 4)))
		_tag("나", _to_map(me) + Vector2(0, -30))

	static func _gate(rid: String) -> Vector2:
		var g: Array = Content.region(rid).get("town_gate", [0, 0])
		return Vector2(float(g[0]), float(g[1]))

	func _tag(text: String, center: Vector2) -> Label:
		var l := UiTheme.label(text, -4, "ink", "bold")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size = Vector2(200, 50)
		l.position = center - Vector2(100, 0)
		add_child(l)
		return l

	func _to_map(w: Vector2) -> Vector2:
		var k := (w - WORLD_MIN) / (WORLD_MAX - WORLD_MIN)
		return Vector2(lerpf(30, SIZE.x - 30, k.x), lerpf(24, SIZE.y - 40, k.y))

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, SIZE), Color("#f7efd9"))
		draw_rect(Rect2(Vector2.ZERO, SIZE), Color("#bfa77a"), false, 3.0)
		var road := Color("#d8c39a")
		var o := _to_map(Vector2.ZERO)
		for f in Content.core_facilities():
			var p: Array = f.get("pos", [0, 0])
			draw_line(o, _to_map(Vector2(float(p[0]), float(p[1]))), road, 14.0)
		draw_line(o, _to_map(HOME), road, 14.0)
		for r in Content.regions():
			draw_line(o, _to_map(_gate(String(r["id"]))), road, 10.0)
		draw_circle(o, 30, Color("#e9dcc0"))
		draw_circle(o, 12, Color("#64b5f6"))
		for f in Content.core_facilities():
			var p: Array = f.get("pos", [0, 0])
			var at := _to_map(Vector2(float(p[0]), float(p[1])))
			draw_circle(at, 22, Color(String(f.get("color", "#888888"))))
			draw_circle(at, 22, Color("#2b2b3a"), false, 2.0)
		var h := _to_map(HOME)
		draw_rect(Rect2(h - Vector2(18, 16), Vector2(36, 32)), Color("#ffb74d"))
		draw_rect(Rect2(h - Vector2(18, 16), Vector2(36, 32)), Color("#2b2b3a"), false, 2.0)
		for r in Content.regions():
			var rid := String(r["id"])
			var at := _to_map(_gate(rid))
			var col := Color("#66bb6a") if String(r.get("theme", "forest")) == "forest" else Color("#4fc3f7")
			if not Explore.is_open(rid):
				col = col.lerp(Color("#bdbdbd"), 0.6)
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -16), at + Vector2(16, 12), at + Vector2(-16, 12)]), col)
			draw_polyline(PackedVector2Array([at + Vector2(0, -16), at + Vector2(16, 12), at + Vector2(-16, 12), at + Vector2(0, -16)]), Color("#2b2b3a"), 2.0)
		var m := _to_map(me)
		draw_circle(m, 11, Color.WHITE)
		draw_circle(m, 8, Color("#e53935"))
