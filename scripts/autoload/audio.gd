extends Node
## 배경음·효과음 (W1, ADR-021).
## - 효과음: tools/gen_music.py가 만든 WAV(assets/audio/*.wav).
## - 배경음악: 장면마다 곡 하나(assets/audio/music/<장면>.ogg, tools/gen_music.py). 끝과 처음이 이어지는 곡을 되풀이한다.
##   분위기(Joon 2026-12-19, OD-W10): 탐험·보스 = 마림바·우쿨렐레(만든 곡), 짓기(내 집) = 칼림바·플루트(만든 곡),
##   처음 화면·마을 = 공개 곡(CC0). 파일 이름은 MUSIC_FILES.
## - 장면 바꾸기: 지역이 바뀌면(region_changed) 지역에 맞는 장면으로, 곡은 1.5초 겹쳐 바꾼다.
## - 위에 얹는 장면(퀴즈): 문제 창이 열리면 push_scene("quiz", 창), 창이 닫히면 저절로 앞 장면으로 돌아간다.
##   퀴즈는 곡이 없는 조용한 장면이다(Joon 2026-12-19).
##   앞 곡은 멈춘 자리에서 이어 들린다(처음부터 다시 시작하지 않음).
## - 음악 음량이 0이면 곡을 재생하지 않는다.
## - 2.2.0까지의 town.wav·study.wav는 파일만 남겨 두고 쓰지 않는다.

const SFX := ["click", "correct", "wrong", "levelup", "coin", "restore", "open", "close", "step", "achievement", "pop"]
## Q6: 파일 없이 합성하는 효과음(블록 놓기·빼기, 섬 도착, 복습 숲). 이름 → [[주파수…] 박마다], 박 길이(초)
const SYNTH := {
	"place": [[[196.0], [294.0]], 0.05],
	"break": [[[330.0], [220.0], [147.0]], 0.05],
	"arrive": [[[523.25], [659.25], [783.99], [1046.5]], 0.09],
	"forest": [[[783.99, 987.77], [1174.66]], 0.12],
	"whistle": [[[587.33, 739.99], [587.33, 739.99], [523.25, 659.25]], 0.22],   # S1 기차 기적
}
## 걷기 소리 두 가지(높낮이를 번갈아): 발 하나씩 다르게 들린다
const STEP_PITCH := [1.0, 0.86]
## 장면 이름. 곡이 있는 장면은 MUSIC_FILES에, 곡 없이 조용한 장면은 SILENT_SCENES에 있다.
const MUSIC := ["title", "town", "explore", "boss", "build", "snow", "snow_festival", "desert", "desert_festival", "cloud", "cloud_festival", "sea", "sea_festival", "dino", "dino_festival", "cave", "cave_festival"]
## 퀴즈·공부는 배경음악을 빼고 조용히(Joon 2026-12-19 "퀴즈/공부는 배경음악을 빼도 될 것 같아").
## 문제 창이 떠 있는 동안 앞 곡이 줄어 멈췄다가, 창이 닫히면 멈춘 자리에서 이어진다.
const SILENT_SCENES := ["quiz"]
const MUSIC_DIR := "res://assets/audio/music/%s.ogg"
## 장면 → 곡 파일 이름(확장자 빼고)
## 처음 화면·마을은 공개 곡(CC0, Joon 2026-12-19): 처음 = JRPG Piano(Joth), 마을 = Wintery loop(Emma_MA).
## 눈꽃 마을(S2)은 tools/gen_music.py가 만든 곡 "snow", 축제가 열린 뒤(S5)는 "snow_festival". 사막 마을(D)은 "desert"·"desert_festival". 구름 마을(C)은 "cloud"·"cloud_festival". 바닷속 마을(O)은 "sea"·"sea_festival". 쥐라기 마을(J)은 "dino"·"dino_festival". 땅속 마을(U)은 "cave"·"cave_festival".
## 출처는 THIRD_PARTY_NOTICES.md. 짓기·탐험·보스는 tools/gen_music.py가 만든 곡.
const MUSIC_FILES := {"title": "title_jrpg_piano", "town": "town_wintery_loop", "explore": "explore", "boss": "boss", "build": "build", "snow": "snow", "snow_festival": "snow_festival", "desert": "desert", "desert_festival": "desert_festival", "cloud": "cloud", "cloud_festival": "cloud_festival", "sea": "sea", "sea_festival": "sea_festival", "dino": "dino", "dino_festival": "dino_festival", "cave": "cave", "cave_festival": "cave_festival"}
const FADE_SCENE := 1.5
const FADE_OVERLAY := 0.8
## 2.2.0까지 쓰던 이름 → 장면(옛 호출을 위한 것)
const LEGACY := {"study": "quiz"}

var _sfx_players: Array[AudioStreamPlayer] = []
var _streams := {}
var _music := {}          # 장면 -> AudioStreamPlayer
var _gain := {}           # 장면 -> 지금 크기(0~1)
var _base_scene := ""     # 지역·화면이 정한 장면
var _overlays: Array = [] # [{scene, owner_id}] 위에 얹은 장면(마지막이 맨 위)
var _fade := FADE_SCENE
var _closed := false  # 종료 절차가 시작되면 새 소리를 내지 않는다.
var _step_i := 0
## S2: 걷기 소리 이름. 눈꽃 마을에서는 "snow_step"(뽀드득), 나머지는 "step".
var step_sound := "step"


func _ready() -> void:
	_ensure_bus("Music")
	_ensure_bus("SFX")
	for n in SFX:
		var path := "res://assets/audio/%s.wav" % n
		if ResourceLoader.exists(path):
			_streams[n] = load(path)
	for n in SYNTH.keys():
		_streams[n] = SongSynth.synth(SYNTH[n][0], float(SYNTH[n][1]))
	_streams["snow_step"] = crunch()
	_streams["sand_step"] = sand_shuffle()
	_streams["cloud_step"] = cloud_puff()
	_streams["sea_step"] = sea_step()
	_streams["dino_step"] = dino_step()
	_streams["cave_step"] = cave_step()
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_sfx_players.append(p)
	apply_volumes()
	EventBus.settings_changed.connect(apply_volumes)
	EventBus.settings_changed.connect(_refresh)
	EventBus.leveled_up.connect(func(_l): play_sfx("levelup"))
	EventBus.facility_stage_changed.connect(func(_f, _s): play_sfx("restore"))
	EventBus.achievement_unlocked.connect(func(_a): play_sfx("achievement"))
	EventBus.region_changed.connect(func(rid): play_scene(scene_for_region(rid)))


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


## 지역 id → 장면. 마을·시험 빈 지역 = 마을, 내 집 = 짓기, 보스 방 = 보스, 그 밖(숲·바닷가·모험 지도·스테이지) = 탐험.
static func scene_for_region(region_id: String) -> String:
	if region_id == "town" or region_id == "test_empty" or region_id == "" or region_id == "train_ride" or region_id == "balloon_ride" or region_id == "submarine_ride" or region_id == "timemachine_ride" or region_id == "tunnel_ride":
		return "town"
	if region_id == "snow_town":   # S2: 눈꽃 마을 왈츠, S5: 축제가 열린 뒤에는 축제 곡
		return "snow_festival" if TownTravel.festival_open("snow_town") else "snow"
	if region_id == "cloud_town":   # C2: 구름 마을 곡, C4: 무지개 축제가 열린 뒤에는 축제 곡
		return "cloud_festival" if TownTravel.festival_open("cloud_town") else "cloud"
	if region_id == "sea_town":   # O2: 바닷속 마을 곡, O4: 진주 축제가 열린 뒤에는 축제 곡
		return "sea_festival" if TownTravel.festival_open("sea_town") else "sea"
	if region_id == "dino_town":   # J2: 쥐라기 마을 곡, J4: 공룡 알 축제가 열린 뒤에는 축제 곡
		return "dino_festival" if TownTravel.festival_open("dino_town") else "dino"
	if region_id == "cave_town":   # U2: 땅속 마을 곡, U4: 수정 빛 축제가 열린 뒤에는 축제 곡
		return "cave_festival" if TownTravel.festival_open("cave_town") else "cave"
	if region_id == "desert_town":   # D2: 사막 마을 곡, D4: 오아시스 축제가 열린 뒤에는 축제 곡
		return "desert_festival" if TownTravel.festival_open("desert_town") else "desert"
	if region_id == "home":
		return "build"
	if region_id.ends_with("_boss"):
		return "boss"
	return "explore"


static func is_scene(scene: String) -> bool:
	return scene in MUSIC or scene in SILENT_SCENES


static func music_path(scene: String) -> String:
	return MUSIC_DIR % String(MUSIC_FILES.get(scene, scene))


func has_stream(sound: String) -> bool:
	if sound in MUSIC:
		return ResourceLoader.exists(music_path(sound))
	return _streams.has(sound)


## Q5: 정답 소리. 3번 이어서 맞히면부터 짧은 높은 음을 더하고 한 번에 한 칸(온음)씩 올린다(합성, 최대 6칸).
## 3 미만이면 보통 정답 소리만.
func play_correct(streak: int) -> void:
	play_sfx("correct")
	if streak < 3 or _closed:
		return
	var step := mini(streak - 3, 6)
	var f := 523.25 * pow(2.0, step * 2.0 / 12.0)
	var p := _sfx_players[_sfx_players.size() - 1]
	p.pitch_scale = 1.0
	p.stream = SongSynth.synth([[f], [f * 1.5]], 0.11)
	p.play()


static func streak_freq(streak: int) -> float:
	return 0.0 if streak < 3 else 523.25 * pow(2.0, mini(streak - 3, 6) * 2.0 / 12.0)


func play_sfx(sound: String, pitch: float = 1.0) -> void:
	if _closed or not _streams.has(sound):
		return
	for p in _sfx_players:
		if not p.playing:
			p.stream = _streams[sound]
			p.pitch_scale = pitch
			p.play()
			return
	_sfx_players[0].stream = _streams[sound]
	_sfx_players[0].pitch_scale = pitch
	_sfx_players[0].play()


## Q6: 걷기 소리. 두 가지 높이를 번갈아 낸다.
func play_step() -> void:
	_step_i = (_step_i + 1) % STEP_PITCH.size()
	play_sfx(step_sound if _streams.has(step_sound) else "step", float(STEP_PITCH[_step_i]))


## S2: 눈 밟는 "뽀드득" 소리. 씨앗을 고정한 짧은 잡음을 몇 번 끊어 만든다(파일 없음).
static func crunch() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.16)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026122
	var prev := 0.0
	for i in n:
		var t := float(i) / float(rate)
		var env := minf(1.0, t / 0.004) * maxf(0.0, 1.0 - t / 0.16)
		var grain := 1.0 if int(t * 90.0) % 3 != 2 else 0.25   # 잘게 끊기는 뽀드득
		var x := rng.randf_range(-1.0, 1.0)
		prev = prev * 0.55 + x * 0.45   # 거친 고음을 조금 줄인다
		data.encode_s16(i * 2, int(clampf(prev * env * grain * 0.55, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav


## D2: 모래 밟는 "사각" 소리(코드로 만듦). 뽀드득보다 부드럽고 짧은 바람 소리.
static func sand_shuffle() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.12)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026311
	var lp := 0.0
	for i in n:
		var t := float(i) / float(rate)
		var env := minf(1.0, t / 0.012) * pow(maxf(0.0, 1.0 - t / 0.12), 1.6)
		lp = lp * 0.82 + rng.randf_range(-1.0, 1.0) * 0.18   # 낮은 쪽만 남긴 부드러운 사각임
		data.encode_s16(i * 2, int(clampf(lp * env * 1.6, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav


## C2 구름 마을 발소리: 솜을 밟는 듯한 아주 부드러운 "폭"(낮은 소리 짧게, 파일 없이 합성)
static func cloud_puff() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.1)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026411
	var lp := 0.0
	for i in n:
		var t := float(i) / float(rate)
		var env := minf(1.0, t / 0.02) * pow(maxf(0.0, 1.0 - t / 0.1), 2.0)
		lp = lp * 0.93 + rng.randf_range(-1.0, 1.0) * 0.07
		var tone := sin(TAU * 140.0 * t) * 0.25
		data.encode_s16(i * 2, int(clampf((lp * 2.2 + tone) * env, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav


## O2 바닷속 마을 발소리: 모래 바닥을 살짝 딛는 소리 + 작은 거품 "뽀글"(파일 없이 합성)
static func sea_step() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.12)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026511
	var lp := 0.0
	for i in n:
		var t := float(i) / float(rate)
		var env := minf(1.0, t / 0.015) * pow(maxf(0.0, 1.0 - t / 0.12), 2.0)
		lp = lp * 0.9 + rng.randf_range(-1.0, 1.0) * 0.1
		var bt := maxf(0.0, t - 0.03)
		var bubble := sin(TAU * (520.0 + 1400.0 * bt) * bt) * exp(-bt * 60.0) * 0.35 if t > 0.03 else 0.0
		data.encode_s16(i * 2, int(clampf(lp * 1.6 * env + bubble, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav


## J2 쥐라기 마을 발소리: 흙을 딛는 낮은 "툭" + 양치식물 잎이 스치는 "사각"(파일 없이 합성)
static func dino_step() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.13)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026612
	var lp := 0.0
	for i in n:
		var t := float(i) / float(rate)
		var thud := sin(TAU * (110.0 - 260.0 * t) * t) * exp(-t * 38.0) * 0.55
		lp = lp * 0.55 + rng.randf_range(-1.0, 1.0) * 0.45
		var rustle := lp * 0.22 * minf(1.0, maxf(0.0, t - 0.02) / 0.02) * pow(maxf(0.0, 1.0 - t / 0.13), 2.0)
		data.encode_s16(i * 2, int(clampf(thud + rustle, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav


## U2 땅속 마을 발소리: 단단한 돌바닥을 딛는 짧은 "톡" + 동굴에 작게 돌아오는 메아리(파일 없이 합성)
static func cave_step() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.26)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026615
	var lp := 0.0
	var dry := PackedFloat32Array()
	dry.resize(n)
	for i in n:
		var t := float(i) / float(rate)
		lp = lp * 0.7 + rng.randf_range(-1.0, 1.0) * 0.3
		dry[i] = sin(TAU * (210.0 - 420.0 * minf(t, 0.2)) * t) * exp(-t * 60.0) * 0.42 + lp * exp(-t * 90.0) * 0.5
	var echo := int(rate * 0.085)
	for i in n:
		var v := dry[i] + (dry[i - echo] * 0.22 if i >= echo else 0.0) + (dry[i - echo * 2] * 0.08 if i >= echo * 2 else 0.0)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav


## 바탕 장면을 바꾼다(지역·처음 화면). 위에 얹은 장면이 있으면 그것이 끝난 뒤에 들린다.
func play_scene(scene: String) -> void:
	if not is_scene(scene) or scene == _base_scene:
		return
	_base_scene = scene
	_fade = FADE_SCENE
	_refresh()


## 옛 이름 호출(2.2.0까지): play_music("town"), play_music("study")
func play_music(track: String) -> void:
	var scene: String = LEGACY.get(track, track)
	play_scene(scene)


## 창 하나가 열려 있는 동안만 장면을 얹는다(창이 트리에서 빠지면 저절로 내려온다).
func push_scene(scene: String, owner_node: Node) -> void:
	if not is_scene(scene) or owner_node == null:
		return
	var oid := owner_node.get_instance_id()
	for o in _overlays:
		if o["owner_id"] == oid:
			return
	_overlays.append({"scene": scene, "owner_id": oid})
	owner_node.tree_exiting.connect(func(): pop_scene(oid), CONNECT_ONE_SHOT)
	_fade = FADE_OVERLAY
	_refresh()


func pop_scene(owner_id: int) -> void:
	var before := _overlays.size()
	for i in range(_overlays.size() - 1, -1, -1):
		if _overlays[i]["owner_id"] == owner_id:
			_overlays.remove_at(i)
	if _overlays.size() != before:
		_fade = FADE_OVERLAY
		_refresh()


## 지금 들려야 하는 장면(맨 위 얹은 장면, 없으면 바탕 장면).
func current_scene() -> String:
	if not _overlays.is_empty():
		return String(_overlays[-1]["scene"])
	return _base_scene


func base_scene() -> String:
	return _base_scene


func music_muted() -> bool:
	return Settings.music_volume <= 0.001 or Settings.master_volume <= 0.001


func _player(scene: String) -> AudioStreamPlayer:
	if _music.has(scene):
		return _music[scene]
	if scene in SILENT_SCENES or not has_stream(scene):
		return null
	var st = load(music_path(scene))
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	var p := AudioStreamPlayer.new()
	p.bus = "Music"
	p.stream = st
	p.volume_db = linear_to_db(0.001)
	add_child(p)
	_music[scene] = p
	_gain[scene] = 0.0
	return p


## 들려야 할 장면만 켜고 나머지는 줄여 멈춘다. 실제 크기 변화는 _process(겹쳐 바꾸기)가 한다.
func _refresh() -> void:
	if _closed:
		return
	if music_muted():
		for s in _music:
			_gain[s] = 0.0
			_apply_gain(s)
		return
	var want := current_scene()
	if want == "":
		return
	var p := _player(want)
	if p == null:
		return
	if not p.playing:
		p.play()
	p.stream_paused = false


func _process(delta: float) -> void:
	step_fade(delta)


## 겹쳐 바꾸기 한 걸음(시험에서도 부른다).
func step_fade(delta: float) -> void:
	var want := current_scene() if not music_muted() else ""
	var rate := delta / maxf(0.05, _fade)
	for s in _music:
		var g: float = _gain[s]
		var target := 1.0 if s == want else 0.0
		if g == target:
			continue
		g = minf(target, g + rate) if target > g else maxf(target, g - rate)
		if absf(g - target) < 0.0005:
			g = target
		_gain[s] = g
		_apply_gain(s)


func _apply_gain(scene: String) -> void:
	var p: AudioStreamPlayer = _music[scene]
	var g: float = _gain[scene]
	p.volume_db = linear_to_db(maxf(g, 0.001))
	if g <= 0.0 and p.playing:
		p.stream_paused = true   # 멈춘 자리를 기억했다가 다시 들릴 때 이어서


func gain_of(scene: String) -> float:
	return float(_gain.get(scene, 0.0))


func is_scene_paused(scene: String) -> bool:
	return not _music.has(scene) or (_music[scene] as AudioStreamPlayer).stream_paused or not (_music[scene] as AudioStreamPlayer).playing


func stop_music() -> void:
	_base_scene = ""
	_overlays.clear()
	for s in _music:
		_gain[s] = 0.0
		(_music[s] as AudioStreamPlayer).stop()


## 모든 소리를 멈춘다. 종료 직전에 재생 중인 스트림이 남으면 오디오 서버가 참조를 쥔 채
## 끝나 누수 경고가 나므로, 트리에서 빠질 때 반드시 정리한다.
func stop_all() -> void:
	stop_music()
	for p in _sfx_players:
		p.stop()
		p.stream = null
	for s in _music:
		(_music[s] as AudioStreamPlayer).stream = null
	_music.clear()
	_gain.clear()


## 종료 직전 호출: 모든 소리를 멈추고 이후 재생 요청을 막는다(닫히는 화면이 소리를 다시 켜지 않게).
func shutdown() -> void:
	_closed = true
	stop_all()


func _exit_tree() -> void:
	shutdown()
