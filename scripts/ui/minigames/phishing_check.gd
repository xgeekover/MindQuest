extends MinigameBase
## 수상한 메시지 감별사: 받은 메시지가 안전한지, 수상한지 가려낸다.
## 예시는 모두 지어낸 것이며 실제 주소·전화번호·인터넷 주소를 넣지 않는다([링크]로만 표시).
## 1~2학년: 당첨·공짜 선물로 개인정보 요구, 낯선 사람의 비밀 약속, 이상한 링크
## 3~4학년: + 가족 사칭(새 번호), 택배 사칭, 계정 빌려 달라는 요청
## 5~6학년: + 이름 철자가 살짝 다른 가짜 회사, 겁을 주며 서두르게 하는 앱 설치 요구

const MAX_ROUNDS := 8
const SAFE_COUNT := 3

# [보낸 사람, 메시지, 수상한가, 해설, 최소 학년군]
const ITEMS := [
	["게임 운영자?", "축하해요! 다이아 1000개에 당첨됐어요! 받으려면 아이디와 비밀번호를 답장으로 보내 주세요.", true,
		"진짜 운영자는 비밀번호를 절대 묻지 않아요. 당첨이라며 비밀번호를 달라면 가짜예요.", 1],
	["모르는 사람", "너 사진이 인터넷에 올라갔어! 여기 눌러서 확인해 봐 [링크]", true,
		"모르는 사람이 보낸 링크는 누르지 않아요. 겁을 주며 누르게 하는 것은 흔한 속임수예요.", 1],
	["선물 이벤트", "선착순 100명! 최신 휴대폰을 공짜로 드려요. 지금 바로 이름, 집 주소, 학교를 적어 주세요.", true,
		"공짜를 내세워 이름·주소·학교 같은 개인정보를 달라고 하면 수상해요.", 1],
	["모르는 사람", "너 게임 정말 잘하더라! 선물 줄게. 엄마 아빠한테는 비밀로 하고 우리 둘이 만나자.", true,
		"비밀로 하고 만나자는 낯선 사람은 위험해요. 답장하지 말고 바로 보호자께 알려요.", 1],
	["담임 선생님 (학급 알림장)", "내일은 현장 체험 학습이 있어요. 편한 운동화를 신고 오세요.", false,
		"늘 쓰던 학급 알림장에서 온 안내이고, 개인정보나 링크를 요구하지 않아요.", 1],
	["친구 지우", "오늘 수학 숙제 몇 쪽까지였지?", false,
		"아는 친구가 평소처럼 물어보는 말이에요. 개인정보나 돈을 요구하지 않아요.", 1],
	["아빠 (저장된 번호)", "학원 끝나면 전화해 줘~", false,
		"저장해 둔 가족 번호이고, 평소와 같은 내용이에요.", 1],
	["엄마? (새 번호)", "엄마 휴대폰이 고장 나서 이 번호로 연락해. 급하니까 문화상품권 사서 번호 좀 보내 줘.", true,
		"가족인 척 새 번호로 돈이나 상품권을 요구하는 것은 대표적인 사기예요. 원래 번호로 전화해서 확인해요.", 2],
	["택배 알림?", "택배 주소가 잘못됐어요. 아래 링크에서 주소와 카드 번호를 다시 입력하세요. [링크]", true,
		"택배 회사는 문자 링크로 카드 번호를 묻지 않아요. 보호자께 보여 드려요.", 2],
	["SNS 친구", "나 지금 급해서 그런데 네 게임 계정 잠깐만 빌려줄 수 있어? 비번 알려 줘.", true,
		"친구라도 계정과 비밀번호는 빌려주지 않아요. 친구 계정을 다른 사람이 훔쳐 쓰는 경우도 있어요.", 2],
	["마을 도서관 알림", "빌린 책 반납일이 3일 남았어요. 도서관에 직접 반납해 주세요.", false,
		"링크나 개인정보를 요구하지 않는 평범한 안내예요.", 2],
	["방과후 교실 안내", "방과후 교실 신청서는 종이로 나눠 줄게요. 보호자 서명을 받아 오세요.", false,
		"학교에서 종이로 확인하는 안내라 안전해요.", 2],
	["Mlnd Mall 고객센터", "주문하신 적 없는 상품이 결제되었어요. 취소하려면 링크에서 바로 로그인하세요. [링크]", true,
		"이름 철자가 살짝 달라요(i 대신 l). 결제 걱정을 하게 만들어 서두르게 하는 것도 속임수의 특징이에요.", 3],
	["은행 보안팀?", "고객님 계좌가 위험합니다! 30분 안에 아래 앱을 설치하지 않으면 계좌가 정지됩니다.", true,
		"겁을 주고 시간을 재촉하며 앱 설치를 요구하면 사기일 가능성이 높아요.", 3],
	["게임 공지사항 (게임 안)", "오늘 밤 12시부터 2시간 동안 점검이 있어요. 운영자는 비밀번호를 절대 묻지 않아요.", false,
		"게임 안 공식 공지이고, 아무것도 요구하지 않아요.", 3],
]

var _rounds: Array = []
var _idx := 0
var _score := 0
var _locked := false
var _progress_lbl: Label
var _sender_lbl: Label
var _msg_lbl: Label
var _safe_btn: Button
var _sus_btn: Button
var _next_btn: Button


func _build() -> void:
	var safe: Array = []
	var sus: Array = []
	for b in range(band, 0, -1):
		var gs: Array = []
		var gx: Array = []
		for it in ITEMS:
			if int(it[4]) == b:
				if bool(it[2]):
					gx.append(it)
				else:
					gs.append(it)
		gs.shuffle()
		gx.shuffle()
		safe.append_array(gs)
		sus.append_array(gx)
	var picked: Array = safe.slice(0, SAFE_COUNT)
	picked.append_array(sus.slice(0, MAX_ROUNDS - picked.size()))
	picked.shuffle()
	for it in picked:
		_rounds.append({"sender": String(it[0]), "msg": String(it[1]), "sus": bool(it[2]), "why": String(it[3])})

	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 16)
	add_child(m)
	var v := UiTheme.vbox(14)
	m.add_child(v)
	var head := UiTheme.hbox()
	head.add_child(UiTheme.label("이 메시지는 안전할까요, 수상할까요?", 0, "ink", "bold"))
	head.add_child(UiTheme.spacer())
	_progress_lbl = UiTheme.label("", 0, "ink_soft")
	head.add_child(_progress_lbl)
	v.add_child(head)
	var phone := PanelContainer.new()
	phone.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.c("bg2"), UiTheme.c("ink_soft"), 24, 4, 18))
	var pv := UiTheme.vbox(8)
	phone.add_child(pv)
	_sender_lbl = UiTheme.label("", 0, "ink_soft", "bold")
	pv.add_child(_sender_lbl)
	var bubble := PanelContainer.new()
	bubble.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.c("bg"), UiTheme.c("border"), 18, 2, 16))
	_msg_lbl = UiTheme.label("", 2)
	bubble.add_child(_msg_lbl)
	pv.add_child(bubble)
	v.add_child(phone)
	var row := UiTheme.hbox(16)
	_safe_btn = UiTheme.color_button("○ 안전해요", Color("#2e9b57"), _pick.bind(false), 6)
	_sus_btn = UiTheme.color_button("× 수상해요", Color("#d9822b"), _pick.bind(true), 6)
	for b in [_safe_btn, _sus_btn]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 72
		row.add_child(b)
	v.add_child(row)
	var foot := UiTheme.hbox()
	foot.add_child(make_feedback_label())
	_feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_next_btn = UiTheme.button("다음 ▶", _next)
	_next_btn.visible = false
	foot.add_child(_next_btn)
	v.add_child(foot)
	v.add_child(UiTheme.label("수상한 메시지를 받으면 답장하거나 링크를 누르지 말고 보호자나 선생님께 보여 드려요.", -2, "ink_soft"))
	_show_round()


func _show_round() -> void:
	if _idx >= _rounds.size():
		finish(_score, _rounds.size())
		return
	var r: Dictionary = _rounds[_idx]
	_progress_lbl.text = "%d / %d   맞힌 수 %d" % [_idx + 1, _rounds.size(), _score]
	_sender_lbl.text = "보낸 사람: " + String(r["sender"])
	_msg_lbl.text = String(r["msg"])
	for b in [_safe_btn, _sus_btn]:
		b.disabled = false
		b.remove_theme_stylebox_override("disabled")
	_feedback.text = ""
	_next_btn.visible = false
	_locked = false
	say(String(r["msg"]))


func _pick(says_sus: bool) -> void:
	if _locked or done or _idx >= _rounds.size():
		return
	_locked = true
	var r: Dictionary = _rounds[_idx]
	var ok: bool = says_sus == bool(r["sus"])
	if ok:
		_score += 1
	var verdict := "수상한 메시지예요. " if r["sus"] else "안전한 메시지예요. "
	show_feedback(ok, ("정확해요! " if ok else "다시 볼까요? ") + verdict + String(r["why"]))
	_safe_btn.disabled = true
	_sus_btn.disabled = true
	var right: Button = _sus_btn if r["sus"] else _safe_btn
	right.add_theme_stylebox_override("disabled", UiTheme.box(UiTheme.c("success"), UiTheme.c("accent"), 14, 4))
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
		_pick(bool(_rounds[_idx]["sus"]))
		_next()
