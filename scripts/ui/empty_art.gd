class_name EmptyArt
extends Control
## Q6(PLAN_Q): 빈 화면 그림. 파일 없이 그린다(그림 파일·외부 자원 없음).
## - "island": 공방 첫 화면(바다 위 작은 섬, 나무, 깃발)
## - "book": 도감에서 아직 고른 카드가 없을 때(펼친 책과 반짝임, 한 번 만든 그림 한 장)
## lock_icon(): 도감 잠금 칸 앞에 붙이는 자물쇠 그림자 그림(작은 텍스처, 한 번 만들어 둔다).

const INK := Color("#3d3766")
const SEA := Color("#7cc6ea")
const GRASS := Color("#7cc26a")
const DIRT := Color("#a5774c")
const PAGE := Color("#fffdf6")
const GOLD := Color("#ffd23f")

var kind := "island"
static var _lock: ImageTexture
static var _book_tex: ImageTexture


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
	# Q7: 도감 화면 그리기 부담(250 한도) 때문에 책은 한 번 만든 그림 한 장으로 그린다.
	var tex := book_texture()
	draw_texture(tex, ((size - Vector2(tex.get_size())) / 2.0).floor())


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


## 펼친 책과 반짝임(200×120). 왼쪽·오른쪽 쪽, 테두리, 글줄, 별 셋
static func book_texture() -> ImageTexture:
	if _book_tex != null:
		return _book_tex
	var img := Image.create(200, 120, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for x0 in [8, 104]:
		img.fill_rect(Rect2i(x0, 28, 88, 84), INK)
		img.fill_rect(Rect2i(x0 + 3, 31, 82, 78), PAGE)
		for i in 3:
			img.fill_rect(Rect2i(x0 + 14, 50 + i * 16, 60, 3), Color("#c9b797"))
	for sp in [Vector2i(30, 10), Vector2i(100, 6), Vector2i(172, 10)]:
		img.fill_rect(Rect2i(sp.x - 2, sp.y - 8, 5, 17), GOLD)
		img.fill_rect(Rect2i(sp.x - 8, sp.y - 2, 17, 5), GOLD)
		img.fill_rect(Rect2i(sp.x - 4, sp.y - 4, 9, 9), GOLD)
	_book_tex = ImageTexture.create_from_image(img)
	return _book_tex
