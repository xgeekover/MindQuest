class_name ItemArt
extends RefCounted
## X3(Joon 2026-12-19 "가방, 상점의 물건 등도 시각적으로 표현되도록"): 물건을 코드로 그린 간단한 2D 그림.
## 3D로 찍은 그림(ItemThumbStudio)이 아직 없거나 그릴 수 없을 때(헤드리스 시험, 화면 밖 그리기가 안 되는 그래픽 드라이버)
## 글자 대신 이 그림을 보인다. 종류·모델마다 도형 몇 개로 그린다. 다른 게임 그림을 베끼지 않는다(07 독창성).
## 좌표는 그림 상자 안 0~1 비율로 적고 P()로 바꾼다.

const OUTLINE := Color(0.17, 0.17, 0.23, 0.55)

static var outline := true   # 측정용: 끄면 테두리 선 없이
static var _ci: CanvasItem
static var _r: Rect2


static func P(x: float, y: float) -> Vector2:
	return _r.position + Vector2(x * _r.size.x, y * _r.size.y)


static func S(v: float) -> float:
	return v * minf(_r.size.x, _r.size.y)


static func poly(pts: Array, c: Color) -> void:
	var arr := PackedVector2Array()
	for p in pts:
		arr.append(P(p[0], p[1]))
	_ci.draw_colored_polygon(arr, c)
	if outline:
		arr.append(arr[0])
		_ci.draw_polyline(arr, OUTLINE, maxf(1.0, S(0.012)), true)


static func rect(x: float, y: float, w: float, h: float, c: Color) -> void:
	poly([[x, y], [x + w, y], [x + w, y + h], [x, y + h]], c)


static func circle(x: float, y: float, rad: float, c: Color) -> void:
	_ci.draw_circle(P(x, y), S(rad), c)
	_ci.draw_arc(P(x, y), S(rad), 0, TAU, 28, OUTLINE, maxf(1.0, S(0.012)), true)


static func ellipse(x: float, y: float, rx: float, ry: float, c: Color) -> void:
	var pts: Array = []
	for i in 24:
		var a := TAU * i / 24.0
		pts.append([x + cos(a) * rx, y + sin(a) * ry])
	poly(pts, c)


static func line(x1: float, y1: float, x2: float, y2: float, c: Color, w: float = 0.03) -> void:
	_ci.draw_line(P(x1, y1), P(x2, y2), c, maxf(1.0, S(w)), true)


static func star(x: float, y: float, rad: float, c: Color) -> void:
	var pts: Array = []
	for i in 10:
		var a := -PI / 2 + TAU * i / 10.0
		var rr := rad if i % 2 == 0 else rad * 0.45
		pts.append([x + cos(a) * rr, y + sin(a) * rr])
	poly(pts, c)


## 블록 한 개를 비스듬히 본 정육면체(윗면·왼쪽 면·오른쪽 면)
static func cube(top: Color, side: Color, x: float = 0.5, y: float = 0.52, s: float = 0.36) -> void:
	var h := s * 0.58
	poly([[x, y - h], [x + s, y - h * 0.42], [x, y + h * 0.16], [x - s, y - h * 0.42]], top)   # 윗면
	poly([[x - s, y - h * 0.42], [x, y + h * 0.16], [x, y + s * 1.02], [x - s, y + s * 0.44]], side)   # 왼쪽
	poly([[x, y + h * 0.16], [x + s, y - h * 0.42], [x + s, y + s * 0.44], [x, y + s * 1.02]], side.darkened(0.18))   # 오른쪽


## ci의 r 안에 물건을 그린다. kind: 아이템 종류 또는 "block"·"fly". model: params.model. c: 대표 색.
static func draw(ci: CanvasItem, r: Rect2, kind: String, model: String, c: Color, c2: Color = Color.WHITE) -> void:
	_ci = ci
	_r = r
	var dark := c.darkened(0.25)
	var light := c.lightened(0.35)
	match kind:
		"block":
			cube(c2, c)
		# ---- X4 창 아이콘(미션·퀘스트·업적·보상). c = 강조색
		"mission":   # 깃발
			line(0.3, 0.18, 0.3, 0.84, Color("#6d4c41"), 0.05)
			poly([[0.32, 0.2], [0.78, 0.3], [0.32, 0.46]], c)
		"daily":   # 달력
			rect(0.2, 0.26, 0.6, 0.54, Color("#fafafa"))
			rect(0.2, 0.26, 0.6, 0.14, c)
			for i in 3:
				for j in 2:
					rect(0.27 + i * 0.17, 0.48 + j * 0.15, 0.1, 0.09, c.lightened(0.4))
		"request", "chat":   # 말풍선
			poly([[0.16, 0.24], [0.84, 0.24], [0.84, 0.64], [0.46, 0.64], [0.3, 0.8], [0.32, 0.64], [0.16, 0.64]], Color("#fafafa"))
			if kind == "request":
				circle(0.43, 0.42, 0.07, c)
				circle(0.57, 0.42, 0.07, c)
				poly([[0.37, 0.45], [0.63, 0.45], [0.5, 0.58]], c)
			else:
				for x in [0.36, 0.5, 0.64]:
					_ci.draw_circle(P(x, 0.44), S(0.045), c)
		"quest_story":   # 책
			poly([[0.5, 0.3], [0.18, 0.24], [0.18, 0.76], [0.5, 0.82]], c)
			poly([[0.5, 0.3], [0.82, 0.24], [0.82, 0.76], [0.5, 0.82]], c.lightened(0.2))
			line(0.5, 0.3, 0.5, 0.82, OUTLINE, 0.02)
		"quest_facility":   # 배움터 건물
			poly([[0.14, 0.44], [0.5, 0.18], [0.86, 0.44]], c)
			rect(0.22, 0.44, 0.56, 0.36, Color("#fafafa"))
			rect(0.44, 0.58, 0.12, 0.22, c.darkened(0.2))
		"quest_npc":   # 사람
			circle(0.5, 0.34, 0.15, Color("#f1c9a5"))
			poly([[0.24, 0.84], [0.3, 0.56], [0.7, 0.56], [0.76, 0.84]], c)
		"trophy":
			poly([[0.28, 0.2], [0.72, 0.2], [0.66, 0.5], [0.34, 0.5]], c)
			rect(0.46, 0.5, 0.08, 0.16, c.darkened(0.15))
			rect(0.32, 0.66, 0.36, 0.1, c.darkened(0.25))
			_ci.draw_arc(P(0.28, 0.3), S(0.1), PI * 0.5, PI * 1.5, 12, c, S(0.04), true)
			_ci.draw_arc(P(0.72, 0.3), S(0.1), -PI * 0.5, PI * 0.5, 12, c, S(0.04), true)
		"coin":
			circle(0.5, 0.5, 0.36, Color("#ffca28"))
			circle(0.5, 0.5, 0.25, Color("#ffd95a"))
			rect(0.45, 0.36, 0.1, 0.28, Color("#f9a825"))
		"exp":
			# 색을 주지 않으면(흰색) 경험치 보라, 주면 그 색
			star(0.5, 0.52, 0.4, Color("#7e57c2") if c == Color.WHITE else c)
		"heart":
			circle(0.36, 0.4, 0.17, c)
			circle(0.64, 0.4, 0.17, c)
			poly([[0.2, 0.46], [0.8, 0.46], [0.5, 0.84]], c)
		"target":
			circle(0.5, 0.5, 0.36, Color("#fafafa"))
			circle(0.5, 0.5, 0.25, c)
			circle(0.5, 0.5, 0.13, Color("#fafafa"))
		"check":
			# 밝은 동그라미(흰색·고대비 노랑)에는 진한 체크를 그린다(흰 체크가 묻혀 안 보임).
			var tick := Color("#2B2B3A") if c.get_luminance() > 0.6 else Color.WHITE
			circle(0.5, 0.5, 0.38, c)
			line(0.32, 0.5, 0.45, 0.64, tick, 0.08)
			line(0.45, 0.64, 0.7, 0.36, tick, 0.08)
		"todo":
			# 아직 못 한 것: 빈 동그라미(빗금 없음, "금지"로 읽히지 않게)
			_ci.draw_arc(P(0.5, 0.5), S(0.3), 0, TAU, 32, OUTLINE, S(0.05), true)
		"none":
			# 아무것도 안 입기: 빈 동그라미에 빗금
			_ci.draw_arc(P(0.5, 0.5), S(0.26), 0, TAU, 32, OUTLINE, S(0.04), true)
			line(0.32, 0.68, 0.68, 0.32, OUTLINE, 0.04)
		"fly":
			ellipse(0.5, 0.62, 0.3, 0.13, Color("#ffffff"))
			poly([[0.5, 0.55], [0.2, 0.3], [0.32, 0.5]], Color("#bbdefb"))
			poly([[0.5, 0.55], [0.8, 0.3], [0.68, 0.5]], Color("#bbdefb"))
			circle(0.5, 0.48, 0.1, Color("#ffd54f"))
		"hat":
			_hat(model, c)
		"outfit", "pattern":
			_shirt(c if kind == "outfit" else Color("#90caf9"))
			if kind == "pattern":
				_pattern(model, c)
		"hair":
			circle(0.5, 0.56, 0.26, Color("#f1c9a5"))
			poly([[0.22, 0.55], [0.26, 0.32], [0.4, 0.22], [0.6, 0.22], [0.74, 0.32], [0.78, 0.55], [0.7, 0.42], [0.5, 0.38], [0.3, 0.42]], c)
			circle(0.41, 0.6, 0.025, OUTLINE)
			circle(0.59, 0.6, 0.025, OUTLINE)
		"shoes":
			poly([[0.18, 0.66], [0.2, 0.42], [0.42, 0.42], [0.5, 0.54], [0.8, 0.58], [0.84, 0.68]], c)
			rect(0.16, 0.66, 0.7, 0.08, Color("#fafafa"))
			if model == "star":
				star(0.36, 0.53, 0.07, Color("#fff176"))
			elif model == "rain" or model == "boot":
				rect(0.2, 0.3, 0.22, 0.14, c)
		"accessory":
			_accessory(model, c)
		"pet":
			_pet(model, c)
		"tool":
			_tool(model, c)
		"decor":
			_decor(model, c)
		"furniture":
			_furniture(model, c)
		"floor":
			for i in 3:
				for j in 3:
					var col := c if (i + j) % 2 == 0 else c.darkened(0.12)
					rect(0.17 + i * 0.22, 0.17 + j * 0.22, 0.22, 0.22, col)
		_:
			# 알 수 없는 물건: 리본 묶은 선물 상자
			rect(0.22, 0.4, 0.56, 0.4, c)
			rect(0.46, 0.4, 0.08, 0.4, light)
			rect(0.18, 0.32, 0.64, 0.12, dark)


static func _hat(model: String, c: Color) -> void:
	match model:
		"crown":
			poly([[0.2, 0.7], [0.2, 0.36], [0.35, 0.5], [0.5, 0.28], [0.65, 0.5], [0.8, 0.36], [0.8, 0.7]], c)
		"cap":
			poly([[0.24, 0.62], [0.28, 0.42], [0.5, 0.32], [0.72, 0.42], [0.76, 0.62]], c)
			poly([[0.6, 0.6], [0.9, 0.62], [0.86, 0.68], [0.58, 0.68]], c.darkened(0.2))
		"flower":
			_ci.draw_arc(P(0.5, 0.66), S(0.3), PI * 1.05, TAU * 0.975, 24, Color("#81c784"), S(0.06), true)
			for p in [[0.3, 0.46], [0.5, 0.37], [0.7, 0.46]]:
				circle(p[0], p[1], 0.09, c)
				circle(p[0], p[1], 0.035, Color("#fff176"))
		"grad":
			poly([[0.12, 0.42], [0.5, 0.26], [0.88, 0.42], [0.5, 0.56]], c)
			rect(0.32, 0.5, 0.36, 0.2, c)
			line(0.8, 0.42, 0.82, 0.66, Color("#ffd54f"), 0.025)
		"helmet":
			poly([[0.2, 0.66], [0.24, 0.44], [0.38, 0.3], [0.62, 0.3], [0.76, 0.44], [0.8, 0.66]], c)
			circle(0.5, 0.42, 0.07, Color("#fff59d"))
		"wizard", "witch":
			poly([[0.18, 0.72], [0.82, 0.72], [0.6, 0.62], [0.52, 0.18], [0.4, 0.62]], c)
			star(0.5, 0.5, 0.06, Color("#fff176"))
		_:
			ellipse(0.5, 0.66, 0.36, 0.09, c.darkened(0.15))
			poly([[0.28, 0.66], [0.3, 0.42], [0.4, 0.32], [0.6, 0.32], [0.7, 0.42], [0.72, 0.66]], c)
			rect(0.29, 0.56, 0.42, 0.06, c.lightened(0.4))


static func _shirt(c: Color) -> void:
	poly([[0.3, 0.22], [0.42, 0.22], [0.5, 0.3], [0.58, 0.22], [0.7, 0.22], [0.88, 0.38], [0.78, 0.5], [0.7, 0.44],
		[0.7, 0.82], [0.3, 0.82], [0.3, 0.44], [0.22, 0.5], [0.12, 0.38]], c)


static func _pattern(model: String, c: Color) -> void:
	match model:
		"stripes":
			for i in 3:
				rect(0.31, 0.46 + i * 0.12, 0.38, 0.05, c)
		"stars":
			star(0.42, 0.52, 0.07, c)
			star(0.58, 0.68, 0.07, c)
		_:
			for p in [[0.4, 0.5], [0.58, 0.56], [0.44, 0.68], [0.6, 0.74]]:
				_ci.draw_circle(P(p[0], p[1]), S(0.04), c)


static func _accessory(model: String, c: Color) -> void:
	match model:
		"glasses", "star_glasses":
			if model == "star_glasses":
				star(0.33, 0.5, 0.15, c)
				star(0.67, 0.5, 0.15, c)
			else:
				for x in [0.32, 0.68]:
					_ci.draw_arc(P(x, 0.5), S(0.14), 0, TAU, 28, c, S(0.04), true)
			line(0.45, 0.48, 0.55, 0.48, c, 0.035)
		"ribbon", "bowtie":
			poly([[0.5, 0.5], [0.2, 0.32], [0.2, 0.68]], c)
			poly([[0.5, 0.5], [0.8, 0.32], [0.8, 0.68]], c)
			circle(0.5, 0.5, 0.07, c.darkened(0.2))
		"scarf":
			rect(0.2, 0.32, 0.6, 0.16, c)
			rect(0.56, 0.44, 0.14, 0.34, c.darkened(0.12))
		"backpack":
			rect(0.28, 0.26, 0.44, 0.54, c)
			rect(0.34, 0.54, 0.32, 0.18, c.lightened(0.2))
			_ci.draw_arc(P(0.5, 0.28), S(0.12), PI, TAU, 16, c.darkened(0.3), S(0.04), true)
		"headphones":
			_ci.draw_arc(P(0.5, 0.52), S(0.28), PI, TAU, 24, c, S(0.06), true)
			rect(0.17, 0.5, 0.13, 0.22, c.darkened(0.15))
			rect(0.7, 0.5, 0.13, 0.22, c.darkened(0.15))
		"badge", "hairpin":
			star(0.5, 0.5, 0.3 if model == "badge" else 0.24, c)
		"headband":
			_ci.draw_arc(P(0.5, 0.6), S(0.3), PI * 1.05, TAU * 0.975, 24, c, S(0.08), true)
		"headscarf":
			poly([[0.2, 0.35], [0.8, 0.35], [0.5, 0.8]], c)
			star(0.5, 0.48, 0.06, c.lightened(0.5))
		_:
			star(0.5, 0.5, 0.26, c)


static func _pet(model: String, c: Color) -> void:
	match model:
		"bird":
			circle(0.48, 0.55, 0.26, c)
			poly([[0.72, 0.5], [0.88, 0.55], [0.72, 0.6]], Color("#ff8f00"))
			poly([[0.3, 0.55], [0.46, 0.6], [0.32, 0.72]], c.darkened(0.2))
			circle(0.58, 0.47, 0.035, OUTLINE)
		"robot":
			rect(0.26, 0.32, 0.48, 0.4, c)
			line(0.5, 0.32, 0.5, 0.2, OUTLINE, 0.025)
			circle(0.5, 0.18, 0.04, Color("#ef5350"))
			circle(0.4, 0.48, 0.05, Color("#263238"))
			circle(0.6, 0.48, 0.05, Color("#263238"))
			rect(0.4, 0.6, 0.2, 0.04, Color("#263238"))
		"kitty":
			poly([[0.26, 0.42], [0.3, 0.2], [0.44, 0.34]], c)
			poly([[0.74, 0.42], [0.7, 0.2], [0.56, 0.34]], c)
			circle(0.5, 0.52, 0.26, c)
			circle(0.41, 0.5, 0.035, OUTLINE)
			circle(0.59, 0.5, 0.035, OUTLINE)
			poly([[0.47, 0.6], [0.53, 0.6], [0.5, 0.64]], Color("#f48fb1"))
		_:   # puppy
			ellipse(0.27, 0.48, 0.09, 0.17, c.darkened(0.25))
			ellipse(0.73, 0.48, 0.09, 0.17, c.darkened(0.25))
			circle(0.5, 0.52, 0.25, c)
			circle(0.41, 0.48, 0.035, OUTLINE)
			circle(0.59, 0.48, 0.035, OUTLINE)
			ellipse(0.5, 0.6, 0.07, 0.05, Color("#3e2723"))


static func _tool(model: String, c: Color) -> void:
	match model:
		"magnifier":
			line(0.6, 0.6, 0.82, 0.82, Color("#6d4c41"), 0.08)
			circle(0.42, 0.42, 0.24, c)
			circle(0.42, 0.42, 0.17, Color("#b3e5fc"))
		"map":
			poly([[0.16, 0.26], [0.38, 0.2], [0.62, 0.28], [0.84, 0.22], [0.84, 0.74], [0.62, 0.8], [0.38, 0.72], [0.16, 0.78]], Color("#fff3e0"))
			line(0.24, 0.6, 0.5, 0.45, Color("#81c784"), 0.04)
			line(0.5, 0.45, 0.72, 0.55, Color("#81c784"), 0.04)
			circle(0.72, 0.42, 0.05, Color("#e53935"))
		"jar":
			rect(0.3, 0.32, 0.4, 0.48, Color("#e1f5fe"))
			rect(0.28, 0.24, 0.44, 0.1, c)
			circle(0.44, 0.58, 0.05, Color("#ffd54f"))
			circle(0.56, 0.66, 0.05, Color("#81c784"))
		"boots":
			poly([[0.24, 0.24], [0.48, 0.24], [0.48, 0.58], [0.8, 0.62], [0.8, 0.76], [0.24, 0.76]], c)
			ellipse(0.4, 0.2, 0.2, 0.08, Color("#ffffff"))
		"lantern":
			rect(0.32, 0.32, 0.36, 0.42, c)
			rect(0.38, 0.38, 0.24, 0.3, Color("#fff8e1"))
			rect(0.28, 0.26, 0.44, 0.08, Color("#6d4c41"))
			_ci.draw_arc(P(0.5, 0.26), S(0.1), PI, TAU, 12, Color("#6d4c41"), S(0.03), true)
		"gloves":
			poly([[0.3, 0.8], [0.3, 0.45], [0.36, 0.28], [0.44, 0.28], [0.46, 0.42], [0.5, 0.24], [0.58, 0.24], [0.6, 0.42],
				[0.66, 0.3], [0.73, 0.33], [0.7, 0.55], [0.7, 0.8]], c)
		_:
			star(0.5, 0.5, 0.26, c)


static func _decor(model: String, c: Color) -> void:
	match model:
		"bench":
			rect(0.16, 0.44, 0.68, 0.1, Color("#a1887f"))
			rect(0.16, 0.3, 0.68, 0.1, Color("#a1887f"))
			rect(0.22, 0.54, 0.06, 0.22, Color("#5d4037"))
			rect(0.72, 0.54, 0.06, 0.22, Color("#5d4037"))
		"flowerbed":
			rect(0.16, 0.58, 0.68, 0.18, Color("#8d6e63"))
			for p in [[0.3, Color("#f06292")], [0.5, Color("#ffd54f")], [0.7, Color("#ba68c8")]]:
				line(p[0], 0.58, p[0], 0.44, Color("#66bb6a"), 0.03)
				circle(p[0], 0.4, 0.07, p[1])
		"lamp":
			rect(0.46, 0.38, 0.08, 0.44, Color("#455a64"))
			circle(0.5, 0.3, 0.12, Color("#fff59d"))
		"cherry":
			rect(0.45, 0.5, 0.1, 0.32, Color("#795548"))
			circle(0.5, 0.36, 0.24, Color("#f8bbd0"))
		"snowman":
			circle(0.5, 0.64, 0.2, Color("#fafafa"))
			circle(0.5, 0.34, 0.14, Color("#fafafa"))
			poly([[0.5, 0.34], [0.64, 0.37], [0.5, 0.38]], Color("#ff9800"))
		"balloon":
			line(0.5, 0.56, 0.5, 0.86, OUTLINE, 0.015)
			ellipse(0.5, 0.36, 0.2, 0.24, Color("#ef5350"))
		"swing":
			rect(0.16, 0.18, 0.68, 0.06, Color("#8d6e63"))
			line(0.36, 0.24, 0.36, 0.62, OUTLINE, 0.015)
			line(0.64, 0.24, 0.64, 0.62, OUTLINE, 0.015)
			rect(0.3, 0.62, 0.4, 0.06, Color("#ffb74d"))
		"telescope":
			poly([[0.24, 0.52], [0.7, 0.24], [0.76, 0.34], [0.3, 0.62]], Color("#5c6bc0"))
			line(0.5, 0.45, 0.38, 0.82, Color("#5d4037"), 0.03)
			line(0.5, 0.45, 0.62, 0.82, Color("#5d4037"), 0.03)
		"fountain":
			ellipse(0.5, 0.68, 0.34, 0.12, Color("#90a4ae"))
			ellipse(0.5, 0.64, 0.26, 0.07, Color("#4fc3f7"))
			rect(0.46, 0.36, 0.08, 0.26, Color("#90a4ae"))
			circle(0.5, 0.3, 0.07, Color("#81d4fa"))
		"statue":
			rect(0.3, 0.68, 0.4, 0.12, Color("#9e9e9e"))
			star(0.5, 0.42, 0.24, Color("#ffd54f"))
		_:
			star(0.5, 0.5, 0.26, c if c != Color.WHITE else Color("#ffd54f"))


static func _furniture(model: String, c: Color) -> void:
	match model:
		"bed":
			rect(0.14, 0.5, 0.72, 0.2, c)
			rect(0.14, 0.36, 0.08, 0.4, Color("#8d6e63"))
			rect(0.24, 0.44, 0.2, 0.08, Color("#fafafa"))
		"desk", "table":
			rect(0.14, 0.4, 0.72, 0.08, c)
			rect(0.2, 0.48, 0.06, 0.3, c.darkened(0.2))
			rect(0.74, 0.48, 0.06, 0.3, c.darkened(0.2))
		"chair":
			rect(0.3, 0.2, 0.08, 0.6, c.darkened(0.15))
			rect(0.3, 0.5, 0.4, 0.08, c)
			rect(0.62, 0.58, 0.08, 0.22, c.darkened(0.15))
		"bookshelf":
			rect(0.24, 0.16, 0.52, 0.68, c)
			for row in 3:
				for i in 4:
					var bc: Color = [Color("#ef5350"), Color("#42a5f5"), Color("#66bb6a"), Color("#ffca28")][(row + i) % 4]
					rect(0.29 + i * 0.1, 0.21 + row * 0.21, 0.08, 0.16, bc)
		"sofa":
			rect(0.14, 0.44, 0.72, 0.26, c)
			rect(0.14, 0.32, 0.72, 0.14, c.darkened(0.12))
			rect(0.1, 0.4, 0.1, 0.3, c.darkened(0.2))
			rect(0.8, 0.4, 0.1, 0.3, c.darkened(0.2))
		"plant":
			poly([[0.34, 0.6], [0.66, 0.6], [0.62, 0.82], [0.38, 0.82]], Color("#a1887f"))
			circle(0.5, 0.42, 0.18, c)
		"standlamp":
			line(0.5, 0.4, 0.5, 0.8, Color("#455a64"), 0.04)
			poly([[0.34, 0.42], [0.66, 0.42], [0.58, 0.2], [0.42, 0.2]], c)
		"rug":
			ellipse(0.5, 0.56, 0.36, 0.22, c)
			ellipse(0.5, 0.56, 0.22, 0.12, c.lightened(0.3))
		"frame":
			rect(0.22, 0.22, 0.56, 0.56, c)
			rect(0.3, 0.3, 0.4, 0.4, Color("#bbdefb"))
			poly([[0.3, 0.7], [0.45, 0.48], [0.58, 0.62], [0.64, 0.56], [0.7, 0.7]], Color("#66bb6a"))
		"musicbox":
			rect(0.24, 0.4, 0.52, 0.36, c)
			line(0.6, 0.38, 0.6, 0.2, OUTLINE, 0.025)
			circle(0.55, 0.22, 0.05, OUTLINE)
		"projector":
			rect(0.2, 0.42, 0.5, 0.3, c)
			circle(0.72, 0.57, 0.1, Color("#fff59d"))
		"globe":
			circle(0.5, 0.42, 0.24, c)
			poly([[0.4, 0.32], [0.52, 0.3], [0.5, 0.44], [0.42, 0.46]], Color("#66bb6a"))
			rect(0.46, 0.66, 0.08, 0.12, Color("#6d4c41"))
			rect(0.34, 0.78, 0.32, 0.05, Color("#6d4c41"))
		"microscope":
			rect(0.3, 0.76, 0.4, 0.06, c.darkened(0.2))
			poly([[0.42, 0.2], [0.52, 0.2], [0.56, 0.62], [0.46, 0.62]], c)
			rect(0.36, 0.56, 0.3, 0.05, c.darkened(0.2))
		"robot":
			_pet("robot", c)
		"wall":
			for row in 3:
				for i in 3:
					var off := 0.0 if row % 2 == 0 else 0.1
					rect(0.16 + i * 0.22 + off - (0.1 if row % 2 == 1 and i == 0 else 0.0), 0.24 + row * 0.18, 0.2, 0.16, c)
		"fence":
			for i in 3:
				poly([[0.22 + i * 0.22, 0.8], [0.22 + i * 0.22, 0.3], [0.29 + i * 0.22, 0.22], [0.36 + i * 0.22, 0.3], [0.36 + i * 0.22, 0.8]], c)
			rect(0.16, 0.44, 0.68, 0.06, c.darkened(0.2))
		_:
			rect(0.24, 0.36, 0.52, 0.42, c)
