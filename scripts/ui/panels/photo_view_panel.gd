class_name PhotoViewPanel
extends ModalPanel
## 내 땅 사진 하나 크게 보기(W6). 사진은 보기만 한다(밖으로 내보내기 없음, OD-07 A와 같음).

var photo_id := ""
var _tex: Texture2D


func _ready() -> void:
	panel_size = Vector2(1000, 620)
	var img := Studio.photo_image(photo_id)
	if img != null:
		_tex = ImageTexture.create_from_image(img)
	title_text = PhotoStore.title_of(photo_id) if _tex != null else "열 수 없는 사진"
	super._ready()


func _build() -> void:
	if _tex == null:
		body.add_child(UiTheme.label("이 사진은 파일이 망가져서 열 수 없어요.", 0, "ink"))
		return
	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(900, 480)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture = _tex
	body.add_child(pic)
