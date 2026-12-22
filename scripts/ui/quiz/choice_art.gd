class_name ChoiceArt
extends RefCounted
## Q4(PLAN_Q, OD-Q01 B "읽어 주기 없이 읽기 짐 줄이기"): 1~2학년 문항 보기·문제 옆에 붙이는 그림 40종.
## 그림 파일 없이 코드로 작은 이미지(SIZE×SIZE)를 그려 한 번만 만들고 다시 쓴다.
## 이름 목록(NAMES)은 고정한다. 문항 JSON의 choice_art·visual.art에는 이 이름만 쓴다(시험이 확인).
## 모든 그림은 진한 테두리를 둘러 밝은 카드·고대비 검은 카드 어디서나 보인다.

const SIZE := 96

const COLORS := {
	"빨강": "#e5484d", "주황": "#f76b15", "노랑": "#ffd23f", "초록": "#30a46c", "파랑": "#3e63dd",
	"보라": "#8e4ec6", "분홍": "#f598c0", "갈색": "#8d5a3b", "검정": "#1c1c1c", "하양": "#ffffff",
}
const SHAPES := ["삼각형", "사각형", "원", "별", "하트", "오각형", "육각형", "마름모"]
const LINES := ["곧은선", "굽은선", "물결선", "지그재그", "점선", "소용돌이"]
const WEATHER := ["해", "구름", "비", "눈", "번개", "무지개"]
const NATURE := ["꽃", "새싹", "나뭇잎", "단풍잎", "나무", "물방울"]
const THINGS := ["물고기", "나비", "눈사람", "사과"]

const OUTLINE := Color("#2b2b33")

static var _cache := {}


static func names() -> Array:
	return COLORS.keys() + SHAPES + LINES + WEATHER + NATURE + THINGS


static func has(art: String) -> bool:
	return names().has(art)


## 그림 텍스처(없는 이름이면 null)
static func texture(art: String) -> ImageTexture:
	if not has(art):
		return null
	if _cache.has(art):
		return _cache[art]
	var c := _Canvas.new(SIZE)
	_paint(c, art)
	var t := ImageTexture.create_from_image(c.img)
	_cache[art] = t
	return t


static func _paint(c: _Canvas, art: String) -> void:
	var m := SIZE / 2.0
	if COLORS.has(art):
		c.round_rect(Rect2(10, 10, SIZE - 20, SIZE - 20), 14, Color(COLORS[art]), OUTLINE, 4)
		return
	match art:
		"삼각형":
			c.poly([Vector2(m, 12), Vector2(SIZE - 10, SIZE - 14), Vector2(10, SIZE - 14)], Color("#3e63dd"), OUTLINE, 4)
		"사각형":
			c.poly([Vector2(14, 14), Vector2(SIZE - 14, 14), Vector2(SIZE - 14, SIZE - 14), Vector2(14, SIZE - 14)], Color("#30a46c"), OUTLINE, 4)
		"원":
			c.circle(Vector2(m, m), 36, Color("#e5484d"), OUTLINE, 4)
		"별":
			c.poly(_star(Vector2(m, m + 3), 40, 17, 5), Color("#ffd23f"), OUTLINE, 4)
		"하트":
			c.poly(_heart(Vector2(m, m), 36), Color("#f05d8c"), OUTLINE, 4)
		"오각형":
			c.poly(_ngon(Vector2(m, m + 3), 38, 5), Color("#8e4ec6"), OUTLINE, 4)
		"육각형":
			c.poly(_ngon(Vector2(m, m), 38, 6), Color("#12a594"), OUTLINE, 4)
		"마름모":
			c.poly([Vector2(m, 8), Vector2(SIZE - 18, m), Vector2(m, SIZE - 8), Vector2(18, m)], Color("#f76b15"), OUTLINE, 4)
		"곧은선":
			c.stroke([Vector2(12, m), Vector2(SIZE - 12, m)], 7, OUTLINE)
		"굽은선":
			c.stroke(_curve(func(t: float): return Vector2(12 + t * (SIZE - 24), m + 24 - 48 * sin(t * PI))), 7, OUTLINE)
		"물결선":
			c.stroke(_curve(func(t: float): return Vector2(10 + t * (SIZE - 20), m + 14 * sin(t * TAU * 2.0))), 7, OUTLINE)
		"지그재그":
			c.stroke([Vector2(10, m + 14), Vector2(25, m - 14), Vector2(40, m + 14), Vector2(56, m - 14), Vector2(71, m + 14), Vector2(86, m - 14)], 7, OUTLINE)
		"점선":
			for i in 6:
				var x := 10.0 + i * 14.0
				c.stroke([Vector2(x, m), Vector2(x + 7, m)], 7, OUTLINE)
		"소용돌이":
			c.stroke(_curve(func(t: float):
				var a := t * TAU * 2.6
				return Vector2(m, m) + Vector2(cos(a), sin(a)) * (4.0 + 34.0 * t), 90), 6, OUTLINE)
		"해":
			for i in 8:
				var a := i * TAU / 8.0
				c.stroke([Vector2(m, m) + Vector2(cos(a), sin(a)) * 30, Vector2(m, m) + Vector2(cos(a), sin(a)) * 43], 6, Color("#f76b15"))
			c.circle(Vector2(m, m), 22, Color("#ffd23f"), OUTLINE, 4)
		"구름":
			_cloud(c, Color("#ffffff"))
		"비":
			_cloud(c, Color("#d7dbe4"), -14)
			for x in [30.0, 48.0, 66.0]:
				c.stroke([Vector2(x, 66), Vector2(x - 6, 84)], 5, Color("#3e63dd"))
		"눈":
			for i in 3:
				var a := i * PI / 3.0
				c.stroke([Vector2(m, m) - Vector2(cos(a), sin(a)) * 38, Vector2(m, m) + Vector2(cos(a), sin(a)) * 38], 6, Color("#3e63dd"))
			c.circle(Vector2(m, m), 8, Color("#ffffff"), OUTLINE, 3)
		"번개":
			c.poly([Vector2(56, 6), Vector2(22, 54), Vector2(46, 54), Vector2(36, 90), Vector2(76, 38), Vector2(52, 38), Vector2(64, 6)], Color("#ffd23f"), OUTLINE, 4)
		"무지개":
			var cols := ["#e5484d", "#f76b15", "#ffd23f", "#30a46c", "#3e63dd", "#8e4ec6"]
			for i in cols.size():
				c.stroke(_curve(func(t: float): return Vector2(m, 80) + Vector2(-cos(t * PI), -sin(t * PI)) * (40.0 - i * 5.0), 40), 5, Color(cols[i]))
		"꽃":
			c.stroke([Vector2(m, m + 6), Vector2(m, SIZE - 6)], 6, Color("#30a46c"))
			for i in 5:
				var a := i * TAU / 5.0 - PI / 2.0
				c.circle(Vector2(m, m - 8) + Vector2(cos(a), sin(a)) * 17, 13, Color("#f598c0"), OUTLINE, 3)
			c.circle(Vector2(m, m - 8), 10, Color("#ffd23f"), OUTLINE, 3)
		"새싹":
			c.stroke([Vector2(m, 86), Vector2(m, 46)], 6, Color("#30a46c"))
			c.poly(_leaf(Vector2(m, 48), Vector2(16, 26)), Color("#5bd28b"), OUTLINE, 3)
			c.poly(_leaf(Vector2(m, 48), Vector2(80, 26)), Color("#5bd28b"), OUTLINE, 3)
			c.round_rect(Rect2(20, 82, SIZE - 40, 10), 4, Color("#8d5a3b"), OUTLINE, 2)
		"나뭇잎":
			c.poly(_leaf(Vector2(20, 80), Vector2(80, 16)), Color("#30a46c"), OUTLINE, 4)
			c.stroke([Vector2(24, 76), Vector2(74, 22)], 3, OUTLINE)
		"단풍잎":
			c.poly(_star(Vector2(m, m - 4), 42, 25, 5), Color("#e5484d"), OUTLINE, 4)
			c.stroke([Vector2(m, m + 10), Vector2(m, SIZE - 6)], 5, OUTLINE)
		"나무":
			c.round_rect(Rect2(m - 9, 54, 18, 36), 4, Color("#8d5a3b"), OUTLINE, 3)
			c.circle(Vector2(m, 40), 32, Color("#30a46c"), OUTLINE, 4)
		"물방울":
			# 아래는 둥근 원호(오른쪽 위 → 아래 → 왼쪽 위), 위는 뾰족한 끝
			var pts: Array = [Vector2(m, 8)]
			for i in 33:
				var a := -PI / 6.0 + i * (PI * 4.0 / 3.0) / 32.0
				pts.append(Vector2(m, 60) + Vector2(cos(a), sin(a)) * 28)
			c.poly(pts, Color("#5eb0ef"), OUTLINE, 4)
		"물고기":
			c.poly([Vector2(70, m), Vector2(92, m - 18), Vector2(92, m + 18)], Color("#f76b15"), OUTLINE, 4)
			c.ellipse(Vector2(44, m), Vector2(34, 22), Color("#f76b15"), OUTLINE, 4)
			c.circle(Vector2(26, m - 5), 5, OUTLINE, OUTLINE, 0)
		"나비":
			for s in [-1.0, 1.0]:
				c.ellipse(Vector2(m + s * 22, m - 14), Vector2(20, 22), Color("#8e4ec6"), OUTLINE, 3)
				c.ellipse(Vector2(m + s * 18, m + 18), Vector2(15, 16), Color("#f598c0"), OUTLINE, 3)
			c.round_rect(Rect2(m - 4, m - 30, 8, 60), 4, OUTLINE, OUTLINE, 0)
		"눈사람":
			c.circle(Vector2(m, 66), 26, Color("#ffffff"), OUTLINE, 4)
			c.circle(Vector2(m, 30), 18, Color("#ffffff"), OUTLINE, 4)
			c.circle(Vector2(m - 6, 27), 3, OUTLINE, OUTLINE, 0)
			c.circle(Vector2(m + 6, 27), 3, OUTLINE, OUTLINE, 0)
			c.poly([Vector2(m, 32), Vector2(m + 12, 35), Vector2(m, 37)], Color("#f76b15"), OUTLINE, 0)
		"사과":
			c.stroke([Vector2(m, 30), Vector2(m + 4, 12)], 5, Color("#8d5a3b"))
			c.poly(_leaf(Vector2(m + 3, 20), Vector2(m + 26, 10)), Color("#30a46c"), OUTLINE, 3)
			c.circle(Vector2(m, 58), 32, Color("#e5484d"), OUTLINE, 4)


static func _cloud(c: _Canvas, col: Color, dy: float = 0.0) -> void:
	for p in [[Vector2(30, 56 + dy), 18], [Vector2(50, 46 + dy), 24], [Vector2(70, 56 + dy), 18]]:
		c.circle(p[0], float(p[1]) + 4, OUTLINE, OUTLINE, 0)
	c.round_rect(Rect2(14, 52 + dy, 68, 26), 12, OUTLINE, OUTLINE, 0)
	for p in [[Vector2(30, 56 + dy), 18], [Vector2(50, 46 + dy), 24], [Vector2(70, 56 + dy), 18]]:
		c.circle(p[0], float(p[1]), col, col, 0)
	c.round_rect(Rect2(18, 56 + dy, 60, 18), 9, col, col, 0)


static func _ngon(center: Vector2, r: float, n: int) -> Array:
	var out: Array = []
	for i in n:
		var a := -PI / 2.0 + i * TAU / n
		out.append(center + Vector2(cos(a), sin(a)) * r)
	return out


static func _star(center: Vector2, r_out: float, r_in: float, n: int) -> Array:
	var out: Array = []
	for i in n * 2:
		var a := -PI / 2.0 + i * PI / n
		out.append(center + Vector2(cos(a), sin(a)) * (r_out if i % 2 == 0 else r_in))
	return out


static func _heart(center: Vector2, r: float) -> Array:
	var out: Array = []
	for i in 48:
		var t := i * TAU / 48.0
		var x := 16.0 * pow(sin(t), 3)
		var y := 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
		out.append(center + Vector2(x, -y) * (r / 17.0))
	return out


static func _leaf(a: Vector2, b: Vector2) -> Array:
	var out: Array = []
	var d := b - a
	var n := Vector2(-d.y, d.x).normalized() * d.length() * 0.28
	for i in 17:
		var t := i / 16.0
		out.append(a + d * t + n * sin(t * PI))
	for i in range(15, 0, -1):
		var t := i / 16.0
		out.append(a + d * t - n * sin(t * PI))
	return out


static func _curve(f: Callable, steps: int = 48) -> Array:
	var out: Array = []
	for i in steps + 1:
		out.append(f.call(float(i) / steps))
	return out


## 아주 작은 래스터 그리기(채운 다각형·원·타원·굵은 선). 그림이 작아(96px) 단순한 셈으로 충분하다.
class _Canvas:
	var img: Image
	var n := 0

	func _init(size: int) -> void:
		n = size
		img = Image.create(size, size, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))

	func _blend(x: int, y: int, col: Color, cover: float) -> void:
		if x < 0 or y < 0 or x >= n or y >= n or cover <= 0.0:
			return
		var src := Color(col.r, col.g, col.b, col.a * clampf(cover, 0.0, 1.0))
		img.set_pixel(x, y, img.get_pixel(x, y).blend(src))

	## 칸마다 2×2 표본으로 가장자리를 부드럽게
	func _fill(inside: Callable, bounds: Rect2, col: Color) -> void:
		var x0 := maxi(0, floori(bounds.position.x) - 1)
		var y0 := maxi(0, floori(bounds.position.y) - 1)
		var x1 := mini(n - 1, ceili(bounds.end.x) + 1)
		var y1 := mini(n - 1, ceili(bounds.end.y) + 1)
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				var k := 0
				for s in [Vector2(0.25, 0.25), Vector2(0.75, 0.25), Vector2(0.25, 0.75), Vector2(0.75, 0.75)]:
					if inside.call(Vector2(x, y) + s):
						k += 1
				if k > 0:
					_blend(x, y, col, k / 4.0)

	func poly(pts: Array, col: Color, line: Color, w: float) -> void:
		var pv := PackedVector2Array(pts)
		var r := Rect2(pv[0], Vector2.ZERO)
		for p in pv:
			r = r.expand(p)
		_fill(func(p: Vector2): return Geometry2D.is_point_in_polygon(p, pv), r, col)
		if w > 0.0:
			var closed := pts.duplicate()
			closed.append(pts[0])
			stroke(closed, w, line)

	func circle(c: Vector2, r: float, col: Color, line: Color, w: float) -> void:
		ellipse(c, Vector2(r, r), col, line, w)

	func ellipse(c: Vector2, r: Vector2, col: Color, line: Color, w: float) -> void:
		if w > 0.0:
			_fill(func(p: Vector2): return pow((p.x - c.x) / (r.x + w / 2.0), 2) + pow((p.y - c.y) / (r.y + w / 2.0), 2) <= 1.0, Rect2(c - r - Vector2(w, w), (r + Vector2(w, w)) * 2.0), line)
		var ri := r - Vector2(w / 2.0, w / 2.0)
		_fill(func(p: Vector2): return pow((p.x - c.x) / ri.x, 2) + pow((p.y - c.y) / ri.y, 2) <= 1.0, Rect2(c - ri, ri * 2.0), col)

	func round_rect(rect: Rect2, rad: float, col: Color, line: Color, w: float) -> void:
		var inside := func(p: Vector2, rr: Rect2, rd: float) -> bool:
			var q := Vector2(clampf(p.x, rr.position.x + rd, rr.end.x - rd), clampf(p.y, rr.position.y + rd, rr.end.y - rd))
			return rr.has_point(p) and p.distance_to(q) <= rd
		if w > 0.0:
			var outer := rect.grow(w / 2.0)
			_fill(func(p: Vector2): return inside.call(p, outer, rad + w / 2.0), outer, line)
		var inner := rect.grow(-w / 2.0)
		_fill(func(p: Vector2): return inside.call(p, inner, maxf(1.0, rad - w / 2.0)), inner, col)

	## 굵은 선: 선분마다 거리로 칠한다(끝은 둥글게)
	func stroke(pts: Array, w: float, col: Color) -> void:
		for i in pts.size() - 1:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var r := Rect2(a, Vector2.ZERO).expand(b).grow(w)
			_fill(func(p: Vector2): return Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) <= w / 2.0, r, col)
