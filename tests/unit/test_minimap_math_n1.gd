extends "res://tests/test_case.gd"
## N1 미니맵 계산: 화면과 같은 방향으로 돌리기, 맞춤 배율, 이름표 겹침 피하기, 바탕 그림 그리기.


func _near(a: Vector2, b: Vector2, msg: String = "") -> void:
	ok(a.distance_to(b) < 0.01, "%s 기대 %s 실제 %s" % [msg, str(b), str(a)])


func test_rotation_matches_camera() -> void:
	var c := Vector2(100, 100)
	# yaw 0: 북쪽(-z)이 위, 동쪽(+x)이 오른쪽
	_near(MinimapMath.to_view(Vector2(0, -10), Vector2.ZERO, 0.0, 2.0, c), Vector2(100, 80), "북쪽은 위")
	_near(MinimapMath.to_view(Vector2(10, 0), Vector2.ZERO, 0.0, 2.0, c), Vector2(120, 100), "동쪽은 오른쪽")
	# 카메라가 보는 앞쪽(−sin yaw, −cos yaw)은 언제나 지도 위쪽
	for deg in [45.0, 90.0, -135.0, 170.0]:
		var y := deg_to_rad(deg)
		var fwd := Vector2(-sin(y), -cos(y))
		var right := Vector2(cos(y), -sin(y))
		_near(MinimapMath.to_view(fwd * 5.0, Vector2.ZERO, y, 1.0, Vector2.ZERO), Vector2(0, -5), "%d도 앞=위" % deg)
		_near(MinimapMath.to_view(right * 5.0, Vector2.ZERO, y, 1.0, Vector2.ZERO), Vector2(5, 0), "%d도 오른쪽=오른쪽" % deg)
	# 기본 마을 카메라(45도)에서 국어 도서관(0, 22)은 왼쪽 아래
	var lib := MinimapMath.to_view(Vector2(0, 22), Vector2.ZERO, deg_to_rad(45.0), 1.0, Vector2.ZERO)
	ok(lib.x < 0.0 and lib.y > 0.0, "도서관은 왼쪽 아래 %s" % str(lib))


func test_fit_scale_and_extent() -> void:
	var b := Rect2(0, 0, 100, 40)
	near_ok(MinimapMath.rotated_extent(b, 0.0), Vector2(100, 40))
	near_ok(MinimapMath.rotated_extent(b, PI * 0.5), Vector2(40, 100))
	var s := MinimapMath.fit_scale(b, deg_to_rad(45.0), Vector2(940, 440), 20.0)
	var e := MinimapMath.rotated_extent(b, deg_to_rad(45.0)) * s
	ok(e.x <= 900.01 and e.y <= 400.01 and (absf(e.x - 900.0) < 0.1 or absf(e.y - 400.0) < 0.1), "돌린 섬이 창에 꼭 맞음 %s" % str(e))


func near_ok(a: Vector2, b: Vector2) -> void:
	ok(a.distance_to(b) < 0.01, "기대 %s 실제 %s" % [str(b), str(a)])


func test_labels_do_not_overlap() -> void:
	var pts: Array = []
	for i in 8:   # 한곳에 몰린 표시 8개
		pts.append({"at": Vector2(200 + i * 18, 200), "size": Vector2(70, 20)})
	pts.append({"at": Vector2(5, 5), "size": Vector2(80, 20)})   # 구석: 안쪽 자리로
	var area := Rect2(0, 0, 500, 400)
	var spots := MinimapMath.place_labels(pts, area, 8.0)
	eq(spots.size(), pts.size())
	var rects: Array = []
	for i in pts.size():
		rects.append(Rect2(spots[i], pts[i]["size"]))
	ok(area.encloses(rects[8]), "구석 이름표도 지도 안")
	var overlaps := 0
	for i in 4:
		for j in range(i + 1, 4):
			if (rects[i] as Rect2).grow(-1.0).intersects(rects[j]):
				overlaps += 1
	eq(overlaps, 0, "자리가 있으면 겹치지 않음")


func test_base_image_drawing() -> void:
	var b := Rect2(-10, -10, 20, 20)
	var img := MinimapMath.new_base(b, 4, Color.BLACK)
	eq(img.get_size(), Vector2i(80, 80))
	MinimapMath.disc(img, b, 4, Vector2.ZERO, 3.0, Color.RED)
	eq(img.get_pixel(40, 40), Color.RED, "원 가운데")
	eq(img.get_pixel(40, 40 + 14), Color.BLACK, "원 밖")
	MinimapMath.segment(img, b, 4, Vector2(-9, 8), Vector2(9, 8), 1.0, Color.GREEN)
	eq(img.get_pixel(40, 72), Color.GREEN, "선 위")
	MinimapMath.box(img, b, 4, Vector2(8, -8), Vector2(2, 2), Color.BLUE)
	eq(img.get_pixel(72, 8), Color.BLUE, "네모 안")
	MinimapMath.box(img, b, 4, Vector2(30, 30), Vector2(2, 2), Color.BLUE)   # 밖: 아무 일 없음
