class_name CreationRender
extends RefCounted
## 저장한 작품을 그림(Image)으로 그린다(내 집 액자·마을 게시판·보관함 썸네일). 파일로 내보내지 않는다(CP-10).
## 획은 정규화 좌표(0~1000)라 어떤 크기로도 그릴 수 있다. 굵기는 원래 캔버스(기준 600×400) 비율로 줄인다.

const PAPER := Color.WHITE


## 그림 데이터의 획 목록(paint는 strokes, flipbook은 frame 장)
static func strokes_of(doc: Dictionary, frame: int = 0) -> Array:
	match String(doc.get("kind", "")):
		"paint":
			return doc.get("strokes", [])
		"flipbook":
			var fr: Array = doc.get("frames", [])
			if fr.is_empty():
				return []
			return fr[clampi(frame, 0, fr.size() - 1)]
	return []


static func frame_count(doc: Dictionary) -> int:
	return Array(doc.get("frames", [])).size() if String(doc.get("kind", "")) == "flipbook" else 1


## 획 목록 → 그림. size는 픽셀.
static func image(strokes: Array, size: Vector2i) -> Image:
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	img.fill(PAPER)
	var k := float(size.x) / CreationCodec.FALLBACK_SIZE.x
	for s in strokes:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		var col := Color(String(s.get("c", "#000000")))
		var r := maxf(0.6, float(s.get("w", 8)) * k * 0.5)
		var flat: Array = s.get("p", [])
		var prev := Vector2(-1, -1)
		for i in range(0, flat.size() - 1, 2):
			var p := Vector2(float(flat[i]) / CreationCodec.SCALE * size.x, float(flat[i + 1]) / CreationCodec.SCALE * size.y)
			if prev.x < 0:
				_dot(img, p, r, col)
			else:
				var d := prev.distance_to(p)
				var steps := maxi(1, int(ceil(d / maxf(0.5, r * 0.6))))
				for t in steps:
					_dot(img, prev.lerp(p, float(t + 1) / steps), r, col)
			prev = p
	return img


static func _dot(img: Image, c: Vector2, r: float, col: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var ri := int(ceil(r))
	for y in range(maxi(0, int(c.y) - ri), mini(h, int(c.y) + ri + 1)):
		for x in range(maxi(0, int(c.x) - ri), mini(w, int(c.x) + ri + 1)):
			if Vector2(x + 0.5, y + 0.5).distance_squared_to(c) <= r * r:
				img.set_pixel(x, y, col)


static func texture(doc: Dictionary, size: Vector2i, frame: int = 0) -> ImageTexture:
	if String(doc.get("kind", "")) == "figure":
		return ImageTexture.create_from_image(figure_image(doc, size))
	return ImageTexture.create_from_image(image(strokes_of(doc, frame), size))


## X8 블록 친구 → 비스듬히 본 블록 그림(앞·윗면·오른쪽 면). 앞에서 오른쪽 위로 깊이가 보인다.
static func figure_image(doc: Dictionary, size: Vector2i, bg: Color = Color("#e3f1fa")) -> Image:
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	img.fill(bg)
	var cells := FigureData.decode(String(doc.get("vox", "")))
	var b := FigureData.bounds(cells)
	if b.is_empty():
		return img
	var lo: Vector3i = b["min"]
	var hi: Vector3i = b["max"]
	var span: Vector3i = hi - lo + Vector3i.ONE
	# 칸 크기 s(짝수), 깊이 밀림 d = s/2. 그림 크기 = 가로 span.x*s + span.z*d, 세로 span.y*s + span.z*d
	var s := 2
	while true:
		var n := s + 2
		var d2 := n >> 1
		if span.x * n + span.z * d2 > size.x - 8 or span.y * n + span.z * d2 > size.y - 8:
			break
		s = n
	var d := s >> 1
	var w := span.x * s + span.z * d
	var h := span.y * s + span.z * d
	var ox := (size.x - w) >> 1
	var oy := ((size.y - h) >> 1) + h      # 바닥 기준선(맨 앞 줄의 아래)
	for z in range(lo.z, hi.z + 1):
		var back := hi.z - z            # 0 = 맨 앞
		for y in range(lo.y, hi.y + 1):
			for x in range(lo.x, hi.x + 1):
				var v := int(cells[FigureData.idx(x, y, z)])
				if v == 0:
					continue
				var col := FigureData.color_of(v)
				var sx := ox + (x - lo.x) * s + back * d
				var sy := oy - (y - lo.y) * s - back * d
				# 앞면
				img.fill_rect(Rect2i(sx, sy - s, s, s), col)
				# 윗면(위에 블록이 없을 때)
				if not FigureData.inside(x, y + 1, z) or cells[FigureData.idx(x, y + 1, z)] == 0:
					var top := col.lightened(0.18)
					for r in d:
						img.fill_rect(Rect2i(sx + r + 1, sy - s - 1 - r, s, 1).intersection(Rect2i(0, 0, size.x, size.y)), top)
				# 오른쪽 면(오른쪽에 블록이 없을 때)
				if not FigureData.inside(x + 1, y, z) or cells[FigureData.idx(x + 1, y, z)] == 0:
					var side := col.darkened(0.22)
					for c in d:
						img.fill_rect(Rect2i(sx + s + c, sy - s - c, 1, s).intersection(Rect2i(0, 0, size.x, size.y)), side)
				# 블록 테두리(레고처럼 칸이 보이게). 칸이 작으면 테두리가 그림을 덮으니 옅게만.
				var edge := col.darkened(0.3 if s >= 8 else 0.12)
				img.fill_rect(Rect2i(sx, sy - 1, s, 1), edge)
				img.fill_rect(Rect2i(sx + s - 1, sy - s, 1, s), edge)
	return img


## 노래 → 악보 칸 그림(줄 = 음, 칸 = 박)
static func music_image(doc: Dictionary, size: Vector2i) -> Image:
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	img.fill(Color("#fff8e1"))
	var grid := CreationCodec.music_grid(doc)
	var rows := grid.size()
	if rows == 0:
		return img
	var steps: int = Array(grid[0]).size()
	var cw := float(size.x) / steps
	var ch := float(size.y) / rows
	var cols := ["#e53935", "#fb8c00", "#f6c21c", "#43a047", "#1e88e5", "#3949ab", "#8e24aa", "#d81b60"]
	for r in rows:
		for s in steps:
			if grid[r][s]:
				img.fill_rect(Rect2i(int(s * cw) + 1, int(r * ch) + 1, maxi(1, int(cw) - 2), maxi(1, int(ch) - 2)), Color(cols[r % cols.size()]))
	return img
