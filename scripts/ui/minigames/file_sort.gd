extends MinigameBase
## 폴더 정리왕: 파일 이름 끝의 확장자(점 뒤 글자)를 보고 알맞은 폴더에 넣는다.
## 1~2학년: 그림(png)·동영상(mp4)·음악(mp3) 3개 폴더
## 3~4학년: + 글(txt·hwp) 폴더, 그림에 jpg 추가
## 5~6학년: + 발표(pptx)·표(xlsx) 폴더, pdf·gif·wav 추가

const ROUNDS := 8
const FOLDERS := {
	"그림": {"color": "#e85d5d", "ext": {1: ["png"], 2: ["png", "jpg"], 3: ["png", "jpg", "gif"]}},
	"동영상": {"color": "#3b6fe0", "ext": {1: ["mp4"], 2: ["mp4"], 3: ["mp4", "avi"]}},
	"음악": {"color": "#9c6ade", "ext": {1: ["mp3"], 2: ["mp3"], 3: ["mp3", "wav"]}},
	"글": {"color": "#2e9b57", "ext": {2: ["txt", "hwp"], 3: ["txt", "hwp", "docx", "pdf"]}},
	"발표": {"color": "#d9822b", "ext": {3: ["pptx"]}},
	"표": {"color": "#16a3b8", "ext": {3: ["xlsx"]}},
}
const NAMES := {
	"그림": ["강아지사진", "가족여행", "내그림", "꽃밭", "운동회사진"],
	"동영상": ["줄넘기영상", "학예회", "과학실험영상", "생일파티"],
	"음악": ["동요모음", "리코더연습", "피아노곡", "응원가"],
	"글": ["독서감상문", "일기", "알림장", "모둠보고서"],
	"발표": ["우리마을소개", "환경발표"],
	"표": ["용돈기록", "키재기기록"],
}
const EXPLAIN := {
	"png": "png는 그림 파일이에요.", "jpg": "jpg는 사진·그림 파일이에요.", "gif": "gif는 그림(움직이는 그림 포함) 파일이에요.",
	"mp4": "mp4는 동영상 파일이에요.", "avi": "avi는 동영상 파일이에요.",
	"mp3": "mp3는 소리·음악 파일이에요.", "wav": "wav는 소리·음악 파일이에요.",
	"txt": "txt는 글자만 담긴 글 파일이에요.", "hwp": "hwp는 한글 문서(글) 파일이에요.",
	"docx": "docx는 워드 문서(글) 파일이에요.", "pdf": "pdf는 문서를 그대로 보여 주는 파일이에요.",
	"pptx": "pptx는 발표 자료 파일이에요.", "xlsx": "xlsx는 표 계산 파일이에요.",
}

var _folders: Array = []
var _rounds: Array = []
var _idx := 0
var _score := 0
var _locked := false
var _progress_lbl: Label
var _file_lbl: Label
var _box: HBoxContainer
var _buttons: Array = []
var _next_btn: Button
var _counts := {}


func _build() -> void:
	for fname in FOLDERS.keys():
		if FOLDERS[fname]["ext"].has(band):
			_folders.append(fname)
	var used := {}
	for i in ROUNDS:
		var folder: String = _folders[i % _folders.size()] if i < _folders.size() else _folders[rng.randi_range(0, _folders.size() - 1)]
		var exts: Array = FOLDERS[folder]["ext"][band]
		var ext: String = exts[rng.randi_range(0, exts.size() - 1)]
		var names: Array = NAMES[folder]
		var nm: String = names[rng.randi_range(0, names.size() - 1)]
		var file := "%s.%s" % [nm, ext]
		if used.has(file):
			file = "%s%d.%s" % [nm, i + 1, ext]
		used[file] = true
		_rounds.append({"file": file, "ext": ext, "folder": folder})
	_rounds.shuffle()
	for f in _folders:
		_counts[f] = 0

	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 16)
	add_child(m)
	var v := UiTheme.vbox(16)
	m.add_child(v)
	var head := UiTheme.hbox()
	head.add_child(UiTheme.label("파일 이름에서 점(.) 뒤의 글자를 보고 알맞은 폴더에 넣어요.", 0, "ink", "bold"))
	head.get_child(0).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_lbl = UiTheme.label("", 0, "ink_soft")
	head.add_child(_progress_lbl)
	v.add_child(head)
	var card := UiTheme.card("bg2", 24)
	_file_lbl = UiTheme.title("", 40)
	_file_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(_file_lbl)
	v.add_child(card)
	_box = UiTheme.hbox(12)
	v.add_child(_box)
	for i in _folders.size():
		var fname: String = _folders[i]
		var b := UiTheme.color_button("", Color(FOLDERS[fname]["color"]), _pick.bind(i), 2)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 90
		_box.add_child(b)
		_buttons.append(b)
	var foot := UiTheme.hbox()
	foot.add_child(make_feedback_label())
	_feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_next_btn = UiTheme.button("다음 ▶", _next)
	_next_btn.visible = false
	foot.add_child(_next_btn)
	v.add_child(foot)
	_show_round()


func _refresh_folder_labels() -> void:
	for i in _folders.size():
		var b: Button = _buttons[i]
		b.text = "%s 폴더\n(%d개)" % [_folders[i], int(_counts[_folders[i]])]


func _show_round() -> void:
	if _idx >= _rounds.size():
		finish(_score, ROUNDS)
		return
	var r: Dictionary = _rounds[_idx]
	_progress_lbl.text = "%d / %d   맞힌 수 %d" % [_idx + 1, ROUNDS, _score]
	_file_lbl.text = String(r["file"])
	_refresh_folder_labels()
	for b in _buttons:
		b.disabled = false
		b.remove_theme_stylebox_override("disabled")
	_next_btn.visible = false
	_locked = false
	say("이 파일은 어느 폴더에 넣을까요?")


func _answer_index() -> int:
	return _folders.find(String(_rounds[_idx]["folder"]))


func _pick(i: int) -> void:
	if _locked or done or _idx >= _rounds.size():
		return
	_locked = true
	var r: Dictionary = _rounds[_idx]
	var right := _answer_index()
	var ok := i == right
	var why: String = EXPLAIN.get(String(r["ext"]), "")
	if ok:
		_score += 1
		_counts[r["folder"]] = int(_counts[r["folder"]]) + 1
		show_feedback(true, "정리 완료! " + why)
	else:
		show_feedback(false, "앗, %s 폴더가 맞아요. %s" % [r["folder"], why])
	_refresh_folder_labels()
	for j in _buttons.size():
		var b: Button = _buttons[j]
		b.disabled = true
		if j == right:
			b.add_theme_stylebox_override("disabled", UiTheme.box(UiTheme.c("success"), UiTheme.c("success"), 14))
	_next_btn.visible = true


func _next() -> void:
	if done:
		return
	_idx += 1
	_show_round()


func auto_play_for_test() -> void:
	var guard := 0
	while not done and guard < 100:
		guard += 1
		_pick(_answer_index())
		_next()
