class_name SongSynth
extends RefCounted
## 사인파 합성(작곡 패드·작품 보기 공용). 소리 파일을 만들지 않고 메모리의 WAV 스트림만 돌려준다.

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
