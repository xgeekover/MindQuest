class_name ItemIcon
extends Control
## X3: 물건 그림 한 칸(가방·상점·블록 가게가 함께 쓴다).
## 3D로 찍은 그림(ItemThumbStudio, 실제 게임 모델)을 쓰고, 그림이 오기 전이나 만들 수 없을 때는
## 코드로 그린 2D 그림(ItemArt)을 보인다. 글자만 보이는 칸이 없게 한다.
## 블록은 3D로 찍지 않고 늘 2D 정육면체로 그린다(블록 색 표에서 바로).

## 그림을 누르면(연결한 곳이 있을 때만 누를 수 있다)
signal clicked

var item: Dictionary = {}
var block_id := ""
var art_kind := ""            # "fly" 같은 아이템이 아닌 그림
var art_color := Color.WHITE  # X4 창 아이콘의 강조색
var tex: Texture2D          # 3D로 찍은 그림
var art_tex: Texture2D      # 그림판에 모아 둔 2D 그림
var key := ""
var art_key := ""
var frame_color := Color(0, 0, 0, 0)
var use_thumb := true
## 2D 그림판 그림은 화면 밖 2D 그리기 결과라 색에 투명도가 미리 곱해져 있다(X3 리뷰에서 확인: 흰색 50% → 0.5,0.5,0.5,0.5).
## 그 그림을 그릴 때만 미리 곱한 투명도 섞기를 쓴다. 한 재료를 함께 써서 그림끼리 한 번에 그려진다.
static var _premult: CanvasItemMaterial


static func for_item(it: Dictionary, px: float = 84.0, thumb: bool = true) -> ItemIcon:
	var n := ItemIcon.new()
	n.item = it
	n.use_thumb = thumb
	n.custom_minimum_size = Vector2(px, px)
	n.tooltip_text = String(it.get("name", ""))
	return n


## X4: 주민 얼굴 그림(3D, 못 그리면 사람 아이콘을 주민 색으로)
static func for_npc(npc: Dictionary, px: float = 112.0) -> ItemIcon:
	var n := ItemIcon.new()
	n.item = {"id": "npc|" + String(npc.get("id", "")), "kind": "_npc", "npc": npc, "name": String(npc.get("name", ""))}
	n.custom_minimum_size = Vector2(px, px)
	n.tooltip_text = String(npc.get("name", ""))
	return n


static func for_block(id: String, px: float = 64.0) -> ItemIcon:
	var n := ItemIcon.new()
	n.block_id = id
	n.custom_minimum_size = Vector2(px, px)
	n.tooltip_text = String(Content.block_types().def(id).get("name", id))
	return n


static func for_art(kind: String, px: float = 64.0, color: Color = Color.WHITE) -> ItemIcon:
	var n := ItemIcon.new()
	n.art_kind = kind
	n.art_color = color
	n.custom_minimum_size = Vector2(px, px)
	return n


func _ready() -> void:
	# 누를 곳이 연결되어 있으면 눌림을 받고(이름 풍선도 뜸), 아니면 아래 버튼이 받게 지나가게 한다
	mouse_filter = Control.MOUSE_FILTER_STOP if clicked.get_connections().size() > 0 else Control.MOUSE_FILTER_IGNORE
	var spec := art_spec()
	art_key = "%s|%s|%s|%s" % [spec["kind"], spec["model"], (spec["color"] as Color).to_html(), (spec["color2"] as Color).to_html()]
	if not item.is_empty() and use_thumb:
		key = ItemThumbStudio.key_for(item)
		tex = ItemThumbStudio.cached(item)
		if tex == null and ItemThumbStudio.can_render() and not ItemThumbStudio.failed(key):
			var st := ItemThumbStudio.studio(get_tree())
			st.thumb_ready.connect(_on_ready)
			st.request(item)
	if tex == null:
		art_tex = ItemArtStudio.cached(art_key)
		if art_tex == null and ItemArtStudio.can_render() and not ItemArtStudio.failed(art_key):
			var ast := ItemArtStudio.studio(get_tree())
			ast.art_ready.connect(_on_art)
			ast.request(art_key, spec)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit()
		accept_event()


func _on_ready(k: String, t: Texture2D) -> void:
	if k == key:
		tex = t
		queue_redraw()


func _on_art(k: String, t: Texture2D) -> void:
	if k == art_key:
		art_tex = t
		queue_redraw()


## 2D 그림에 쓸 종류·모델·색
func art_spec() -> Dictionary:
	if block_id != "":
		var t := Content.block_types()
		var num := t.num_of(block_id)
		var side: Color = t.color[num] if num > 0 else Color("#bdbdbd")
		var top: Color = t.top_color[num] if num > 0 else side.lightened(0.2)
		if num > 0 and t.transparent[num] == 1:
			side.a = 0.75
			top.a = 0.75
		return {"kind": "block", "model": "", "color": side, "color2": top}
	if art_kind != "":
		return {"kind": art_kind, "model": "", "color": art_color, "color2": Color.WHITE}
	if String(item.get("kind", "")) == "_npc":
		var npc: Dictionary = item["npc"]
		return {"kind": "chat" if String(npc.get("kind", "")) == "robot" else "quest_npc", "model": "",
			"color": Color(String(npc.get("color", "#888888"))), "color2": Color.WHITE}
	var p: Dictionary = item.get("params", {})
	return {"kind": String(item.get("kind", "")), "model": String(p.get("model", "")),
		"color": Color(String(p.get("color", "#bdbdbd"))), "color2": Color.WHITE}


## 지금 3D 그림을 쓰는가(시험용)
func has_thumb() -> bool:
	return tex != null


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if tex != null:
		if material != null:
			material = null
		draw_texture_rect(tex, r, false)
		return
	if art_tex != null:
		if _premult == null:
			_premult = CanvasItemMaterial.new()
			_premult.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
		if material != _premult:
			material = _premult
		draw_texture_rect(art_tex, r, false)
		return
	if material != null:
		material = null
	# 그림판 그림이 오기 전·만들 수 없을 때: 바로 도형으로 그린다
	var spec := art_spec()
	var pad := minf(size.x, size.y) * 0.04
	ItemArt.draw(self, r.grow(-pad), String(spec["kind"]), String(spec["model"]), spec["color"], spec["color2"])
