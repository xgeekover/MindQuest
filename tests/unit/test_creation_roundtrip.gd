extends "res://tests/test_case.gd"
## E5 창작 활동 3종 export_data() → load_data() 왕복 (T-E5-04).
## 활동 화면을 실제로 만들고, 내보낸 데이터를 새 화면에 불러와 다시 내보내면 같아야 한다.
## 그림 좌표는 캔버스 크기에 대한 비율(0~1000)로 저장해 화면 크기가 달라도 같은 그림이 된다.


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(n: int) -> void:
	for i in n:
		await _tree().process_frame


func _make(activity_id: String, band: int, host: Control):
	var info := Content.minigame(activity_id)
	var mg = load(String(info["script"])).new()
	mg.setup(info, band, 5)
	host.add_child(mg)
	return mg


func _host(size: Vector2) -> Control:
	var host := Control.new()
	host.size = size
	_tree().root.add_child(host)
	return host


func test_paint_roundtrip() -> void:
	var host := _host(Vector2(1100, 560))
	var a = _make("act_paint", 2, host)
	await _frames(2)
	var cv = a.canvas
	cv.color = Color("#e53935")
	cv.width = 12.0
	cv.add_stroke(PackedVector2Array([Vector2(10, 10), Vector2(80, 40), Vector2(200, 120)]))
	cv.color = Color("#1e88e5")
	cv.width = 4.0
	cv.add_stroke(PackedVector2Array([Vector2(300, 50), Vector2(301, 51), Vector2(330, 90)]))
	var doc: Dictionary = a.export_data()
	eq(CreationCodec.validate(doc), [], "내보낸 그림은 검사 통과")
	eq(Array(doc["strokes"]).size(), 2, "획 2개")
	eq(doc["strokes"][0]["c"], "#e53935", "색")
	eq(int(doc["strokes"][1]["w"]), 4, "굵기")
	var b = _make("act_paint", 2, host)
	await _frames(2)
	ok(b.load_data(doc), "새 화면에 불러오기")
	eq(b.export_data(), doc, "다시 내보내면 같다")
	ok(not b.load_data({"v": 1, "kind": "music", "rows": ["도"], "steps": 8, "notes": []}), "다른 종류는 거부")
	ok(not b.load_data({"v": 1, "kind": "paint", "strokes": [{"c": "#000000", "w": 99, "p": [1, 1]}]}), "틀린 굵기는 거부")
	# 다른 크기 캔버스에서 불러와도 비율이 같다
	var small := _host(Vector2(600, 300))
	var c = _make("act_paint", 1, small)
	await _frames(2)
	ok(c.load_data(doc))
	eq(c.export_data(), doc, "다른 크기 화면에서도 같은 그림")
	host.queue_free()
	small.queue_free()
	await _frames(1)


func test_paint_canvas_resize_keeps_drawing() -> void:
	var host := _host(Vector2(1100, 560))
	var a = _make("act_paint", 2, host)
	await _frames(2)
	var cv = a.canvas
	cv.add_stroke(PackedVector2Array([Vector2(0, 0), Vector2(100, 50)]))
	var before: Dictionary = a.export_data()
	var sz: Vector2 = cv.coord_size()
	if cv.size.x >= 1.0:
		cv.basis = cv.size
		cv.size = cv.size * 0.5
		await _frames(1)
		eq(cv.coord_size(), sz * 0.5, "기준 크기가 따라 바뀜")
		eq(a.export_data(), before, "창 크기가 바뀌어도 저장되는 그림은 같다")
	else:
		ok(true, "머리 없는 실행: 기준 크기(%s)로 계산" % str(sz))
	host.queue_free()
	await _frames(1)


func test_music_roundtrip() -> void:
	var host := _host(Vector2(1100, 560))
	var a = _make("act_music", 3, host)
	await _frames(2)
	a._playing = true   # 미리 듣기 소리 생략
	a.set_cell(0, 0, true)                                    # 가장 높은 음(5~6학년만)
	a.set_cell(a.rows.find("미"), 3, true)                    # 모든 학년군에 있는 음
	a.set_cell(a.rows.size() - 1, a.steps - 1, true)          # 가장 낮은 음·마지막 박
	a._playing = false
	var doc: Dictionary = a.export_data()
	eq(CreationCodec.validate(doc), [], "내보낸 노래는 검사 통과")
	eq(Array(doc["notes"]).size(), 3, "음 3개")
	var b = _make("act_music", 3, host)
	await _frames(2)
	ok(b.load_data(doc), "같은 학년군 패드에 모두 들어감")
	eq(b.export_data(), doc, "다시 내보내면 같다")
	eq(b.note_count(), 3)
	# 다시 불러오면 앞의 음은 지운다
	ok(b.load_data({"v": 1, "kind": "music", "rows": doc["rows"], "steps": doc["steps"], "notes": [[1, 1]]}))
	eq(b.note_count(), 1, "불러오기는 덮어쓴다")
	# 노래 파일은 작다
	ok(CreationCodec.to_text(doc).length() < 2048, "노래 하나 2KB 미만")
	# 합성 소리
	var song := SongSynth.song(doc["rows"], CreationCodec.music_grid(doc), int(doc["steps"]))
	ok(song.data.size() > 0, "노래 소리 만들기")
	# 1학년군 패드(음·박이 더 적음)에 큰 노래를 넣으면 들어가는 것만 넣고 false
	var c = _make("act_music", 1, host)
	await _frames(2)
	if c.rows.size() < a.rows.size() or c.steps < a.steps:
		ok(not c.load_data(doc), "다 못 넣으면 false")
		ok(c.note_count() >= 1 and c.note_count() <= 3, "들어가는 음은 넣음")
	else:
		ok(c.load_data(doc), "1학년군 패드도 같은 크기")
	host.queue_free()
	await _frames(1)


func test_flipbook_roundtrip() -> void:
	var host := _host(Vector2(1100, 560))
	var a = _make("act_flipbook", 2, host)
	await _frames(2)
	for i in 3:
		a._select(i)
		a.canvas.add_stroke(PackedVector2Array([Vector2(30 + i * 40, 60), Vector2(80 + i * 40, 120)]))
	a._set_fps(8.0)
	var doc: Dictionary = a.export_data()
	eq(CreationCodec.validate(doc), [], "내보낸 플립북은 검사 통과")
	eq(Array(doc["frames"]).size(), a.frame_count, "빈 장까지 순서대로")
	eq(float(doc["fps"]), 8.0, "빠르기")
	eq(Array(doc["frames"][3]).size(), 0, "넷째 장은 비어 있음")
	var b = _make("act_flipbook", 2, host)
	await _frames(2)
	ok(b.load_data(doc), "불러오기")
	eq(b.export_data(), doc, "다시 내보내면 같다")
	eq(b.filled_frames(), 3, "그린 장 3개")
	eq(CreationRender.frame_count(doc), a.frame_count)
	var img := CreationRender.image(CreationRender.strokes_of(doc, 0), Vector2i(60, 40))
	ok(img.get_width() == 60 and img.get_height() == 40, "작은 그림 만들기")
	host.queue_free()
	await _frames(1)


func test_codec_rejects_broken_values() -> void:
	# 망가진 파일을 읽어도 멈추지 않고 '열 수 없음'이 되어야 한다(ADR-012).
	var bad: Array = [
		null, 3, "x", [], {},
		{"v": [1], "kind": "paint", "strokes": []},
		{"v": 1, "kind": 5, "strokes": []},
		{"v": 1, "kind": "paint", "strokes": "x"},
		{"v": 1, "kind": "paint", "strokes": [3]},
		{"v": 1, "kind": "paint", "strokes": [{"c": 1, "w": 8, "p": [1, 1]}]},
		{"v": 1, "kind": "paint", "strokes": [{"c": "#000000", "w": "8", "p": [1, 1]}]},
		{"v": 1, "kind": "paint", "strokes": [{"c": "#000000", "w": 8, "p": [1, "a"]}]},
		{"v": 1, "kind": "paint", "strokes": [{"c": "#000000", "w": 8, "p": [1, 1001]}]},
		{"v": 1, "kind": "music", "rows": [{}], "steps": 8, "notes": []},
		{"v": 1, "kind": "music", "rows": ["도"], "steps": "8", "notes": []},
		{"v": 1, "kind": "music", "rows": ["도"], "steps": 8, "notes": [[{}, 0]]},
		{"v": 1, "kind": "music", "rows": ["도"], "steps": 8, "notes": [[0, 8]]},
		{"v": 1, "kind": "flipbook", "fps": [4], "frames": [[]]},
		{"v": 1, "kind": "flipbook", "fps": 4.0, "frames": "x"},
		{"v": 1, "kind": "flipbook", "fps": 4.0, "frames": [3]},
		{"v": 1, "kind": "flipbook", "fps": 5.0, "frames": [[]]},
		{"v": 2, "kind": "paint", "strokes": []},
	]
	for d in bad:
		ok(not CreationCodec.validate(d).is_empty(), "거부: %s" % str(d).left(60))
	eq(CreationCodec.validate({"v": 1, "kind": "flipbook", "fps": 4.0, "frames": [[]]}), [], "빈 한 장 플립북은 괜찮음")
	eq(CreationCodec.validate({"v": 1, "kind": "paint", "strokes": []}), [], "빈 그림도 형식은 괜찮음")
