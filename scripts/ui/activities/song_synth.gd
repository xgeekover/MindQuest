class_name SongSynth
extends RefCounted
## 사인파 합성(듣기 문항·효과음. 노래 작품은 O 3.6.0부터 MusicBoxPlayer가 낸다). 소리 파일을 만들지 않고 메모리의 WAV 스트림만 돌려준다.

const MIX_RATE := 22050
const STEP_SEC := 0.3
const NOTES := {
	"도": 261.63, "레": 293.66, "미": 329.63, "파": 349.23, "솔": 392.0, "라": 440.0, "시": 493.88, "높은 도": 523.25,
}


## step_freqs: 박마다 주파수 배열. 비면 쉼표(무음).
static func synth(step_freqs: Array, step_sec: float) -> AudioStreamWAV:
	var per := int(MIX_RATE * step_sec)
	var data := PackedByteArray()
	data.resize(per * step_freqs.size() * 2)
	var idx := 0
	for freqs in step_freqs:
		var amp := 0.0 if freqs.is_empty() else 0.5 / sqrt(float(freqs.size()))
		for i in per:
			var t := float(i) / MIX_RATE
			var env := minf(1.0, t / 0.01) * maxf(0.0, 1.0 - t / step_sec)
			var v := 0.0
			for f in freqs:
				v += sin(TAU * float(f) * t)
			var sample := int(clampf(v * amp * env, -1.0, 1.0) * 32767.0)
			data.encode_s16(idx, sample)
			idx += 2
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = data
	return wav


## rows(음 이름) × grid_on[row][step] → 노래
static func song(rows: Array, grid_on: Array, steps: int) -> AudioStreamWAV:
	var seq: Array = []
	for s in steps:
		var freqs: Array = []
		for r in rows.size():
			if r < grid_on.size() and s < grid_on[r].size() and grid_on[r][s]:
				freqs.append(float(NOTES.get(String(rows[r]), 261.63)))
		seq.append(freqs)
	return synth(seq, STEP_SEC)


## Q3 듣기 문항: 소리 조각 여럿을 차례로, 사이에 쉼을 두고 이어 붙인다.
## parts: [{"notes": [음, …], "step": 박 길이(초)}]. 음은 "도"처럼 이름 하나, 또는 [이름, 박 수, 세기 0~1].
## 이름이 ""이면 그 박은 쉰다. 모르는 이름은 쉼으로 본다(문항 데이터가 잘못돼도 소리가 튀지 않게).
static func clip(parts: Array, gap_sec: float = 0.6) -> AudioStreamWAV:
	var data := PackedByteArray()
	for pi in parts.size():
		var part = parts[pi]
		if typeof(part) != TYPE_DICTIONARY:
			continue
		var step := clampf(_f(part.get("step", STEP_SEC), STEP_SEC), 0.08, 2.0)
		var notes = part.get("notes", [])
		if typeof(notes) != TYPE_ARRAY:
			continue
		for n in notes:
			var nm := ""
			var beats := 1.0
			var gain := 1.0
			if typeof(n) == TYPE_ARRAY:
				nm = str(n[0]) if n.size() > 0 else ""
				beats = clampf(_f(n[1], 1.0), 0.25, 8.0) if n.size() > 1 else 1.0
				gain = clampf(_f(n[2], 1.0), 0.0, 1.0) if n.size() > 2 else 1.0
			else:
				nm = str(n)
			_append_tone(data, float(NOTES.get(nm, 0.0)), step * beats, gain)
		if pi < parts.size() - 1:
			_append_tone(data, 0.0, gap_sec, 0.0)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = data
	return wav


## 숫자가 아니면 기본값(Q7 fuzz: 망가진 문항 소리 값)
static func _f(v, d: float) -> float:
	return float(v) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else d


static func _append_tone(data: PackedByteArray, freq: float, sec: float, gain: float) -> void:
	var per := int(MIX_RATE * sec)
	var start := data.size()
	data.resize(start + per * 2)
	for i in per:
		var t := float(i) / MIX_RATE
		var v := 0.0
		if freq > 0.0 and gain > 0.0:
			# 끝 0.06초만 줄여 박이 또렷하게 끊기게(길게 끄는 소리는 길게 들림)
			var env := minf(1.0, t / 0.01) * clampf((sec - t) / 0.06, 0.0, 1.0)
			v = sin(TAU * freq * t) * 0.5 * gain * env
		data.encode_s16(start + i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
