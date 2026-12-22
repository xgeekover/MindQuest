class_name EncounterFoe
extends Control
## Q5(PLAN_Q): 만남 카드의 흐림이 그림. 맞히면 카드 안에서 회색 흐림이가 노란 반짝이로 바뀐다.
## 움직임 줄이기면 바뀐 그림만 바로 보여 준다. 그림 파일 없이 그린다.

const GRAY := Color("#9aa0ad")
const GOLD := Color("#ffd23f")
const INK := Color("#2b2b33")
const MORPH_SECS := 0.7

## 0 = 흐림이, 1 = 반짝이
var t := 0.0:
	set(v):
		t = clampf(v, 0.0, 1.0)
		queue_redraw()


func _init(start_friend: bool = false) -> void:
	name = "EncounterFoe"
	custom_minimum_size = Vector2(132, 112)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	t = 1.0 if start_friend else 0.0


## 반짝이로 바꾼다(움직임 줄이기면 바로)
func morph_to_friend() -> void:
	if Settings.reduce_motion or not is_inside_tree():
		t = 1.0
		return
	var tw := create_tween()
	tw.tween_property(self, "t", 1.0, MORPH_SECS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	var c := size / 2.0 + Vector2(0, 6)
	var col := GRAY.lerp(GOLD, t)
	var s := 1.0 + 0.08 * sin(t * PI)
	for p in [[Vector2(-26, 6), 22.0], [Vector2(0, -8), 30.0], [Vector2(26, 6), 22.0]]:
		draw_circle(c + (p[0] as Vector2) * s, float(p[1]) * s + 3.0, INK)
	draw_rect(Rect2(c + Vector2(-44, 4) * s, Vector2(88, 26) * s), INK)
	for p in [[Vector2(-26, 6), 22.0], [Vector2(0, -8), 30.0], [Vector2(26, 6), 22.0]]:
		draw_circle(c + (p[0] as Vector2) * s, float(p[1]) * s, col)
	draw_rect(Rect2(c + Vector2(-40, 6) * s, Vector2(80, 20) * s), col)
	# 눈: 흐림이는 졸린 선, 반짝이는 동그란 눈
	for ex in [-12.0, 12.0]:
		var e := c + Vector2(ex, 0) * s
		if t < 0.5:
			draw_line(e + Vector2(-6, 0), e + Vector2(6, 0), INK, 3.0)
		else:
			draw_circle(e, 5.0, INK)
			draw_circle(e + Vector2(-1.5, -1.5), 1.6, Color.WHITE)
	if t >= 0.5:
		draw_arc(c + Vector2(0, 8) * s, 8.0, 0.2, PI - 0.2, 12, INK, 3.0)
		var a := (t - 0.5) * 2.0
		for sp in [Vector2(-54, -30), Vector2(52, -34), Vector2(56, 18)]:
			_sparkle(c + sp, 9.0 * a)


func _sparkle(p: Vector2, r: float) -> void:
	if r <= 0.5:
		return
	var pts := PackedVector2Array()
	for i in 8:
		var ang := i * PI / 4.0
		pts.append(p + Vector2(cos(ang), sin(ang)) * (r if i % 2 == 0 else r * 0.35))
	draw_colored_polygon(pts, GOLD)
	pts.append(pts[0])
	draw_polyline(pts, INK, 1.5)
