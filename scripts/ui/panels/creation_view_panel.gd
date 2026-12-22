class_name CreationViewPanel
extends ModalPanel
## 작품 하나 크게 보기(확장 E5). 그림은 그대로, 플립북은 정한 빠르기로 넘기고, 노래는 칸 그림과 함께 들려준다.

var creation_id := ""
var _doc: Dictionary = {}
var _frames: Array = []
var _pic: TextureRect
var _frame_label: Label
var _player: AudioStreamPlayer
var _t := 0.0
var _i := 0
var _playing := true
var _play_btn: Button


func _ready() -> void:
	panel_size = Vector2(900, 620)
	var e := Studio.entry(creation_id)
	title_text = Studio.title_of(e) if not e.is_empty() else "작품"
	var res := Studio.load_creation(creation_id)
	if res["ok"]:
		_doc = res["data"]
	else:
		title_text = Studio.BROKEN_TITLE
	super._ready()


func _build() -> void:
	if _doc.is_empty():
		body.add_child(UiTheme.label("이 작품은 파일이 망가져서 열 수 없어요.", 0, "ink"))
		return
	var kind := String(_doc.get("kind", ""))
	var e := Studio.entry(creation_id)
	var made := String(e.get("created_at", "")).substr(0, 10)
	body.add_child(UiTheme.label("%s · %s" % [CreationCodec.KIND_NAMES.get(kind, ""), made], -2, "ink_soft"))
	_pic = TextureRect.new()
	_pic.custom_minimum_size = Vector2(840, 430)
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	body.add_child(_pic)
	var row := UiTheme.hbox(10)
	body.add_child(row)
	match kind:
		"paint":
			_pic.texture = CreationRender.texture(_doc, Vector2i(600, 400))
		"flipbook":
			for i in CreationRender.frame_count(_doc):
				_frames.append(CreationRender.texture(_doc, Vector2i(600, 400), i))
			_pic.texture = _frames[0] if not _frames.is_empty() else null
			_frame_label = UiTheme.label("", -2, "ink_soft")
			row.add_child(_frame_label)
			row.add_child(UiTheme.spacer())
			_play_btn = UiTheme.ghost_button("멈추기", _toggle_play, -2)
			row.add_child(_play_btn)
			row.add_child(UiTheme.ghost_button("다음 장", _next_frame, -2))
			_show_frame()
		"figure":
			# X8: 블록 친구는 3D로 천천히 돌려 보여 준다(끌어서 직접 돌리기).
			_pic.visible = false
			var stage := FigureStage.new()
			stage.name = "FigureStage"
			stage.custom_minimum_size = Vector2(840, 430)
			body.add_child(stage)
			body.move_child(stage, _pic.get_index())
			stage.set_cells(FigureData.decode(String(_doc.get("vox", ""))))
			row.add_child(UiTheme.label("끌어서 돌려 볼 수 있어요.", -2, "ink_soft"))
			if Studio.companion_id() == creation_id:
				row.add_child(UiTheme.spacer())
				row.add_child(UiTheme.label("지금 같이 다니는 친구예요.", -2, "success", "bold"))
		"music":
			_pic.texture = ImageTexture.create_from_image(CreationRender.music_image(_doc, Vector2i(640, 360)))
			_player = AudioStreamPlayer.new()
			_player.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
			add_child(_player)
			row.add_child(UiTheme.button("듣기", _play_song))
			row.add_child(UiTheme.ghost_button("멈추기", func(): _player.stop()))
			_play_song()


func _play_song() -> void:
	_player.stream = SongSynth.song(_doc.get("rows", []), CreationCodec.music_grid(_doc), int(_doc.get("steps", 8)))
	_player.play()


func _toggle_play() -> void:
	_playing = not _playing
	_play_btn.text = "멈추기" if _playing else "움직이기"


func _next_frame() -> void:
	_playing = false
	_play_btn.text = "움직이기"
	_i = (_i + 1) % maxi(1, _frames.size())
	_show_frame()


func _show_frame() -> void:
	if _frames.is_empty():
		return
	_pic.texture = _frames[_i]
	if _frame_label:
		_frame_label.text = "%d / %d장" % [_i + 1, _frames.size()]


func _process(delta: float) -> void:
	if _frames.size() < 2 or not _playing:
		return
	_t += delta
	if _t >= 1.0 / maxf(1.0, float(_doc.get("fps", 4.0))):
		_t = 0.0
		_i = (_i + 1) % _frames.size()
		_show_frame()
