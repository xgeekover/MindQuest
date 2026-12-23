extends "res://tests/test_case.gd"
## W1 장면별 배경음악(ADR-021): 지역 → 장면, 곡 파일, 겹쳐 바꾸기, 퀴즈 창 얹기·내리기, 음량 0, 옛 이름.

var _vol_music := 1.0
var _vol_master := 1.0


func before_all() -> void:
	_vol_music = Settings.music_volume
	_vol_master = Settings.master_volume


func before_each() -> void:
	Settings.music_volume = 0.8
	Settings.master_volume = 1.0
	Audio.stop_music()


func after_all() -> void:
	Settings.music_volume = _vol_music
	Settings.master_volume = _vol_master
	Audio.stop_music()


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _settle(seconds: float) -> void:
	var t := 0.0
	while t < seconds - 0.0001:
		Audio.step_fade(0.05)
		t += 0.05


func test_region_to_scene() -> void:
	var want := {"town": "town", "test_empty": "town", "home": "build", "forest": "explore", "seashore": "explore",
		"adv_map": "explore", "w1_s1": "explore", "w3_s3": "explore", "adv_test": "explore",
		"w1_boss": "boss", "w2_boss": "boss", "adv_a3_boss": "boss", "train_ride": "town", "snow_town": "snow", "desert_town": "desert",
		"balloon_ride": "town", "cloud_town": "cloud"}
	for rid in want:
		eq(Audio.scene_for_region(rid), want[rid], "지역 %s" % rid)


func test_tracks_exist_and_loop() -> void:
	for s in Audio.MUSIC:
		ok(Audio.has_stream(s), "곡 파일 " + s)
		var st = load(Audio.music_path(s))
		ok(st is AudioStreamOggVorbis, s + " ogg")
		if st is AudioStreamOggVorbis:
			var len_s: float = (st as AudioStreamOggVorbis).get_length()
			ok(len_s >= 20.0 and len_s <= 150.0, "%s 길이 %.1f초(20~150)" % [s, len_s])
	for n in Audio.SFX:
		ok(Audio.has_stream(n), "효과음 " + n)


func test_crossfade_between_scenes() -> void:
	Audio.play_scene("town")
	eq(Audio.current_scene(), "town")
	_settle(Audio.FADE_SCENE)
	ok(Audio.gain_of("town") > 0.99, "마을 곡이 다 커짐")
	Audio.play_scene("explore")
	_settle(Audio.FADE_SCENE / 2.0)
	ok(Audio.gain_of("explore") > 0.4 and Audio.gain_of("explore") < 0.6, "반쯤: 탐험 곡 커지는 중 %.2f" % Audio.gain_of("explore"))
	ok(Audio.gain_of("town") > 0.4 and Audio.gain_of("town") < 0.6, "반쯤: 마을 곡 작아지는 중 %.2f" % Audio.gain_of("town"))
	_settle(Audio.FADE_SCENE)
	ok(Audio.gain_of("explore") > 0.99)
	eq(Audio.gain_of("town"), 0.0)
	ok(Audio.is_scene_paused("town"), "다 작아진 곡은 멈춤(자리 기억)")


func test_quiz_overlay_follows_window() -> void:
	Audio.play_scene("explore")
	_settle(2.0)
	var card := Control.new()
	_tree().root.add_child(card)
	Audio.push_scene("quiz", card)
	eq(Audio.current_scene(), "quiz", "문제 창이 열리면 퀴즈 곡")
	eq(Audio.base_scene(), "explore", "바탕 장면은 그대로")
	Audio.push_scene("quiz", card)   # 같은 창이 두 번 얹어도 하나
	_settle(1.0)
	eq(Audio.gain_of("explore"), 0.0, "퀴즈는 곡 없이 조용히: 앞 곡이 줄어 멈춤")
	ok(Audio.is_scene_paused("explore"), "앞 곡은 멈춘 자리를 기억")
	ok(not Audio.has_stream("quiz"), "퀴즈 곡 파일은 쓰지 않음")
	card.queue_free()
	await _tree().process_frame
	await _tree().process_frame
	eq(Audio.current_scene(), "explore", "창이 닫히면 앞 곡으로")
	ok(not Audio.is_scene_paused("explore"), "앞 곡이 다시 들림(멈춘 자리에서)")
	_settle(1.0)
	ok(Audio.gain_of("explore") > 0.99)


func test_region_signal_sets_scene() -> void:
	EventBus.region_changed.emit("w1_boss")
	eq(Audio.base_scene(), "boss")
	EventBus.region_changed.emit("home")
	eq(Audio.base_scene(), "build")
	EventBus.region_changed.emit("town")
	eq(Audio.base_scene(), "town")


func test_muted_music_does_not_play() -> void:
	Settings.music_volume = 0.0
	Audio.play_scene("town")
	_settle(2.0)
	eq(Audio.gain_of("town"), 0.0, "음악 음량 0이면 커지지 않음")
	ok(Audio.is_scene_paused("town"), "재생하지 않음")
	Settings.music_volume = 0.8
	EventBus.settings_changed.emit()
	_settle(2.0)
	ok(Audio.gain_of("town") > 0.99, "음량을 올리면 다시 들림")


func test_legacy_and_unknown_names() -> void:
	Audio.play_music("study")
	eq(Audio.base_scene(), "quiz", "옛 이름 study = 퀴즈(조용한 장면)")
	Audio.play_music("town")
	eq(Audio.base_scene(), "town")
	Audio.play_scene("nope")
	eq(Audio.base_scene(), "town", "모르는 장면은 무시")
	Audio.push_scene("quiz", null)
	eq(Audio.current_scene(), "town", "창 없이 얹기는 무시")
