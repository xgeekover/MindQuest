class_name EmptyArt
extends Control
## Q6(PLAN_Q): 빈 화면 그림. 파일 없이 그린다(그림 파일·외부 자원 없음).
## - "island": 공방 첫 화면(바다 위 작은 섬, 나무, 깃발)
## - "book": 도감에서 아직 고른 카드가 없을 때(펼친 책과 반짝임)
## lock_icon(): 도감 잠금 칸 앞에 붙이는 자물쇠 그림자 그림(작은 텍스처, 한 번 만들어 둔다).

const INK := Color("#3d3766")
const SEA := Color("#7cc6ea")
const GRASS := Color("#7cc26a")
const DIRT := Color("#a5774c")
const PAGE := Color("#fffdf6")
const GOLD := Color("#ffd23f")

var kind := "island"
static var _lock: ImageTexture


func _init(k: String = "island", sz: Vector2 = Vector2(260, 150)) -> void:
	kind = k
	name = "EmptyArt"
	custom_minimum_size = sz
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	match kind:
		"book":
			_book()
		_:
			_island()


func _ellipse(c: Vector2, r: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	draw_colored_polygon(pts, col)


func _island() -> void:
	var c := size / 2.0 + Vector2(0, 18)
	_ellipse(c + Vector2(0, 18), Vector2(minf(size.x * 0.46, 130), 30), SEA)
	# 섬: 윗면(마름모) + 흙 옆면
	var top := PackedVector2Array([c + Vector2(-80, 0), c + Vector2(0, -32), c + Vector2(80, 0), c + Vector2(0, 32)])
	var side := PackedVector2Array([c + Vector2(-80, 0), c + Vector2(0, 32), c + Vector2(80, 0), c + Vector2(80, 16), c + Vector2(0, 48), c + Vector2(-80, 16)])
	draw_colored_polygon(side, DIRT)
	draw_colored_polygon(top, GRASS)
	var outline := top.duplicate()
	outline.append(top[0])
	draw_polyline(outline, INK, 2.0)
	# 나무
	draw_rect(Rect2(c + Vector2(-44, -30), Vector2(8, 18)), DIRT)
	draw_circle(c + Vector2(-40, -38), 16, Color("#4f9e45"))
	# 깃발
	var pole := c + Vector2(34, -4)
	draw_line(pole, pole + Vector2(0, -56), INK, 3.0)
	draw_colored_polygon(PackedVector2Array([pole + Vector2(0, -56), pole + Vector2(30, -46), pole + Vector2(0, -36)]), Color("#ef6f6c"))


func _book() -> void:
	var c := size / 2.0
	var l := PackedVector2Array([c + Vector2(-90, -40), c + Vector2(-4, -30), c + Vector2(-4, 44), c + Vector2(-90, 34)])
	var r := PackedVector2Array([c + Vector2(4, -30), c + Vector2(90, -40), c + Vector2(90, 34), c + Vector2(4, 44)])
	for poly in [l, r]:
		draw_colored_polygon(poly, PAGE)
		var o: PackedVector2Array = poly.duplicate()
		o.append(poly[0])
		draw_polyline(o, INK, 2.0)
	for i in 3:
		var y := -14.0 + i * 16.0
		draw_line(c + Vector2(-76, y), c + Vector2(-18, y + 4), Color("#c9b797"), 3.0)
		draw_line(c + Vector2(18, y + 4), c + Vector2(76, y), Color("#c9b797"), 3.0)
	for sp in [Vector2(-70, -60), Vector2(80, -62), Vector2(0, -58)]:
		_star(c + sp, 9.0)


func _star(p: Vector2, r: float) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var a := i * PI / 4.0
		pts.append(p + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.38))
	draw_colored_polygon(pts, GOLD)


## 자물쇠 그림자(28px). 고리 + 몸통 + 열쇠 구멍
static func lock_icon() -> ImageTexture:
	if _lock != null:
		return _lock
	var n := 28
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var shade := Color("#8a8296")
	# 고리(ㄇ 모양)
	img.fill_rect(Rect2i(8, 3, 12, 3), shade)
	img.fill_rect(Rect2i(7, 4, 3, 9), shade)
	img.fill_rect(Rect2i(18, 4, 3, 9), shade)
	# 몸통
	img.fill_rect(Rect2i(4, 12, 20, 14), shade)
	# 열쇠 구멍
	img.fill_rect(Rect2i(12, 16, 4, 4), Color("#f3e7d3"))
	img.fill_rect(Rect2i(13, 19, 2, 4), Color("#f3e7d3"))
	_lock = ImageTexture.create_from_image(img)
	return _lock
