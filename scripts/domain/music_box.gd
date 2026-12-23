class_name MusicBox
extends RefCounted
## O(3.6.0) 오르골: 음 이름·학년군별 음 범위와 길이·빠르기·태엽 규칙·예제 곡. 화면과 소리가 없는 순수 규칙이라 시험하기 쉽다.
## 소리는 MusicBoxPlayer, 저장 형식은 CreationCodec("music" 종류, 예전 노래도 그대로 읽힌다)이 맡는다.

## 낮은 음 → 높은 음. 이름표는 예전 작곡 패드(도~높은 도)와 같은 말을 쓴다.
const SCALE := ["낮은 솔", "낮은 라", "낮은 시", "도", "레", "미", "파", "솔", "라", "시", "높은 도", "높은 레", "높은 미", "높은 파", "높은 솔"]
## 가운데 도 = 261.63 Hz 기준. 오르골 소리는 MusicBoxPlayer가 한 옥타브 올려 맑게 낸다.
const FREQ := {
	"낮은 솔": 196.0, "낮은 라": 220.0, "낮은 시": 246.94,
	"도": 261.63, "레": 293.66, "미": 329.63, "파": 349.23, "솔": 392.0, "라": 440.0, "시": 493.88,
	"높은 도": 523.25, "높은 레": 587.33, "높은 미": 659.25, "높은 파": 698.46, "높은 솔": 783.99,
}
## 학년군별 음 범위(낮은 음, 높은 음)와 고를 수 있는 길이(박 수), 처음 길이
const BAND_RANGE := {1: ["도", "높은 도"], 2: ["낮은 솔", "높은 도"], 3: ["낮은 솔", "높은 솔"]}
const BAND_LENGTHS := {1: [16, 32, 48], 2: [16, 32, 48, 64], 3: [16, 32, 48, 64]}
const BAND_DEFAULT_LENGTH := {1: 16, 2: 32, 3: 32}
const PAGE := 16                     # 한 화면에 보이는 박 수
const METERS := [4, 3]               # 한 마디의 박 수(3은 왈츠)
const TEMPO := {"slow": 0.42, "normal": 0.32, "fast": 0.24}   # 한 박의 길이(초)
const TEMPO_NAMES := {"slow": "느리게", "normal": "보통", "fast": "빠르게"}

## 태엽: 0~1. 한 번 감으면 +0.25, 다 감으면 64박 동안 돈다. 0.15 아래에서는 점점 느려진다.
const WIND_STEP := 0.25
const FULL_WIND_STEPS := 64.0
const SLOW_BELOW := 0.15
const SLOWEST := 1.8                 # 다 풀리기 직전 한 박이 보통의 몇 배


## 학년군의 음(위에서 아래로: 높은 음 → 낮은 음). 화면 줄 순서와 같다.
static func rows_for(band: int) -> Array:
	var r: Array = BAND_RANGE.get(clampi(band, 1, 3), BAND_RANGE[3])
	var lo := SCALE.find(String(r[0]))
	var hi := SCALE.find(String(r[1]))
	var out: Array = []
	for i in range(hi, lo - 1, -1):
		out.append(SCALE[i])
	return out


static func lengths_for(band: int) -> Array:
	return BAND_LENGTHS.get(clampi(band, 1, 3), BAND_LENGTHS[3])


static func freq(name: String) -> float:
	return float(FREQ.get(name, 0.0))


## 태엽 감기: 넘치지 않게 더한다.
static func wind(energy: float, turns: int = 1) -> float:
	return clampf(energy + WIND_STEP * turns, 0.0, 1.0)


## 한 박을 돌 때 쓰는 태엽
static func spend_per_step() -> float:
	return 1.0 / FULL_WIND_STEPS


## 남은 태엽에 따른 한 박 길이 배수(1 = 제 빠르기). 다 풀려 갈수록 느려진다.
static func slow_factor(energy: float) -> float:
	if energy >= SLOW_BELOW:
		return 1.0
	var k := clampf(energy / SLOW_BELOW, 0.0, 1.0)
	return lerpf(SLOWEST, 1.0, k)


## 박마다 울릴 음 이름들. grid[row][step], rows는 그 줄의 음 이름.
static func events(rows: Array, grid: Array, steps: int) -> Array:
	var out: Array = []
	for s in steps:
		var names: Array = []
		for r in rows.size():
			if r < grid.size() and s < Array(grid[r]).size() and grid[r][s]:
				names.append(String(rows[r]))
		out.append(names)
	return out


## 예제 곡. 저작권이 끝난 곡과 이 게임을 위해 새로 지은 곡만 넣는다(저작권이 있는 곡은 음표로도 넣지 않는다).
## notes: [[박, 음 이름], …]. 학년군 범위 밖 음은 불러올 때 빠진다.
static func examples() -> Array:
	return [
		{"id": "twinkle", "name": "반짝반짝 작은 별", "credit": "프랑스 옛 노래(모차르트 변주곡 주제)", "meter": 4, "tempo": "normal",
			"steps": 48, "notes": _melody(["도", "도", "솔", "솔", "라", "라", "솔", "", "파", "파", "미", "미", "레", "레", "도", "",
				"솔", "솔", "파", "파", "미", "미", "레", "", "솔", "솔", "파", "파", "미", "미", "레", "",
				"도", "도", "솔", "솔", "라", "라", "솔", "", "파", "파", "미", "미", "레", "레", "도", ""])},
		{"id": "ode_to_joy", "name": "환희의 송가", "credit": "베토벤 교향곡 9번", "meter": 4, "tempo": "normal",
			"steps": 32, "notes": _melody(["미", "미", "파", "솔", "솔", "파", "미", "레", "도", "도", "레", "미", "미", "", "레", "",
				"미", "미", "파", "솔", "솔", "파", "미", "레", "도", "도", "레", "미", "레", "", "도", ""])},
		{"id": "mq_waltz", "name": "태엽 왈츠", "credit": "MIND QUEST를 위해 새로 지은 곡", "meter": 3, "tempo": "slow",
			"steps": 48, "notes": _waltz()},
	]


static func example(id: String) -> Dictionary:
	for e in examples():
		if String(e["id"]) == id:
			return e
	return {}


static func _melody(seq: Array) -> Array:
	var out: Array = []
	for i in seq.size():
		if String(seq[i]) != "":
			out.append([i, String(seq[i])])
	return out


## 3박 왈츠 16마디. 가락은 도~높은 도 안이라 1~2학년도 다 들어가고, 마디 첫 박 낮은 음(반주)은 3학년부터 들린다.
static func _waltz() -> Array:
	var melody := [
		["미", "", "솔"], ["높은 도", "", "시"], ["라", "", "미"], ["라", "", ""],
		["파", "", "라"], ["높은 도", "", "라"], ["솔", "", "파"], ["레", "", ""],
		["미", "", "솔"], ["라", "", "높은 도"], ["시", "", "높은 도"], ["라", "", ""],
		["파", "", "라"], ["솔", "", "레"], ["미", "", "레"], ["도", "", ""],
	]
	var bass := ["도", "도", "낮은 라", "낮은 라", "낮은 라", "낮은 라", "낮은 솔", "낮은 솔",
		"도", "낮은 라", "낮은 솔", "낮은 라", "낮은 라", "낮은 솔", "도", "도"]
	var out: Array = []
	for bar in melody.size():
		for beat in 3:
			var nm := String(melody[bar][beat])
			if nm != "":
				out.append([bar * 3 + beat, nm])
		if String(bass[bar]) != String(melody[bar][0]):
			out.append([bar * 3, String(bass[bar])])
	return out
