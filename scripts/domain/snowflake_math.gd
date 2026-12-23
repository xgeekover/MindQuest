class_name SnowflakeMath
extends RefCounted
## S4 눈 결정: 획을 가운데를 중심으로 60°씩 여섯 번 돌리고, 가로선 기준 거울 모양도 더해 열두 벌로 펼친다(정육각형의 대칭).
## 순수 계산(엔진 노드 없음).

const TURNS := 6


## strokes: [{points: PackedVector2Array, color, width}] → 열두 벌 펼친 획(원래 획이 맨 앞)
static func expand(strokes: Array, center: Vector2) -> Array:
	var out: Array = []
	for mirror in [false, true]:
		for k in TURNS:
			var ang := TAU * float(k) / float(TURNS)
			for s in strokes:
				var src: PackedVector2Array = s["points"]
				var pts := PackedVector2Array()
				pts.resize(src.size())
				for i in src.size():
					var d: Vector2 = src[i] - center
					if mirror:
						d.y = -d.y
					pts[i] = center + d.rotated(ang)
				out.append({"points": pts, "color": s["color"], "width": s["width"]})
	return out
