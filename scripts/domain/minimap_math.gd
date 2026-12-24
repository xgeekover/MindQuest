class_name MinimapMath
extends RefCounted
## 미니맵(N1, Joon 2026-12-23 "마을과 탐험에도 미니맵(확대 눌렀을 시 크게 보여지는)").
## 땅 좌표(x, z)를 지도 화면 좌표로 바꾸는 계산과 바탕 그림(Image)을 그리는 작은 도구. 노드·자동 로드에 기대지 않는다.
##
## 지도는 지금 카메라와 같은 방향으로 돈다: 화면 위쪽 = 카메라가 보는 앞쪽. 그래서 지도와 화면을 견주기 쉽다.
## CameraRig는 y축으로 yaw만큼 돌고 카메라는 +z 뒤에서 -z를 본다.
##   화면 오른쪽 = (cos yaw, -sin yaw), 화면 앞(위) = (-sin yaw, -cos yaw)  [(x, z)]
##   → 지도 x = x·cos − z·sin,  지도 y(아래) = x·sin + z·cos   (yaw 0이면 북쪽(−z)이 위)


## 땅 (x, z)를 지도 화면 점으로. center(땅)가 view_center(화면)에 오고, scale = 땅 1칸이 몇 픽셀인지.
static func to_view(w: Vector2, center: Vector2, yaw: float, scale: float, view_center: Vector2) -> Vector2:
	var d := w - center
	var c := cos(yaw)
	var s := sin(yaw)
	return view_center + Vector2(d.x * c - d.y * s, d.x * s + d.y * c) * scale


## 땅 방향(x, z)을 지도 화면 방향으로(길이는 그대로).
static func dir_to_view(d: Vector2, yaw: float) -> Vector2:
	var c := cos(yaw)
	var s := sin(yaw)
	return Vector2(d.x * c - d.y * s, d.x * s + d.y * c)


## 돌린 땅 범위(bounds)가 size 안에 여백 margin을 두고 들어가는 가장 큰 scale.
static func fit_scale(bounds: Rect2, yaw: float, size: Vector2, margin: float = 24.0) -> float:
	var r := rotated_extent(bounds, yaw)
	var avail := size - Vector2(margin, margin) * 2.0
	if r.x <= 0.0 or r.y <= 0.0 or avail.x <= 0.0 or avail.y <= 0.0:
		return 1.0
	return minf(avail.x / r.x, avail.y / r.y)


## 돌린 사각형을 감싸는 축 정렬 상자의 폭·높이(땅 칸).
static func rotated_extent(bounds: Rect2, yaw: float) -> Vector2:
	var c := absf(cos(yaw))
	var s := absf(sin(yaw))
	return Vector2(bounds.size.x * c + bounds.size.y * s, bounds.size.x * s + bounds.size.y * c)


## 이름표 자리 고르기: 표시 점마다 아래 → 위 → 오른쪽 → 왼쪽 → 네 모서리 → 한 줄 더 먼 아래·위 순으로,
## 앞서 놓은 이름표·모든 표시와 겹치지 않는 첫 자리. 자리는 area 안으로 밀어 넣는다.
## 다 겹치면 겹치는 넓이가 가장 작은 자리를 쓴다.
## points: [{"at": Vector2, "size": Vector2(글자 폭, 높이)}], obstacles: 피할 칸(Rect2, 예: 목표 별).
## 돌려주는 값: 이름표 왼쪽 위 좌표 목록(같은 순서).
static func place_labels(points: Array, area: Rect2, icon_r: float = 14.0, obstacles: Array = []) -> Array:
	var taken: Array = obstacles.duplicate()
	for p in points:
		var at: Vector2 = p["at"]
		taken.append(Rect2(at - Vector2(icon_r, icon_r), Vector2(icon_r, icon_r) * 2.0))
	var out: Array = []
	for p in points:
		var at: Vector2 = p["at"]
		var sz: Vector2 = p["size"]
		var g := icon_r + 2.0
		var cands := [
			Vector2(at.x - sz.x * 0.5, at.y + g),
			Vector2(at.x - sz.x * 0.5, at.y - g - sz.y),
			Vector2(at.x + g + 2.0, at.y - sz.y * 0.5),
			Vector2(at.x - g - 2.0 - sz.x, at.y - sz.y * 0.5),
			Vector2(at.x + g * 0.5, at.y + g),
			Vector2(at.x - g * 0.5 - sz.x, at.y + g),
			Vector2(at.x + g * 0.5, at.y - g - sz.y),
			Vector2(at.x - g * 0.5 - sz.x, at.y - g - sz.y),
			Vector2(at.x - sz.x * 0.5, at.y + g + sz.y + 2.0),
			Vector2(at.x - sz.x * 0.5, at.y - g - sz.y * 2.0 - 2.0),
			# 3.11.1: 가까운 자리가 모두 찼을 때 조금 더 먼 자리(광장 둘레처럼 표시가 모인 곳)
			Vector2(at.x + g * 2.0, at.y - sz.y * 0.5),
			Vector2(at.x - g * 2.0 - sz.x, at.y - sz.y * 0.5),
			Vector2(at.x + g, at.y - g * 1.5 - sz.y),
			Vector2(at.x - g - sz.x, at.y - g * 1.5 - sz.y),
			Vector2(at.x + g, at.y + g * 1.5),
			Vector2(at.x - g - sz.x, at.y + g * 1.5),
		]
		var best := Vector2.ZERO
		var best_cost := INF
		for c0 in cands:
			var c := _clamp_into(Rect2(c0, sz), area)
			var r := Rect2(c, sz).grow(-1.0)
			var cost := 0.0
			for t in taken:
				var it := r.intersection(t)
				if it.has_area():
					cost += it.get_area()
			# 표시에서 멀리 밀려난 자리는 덜 좋게
			cost += (c - c0).length() * 0.5
			if cost < best_cost - 0.001:
				best_cost = cost
				best = c
			if cost <= 0.0:
				break
		taken.append(Rect2(best, sz).grow_individual(16.0, 3.0, 16.0, 3.0))   # 이름표 사이 틈(붙어 한 말처럼 읽히지 않게)
		out.append(best)
	return out


static func _clamp_into(r: Rect2, area: Rect2) -> Vector2:
	var x := clampf(r.position.x, area.position.x, maxf(area.position.x, area.end.x - r.size.x))
	var y := clampf(r.position.y, area.position.y, maxf(area.position.y, area.end.y - r.size.y))
	return Vector2(x, y)


# ------------------------------------------------------------------ 바탕 그림(Image)

## 땅 범위 bounds를 ppu(칸당 픽셀) 그림으로. 바깥(배경) 색으로 채운 빈 그림을 만든다.
static func new_base(bounds: Rect2, ppu: int, bg: Color) -> Image:
	var w := maxi(1, int(ceil(bounds.size.x * ppu)))
	var h := maxi(1, int(ceil(bounds.size.y * ppu)))
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(bg)
	return img


static func _px(bounds: Rect2, ppu: int, w: Vector2) -> Vector2:
	return (w - bounds.position) * float(ppu)


## 땅 좌표 사각형(가운데 c, 크기 s)을 채운다.
static func box(img: Image, bounds: Rect2, ppu: int, c: Vector2, s: Vector2, col: Color) -> void:
	var a := _px(bounds, ppu, c - s * 0.5)
	var r := Rect2i(Vector2i(a.round()), Vector2i((s * float(ppu)).round()))
	r = r.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if r.size.x > 0 and r.size.y > 0:
		img.fill_rect(r, col)


## 땅 좌표 원(가운데 c, 반지름 rad 칸)을 채운다.
static func disc(img: Image, bounds: Rect2, ppu: int, c: Vector2, rad: float, col: Color) -> void:
	var pc := _px(bounds, ppu, c)
	var pr := rad * float(ppu)
	var x0 := maxi(0, int(floor(pc.x - pr)))
	var x1 := mini(img.get_width() - 1, int(ceil(pc.x + pr)))
	var y0 := maxi(0, int(floor(pc.y - pr)))
	var y1 := mini(img.get_height() - 1, int(ceil(pc.y + pr)))
	var r2 := pr * pr
	for y in range(y0, y1 + 1):
		var dy := float(y) + 0.5 - pc.y
		var half := r2 - dy * dy
		if half < 0.0:
			continue
		var hw := sqrt(half)
		var xa := maxi(x0, int(round(pc.x - hw)))
		var xb := mini(x1, int(round(pc.x + hw)) - 1)
		if xb >= xa:
			img.fill_rect(Rect2i(xa, y, xb - xa + 1, 1), col)


## 땅 좌표 굵은 선(a → b, 폭 width 칸). 선을 따라 작은 네모를 찍어 그린다(빠르고 충분히 매끈하다).
static func segment(img: Image, bounds: Rect2, ppu: int, a: Vector2, b: Vector2, width: float, col: Color) -> void:
	var pa := _px(bounds, ppu, a)
	var pb := _px(bounds, ppu, b)
	var n := maxi(1, int(ceil(pa.distance_to(pb))))
	var hw := maxf(1.0, width * float(ppu) * 0.5)
	var s := Vector2i(int(ceil(hw * 2.0)), int(ceil(hw * 2.0)))
	var full := Rect2i(Vector2i.ZERO, img.get_size())
	for i in n + 1:
		var p := pa.lerp(pb, float(i) / float(n))
		var r := Rect2i(Vector2i((p - Vector2(hw, hw)).round()), s).intersection(full)
		if r.size.x > 0 and r.size.y > 0:
			img.fill_rect(r, col)
