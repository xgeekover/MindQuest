class_name CreationsPanel
extends ModalPanel
## 작품 보관함(확장 E5, T-E5-03·05, ADR-012).
## - 그림·노래·플립북을 종류별로 12개까지 모은다. 보기·이름 바꾸기·마을에 걸기·지우기(두 번 확인).
## - 내 집 전시 가구에서 열면(pick_key) 그 가구에 걸 작품을 고른다.
## - 파일이 망가진 작품은 "열 수 없는 작품"으로 보이고, 지우기만 할 수 있다. 나머지는 그대로 열린다.
## - 밖으로 내보내기(PC에 그림 파일 저장)는 없다(OD-07 기본안 A).
## - X8: '블록 친구' 칸. "같이 다니기"로 따라다닐 친구 한 명을 고른다(바꾸기는 여기서만, Joon 2026-12-20). 마을에는 걸지 않는다.
## - W6: '사진' 칸(kind = "photo")에 내 땅에서 찍은 사진을 24장까지 둔다. 보기·지우기(두 번 확인)만 한다(마을에 걸지 않음).

var host: Node
## 내 집 전시 가구 자리. 비어 있지 않으면 '고르기' 모드.
var pick_key := ""
var kind := "paint"
var _confirm_id := ""
var _rename_id := ""
var _msg := ""

const PHOTO := "photo"


func _ready() -> void:
	title_text = "작품 보관함"
	if pick_key != "":
		var e := Studio.entry_at(pick_key)
		var sp := HomeRules.spec(Content.item(String(e.get("item", ""))))
		if not sp.is_empty() and String(sp["display"]) != "":
			kind = String(sp["display"])
			title_text = "%s에 걸 작품 고르기" % String(Content.item(String(e.get("item", ""))).get("name", ""))
	super._ready()


func _build() -> void:
	if pick_key == "":
		var tabs := UiTheme.hbox(8)
		body.add_child(tabs)
		for k in CreationCodec.KINDS:
			var text := "%s %d/%d" % [CreationCodec.KIND_NAMES[k], Studio.count(k), Studio.PER_KIND_MAX]
			tabs.add_child(UiTheme.button(text, _set_kind.bind(k)) if kind == k else UiTheme.ghost_button(text, _set_kind.bind(k)))
		var pt := "사진 %d/%d" % [Studio.photo_count(), PhotoStore.MAX]
		tabs.add_child(UiTheme.button(pt, _set_kind.bind(PHOTO)) if kind == PHOTO else UiTheme.ghost_button(pt, _set_kind.bind(PHOTO)))
		tabs.add_child(UiTheme.spacer())
		tabs.add_child(UiTheme.label("마을 게시판 %d/%d" % [Studio.gallery_ids().size(), StudioSlice.GALLERY_MAX], -2, "ink_soft", "bold"))
	else:
		var row := UiTheme.hbox(8)
		body.add_child(row)
		row.add_child(UiTheme.label("걸 %s을 고르세요." % CreationCodec.KIND_NAMES[kind] if kind != "music" else "넣을 노래를 고르세요.", 0, "ink"))
		row.add_child(UiTheme.spacer())
		if String(Studio.entry_at(pick_key).get("show", "")) != "":
			row.add_child(UiTheme.ghost_button("비워 두기", _pick.bind(""), -2))
	if _msg != "":
		var m := UiTheme.label(_msg, -2, "primary", "bold")
		m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(m)
	if kind == PHOTO:
		_build_photos()
		return
	var items := Studio.list(kind)
	if items.is_empty():
		var e := UiTheme.label("아직 %s 없어요. %s에서 만든 뒤 '보관함에 저장'을 눌러 보세요." % [
				{"paint": "그림이", "music": "노래가", "flipbook": "플립북이", "figure": "블록 친구가"}[kind], _where(kind)], 0, "ink_soft")
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(e)
		return
	if kind == "figure":
		var cid := Studio.companion_id()
		var who := UiTheme.label("같이 다니는 친구: %s" % (Studio.title_of(Studio.entry(cid)) if cid != "" else "없음(혼자 다녀요)")
				+ " · 한 번에 한 명만 같이 다닐 수 있어요.", -2, "ink_soft", "bold")
		who.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(who)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	for e in items:
		grid.add_child(_card(e))
	body.add_child(UiTheme.scroll(grid, 440))


func _build_photos() -> void:
	var ids := Studio.photo_ids()
	if ids.is_empty():
		var e := UiTheme.label("아직 사진이 없어요. 내 집과 내 땅에서 '사진 찍기'를 눌러 보세요. 화면 글자는 빼고 찍혀요.", 0, "ink_soft")
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(e)
		return
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	for id in ids:
		grid.add_child(_photo_card(String(id)))
	body.add_child(UiTheme.scroll(grid, 440))


func _photo_card(id: String) -> Control:
	var tex := Studio.photo_thumb(id)
	var broken := tex == null
	var card := UiTheme.card("bg2", 10)
	card.custom_minimum_size = Vector2(320, 0)
	var v := UiTheme.vbox(6)
	card.add_child(v)
	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(296, 166)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture = tex
	v.add_child(pic)
	var title := UiTheme.label("열 수 없는 사진" if broken else PhotoStore.title_of(id), 0, "ink", "bold")
	v.add_child(title)
	if broken:
		var why := UiTheme.label("파일이 망가져서 열 수 없어요. 지워도 다른 사진은 그대로예요.", -4, "ink_soft")
		why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(why)
	if _confirm_id == id:
		v.add_child(UiTheme.label("정말 지울까요? 되돌릴 수 없어요.", -2, "primary", "bold"))
		var row := UiTheme.hbox(6)
		v.add_child(row)
		row.add_child(UiTheme.color_button("지우기", UiTheme.c("warn"), _delete_photo.bind(id), -2))
		row.add_child(UiTheme.ghost_button("그만두기", _cancel_delete, -2))
		return card
	var row1 := UiTheme.hbox(6)
	v.add_child(row1)
	var see := UiTheme.button("보기", _view_photo.bind(id), -4)
	see.disabled = broken
	row1.add_child(see)
	var del := UiTheme.ghost_button("지우기", _ask_delete.bind(id), -4)
	del.disabled = Game.read_only
	row1.add_child(del)
	return card


func _view_photo(id: String) -> void:
	var h := host if host else get_tree().current_scene
	if h and h.has_method("open_modal"):
		var p := PhotoViewPanel.new()
		p.photo_id = id
		h.open_modal(p)


func _delete_photo(id: String) -> void:
	_confirm_id = ""
	_msg = "사진을 지웠어요." if Studio.delete_photo(id) else "지우지 못했어요."
	rebuild()


static func _where(k: String) -> String:
	return {"paint": "창작 공방의 그림판", "music": "창작 공방의 오르골 만들기", "flipbook": "창작 공방의 플립북 만들기",
			"figure": "창작 공방의 블록 친구 만들기"}.get(k, "창작 공방")


func _card(e: Dictionary) -> Control:
	var id := String(e["id"])
	var res := Studio.load_creation(id)
	var broken: bool = not res["ok"]
	var card := UiTheme.card("bg2", 10)
	card.custom_minimum_size = Vector2(320, 0)
	var v := UiTheme.vbox(6)
	card.add_child(v)
	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(296, 150)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if not broken:
		var doc: Dictionary = res["data"]
		if kind == "music":
			pic.texture = ImageTexture.create_from_image(CreationRender.music_image(doc, Vector2i(240, 120)))
		else:
			pic.texture = CreationRender.texture(doc, Vector2i(225, 150))
	v.add_child(pic)
	var title := UiTheme.label(Studio.BROKEN_TITLE if broken else Studio.title_of(e), 0, "ink", "bold")
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(title)
	if broken:
		var why := UiTheme.label("파일이 망가져서 열 수 없어요. 지워도 다른 작품은 그대로예요.", -4, "ink_soft")
		why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(why)
	if pick_key != "":
		var b := UiTheme.button("여기에 걸기" if kind != "music" else "이 노래 넣기", _pick.bind(id), -2)
		b.disabled = broken
		v.add_child(b)
		return card
	if _confirm_id == id:
		v.add_child(UiTheme.label("정말 지울까요? 되돌릴 수 없어요.", -2, "primary", "bold"))
		var row := UiTheme.hbox(6)
		v.add_child(row)
		row.add_child(UiTheme.color_button("지우기", UiTheme.c("warn"), _delete.bind(id), -2))
		row.add_child(UiTheme.ghost_button("그만두기", _cancel_delete, -2))
		return card
	if _rename_id == id:
		var le := LineEdit.new()
		le.text = String(e.get("title", ""))
		le.placeholder_text = Studio.title_of(e)
		le.max_length = NicknamePolicy.TITLE_MAX_LEN
		v.add_child(le)
		var row := UiTheme.hbox(6)
		v.add_child(row)
		row.add_child(UiTheme.button("이름 저장", func(): _rename(id, le.text), -2))
		row.add_child(UiTheme.ghost_button("그만두기", _cancel_rename, -2))
		UiTheme.focus_later(le)
		return card
	var row1 := UiTheme.hbox(6)
	v.add_child(row1)
	var see := UiTheme.button("보기" if kind != "music" else "듣기", _view.bind(id), -4)
	see.disabled = broken
	row1.add_child(see)
	var ren := UiTheme.ghost_button("이름 바꾸기", _start_rename.bind(id), -4)
	ren.disabled = broken
	row1.add_child(ren)
	var row2 := UiTheme.hbox(6)
	v.add_child(row2)
	if kind == "figure":
		var with_me := Studio.companion_id() == id
		var go := UiTheme.ghost_button("혼자 다니기" if with_me else "같이 다니기", _toggle_companion.bind(id), -4)
		go.name = "Companion"
		go.disabled = Game.read_only or (broken and not with_me)
		row2.add_child(go)
		if with_me:
			v.add_child(UiTheme.label("지금 같이 다니는 중", -4, "success", "bold"))
	elif kind != "music":
		var hung := Studio.in_gallery(id)
		var hang := UiTheme.ghost_button("마을에서 내리기" if hung else "마을에 걸기", _toggle_gallery.bind(id), -4)
		hang.disabled = not hung and (broken or Studio.gallery_ids().size() >= StudioSlice.GALLERY_MAX)
		row2.add_child(hang)
	row2.add_child(UiTheme.ghost_button("지우기", _ask_delete.bind(id), -4))
	return card


## X8: 같이 다닐 블록 친구 고르기·그만두기. 다른 친구가 같이 다니고 있었으면 바뀐다(한 명만).
func _toggle_companion(id: String) -> void:
	var stop := Studio.companion_id() == id
	var t := Studio.title_of(Studio.entry(id))
	if Studio.set_companion("" if stop else id):
		_msg = "이제 혼자 다녀요." if stop else "%s 같이 다녀요!" % Josa.i(t)
	else:
		_msg = "지금은 바꿀 수 없어요."
	rebuild()


func _set_kind(k: String) -> void:
	kind = k
	_confirm_id = ""
	_rename_id = ""
	_msg = ""
	rebuild()


func _view(id: String) -> void:
	var h := host if host else get_tree().current_scene
	if h and h.has_method("open_modal"):
		var p := CreationViewPanel.new()
		p.creation_id = id
		h.open_modal(p)


func _start_rename(id: String) -> void:
	_rename_id = id
	_confirm_id = ""
	_msg = ""
	rebuild()


func _cancel_rename() -> void:
	_rename_id = ""
	rebuild()


func _rename(id: String, text: String) -> void:
	var why := Studio.rename(id, text)
	if why == "":
		_rename_id = ""
		_msg = "이름을 바꿨어요."
	else:
		_msg = why
	rebuild()


func _ask_delete(id: String) -> void:
	_confirm_id = id
	_rename_id = ""
	_msg = ""
	rebuild()


func _cancel_delete() -> void:
	_confirm_id = ""
	rebuild()


func _delete(id: String) -> void:
	_confirm_id = ""
	_msg = "지웠어요." if Studio.delete_creation(id) else "지우지 못했어요."
	rebuild()


func _toggle_gallery(id: String) -> void:
	var was := Studio.in_gallery(id)
	if Studio.toggle_gallery(id):
		_msg = "마을 게시판에서 내렸어요." if was else "마을 게시판에 걸었어요. 광장 동쪽, 내 집 옆 작품 게시판에서 볼 수 있어요."
	else:
		_msg = "마을 게시판에는 %d개까지 걸 수 있어요." % StudioSlice.GALLERY_MAX
	rebuild()


func _pick(id: String) -> void:
	if Studio.set_display(pick_key, id):
		Audio.play_sfx("pop")
		EventBus.toast.emit("작품을 걸었어요." if id != "" else "비워 두었어요.", "info")
		request_close()
	else:
		_msg = "걸 수 없어요."
		rebuild()
