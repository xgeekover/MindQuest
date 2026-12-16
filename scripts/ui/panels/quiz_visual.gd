class_name QuizVisual
extends Control
## 문항 그림: 아날로그 시계, 넓이 도형(직사각형·삼각형·평행사변형·사다리꼴). 길이 값은 글자로도 함께 보여 준다.

var vis: Dictionary = {}


static func make(v: Dictionary) -> QuizVisual:
	var q := QuizVisual.new()
	q.vis = v
	q.custom_minimum_size = Vector2(220, 200) if String(v.get("kind", "")) == "clock" else Vector2(360, 200)
	return q


func _draw() -> void:
	match String(vis.get("kind", "")):
		"clock":
			_draw_clock()
		"shape":
			_draw_shape()


func _ink() -> Color:
	return UiTheme.c("ink")


func _draw_clock() -> void:
	var c := size / 2.0
	var r := minf(size.x, size.y) * 0.46
	draw_circle(c, r, Color.WHITE if not Settings.high_contrast else Color.BLACK)
	draw_arc(c, r, 0, TAU, 64, _ink(), 4.0, true)
	var f := UiTheme.font("bold")
	for i in range(1, 13):
		var a := TAU * i / 12.0 - PI / 2.0
		var p := c + Vector2(cos(a), sin(a)) * r * 0.8
		var s := str(i)
		var fs := 18
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, p + Vector2(-w / 2.0, fs * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _ink())
	for i in 60:
		var a := TAU * i / 60.0
		var inner := r * (0.9 if i % 5 == 0 else 0.95)
		draw_line(c + Vector2(cos(a), sin(a)) * inner, c + Vector2(cos(a), sin(a)) * r * 0.99, _ink(), 2.0 if i % 5 == 0 else 1.0)
	var h := int(vis.get("h", 12)) % 12
	var m := int(vis.get("m", 0))
	var ha := TAU * (h + m / 60.0) / 12.0 - PI / 2.0
	var ma := TAU * m / 60.0 - PI / 2.0
	draw_line(c, c + Vector2(cos(ha), sin(ha)) * r * 0.5, Color("#d9534f"), 7.0, true)
	draw_line(c, c + Vector2(cos(ma), sin(ma)) * r * 0.78, Color("#3B6FE0"), 4.0, true)
	draw_circle(c, 6, _ink())


func _draw_shape() -> void:
	var shape := String(vis.get("shape", "rect"))
	var a := float(vis.get("a", 4))
	var b := float(vis.get("b", 0))
	var hh := float(vis.get("h", 3))
	var maxw := size.x - 80
	var maxh := size.y - 60
	var k := minf(maxw / maxf(a, 1.0), maxh / maxf(hh, 1.0))
	var w := a * k
	var hp := hh * k
	var o := Vector2((size.x - w) / 2.0, (size.y + hp) / 2.0 - 10)
	var pts: PackedVector2Array
	match shape:
		"rect":
			pts = PackedVector2Array([o, o + Vector2(w, 0), o + Vector2(w, -hp), o + Vector2(0, -hp)])
		"triangle":
			pts = PackedVector2Array([o, o + Vector2(w, 0), o + Vector2(w * 0.35, -hp)])
		"parallelogram":
			var sh := minf(w * 0.25, 60.0)
			pts = PackedVector2Array([o, o + Vector2(w - sh, 0), o + Vector2(w, -hp), o + Vector2(sh, -hp)])
			o.x += 0
		"trapezoid":
			var tw := b * k
			var off := (w - tw) / 2.0
			pts = PackedVector2Array([o, o + Vector2(w, 0), o + Vector2(off + tw, -hp), o + Vector2(off, -hp)])
	var fill := Color("#bbdefb") if not Settings.high_contrast else Color("#333333")
	draw_colored_polygon(pts, fill)
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, _ink(), 3.0, true)
	# 높이(점선)와 길이 글자
	var f := UiTheme.font("bold")
	var fs := 16
	var top_x := pts[pts.size() - 1].x if shape != "triangle" else pts[2].x
	if shape != "rect":
		draw_dashed_line(Vector2(top_x, o.y - hp), Vector2(top_x, o.y), Color("#d9534f"), 2.0, 6.0)
		draw_string(f, Vector2(top_x + 6, o.y - hp / 2.0), "높이 %scm" % _n(hh), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#d9534f"))
	else:
		draw_string(f, Vector2(o.x + w + 8, o.y - hp / 2.0), "%scm" % _n(hh), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _ink())
	var base_label := ("아랫변 " if shape == "trapezoid" else ("밑변 " if shape != "rect" else "")) + "%scm" % _n(a)
	draw_string(f, Vector2(o.x + w / 2.0 - 30, o.y + 22), base_label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _ink())
	if shape == "trapezoid":
		draw_string(f, Vector2(o.x + w / 2.0 - 30, o.y - hp - 8), "윗변 %scm" % _n(b), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _ink())


func _n(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else str(v)
