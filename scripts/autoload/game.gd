extends Node
## 현재 프로필(저장 슬롯) 상태와 자동 저장. 저장 형식은 SaveRepository 뒤에 숨긴다.

const AUTOSAVE_SECONDS := 60.0
const BREAK_REMINDER_SECONDS := 40 * 60

var repository: SaveRepository = JsonFileRepository.new()
var slot := 0
## 저장 문서와 슬라이스(ADR-015). 서비스는 state.<슬라이스> API를 쓰고, UI·월드는 Game·서비스 API만 쓴다.
var state := GameState.new()
## 저장 문서 전체. 하위 호환(테스트·도구)용이며 scripts/ 안에서는 이 파일 밖에서 쓰지 않는다(정적 검사).
var data: Dictionary:
	get:
		return state.doc
	set(v):
		state.apply(v)
var dirty := false
## 더 새로운 버전이 쓴 기록을 열었을 때 true. 저장하지 않는다.
var read_only := false
## 불러올 때 알게 된 안내(옮김·읽기 전용·옛 버전에서 더 플레이함). 마을에 들어갈 때 한 번 보여 준다.
var pending_notices: Array = []
## 마지막 불러오기가 실패한 까닭("migration: ..."이면 새 버전으로 옮기지 못함).
var last_load_error := ""
var _autosave_timer := 0.0
var _play_accum := 0.0
var _session_seconds := 0.0
var _break_reminded_at := 0.0


func _ready() -> void:
	get_tree().set_auto_accept_quit(false)


func has_profile() -> bool:
	return slot > 0 and not state.is_empty()


func app_version() -> String:
	return String(ProjectSettings.get_setting("application/config/version", "0"))


func new_profile(target_slot: int, nickname: String, band: int, avatar: Dictionary, grade: int = 0) -> bool:
	slot = target_slot
	state = GameState.new(SaveSchema.default_save(NicknamePolicy.sanitize(nickname), band, avatar, "", grade))
	read_only = false
	pending_notices = []
	_session_seconds = 0.0
	_break_reminded_at = 0.0
	EventBus.profile_loaded.emit()
	return save_now()


func load_profile(target_slot: int) -> bool:
	var res := repository.load_slot(target_slot)
	last_load_error = String(res.get("error", ""))
	if not res["ok"]:
		return false
	slot = target_slot
	state = GameState.new(res["data"])
	read_only = bool(res.get("read_only", false))
	pending_notices = []
	if bool(res.get("migrated", false)):
		pending_notices.append("migrated")
	if read_only:
		pending_notices.append("read_only")
	if bool(res.get("legacy_newer", false)):
		pending_notices.append("legacy_newer")
	_session_seconds = 0.0
	_break_reminded_at = 0.0
	if res["recovered"]:
		EventBus.save_recovered.emit(target_slot)
		save_now()
	EventBus.profile_loaded.emit()
	return true


## 불러온 뒤 마을에 들어갈 때 한 번 보여 줄 안내 문구(T-E1-17, OD-03). 보여 준 뒤 비운다.
const NOTICE_TEXTS := {
	"migrated": "새 버전으로 기록을 옮겼어요. 예전 기록도 그대로 남아 있어요.",
	"read_only": "더 새로운 MIND QUEST에서 저장한 기록이에요. 최신 버전으로 열어 주세요. 지금은 저장되지 않아요.",
	"legacy_newer": "예전 버전에서 더 플레이한 기록이 있어요. 그 내용은 이 버전에 들어오지 않아요.",
	"town_seeded": "마을 발전도가 새로 생겼어요. 지금까지 복구한 배움터와 모은 카드만큼 마을이 이미 자랐어요. 마을 게시판에서 볼 수 있어요.",
	"town_upgrades": "완전히 복구한 배움터에 새 건물이 생겼어요. 마을 게시판에서 볼 수 있어요.",
	"adventure_open": "마을 가장자리에 모험 문이 새로 생겼어요. 흐림이를 만나 문제를 풀고 반짝이로 바꿔 주세요!",
}


func take_notices() -> Array:
	var out: Array = []
	for n in pending_notices:
		if NOTICE_TEXTS.has(n):
			out.append(NOTICE_TEXTS[n])
	pending_notices = []
	return out


func unload() -> void:
	if has_profile():
		save_now()
	slot = 0
	state = GameState.new()
	read_only = false
	pending_notices = []


func save_now() -> bool:
	if not has_profile():
		return false
	if read_only:
		# 더 새로운 버전의 기록을 덮어쓰지 않는다(ADR-007).
		dirty = false
		_autosave_timer = 0.0
		return false
	EventBus.saving.emit()   # W3: 내 땅 블록 파일을 세이브와 함께 쓴다
	state.profile.touch(Time.get_datetime_string_from_system())
	state.learning.trim_log()
	SaveMigrations.stamp(state.doc, app_version())
	var ok := repository.save_slot(slot, state.doc)
	if ok:
		dirty = false
		_autosave_timer = 0.0
	EventBus.saved.emit(ok)
	return ok


func mark_dirty() -> void:
	dirty = true


func _process(delta: float) -> void:
	if not has_profile():
		return
	_play_accum += delta
	_session_seconds += delta
	if _play_accum >= 1.0:
		var whole := int(_play_accum)
		state.profile.add_play_seconds(whole)
		_play_accum -= whole
	_autosave_timer += delta
	if dirty and _autosave_timer >= AUTOSAVE_SECONDS:
		save_now()
	if Settings.break_reminder and _session_seconds - _break_reminded_at >= BREAK_REMINDER_SECONDS:
		_break_reminded_at = _session_seconds
		EventBus.toast.emit("40분 동안 열심히 했어요! 잠깐 눈을 쉬고 스트레칭해 볼까요?", "info")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not hold_close:
		request_quit()


## 업데이트로 실행 파일을 바꿔 끼우는 몇 초 동안만 창 닫기를 미룬다(3.14.0, UpdateApply).
var hold_close := false
var _quitting := false


## 창 닫기·끝내기 버튼 공통 종료 경로: 저장 → 소리 정지 → 종료.
func request_quit() -> void:
	if _quitting:
		return
	_quitting = true
	if has_profile():
		save_now()
	Audio.shutdown()
	# 오디오 스레드가 재생 객체를 놓을 짧은 시간을 둔 뒤 종료한다.
	await get_tree().create_timer(0.15).timeout
	get_tree().quit()


# ------------------------------------------------------------ profile accessors

func profile() -> Dictionary:
	return state.profile.raw()


func band() -> int:
	return state.profile.band()


func set_band(b: int) -> void:
	state.profile.set_band(b)
	mark_dirty()
	EventBus.profile_changed.emit()


## Q4(OD-Q02): 학년 1~6. 학년군은 학년에서 계산한다.
func grade() -> int:
	return state.profile.grade()


func set_grade(g: int) -> void:
	state.profile.set_grade(g)
	mark_dirty()
	EventBus.profile_changed.emit()


func nickname() -> String:
	return state.profile.nickname()


func level() -> int:
	return state.profile.level()


func exp_points() -> int:
	return state.profile.exp_points()


func coins() -> int:
	return state.profile.coins()


func avatar() -> Dictionary:
	if state.is_empty():
		return SaveSchema.DEFAULT_AVATAR.duplicate()
	return state.profile.avatar()


func set_avatar_value(key: String, value: String) -> void:
	state.profile.set_avatar_value(key, value)
	mark_dirty()
	EventBus.avatar_changed.emit()


func stat(key: String) -> int:
	return state.profile.stat(key)


func add_stat(key: String, n: int = 1) -> void:
	state.profile.add_stat(key, n)
	mark_dirty()
	EventBus.stats_changed.emit()


# ------------------------------------------------------------ topics

func topic_progress(topic_id: String) -> Dictionary:
	return state.learning.topic(topic_id)


func has_topic_progress(topic_id: String) -> bool:
	return state.learning.has_topic(topic_id)


## 화면 표시용 읽기: 진행이 없으면 빈 사전(새로 만들지 않음).
func topic_progress_or_empty(topic_id: String) -> Dictionary:
	return state.learning.topic_or_empty(topic_id)


func log_answer(entry: Dictionary) -> void:
	state.learning.log_answer(entry)
	mark_dirty()


func recent_question_ids(topic_id: String, n: int = 30) -> Array:
	return state.learning.recent_question_ids(topic_id, n)


func minigame_record(mg_id: String) -> Dictionary:
	return state.learning.minigame_record(mg_id)


# ------------------------------------------------------------ inventory / decor

func has_item(item_id: String) -> bool:
	return state.inventory.has_item(item_id)


func add_item(item_id: String, qty: int = 1) -> void:
	state.inventory.add_item(item_id, qty)
	mark_dirty()
	EventBus.item_acquired.emit(item_id)


func item_qty(item_id: String) -> int:
	return state.inventory.item_qty(item_id)


func decor() -> Dictionary:
	return state.inventory.decor()


func placed_count(item_id: String) -> int:
	return state.inventory.placed_count(item_id)


func place_decor(plot: int, item_id: String) -> bool:
	if not state.inventory.place_decor(plot, item_id):
		return false
	mark_dirty()
	EventBus.decor_changed.emit()
	return true


# ------------------------------------------------------------ codex / achievements

func has_codex(codex_id: String) -> bool:
	return state.learning.has_codex(codex_id)


func unlock_codex(codex_id: String) -> bool:
	if not state.learning.unlock_codex(codex_id, Time.get_datetime_string_from_system()):
		return false
	mark_dirty()
	EventBus.codex_unlocked.emit(codex_id)
	return true


func has_achievement(id: String) -> bool:
	return state.missions.has_achievement(id)


func record_achievement(id: String) -> void:
	state.missions.record_achievement(id, Time.get_datetime_string_from_system())
	mark_dirty()


# ------------------------------------------------------------ tutorial

func tutorial_done() -> bool:
	return state.profile.tutorial_done()


func complete_tutorial() -> void:
	if not has_profile() or tutorial_done():
		return
	state.profile.set_tutorial_done()
	mark_dirty()
	EventBus.stats_changed.emit()
	save_now()
