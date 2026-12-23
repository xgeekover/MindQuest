class_name MapCanvas
extends Control
## 지역 지도 그림(N1). 작은 지도(mini, 내 자리 가운데)와 큰 지도(full, 지역 전체 + 이름표)를 같은 코드로 그린다.
## 지역이 주는 info(RegionBase.minimap_info):
##   title: String, bounds: Rect2(땅 x·z), tex: Texture2D(bounds 전체 바탕 그림), bg: Color(바깥), span: float(작은 지도 폭에 보이는 칸 수)
##   points: [{pos: Vector2, icon: String, color: Color, label: String, dim: bool, goal: bool}]
## 지도는 카메라와 같은 방향으로 돈다(MinimapMath). 그리기는 같은 종류끼리 모아 드로우콜을 아낀다:
##   바탕 그림 한 장 → 모든 표시(다각형) → 이름표(큰 지도만, Label 노드).

const ICONS := ["facility", "plaza", "gate", "home", "board", "hut", "lantern", "chest", "card", "door", "enemy", "marker", "start"]
const OUTLINE := Color("#2b2b3a")
const GOAL := Color("#ffd23f")
const ME := Color("#e53935")

var mode := "mini"          # "mini" | "full"
var info: Dictionary = {}
var yaw := 0.0
var me := Vector2.ZERO       # 내 자리(땅)
var me_face := 0.0           # 몸 각도(rotation.y, 앞 = (sin, cos))
var show_me := true
var _labels: Array = []      # 큰 지도 이름표(Label)
var _links: Array = []       # 큰 지도: 표시에서 떨어진 이름표를 잇는 가는 선 [표시 자리, 이름표 칸]


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func bounds() -> Rect2:
	return info.get("bounds", Rect2(-10, -10, 20, 20))


## 지금 보기의 (땅 가운데, 칸당 픽셀)
func view_params() -> Array:
	if mode == "full":
		return _full_fit()
	var span := float(info.get("span", 34.0))
	return [me, minf(size.x, size.y) / maxf(span, 1.0)]


## 큰 지도: 표시(와 내 자리)가 모두 들어가는 가장 큰 배율. 지역 전체 사각형보다 꽉 차게 보인다.
func _full_fit() -> Array:
	var b := bounds()
	var bc := b.get_center()
	var ws: Array = []
	for p in info.get("points", []):
		ws.append(p["pos"])
	if show_me:
		ws.append(me)
	if ws.size() < 2:
		return [bc, MinimapMath.fit_scale(b, yaw, size, 26.0)]
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for w in ws:
		var v := MinimapMath.dir_to_view((w as Vector2) - bc, yaw)
		lo = Vector2(minf(lo.x, v.x), minf(lo.y, v.y))
		hi = Vector2(maxf(hi.x, v.x), maxf(hi.y, v.y))
	var pad := Vector2(5.0, 5.0)   # 칸: 표시 둘레 땅이 조금 보이게
	var ext := hi - lo + pad * 2.0
	var avail := size - Vector2(150.0, 70.0)   # 이름표 자리(옆 75, 위아래 35 픽셀)
	var sc := minf(avail.x / maxf(ext.x, 1.0), avail.y / maxf(ext.y, 1.0))
	var mid_view := (lo + hi) * 0.5
	var center := bc + MinimapMath.dir_to_view(mid_view, -yaw)
	return [center, sc]


func to_view(w: Vector2) -> Vector2:
	var vp := view_params()
	return MinimapMath.to_view(w, vp[0], yaw, vp[1], size * 0.5)


func set_info(i: Dictionary) -> void:
	info = i
	if mode == "full":
		_build_labels()
	queue_redraw()


func _icon_r() -> float:
	return 7.0 if mode == "mini" else 11.0


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), info.get("bg", Color("#cfe3ef")))
	var vp := view_params()
	var center: Vector2 = vp[0]
	var scale: float = vp[1]
	var tex: Texture2D = info.get("tex")
	if tex:
		var b := bounds()
		var origin := MinimapMath.to_view(b.position, center, yaw, scale, size * 0.5)
		draw_set_transform(origin, yaw, Vector2(scale, scale))
		draw_texture_rect(tex, Rect2(Vector2.ZERO, b.size), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var r := _icon_r()
	var inner := Rect2(Vector2.ZERO, size).grow(-r * 1.2)
	# 큰 지도: 떨어져 놓인 이름표는 가는 선으로 제 표시와 잇는다(표시 밑에 그린다).
	for lk in _links:
		var at: Vector2 = lk[0]
		var lr: Rect2 = lk[1]
		var to := Vector2(clampf(at.x, lr.position.x, lr.end.x), clampf(at.y, lr.position.y, lr.end.y))
		if at.distance_to(to) > r * 1.9:
			draw_line(at, to, Color(0.17, 0.17, 0.23, 0.55), 1.5, true)
	var goal_at := Vector2.INF
	for p in info.get("points", []):
		var at := MinimapMath.to_view(p["pos"], center, yaw, scale, size * 0.5)
		if bool(p.get("goal", false)):
			goal_at = at
		if not inner.grow(r * 3.0).has_point(at):
			continue
		_icon(String(p.get("icon", "facility")), at, r, p.get("color", Color.WHITE), bool(p.get("dim", false)))
	# 목표: 별. 작은 지도 밖이면 가장자리에 붙여 그 쪽을 알려 준다.
	if goal_at != Vector2.INF:
		var g := goal_at + Vector2(0, -r * 1.5)
		var box := Rect2(Vector2.ZERO, size).grow(-r * 1.5)
		if mode == "mini" and not box.has_point(g):
			var c := size * 0.5
			var d := g - c
			var k := minf(absf((box.size.x * 0.5) / maxf(absf(d.x), 0.001)), absf((box.size.y * 0.5) / maxf(absf(d.y), 0.001)))
			g = c + d * minf(k, 1.0)
		_star(g, r * 1.15)
	if show_me:
		var at := MinimapMath.to_view(me, center, yaw, scale, size * 0.5)
		var f := MinimapMath.dir_to_view(Vector2(sin(me_face), cos(me_face)), yaw)
		_arrow(at, f, r * 1.25)


# ------------------------------------------------------------------ 표시 그림(한 장의 그림판)
## 표시는 모두 한 장의 그림판(SVG로 한 번 그림)에서 잘라 그린다. 같은 그림판을 쓰는 네모는 한 번에 묶여 그려져
## 표시가 수십 개여도 드로우콜이 거의 늘지 않는다(다각형은 하나마다 따로 그려진다).
## 흰 바탕 칸은 표시 색으로 물들이고(modulate), 별·화살표 칸은 제 색 그대로 쓴다.

const CELL := 64
const CELLS := {"circle": 0, "tri": 1, "square": 2, "diamond": 3, "card": 4, "star": 5, "arrow": 6}
static var _atlas: Texture2D


static func atlas() -> Texture2D:
	if _atlas:
		return _atlas
	var o := "#2b2b3a"
	var body := ""
	body += "<circle cx='32' cy='32' r='25' fill='#fff' stroke='%s' stroke-width='5'/>" % o
	body += "<g transform='translate(64 0)'><path d='M32 6 L58 54 L6 54 Z' fill='#fff' stroke='%s' stroke-width='5' stroke-linejoin='round'/></g>" % o
	body += "<g transform='translate(128 0)'><rect x='8' y='8' width='48' height='48' rx='5' fill='#fff' stroke='%s' stroke-width='5'/></g>" % o
	body += "<g transform='translate(192 0)'><path d='M32 4 L58 32 L32 60 L6 32 Z' fill='#fff' stroke='%s' stroke-width='5' stroke-linejoin='round'/></g>" % o
	body += "<g transform='translate(256 0)'><rect x='14' y='5' width='36' height='54' rx='4' fill='#fff' stroke='%s' stroke-width='5'/></g>" % o
	body += "<g transform='translate(320 0)'><path d='M32 3 L40 23 L61 24 L45 38 L50 59 L32 48 L14 59 L19 38 L3 24 L24 23 Z' fill='#ffd23f' stroke='%s' stroke-width='4' stroke-linejoin='round'/></g>" % o
	body += "<g transform='translate(384 0)'><path d='M32 4 L56 58 L32 46 L8 58 Z' fill='#e53935' stroke='#ffffff' stroke-width='5' stroke-linejoin='round'/></g>"
	var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='%d' height='%d' viewBox='0 0 %d %d'>%s</svg>" % [CELL * 7, CELL, CELL * 7, CELL, body]
	var img := Image.new()
	if img.load_svg_from_string(svg, 1.0) != OK or img.is_empty():
		img = Image.create(CELL * 7, CELL, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
	_atlas = ImageTexture.create_from_image(img)
	return _atlas


static func _cell(icon: String) -> Array:
	# [그림판 칸 이름, 크기 비율]
	match icon:
		"gate":
			return ["tri", 1.1]
		"home", "hut":
			return ["square", 1.0]
		"board", "chest":
			return ["square", 0.8]
		"card", "door":
			return ["card", 1.0]
		"lantern", "marker":
			return ["diamond", 1.1]
		"enemy", "start":
			return ["circle", 0.65]
		"plaza":
			return ["circle", 1.25]
	return ["circle", 1.0]


func _blit(cell: String, c: Vector2, half: float, col: Color) -> void:
	var src := Rect2(float(CELLS[cell] * CELL), 0, CELL, CELL)
	draw_texture_rect_region(atlas(), Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0), src, col)


func _icon(icon: String, c: Vector2, rad: float, col: Color, dim: bool) -> void:
	var fill := col
	if dim:
		fill = col.lerp(Color("#bdbdbd"), 0.65)
	var cl := _cell(icon)
	_blit(String(cl[0]), c, rad * float(cl[1]) * 1.25, fill)


func _star(c: Vector2, rad: float) -> void:
	_blit("star", c, rad * 1.2, Color.WHITE)


## 내 자리 화살표(f = 화면 방향). 돌려 그려야 해서 이것만 따로 한 번 더 그린다.
func _arrow(c: Vector2, f: Vector2, rad: float) -> void:
	var d := f.normalized() if f.length() > 0.01 else Vector2(0, -1)
	draw_set_transform(c, d.angle() + PI * 0.5, Vector2.ONE)
	_blit("arrow", Vector2.ZERO, rad * 1.3, Color.WHITE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ------------------------------------------------------------------ 큰 지도 이름표

func _build_labels() -> void:
	for l in _labels:
		if is_instance_valid(l):
			l.queue_free()
	_labels.clear()
	_links.clear()
	if size.x <= 0.0:
		return
	var items: Array = []
	var named: Array = []
	var avoid: Array = []
	var r := _icon_r()
	for p in info.get("points", []):
		if bool(p.get("goal", false)):   # 목표 별 자리(_draw와 같은 곳)
			var st := to_view(p["pos"]) + Vector2(0, -r * 1.5)
			avoid.append(Rect2(st - Vector2(r, r) * 1.4, Vector2(r, r) * 2.8))
		var txt := String(p.get("label", ""))
		if txt == "":
			continue
		var l := UiTheme.label(txt, -6, "ink", "bold")
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		# 지도 바탕은 고대비에서도 밝은 땅색이라 이름표는 늘 진한 글자 + 흰 테두리
		l.add_theme_color_override("font_color", Color("#1f1f2a"))
		l.add_theme_color_override("font_outline_color", Color("#fffaf0"))
		l.add_theme_constant_override("outline_size", 6)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
		l.size = l.get_minimum_size()
		items.append({"at": to_view(p["pos"]), "size": l.size})
		named.append(l)
	var spots := MinimapMath.place_labels(items, Rect2(Vector2.ZERO, size), r * 1.45 + 2.0, avoid)
	_links.clear()
	for i in named.size():
		(named[i] as Label).position = spots[i]
		_links.append([items[i]["at"], Rect2(spots[i], items[i]["size"])])
	_labels = named


func label_texts() -> Array:
	var out: Array = []
	for l in _labels:
		out.append((l as Label).text)
	return out


func label_rects() -> Array:
	var out: Array = []
	for l in _labels:
		out.append(Rect2((l as Label).position, (l as Label).size))
	return out
