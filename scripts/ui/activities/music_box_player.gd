class_name MusicBoxPlayer
extends Node
## O(3.6.0) 오르골 소리. 빗살(금속 판)을 튕기는 소리 한 조각을 코드로 한 번만 만들고, 음 높이만 바꿔 여러 개를 겹쳐 울린다
## (AudioStreamPolyphonic). 소리 파일을 더하지 않는다. 높은 음은 짧게, 낮은 음은 길게 울려 실제 오르골처럼 들린다.
## spring = true면 태엽(energy)을 쓰며 곡을 되풀이하고, 다 풀려 가면 느려지다 멈춘다.

signal step_played(step: int)
signal finished

const BASE_HZ := 523.25              # 소리 조각의 음(높은 도). 음 이름 주파수의 2배로 울린다(한 옥타브 위)
const SAMPLE_SEC := 1.8
const MIX_RATE := 22050

static var _tine: AudioStreamWAV

var rows: Array = []
var grid: Array = []
var steps := 16
var step_sec := 0.32
var spring := false                  # true: 태엽으로 돌기(되풀이)
var energy := 0.0                    # 태엽 0~1
var playing := false
var step := -1                       # 방금 울린 박
var _t := 0.0                        # 다음 박까지 남은 시간
var _player: AudioStreamPlayer
var _pb: AudioStreamPlaybackPolyphonic


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	var poly := AudioStreamPolyphonic.new()
	poly.polyphony = 24
	_player.stream = poly
	add_child(_player)


## 빗살 소리 조각: 바탕음 + 2·3배음(빨리 사라짐) + 아주 짧은 처음 딸깍
static func tine() -> AudioStreamWAV:
	if _tine:
		return _tine
	var n := int(MIX_RATE * SAMPLE_SEC)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / MIX_RATE
		var attack := minf(1.0, t / 0.003)
		var v := sin(TAU * BASE_HZ * t) * exp(-t / 0.55)
		v += 0.30 * sin(TAU * BASE_HZ * 2.0 * t) * exp(-t / 0.18)
		v += 0.12 * sin(TAU * BASE_HZ * 3.01 * t) * exp(-t / 0.07)
		v *= attack * 0.42
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = MIX_RATE
	w.stereo = false
	w.data = data
	_tine = w
	return _tine


## 한 음을 튕긴다. 화음이면 count만큼 조금씩 작게.
func strike(note_name: String, count: int = 1) -> void:
	var f := MusicBox.freq(note_name)
	if f <= 0.0:
		return
	if _pb == null or not _player.playing:
		_player.play()
		_pb = _player.get_stream_playback() as AudioStreamPlaybackPolyphonic
	if _pb == null:
		return
	var vol := -2.0 - 3.0 * log(maxf(1.0, float(count))) / log(2.0)
	_pb.play_stream(tine(), 0.0, vol, f * 2.0 / BASE_HZ)


## 곡을 처음부터 한 번(spring이면 태엽이 다할 때까지 되풀이) 돌린다.
func play(p_rows: Array, p_grid: Array, p_steps: int, p_step_sec: float, p_spring: bool = false) -> void:
	rows = p_rows
	grid = p_grid
	steps = maxi(1, p_steps)
	step_sec = clampf(p_step_sec, 0.12, 1.0)
	spring = p_spring
	if spring and energy <= 0.0:
		return
	playing = true
	step = -1
	_t = 0.0


## cut이면 울리던 소리도 바로 끊는다(멈추기 단추). 곡이 끝나 멈출 때는 마지막 음이 자연스럽게 사라지게 둔다.
func stop(cut: bool = true) -> void:
	if cut and _player and _player.playing:
		_player.stop()
		_pb = null
	if not playing:
		return
	playing = false
	step = -1
	finished.emit()


## 저장한 노래(CreationCodec "music")를 한 번 들려준다.
func play_doc(doc: Dictionary) -> void:
	var t := String(doc.get("tempo", "normal"))
	play(Array(doc.get("rows", [])), CreationCodec.music_grid(doc), int(doc.get("steps", 8)), float(MusicBox.TEMPO.get(t, MusicBox.TEMPO["normal"])))


func _process(delta: float) -> void:
	tick(delta)


## 시간이 흘러 박이 바뀌면 그 박의 음을 울린다. 시험에서 직접 부른다.
func tick(delta: float) -> void:
	if not playing:
		return
	_t -= delta
	while playing and _t <= 0.0:
		_advance()


func _advance() -> void:
	var nxt := step + 1
	if nxt >= steps:
		if not spring:
			stop(false)
			return
		nxt = 0
	if spring:
		if energy <= 0.0:
			stop(false)
			return
		energy = maxf(0.0, energy - MusicBox.spend_per_step())
	step = nxt
	var names: Array = []
	for r in rows.size():
		if r < grid.size() and step < Array(grid[r]).size() and grid[r][step]:
			names.append(String(rows[r]))
	for nm in names:
		strike(nm, names.size())
	_t += step_sec * (MusicBox.slow_factor(energy) if spring else 1.0)
	step_played.emit(step)
