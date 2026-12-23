class_name SandBottleRules
extends RefCounted
## D3 모래 병 쌓기 규칙(PLAN_D §4). 병 하나는 똑같은 여덟 칸. 칸마다 색모래 한 가지(색 번호 0~7)를 붓는다.
## 채운 칸 수를 "8분의 몇"으로, 색마다 차지한 몫을 분수로 보여 준다(5~6학년은 약분한 꼴도 함께).
## 저장 형식: 색 번호 배열(아래 칸부터). 모르는 값은 버리고 여덟 칸을 넘지 않는다.

const LAYERS := 8
const NAMES := ["빨강", "주황", "노랑", "초록", "하늘", "파랑", "보라", "하양"]
const COLORS := ["#e57373", "#ffb74d", "#ffe066", "#81c784", "#4fc3f7", "#5c6bc0", "#ba68c8", "#fbf6ec"]


static func sanitize(v) -> Array:
	var out: Array = []
	if typeof(v) != TYPE_ARRAY:
		return out
	for x in v:
		if out.size() >= LAYERS:
			break
		if typeof(x) in [TYPE_INT, TYPE_FLOAT] and int(x) >= 0 and int(x) < NAMES.size() and float(x) == float(int(x)):
			out.append(int(x))
	return out


static func is_full(layers: Array) -> bool:
	return layers.size() >= LAYERS


static func color_of(i: int) -> Color:
	return Color(COLORS[clampi(i, 0, COLORS.size() - 1)])


## 최대공약수로 나눈 분수 [분자, 분모]. 0이면 [0, 1].
static func reduced(num: int, den: int) -> Array:
	if num <= 0 or den <= 0:
		return [0, 1]
	var a := num
	var b := den
	while b != 0:
		var t := a % b
		a = b
		b = t
	return [num / a, den / a]


## "8분의 3". band 3이고 약분되면 "8분의 4(= 2분의 1)", 꽉 차면 "8분의 8(= 1)".
static func fraction_text(num: int, band: int = 2) -> String:
	var s := "%d분의 %d" % [LAYERS, num]
	if band >= 3:
		if num == LAYERS:
			s += "(= 1)"
		else:
			var r := reduced(num, LAYERS)
			if num > 0 and int(r[1]) != LAYERS:
				s += "(= %d분의 %d)" % [int(r[1]), int(r[0])]
	return s


## 지금 병을 아이 눈높이 한 줄로. band 1: "8칸 중 3칸을 채웠어요", 그 위: "8칸 중 3칸 = 8분의 3".
static func fill_text(layers: Array, band: int) -> String:
	var n := mini(layers.size(), LAYERS)
	if n == 0:
		return "빈 병이에요. 아래 색을 눌러 모래를 부어 보세요."
	if band <= 1:
		return "8칸 중 %d칸을 채웠어요." % n if n < LAYERS else "8칸을 모두 채웠어요!"
	return "%d칸 중 %d칸 = %s" % [LAYERS, n, fraction_text(n, band)]


## 색마다 몇 칸인지: [[색 번호, 칸 수], …] 처음 나온 차례대로.
static func color_counts(layers: Array) -> Array:
	var order: Array = []
	var cnt := {}
	for x in layers:
		if not cnt.has(x):
			cnt[x] = 0
			order.append(x)
		cnt[x] += 1
	var out: Array = []
	for x in order:
		out.append([int(x), int(cnt[x])])
	return out
