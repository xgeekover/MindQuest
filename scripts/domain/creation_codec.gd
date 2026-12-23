class_name CreationCodec
extends RefCounted
## 창작물(그림·노래·플립북)을 작은 구조 데이터로 바꾸고 검사한다 (ADR-012, T-E5-04).
## - 그림은 이미지 파일이 아니라 "획" 목록으로 남긴다. 좌표는 캔버스 크기와 상관없이 0~1000 정수.
## - 노래는 음 이름 줄 + 켜진 칸 [줄, 박] 목록.
## - 플립북은 장마다 그림 획 목록.
## - 블록 친구(X8)는 12×8×18 칸의 색 글자(FigureData).
## 파일 하나는 64KB를 넘지 않는다. 점이 너무 많으면 가까운 점을 덜어 낸다.
## 순수 계산만 한다(파일·장면 트리 없음). 저장은 CreationStore, 서비스는 Studio가 맡는다.

const VERSION := 1
const KINDS := ["paint", "music", "flipbook", "figure"]
## 활동 id → 창작물 종류
const ACTIVITY_KIND := {"act_paint": "paint", "act_music": "music", "act_flipbook": "flipbook", "act_figure": "figure", "act_snowflake": "paint"}
const KIND_NAMES := {"paint": "그림", "music": "노래", "flipbook": "플립북", "figure": "블록 친구"}
const MAX_BYTES := 65536
const SCALE := 1000
## 캔버스 크기를 모를 때(화면에 붙기 전, 헤드리스 테스트) 쓰는 기준 크기. 플립북 미리보기와 같다.
const FALLBACK_SIZE := Vector2(600, 400)
const MAX_STROKES := 400
const MAX_POINTS := 5000        # 창작물 하나의 점 합계. 가장 큰 경우에도 파일이 64KB 아래(테스트로 확인)
const MIN_GAP := 3              # 정규화 좌표에서 이보다 가까운 점은 덜어 낸다
const MIN_WIDTH := 1
const MAX_WIDTH := 40
## O(3.6.0) 오르골: 낮은 솔~높은 솔(MusicBox.SCALE)과 64박까지. 예전 노래(도~높은 도, 8·16박)도 그대로 맞다.
const NOTE_NAMES := ["도", "레", "미", "파", "솔", "라", "시", "높은 도", "낮은 솔", "낮은 라", "낮은 시", "높은 레", "높은 미", "높은 파", "높은 솔"]
const MUSIC_STEPS := [8, 16, 24, 32, 48, 64]
const MUSIC_TEMPOS := ["slow", "normal", "fast"]
const MIN_FRAMES := 1
const MAX_FRAMES := 8
const FPS_CHOICES := [2.0, 4.0, 8.0]


static func kind_for_activity(activity_id: String) -> String:
	return String(ACTIVITY_KIND.get(activity_id, ""))


static func activity_for_kind(kind: String) -> String:
	for a in ACTIVITY_KIND.keys():
		if ACTIVITY_KIND[a] == kind:
			return String(a)
	return ""


static func _size_or_fallback(size: Vector2) -> Vector2:
	return size if size.x >= 1.0 and size.y >= 1.0 else FALLBACK_SIZE


## 캔버스 획 [{points: PackedVector2Array, color: Color, width: float}] → 저장용 [{c, w, p}]
## budget은 남은 점 개수(여러 장을 합쳐 셀 때 쓴다). 반환: {strokes, used}
static func encode_strokes(strokes: Array, canvas_size: Vector2, budget: int = MAX_POINTS) -> Dictionary:
	var sz := _size_or_fallback(canvas_size)
	var out: Array = []
	var used := 0
	for s in strokes:
		if out.size() >= MAX_STROKES or used >= budget:
			break
		var pts = s.get("points", PackedVector2Array())
		var flat: Array = []
		var last := Vector2i(-99999, -99999)
		var n: int = pts.size()
		for i in n:
			var p: Vector2 = pts[i]
			var q := Vector2i(clampi(roundi(p.x / sz.x * SCALE), 0, SCALE), clampi(roundi(p.y / sz.y * SCALE), 0, SCALE))
			var is_last := i == n - 1
			if flat.size() > 0 and absi(q.x - last.x) < MIN_GAP and absi(q.y - last.y) < MIN_GAP and not is_last:
				continue
			if flat.size() > 0 and q == last:
				continue
			if used >= budget:
				break
			flat.append(q.x)
			flat.append(q.y)
			last = q
			used += 1
		if flat.is_empty():
			continue
		var col: Color = s.get("color", Color.BLACK)
		out.append({"c": "#" + col.to_html(false), "w": clampi(roundi(float(s.get("width", 8.0))), MIN_WIDTH, MAX_WIDTH), "p": flat})
	return {"strokes": out, "used": used}


## 저장용 [{c, w, p}] → 캔버스 획. canvas_size가 0이면 기준 크기를 쓴다.
static func decode_strokes(data: Array, canvas_size: Vector2) -> Array:
	var sz := _size_or_fallback(canvas_size)
	var out: Array = []
	for s in data:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		var flat: Array = s.get("p", [])
		var pts := PackedVector2Array()
		for i in range(0, flat.size() - 1, 2):
			pts.append(Vector2(float(flat[i]) / SCALE * sz.x, float(flat[i + 1]) / SCALE * sz.y))
		if pts.is_empty():
			continue
		out.append({"points": pts, "color": Color(String(s.get("c", "#000000"))), "width": float(s.get("w", 8))})
	return out


## 다른 크기 캔버스로 옮길 때 획 좌표를 늘이거나 줄인다(굵기는 그대로).
static func rescale_strokes(strokes: Array, from: Vector2, to: Vector2) -> Array:
	var a := _size_or_fallback(from)
	var b := _size_or_fallback(to)
	var k := Vector2(b.x / a.x, b.y / a.y)
	var out: Array = []
	for s in strokes:
		var pts := PackedVector2Array()
		for p in s["points"]:
			pts.append(Vector2(p.x * k.x, p.y * k.y))
		out.append({"points": pts, "color": s["color"], "width": s["width"]})
	return out


static func encode_paint(strokes: Array, canvas_size: Vector2) -> Dictionary:
	var enc := encode_strokes(strokes, canvas_size)
	return {"v": VERSION, "kind": "paint", "strokes": enc["strokes"]}


## meter·tempo(O 3.6.0)는 예전 노래에 없으면 4박·보통으로 읽는다.
static func encode_music(rows: Array, steps: int, grid_on: Array, meter: int = 4, tempo: String = "normal") -> Dictionary:
	var notes: Array = []
	for r in grid_on.size():
		var line: Array = grid_on[r]
		for s in line.size():
			if line[s]:
				notes.append([r, s])
	var doc := {"v": VERSION, "kind": "music", "rows": rows.duplicate(), "steps": steps, "notes": notes}
	# 기본값(4박·보통)이면 적지 않는다: 예전 게임(3.5.0까지)도 이 노래를 그대로 연다.
	if meter != 4:
		doc["meter"] = meter
	if tempo != "normal":
		doc["tempo"] = tempo
	return doc


## frames: 장마다 캔버스 획 배열. 점 합계는 모든 장을 합쳐 MAX_POINTS까지.
static func encode_flipbook(frames: Array, canvas_size: Vector2, fps: float) -> Dictionary:
	var out: Array = []
	var budget := MAX_POINTS
	for f in frames:
		var enc := encode_strokes(f, canvas_size, budget)
		budget -= int(enc["used"])
		out.append(enc["strokes"])
	return {"v": VERSION, "kind": "flipbook", "fps": fps, "frames": out}


## 노래 데이터 → grid_on[row][step] (bool)
static func music_grid(doc: Dictionary) -> Array:
	var rows: Array = doc.get("rows", [])
	var steps := int(doc.get("steps", 8))
	var grid: Array = []
	for r in rows.size():
		var line: Array = []
		line.resize(steps)
		line.fill(false)
		grid.append(line)
	for n in doc.get("notes", []):
		var r := int(n[0])
		var s := int(n[1])
		if r >= 0 and r < rows.size() and s >= 0 and s < steps:
			grid[r][s] = true
	return grid


static func count_points(doc: Dictionary) -> int:
	var n := 0
	var lists = []
	if str(doc.get("kind", "")) == "paint":
		lists = [doc.get("strokes", [])]
	elif str(doc.get("kind", "")) == "flipbook":
		lists = doc.get("frames", [])
	# 망가진 파일도 읽다 멈추지 않게 형식을 하나씩 확인한다(형식 오류는 validate가 따로 잡는다).
	if typeof(lists) != TYPE_ARRAY:
		return 0
	for strokes in lists:
		if typeof(strokes) != TYPE_ARRAY:
			continue
		for s in strokes:
			if typeof(s) == TYPE_DICTIONARY and typeof(s.get("p")) == TYPE_ARRAY:
				n += int(Array(s["p"]).size() / 2.0)
	return n


## 저장해도 되는 문서인지. 문제가 없으면 빈 배열.
static func validate(doc) -> Array:
	var errs: Array = []
	if typeof(doc) != TYPE_DICTIONARY:
		return ["not an object"]
	var kind := str(doc.get("kind", ""))
	if not kind in KINDS:
		return ["unknown kind %s" % kind]
	if _num(doc.get("v", 0)) < 1 or _num(doc.get("v", 0)) > VERSION:
		errs.append("version %s" % str(doc.get("v")))
	match kind:
		"paint":
			_check_strokes(doc.get("strokes"), "strokes", errs)
		"music":
			var rows = doc.get("rows")
			var steps := int(_num(doc.get("steps", 0)))
			if typeof(rows) != TYPE_ARRAY or rows.is_empty() or rows.size() > NOTE_NAMES.size():
				errs.append("rows")
			else:
				for r in rows:
					if typeof(r) != TYPE_STRING or not r in NOTE_NAMES:
						errs.append("row name %s" % str(r))
			if not steps in MUSIC_STEPS:
				errs.append("steps %d" % steps)
			if doc.has("meter") and not _num(doc.get("meter")) in [3.0, 4.0]:
				errs.append("meter %s" % str(doc.get("meter")))
			if doc.has("tempo") and (typeof(doc.get("tempo")) != TYPE_STRING or not doc.get("tempo") in MUSIC_TEMPOS):
				errs.append("tempo %s" % str(doc.get("tempo")))
			var notes = doc.get("notes")
			if typeof(notes) != TYPE_ARRAY:
				errs.append("notes")
			elif typeof(rows) == TYPE_ARRAY:
				for n in notes:
					if typeof(n) != TYPE_ARRAY or n.size() != 2 or _num(n[0]) < 0 or _num(n[0]) >= rows.size() or _num(n[1]) < 0 or _num(n[1]) >= steps:
						errs.append("note %s" % str(n))
						break
		"flipbook":
			var frames = doc.get("frames")
			if typeof(frames) != TYPE_ARRAY or frames.size() < MIN_FRAMES or frames.size() > MAX_FRAMES:
				errs.append("frames")
			else:
				for i in frames.size():
					_check_strokes(frames[i], "frame %d" % i, errs)
			if not _num(doc.get("fps", 0)) in FPS_CHOICES:
				errs.append("fps")
		"figure":
			FigureData.check(doc, errs)
	if count_points(doc) > MAX_POINTS:
		errs.append("too many points")
	var allowed: Array = ["v", "kind", "size", "vox"] if kind == "figure" else ["v", "kind", "strokes", "rows", "steps", "notes", "frames", "fps", "meter", "tempo"]
	for k in doc.keys():
		if not String(k) in allowed:
			errs.append("unknown key %s" % k)
	return errs


static func _check_strokes(strokes, where: String, errs: Array) -> void:
	if typeof(strokes) != TYPE_ARRAY or strokes.size() > MAX_STROKES:
		errs.append(where)
		return
	for s in strokes:
		if typeof(s) != TYPE_DICTIONARY:
			errs.append(where + " stroke")
			return
		if typeof(s.get("c")) != TYPE_STRING:
			errs.append(where + " color")
			return
		var c := String(s.get("c", ""))
		if c.length() != 7 or not c.begins_with("#") or not c.substr(1).is_valid_hex_number():
			errs.append(where + " color")
			return
		var w := int(_num(s.get("w", 0)))
		if w < MIN_WIDTH or w > MAX_WIDTH:
			errs.append(where + " width")
			return
		var p = s.get("p")
		if typeof(p) != TYPE_ARRAY or p.is_empty() or p.size() % 2 != 0:
			errs.append(where + " points")
			return
		for v in p:
			if typeof(v) != TYPE_INT and typeof(v) != TYPE_FLOAT:
				errs.append(where + " point type")
				return
			if int(v) < 0 or int(v) > SCALE:
				errs.append(where + " point range")
				return


## 숫자가 아니면 -1(어느 검사도 통과하지 못하는 값). 망가진 파일에서 형 변환 오류를 막는다.
static func _num(v) -> float:
	return float(v) if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT else -1.0


## 저장할 글자(JSON). 크기 검사에 쓴다.
static func to_text(doc: Dictionary) -> String:
	return JSON.stringify(doc)


static func default_title(kind: String, n: int) -> String:
	return "%s %d" % [String(KIND_NAMES.get(kind, "작품")), n]
