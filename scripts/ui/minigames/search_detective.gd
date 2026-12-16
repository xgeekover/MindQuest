extends MinigameBase
## 검색 탐정: 궁금한 것을 찾을 때 알맞은 검색어(핵심 낱말)를 고르고, 믿을 만한 정보를 가려낸다.
## 1~2학년: 핵심 낱말 2개로 된 검색어 고르기
## 3~4학년: + 너무 넓거나 긴 문장 대신 핵심어, 검색 결과 중 알맞은 것 고르기
## 5~6학년: + 정보 믿을 만한지 확인(출처·날짜·여러 곳 비교), 광고 구별, 개인정보 검색 금지

const ROUNDS := 8

# [상황(질문), 정답, 오답1, 오답2, 해설, 최소 학년군]
const ITEMS := [
	["내일 우리 동네 날씨가 궁금해요. 어떤 검색어가 좋을까요?", "우리 동네 내일 날씨", "날씨", "비",
		"'어디'와 '언제'를 넣으면 원하는 날씨를 바로 찾을 수 있어요.", 1],
	["고양이가 무엇을 먹는지 알고 싶어요.", "고양이 먹이", "동물", "고양이 귀여운 사진",
		"알고 싶은 것(고양이, 먹이)만 골라 쓰면 돼요.", 1],
	["공룡 중에서 가장 큰 공룡을 찾고 싶어요.", "가장 큰 공룡", "공룡 장난감", "큰 동물",
		"궁금한 내용을 짧은 낱말로 바꾸면 검색이 쉬워요.", 1],
	["무지개가 왜 생기는지 알고 싶어요.", "무지개가 생기는 까닭", "무지개 그림", "하늘",
		"'까닭', '원리'처럼 알고 싶은 점을 넣으면 설명을 찾기 쉬워요.", 1],
	["바다에 사는 동물을 알고 싶어요.", "바다에 사는 동물", "물", "수영복",
		"'어디에'와 '무엇'을 함께 쓰면 원하는 것을 찾기 쉬워요.", 1],
	["개미는 어디에 집을 짓는지 궁금해요.", "개미가 사는 곳", "곤충 그림", "집",
		"궁금한 것(개미, 사는 곳)을 낱말로 골라 써요.", 1],
	["여름에 가까운 도서관이 몇 시에 문을 닫는지 알고 싶어요.", "우리 동네 도서관 운영 시간", "도서관에 가고 싶은데 몇 시까지 하는지 정말 궁금해요 알려 주세요", "책",
		"긴 문장보다 핵심 낱말(도서관, 운영 시간)이 더 정확해요.", 2],
	["세종 대왕이 만든 발명품을 알고 싶어요.", "세종 대왕 때 발명품", "왕", "세종 대왕 그림 그리기",
		"사람 이름과 알고 싶은 내용을 함께 쓰면 좋아요.", 2],
	["'물의 순환' 숙제를 하려고 해요. 검색 결과 중 숙제에 가장 알맞은 것은?", "물의 순환 과정을 그림으로 설명한 과학 자료", "물놀이 장소 추천", "생수 할인 광고",
		"검색 결과 제목을 보고 숙제 내용과 관련 있는 것을 골라요.", 2],
	["우리나라에서 가장 높은 산을 찾을 때 좋은 검색어는?", "우리나라에서 가장 높은 산", "산", "등산 가방",
		"'가장 높은'처럼 비교하는 말을 넣으면 정확한 답을 찾기 좋아요.", 2],
	["인터넷에서 찾은 정보가 믿을 만한지 확인하는 방법은?", "누가 썼는지(출처)와 언제 썼는지 확인하고 여러 곳과 비교한다", "맨 처음 나온 글을 그대로 믿는다", "댓글이 많은 글을 믿는다",
		"출처·날짜를 보고, 공공 기관이나 백과사전 등 여러 곳과 비교해요.", 3],
	["검색 결과 맨 위에 '광고'라고 적힌 글이 있어요. 어떻게 할까요?", "광고라는 것을 알고 다른 결과와 함께 비교한다", "맨 위에 있으니 가장 정확하다고 생각한다", "바로 물건을 산다",
		"광고는 돈을 내고 위에 보이게 한 글이라 꼭 가장 좋은 정보는 아니에요.", 3],
	["반 친구의 집 주소를 인터넷에서 검색해도 될까요?", "안 된다. 다른 사람의 개인정보를 찾거나 퍼뜨리지 않는다", "친구니까 괜찮다", "몰래 하면 괜찮다",
		"다른 사람의 개인정보는 함부로 찾거나 퍼뜨리면 안 돼요.", 3],
	["'지구 온난화' 조사 자료를 찾을 때 가장 믿을 만한 곳은?", "기상청 같은 공공 기관의 자료", "출처가 없는 블로그 글", "누가 올렸는지 모르는 영상 댓글",
		"공공 기관 자료는 근거와 출처가 분명해서 믿을 만해요.", 3],
	["같은 질문에 두 웹사이트의 답이 달라요. 어떻게 할까요?", "다른 믿을 만한 자료를 더 찾아 비교한다", "마음에 드는 답을 고른다", "둘 다 틀렸다고 생각하고 그만둔다",
		"정보가 서로 다르면 더 많은 자료를 비교해서 확인해요.", 3],
]

var _rounds: Array = []
var _idx := 0
var _score := 0
var _locked := false
var _progress_lbl: Label
var _question_lbl: Label
var _search_bar: Label
var _box: VBoxContainer
var _buttons: Array = []
var _next_btn: Button


func _build() -> void:
	var pool: Array = []
	for b in range(band, 0, -1):
		var group: Array = []
		for it in ITEMS:
			if int(it[5]) == b:
				group.append(it)
		group.shuffle()
		pool.append_array(group)
	var total: int = min(ROUNDS, pool.size())
	for i in total:
		var it: Array = pool[i]
		var choices: Array = [String(it[1]), String(it[2]), String(it[3])]
		choices.shuffle()
		_rounds.append({"q": String(it[0]), "choices": choices, "answer": choices.find(String(it[1])), "why": String(it[4])})
	_rounds.shuffle()

	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 16)
	add_child(m)
	var v := UiTheme.vbox(12)
	m.add_child(v)
	var head := UiTheme.hbox()
	head.add_child(UiTheme.label("검색 탐정이 되어 알맞은 것을 골라요.", 0, "ink", "bold"))
	head.add_child(UiTheme.spacer())
	_progress_lbl = UiTheme.label("", 0, "ink_soft")
	head.add_child(_progress_lbl)
	v.add_child(head)
	_question_lbl = UiTheme.label("", 4, "ink", "bold")
	v.add_child(_question_lbl)
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.c("bg"), UiTheme.c("primary"), 24, 3, 12))
	_search_bar = UiTheme.label("검색어를 골라 보세요", 2, "ink_soft")
	bar.add_child(_search_bar)
	v.add_child(bar)
	_box = UiTheme.vbox(10)
	v.add_child(_box)
	var foot := UiTheme.hbox()
	foot.add_child(make_feedback_label())
	_feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_next_btn = UiTheme.button("다음 ▶", _next)
	_next_btn.visible = false
	foot.add_child(_next_btn)
	v.add_child(foot)
	_show_round()


func _show_round() -> void:
	if _idx >= _rounds.size():
		finish(_score, _rounds.size())
		return
	var r: Dictionary = _rounds[_idx]
	_progress_lbl.text = "%d / %d   맞힌 수 %d" % [_idx + 1, _rounds.size(), _score]
	_question_lbl.text = String(r["q"])
	_search_bar.text = "검색: ..."
	UiTheme.clear(_box)
	_buttons.clear()
	for i in r["choices"].size():
		var b := UiTheme.ghost_button(String(r["choices"][i]), _pick.bind(i))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_box.add_child(b)
		_buttons.append(b)
	_feedback.text = ""
	_next_btn.visible = false
	_locked = false
	say(String(r["q"]))


func _pick(i: int) -> void:
	if _locked or done or _idx >= _rounds.size():
		return
	_locked = true
	var r: Dictionary = _rounds[_idx]
	var right := int(r["answer"])
	var ok := i == right
	if ok:
		_score += 1
	_search_bar.text = "검색: " + String(r["choices"][i])
	show_feedback(ok, ("명탐정! " if ok else "더 좋은 답이 있어요. ") + String(r["why"]))
	for j in _buttons.size():
		var b: Button = _buttons[j]
		b.disabled = true
		if j == right:
			b.add_theme_stylebox_override("disabled", UiTheme.box(UiTheme.c("success"), UiTheme.c("success"), 14))
			b.add_theme_color_override("font_disabled_color", Color.WHITE)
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
		_pick(int(_rounds[_idx]["answer"]))
		_next()
