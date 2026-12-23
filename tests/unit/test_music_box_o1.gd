extends "res://tests/test_case.gd"
## O(3.6.0) 오르골: 음 범위·길이, 예제 곡(저작권이 끝난 곡·새 곡), 태엽 규칙, 소리 차례, 저장 형식(예전 노래 호환), 악보판.


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(n: int) -> void:
	for i in n:
		await _tree().process_frame


func _pad(band: int, host: Control):
	var info := Content.minigame("act_music")
	var mg = load(String(info["script"])).new()
	mg.setup(info, band, 3)
	host.add_child(mg)
	return mg


func _host() -> Control:
	var host := Control.new()
	host.size = Vector2(1160, 620)
	_tree().root.add_child(host)
	return host


func test_ranges_and_lengths() -> void:
	var r1 := MusicBox.rows_for(1)
	eq(r1.size(), 8, "1~2학년 8음")
	eq([r1[0], r1[r1.size() - 1]], ["높은 도", "도"], "위가 높은 음")
	eq(MusicBox.rows_for(2).size(), 11, "3~4학년 11음(낮은 솔~높은 도)")
	eq(MusicBox.rows_for(3).size(), 15, "5~6학년 15음(낮은 솔~높은 솔)")
	for b in [1, 2, 3]:
		ok(int(MusicBox.lengths_for(b).max()) >= 48, "%d학년군 48박 이상" % b)
		for n in MusicBox.lengths_for(b):
			ok(int(n) in CreationCodec.MUSIC_STEPS, "길이 %d는 저장 가능" % n)
		for nm in MusicBox.rows_for(b):
			ok(nm in CreationCodec.NOTE_NAMES and MusicBox.freq(nm) > 0.0, "%s 저장·소리 가능" % nm)
	# 음 높이는 위에서 아래로 낮아진다
	var r3 := MusicBox.rows_for(3)
	for i in r3.size() - 1:
		ok(MusicBox.freq(r3[i]) > MusicBox.freq(r3[i + 1]), "%s > %s" % [r3[i], r3[i + 1]])


func test_examples_are_valid_and_public() -> void:
	var ids: Array = []
	for e in MusicBox.examples():
		ids.append(e["id"])
		ok(String(e["credit"]) != "", "%s 출처 있음" % e["id"])
		ok(int(e["steps"]) in CreationCodec.MUSIC_STEPS and int(e["meter"]) in [3, 4] and String(e["tempo"]) in MusicBox.TEMPO, "%s 형식" % e["id"])
		ok(Array(e["notes"]).size() >= 16, "%s 음 16개 이상" % e["id"])
		for n in e["notes"]:
			ok(String(n[1]) in MusicBox.SCALE and int(n[0]) >= 0 and int(n[0]) < int(e["steps"]), "%s 음 %s" % [e["id"], str(n)])
	eq(ids, ["twinkle", "ode_to_joy", "mq_waltz"], "예제: 반짝반짝 작은 별·환희의 송가·새로 지은 태엽 왈츠")
	ok(String(MusicBox.example("mq_waltz")["credit"]).contains("새로 지은"), "왈츠는 새로 지은 곡")


func test_wind_and_slowdown() -> void:
	ok(absf(MusicBox.wind(0.0) - 0.25) < 0.001, "한 번 감으면 25%")
	ok(absf(MusicBox.wind(0.9) - 1.0) < 0.001, "100%를 넘지 않음")
	eq(MusicBox.slow_factor(0.5), 1.0, "넉넉하면 제 빠르기")
	ok(MusicBox.slow_factor(0.05) > 1.0 and MusicBox.slow_factor(0.0) >= MusicBox.slow_factor(0.05), "풀려 갈수록 느려짐")
	ok(absf(MusicBox.slow_factor(0.0) - MusicBox.SLOWEST) < 0.001)


func test_player_plays_once_and_spring_runs_down() -> void:
	var p := MusicBoxPlayer.new()
	_tree().root.add_child(p)
	var rows := ["미", "도"]
	var grid := [[true, false, false, false], [false, true, false, false]]
	var fired: Array = []
	p.step_played.connect(func(s): fired.append(s))
	p.play(rows, grid, 4, 0.3, false)
	for i in 20:
		p.tick(0.1)
	eq(fired, [0, 1, 2, 3], "한 번 듣기는 끝까지 한 번")
	ok(not p.playing, "끝나면 멈춤")
	# 태엽: 안 감았으면 돌지 않는다
	fired.clear()
	p.energy = 0.0
	p.play(rows, grid, 4, 0.3, true)
	ok(not p.playing, "태엽이 없으면 돌지 않음")
	p.energy = MusicBox.wind(0.0)   # 25% = 16박
	p.play(rows, grid, 4, 0.3, true)
	for i in 400:
		p.tick(0.1)
	ok(fired.size() >= 15 and fired.size() <= 17, "25%% 태엽으로 약 16박(되풀이) %d" % fired.size())
	ok(fired.has(0) and fired.count(0) >= 3, "곡을 되풀이")
	ok(not p.playing and p.energy <= 0.0, "다 풀리면 멈춤")
	ok(MusicBoxPlayer.tine().data.size() > 0, "빗살 소리 조각")
	p.queue_free()


func test_codec_old_and_new_songs() -> void:
	var old := {"v": 1, "kind": "music", "rows": ["도", "미"], "steps": 8, "notes": [[0, 0], [1, 1]]}
	eq(CreationCodec.validate(old), [], "예전 노래(3.5.0까지)도 맞음")
	var plain := CreationCodec.encode_music(["도"], 16, [[true]], 4, "normal")
	ok(not plain.has("meter") and not plain.has("tempo"), "기본값은 적지 않아 예전 게임도 연다")
	var waltz := CreationCodec.encode_music(["도"], 48, [[true]], 3, "slow")
	eq([waltz.get("meter"), waltz.get("tempo")], [3, "slow"])
	eq(CreationCodec.validate(waltz), [])
	ok(not CreationCodec.validate(CreationCodec.encode_music(["도"], 16, [[true]], 5, "normal")).is_empty(), "박자 5는 거부")
	ok(not CreationCodec.validate(CreationCodec.encode_music(["도"], 16, [[true]], 4, "zoom")).is_empty(), "모르는 빠르기 거부")
	ok(not CreationCodec.validate({"v": 1, "kind": "music", "rows": ["도"], "steps": 128, "notes": []}).is_empty(), "128박은 거부")
	# 가장 긴 곡도 작다
	var full: Array = []
	for r in 15:
		var line: Array = []
		line.resize(64)
		line.fill(true)
		full.append(line)
	var big := CreationCodec.encode_music(MusicBox.rows_for(3), 64, full, 3, "fast")
	eq(CreationCodec.validate(big), [])
	ok(CreationCodec.to_text(big).length() < CreationCodec.MAX_BYTES, "64박 × 15음을 다 채워도 저장 한도 안")


func test_pad_examples_length_and_wind() -> void:
	var host := _host()
	var a = _pad(3, host)
	await _frames(2)
	ok(a.load_example("mq_waltz"), "5~6학년 오르골에는 왈츠가 다 들어감")
	eq([a.steps, a.meter, a.tempo], [48, 3, "slow"], "길이·박자·빠르기도 따라옴")
	var doc: Dictionary = a.export_data()
	eq(CreationCodec.validate(doc), [], "내보낸 왈츠는 저장 가능")
	eq(a.note_count(), Array(MusicBox.example("mq_waltz")["notes"]).size())
	var c = _pad(1, host)
	await _frames(2)
	ok(not c.load_example("mq_waltz"), "1~2학년에는 낮은 반주 음이 빠짐")
	ok(c.note_count() >= 30, "가락은 다 들어감 %d" % c.note_count())
	ok(c.load_example("twinkle"), "반짝반짝 작은 별은 1~2학년에도 다 들어감")
	eq(c.steps, 48)
	# 예전 8박 노래는 오르골의 가장 짧은 길이로 열린다
	ok(c.load_data({"v": 1, "kind": "music", "rows": ["도", "미"], "steps": 8, "notes": [[0, 0], [1, 7]]}), "예전 노래 열기")
	eq([c.steps, c.note_count()], [16, 2])
	# 길이를 줄이면 뒤 음이 빠진다
	a.set_length(16)
	eq(a.steps, 16)
	ok(a.note_count() < Array(MusicBox.example("mq_waltz")["notes"]).size(), "줄인 만큼 음이 빠짐")
	# 태엽: 안 감고 돌리면 돌지 않고, 감으면 돈다
	a.run_box()
	ok(not a._player.playing, "태엽 없이 돌리기 안 됨")
	a.wind()
	a.wind()
	ok(absf(a._player.energy - 0.5) < 0.001, "두 번 감기 = 50%")
	a.run_box()
	ok(a._player.playing and a._player.spring, "감으면 오르골이 돈다")
	var before: float = a._player.energy
	for i in 30:
		a._player.tick(0.2)
	ok(a._player.energy < before, "도는 동안 태엽이 풀림")
	a.stop_song()
	ok(not a._player.playing)
	host.queue_free()
	await _frames(1)


func test_roll_grid_pages_and_keys() -> void:
	var g := RollGrid.new()
	g.setup(MusicBox.rows_for(2), 48, 3)
	_tree().root.add_child(g)
	g.size = g.custom_minimum_size
	eq(g.pages(), 3, "48박 = 16박씩 3쪽")
	g.set_cell(1, 40, true)
	g.resize(64)
	ok(g.grid_on[1][40], "길이를 늘려도 음은 그대로")
	eq(g.pages(), 4)
	# 칸 위치 → (박, 줄)
	var p := Vector2(RollGrid.LABEL_W + 2 * (g.cell_w() + RollGrid.GAP) + 5, 3 * (g.cell_h() + RollGrid.GAP) + 5)
	eq(g.cell_at(p), Vector2i(2, 3), "첫 쪽")
	g.set_page(2)
	eq(g.cell_at(p), Vector2i(34, 3), "셋째 쪽")
	eq(g.cell_at(Vector2(5, 5)), Vector2i(-1, -1), "음 이름 칸은 칸이 아님")
	# 키보드: 오른쪽 끝에서 다음 쪽으로 넘어가고, Space로 놓는다
	g.set_page(0)
	g.cursor = Vector2i(15, 0)
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.keycode = KEY_RIGHT
	g._gui_input(ev)
	eq([g.cursor, g.page], [Vector2i(16, 0), 1], "오른쪽 화살표로 다음 쪽")
	ev.keycode = KEY_SPACE
	g._gui_input(ev)
	ok(g.grid_on[0][16], "Space로 음 놓기")
	g.queue_free()


func test_library_is_named_korean() -> void:
	# 3.6.0(Joon 선택): 국어 주제가 모인 건물 이름을 과목이 드러나게 "국어 도서관"으로
	eq(String(Content.facility("library")["name"]), "국어 도서관")
	for m in Content.main_missions():
		ok(not JSON.stringify(m).contains("지식 도서관"), "미션 %s" % m.get("id"))
	ok(not JSON.stringify(Content.npc("npc_library")).contains("지식 도서관"), "사서 소개")
