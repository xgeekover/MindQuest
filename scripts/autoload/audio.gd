extends Node
## 배경음·효과음. 사운드 파일은 tools/gen_audio.py가 절차 합성으로 만든 WAV이다.

const SFX := ["click", "correct", "wrong", "levelup", "coin", "restore", "open", "close", "step", "achievement", "pop"]
const MUSIC := ["town", "study"]

var _sfx_players: Array[AudioStreamPlayer] = []
var _music_player: AudioStreamPlayer
var _streams := {}
var _current_music := ""
var _closed := false  # 종료 절차가 시작되면 새 소리를 내지 않는다.


func _ready() -> void:
	_ensure_bus("Music")
	_ensure_bus("SFX")
	for n in SFX + MUSIC:
		var path := "res://assets/audio/%s.wav" % n
		if ResourceLoader.exists(path):
			_streams[n] = load(path)
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Music"
	add_child(_music_player)
	_music_player.finished.connect(func(): if _current_music != "": _music_player.play())
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_sfx_players.append(p)
	apply_volumes()
	EventBus.settings_changed.connect(apply_volumes)
	EventBus.leveled_up.connect(func(_l): play_sfx("levelup"))
	EventBus.facility_stage_changed.connect(func(_f, _s): play_sfx("restore"))
	EventBus.achievement_unlocked.connect(func(_a): play_sfx("achievement"))


func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) == -1:
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, "Master")


func apply_volumes() -> void:
	_set_bus("Master", Settings.master_volume)
	_set_bus("Music", Settings.music_volume)
	_set_bus("SFX", Settings.sfx_volume)


func _set_bus(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, linear <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.001)))


func has_stream(sound: String) -> bool:
	return _streams.has(sound)


func play_sfx(sound: String) -> void:
	if _closed or not _streams.has(sound):
		return
	for p in _sfx_players:
		if not p.playing:
			p.stream = _streams[sound]
			p.play()
			return
	_sfx_players[0].stream = _streams[sound]
	_sfx_players[0].play()


func play_music(track: String) -> void:
	if _closed or track == _current_music or not _streams.has(track):
		return
	_current_music = track
	_music_player.stream = _streams[track]
	_music_player.play()


func stop_music() -> void:
	_current_music = ""
	_music_player.stop()


## 모든 소리를 멈춘다. 종료 직전에 재생 중인 스트림이 남으면 오디오 서버가 참조를 쥔 채
## 끝나 누수 경고가 나므로, 트리에서 빠질 때 반드시 정리한다.
func stop_all() -> void:
	stop_music()
	for p in _sfx_players:
		p.stop()
		p.stream = null
	if _music_player:
		_music_player.stream = null


## 종료 직전 호출: 모든 소리를 멈추고 이후 재생 요청을 막는다(닫히는 화면이 소리를 다시 켜지 않게).
func shutdown() -> void:
	_closed = true
	stop_all()


func _exit_tree() -> void:
	shutdown()
