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
	return ImageTexture.create_from_image(image(strokes_of(doc, frame), size))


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
