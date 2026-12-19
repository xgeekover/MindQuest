class_name ItemArtStudio
extends Node
## X3: 코드로 그린 2D 물건 그림(ItemArt)을 한 번 그려 그림판(ItemThumbStudio 페이지)에 모아 둔다.
## 까닭: 칸마다 도형을 직접 그리면 칸 하나에 그리기 명령 묶음이 여러 개 생겨(블록 가게 9칸에 +120) 드로우콜이 크게 는다.
## 그림판 한 장에 모아 두면 같은 바탕 그림이라 한 번에 그려진다(상점 3D 그림과 같은 방법, R-15).
## 한 프레임에 들어온 요청을 모아 화면 밖 2D 그림판(SubViewport) 하나에 한꺼번에 그리고 칸마다 잘라 둔다.
## 그림을 만들 수 없는 환경(헤드리스)에서는 아무것도 하지 않고, ItemIcon이 그때그때 도형으로 그린다.

signal art_ready(key: String, tex: Texture2D)

const SIZE := ItemThumbStudio.SIZE
const PER_ROW := 8
const MAX_BATCH := 64

static var _cache := {}
static var _failed := {}
var _queue: Array = []      # [key, spec]
var _scheduled := false
var _busy := false
var _inflight := {}


static func studio(tree: SceneTree) -> ItemArtStudio:
	var s := tree.root.get_node_or_null("ItemArtStudio") as ItemArtStudio
	if s == null:
		s = ItemArtStudio.new()
		s.name = "ItemArtStudio"
		tree.root.add_child(s)
	return s


static func can_render() -> bool:
	return DisplayServer.get_name() != "headless"


static func cached(key: String) -> Texture2D:
	return _cache.get(key, null)


static func failed(key: String) -> bool:
	return _failed.has(key)


## spec: {kind, model, color, color2}
func request(key: String, spec: Dictionary) -> void:
	if not can_render() or _cache.has(key) or _failed.has(key) or _inflight.has(key):
		return
	for q in _queue:
		if String(q[0]) == key:
			return
	_queue.append([key, spec])
	if not _scheduled and not _busy:
		_scheduled = true
		_flush.call_deferred()


func _flush() -> void:
	_scheduled = false
	_busy = true
	while not _queue.is_empty():
		var batch: Array = _queue.slice(0, MAX_BATCH)
		_queue = _queue.slice(batch.size())
		for q in batch:
			_inflight[String(q[0])] = true
		await _render_batch(batch)
		for q in batch:
			_inflight.erase(String(q[0]))
	_busy = false


func _render_batch(batch: Array) -> void:
	var rows := int(ceil(batch.size() / float(PER_ROW)))
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE * mini(PER_ROW, batch.size()), SIZE * rows)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	for i in batch.size():
		var cell := _Cell.new()
		cell.spec = batch[i][1]
		cell.position = Vector2((i % PER_ROW) * SIZE, (i / PER_ROW) * SIZE)
		cell.size = Vector2(SIZE, SIZE)
		vp.add_child(cell)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	var made: Array = []
	for i in batch.size():
		var key := String(batch[i][0])
		if img == null or img.is_empty():
			_failed[key] = true
			continue
		var part := img.get_region(Rect2i((i % PER_ROW) * SIZE, (i / PER_ROW) * SIZE, SIZE, SIZE))
		if part.get_used_rect().size.x < 4:
			_failed[key] = true
			continue
		var tex := ItemThumbStudio._pack(part, false)
		_cache[key] = tex
		made.append([key, tex])
	ItemThumbStudio.flush_pages()   # 묶음 전체를 붙인 뒤 페이지마다 한 번만 올린다
	for m in made:
		art_ready.emit(String(m[0]), m[1])


class _Cell extends Control:
	var spec: Dictionary

	func _draw() -> void:
		var pad := SIZE * 0.04
		ItemArt.draw(self, Rect2(Vector2(pad, pad), Vector2(SIZE - pad * 2, SIZE - pad * 2)), String(spec.get("kind", "")),
			String(spec.get("model", "")), spec.get("color", Color.WHITE), spec.get("color2", Color.WHITE))
