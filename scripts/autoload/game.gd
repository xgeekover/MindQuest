extends Node
## 현재 프로필(저장 슬롯) 상태와 자동 저장. 저장 형식은 SaveRepository 뒤에 숨긴다.

const AUTOSAVE_SECONDS := 60.0
const BREAK_REMINDER_SECONDS := 40 * 60

var repository: SaveRepository = JsonFileRepository.new()
var slot := 0
var data := {}
var dirty := false
var _autosave_timer := 0.0
var _play_accum := 0.0
var _session_seconds := 0.0
var _break_reminded_at := 0.0


func _ready() -> void:
	get_tree().set_auto_accept_quit(false)


func has_profile() -> bool:
	return slot > 0 and not data.is_empty()


func new_profile(target_slot: int, nickname: String, band: int, avatar: Dictionary) -> bool:
	slot = target_slot
	data = SaveSchema.default_save(NicknamePolicy.sanitize(nickname), band, avatar)
	_session_seconds = 0.0
	_break_reminded_at = 0.0
	EventBus.profile_loaded.emit()
	return save_now()


func load_profile(target_slot: int) -> bool:
	var res := repository.load_slot(target_slot)
	if not res["ok"]:
		return false
	slot = target_slot
	data = res["data"]
	_session_seconds = 0.0
	_break_reminded_at = 0.0
	if res["recovered"]:
		EventBus.save_recovered.emit(target_slot)
		save_now()
	EventBus.profile_loaded.emit()
	return true


func unload() -> void:
	if has_profile():
		save_now()
	slot = 0
	data = {}


func save_now() -> bool:
	if not has_profile():
		return false
	data["profile"]["updated_at"] = Time.get_datetime_string_from_system()
	SaveSchema.trim_answer_log(data)
	var ok := repository.save_slot(slot, data)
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
		data["profile"]["play_seconds"] = int(data["profile"].get("play_seconds", 0)) + whole
		_play_accum -= whole
	_autosave_timer += delta
	if dirty and _autosave_timer >= AUTOSAVE_SECONDS:
		save_now()
	if Settings.break_reminder and _session_seconds - _break_reminded_at >= BREAK_REMINDER_SECONDS:
		_break_reminded_at = _session_seconds
		EventBus.toast.emit("40분 동안 열심히 했어요! 잠깐 눈을 쉬고 스트레칭해 볼까요?", "info")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		request_quit()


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
	return data.get("profile", {})


func band() -> int:
	return int(profile().get("band", 1))


func set_band(b: int) -> void:
	data["profile"]["band"] = clampi(b, 1, 3)
	mark_dirty()
	EventBus.profile_changed.emit()


func nickname() -> String:
	return String(profile().get("nickname", ""))


func level() -> int:
	return int(profile().get("level", 1))


func exp_points() -> int:
	return int(profile().get("exp", 0))


func coins() -> int:
	return int(profile().get("coins", 0))


func avatar() -> Dictionary:
	return data.get("avatar", SaveSchema.DEFAULT_AVATAR.duplicate())


func set_avatar_value(key: String, value: String) -> void:
	data["avatar"][key] = value
	mark_dirty()
	EventBus.avatar_changed.emit()


func stat(key: String) -> int:
	return int(data.get("stats", {}).get(key, 0))


func add_stat(key: String, n: int = 1) -> void:
	data["stats"][key] = stat(key) + n
	mark_dirty()
	EventBus.stats_changed.emit()


# ------------------------------------------------------------ topics

func topic_progress(topic_id: String) -> Dictionary:
	var topics: Dictionary = data["topics"]
	if not topics.has(topic_id):
		topics[topic_id] = SaveSchema.new_topic_progress()
	return topics[topic_id]


func has_topic_progress(topic_id: String) -> bool:
	return data.get("topics", {}).has(topic_id)


func log_answer(entry: Dictionary) -> void:
	data["answer_log"].append(entry)
	mark_dirty()


func recent_question_ids(topic_id: String, n: int = 30) -> Array:
	var out: Array = []
	var log: Array = data.get("answer_log", [])
	for i in range(log.size() - 1, -1, -1):
		if log[i].get("topic", "") == topic_id:
			out.append(String(log[i].get("q", "")))
			if out.size() >= n:
				break
	return out


# ------------------------------------------------------------ inventory / decor

func has_item(item_id: String) -> bool:
	return data.get("inventory", {}).has(item_id)


func add_item(item_id: String, qty: int = 1) -> void:
	var inv: Dictionary = data["inventory"]
	if inv.has(item_id):
		inv[item_id]["qty"] = int(inv[item_id]["qty"]) + qty
	else:
		inv[item_id] = {"qty": qty}
	mark_dirty()
	EventBus.item_acquired.emit(item_id)


func item_qty(item_id: String) -> int:
	return int(data.get("inventory", {}).get(item_id, {}).get("qty", 0))


func decor() -> Dictionary:
	return data.get("decor", {})


func placed_count(item_id: String) -> int:
	var n := 0
	for k in decor().keys():
		if decor()[k] == item_id:
			n += 1
	return n


func place_decor(plot: int, item_id: String) -> bool:
	if item_id != "" and placed_count(item_id) >= item_qty(item_id):
		return false
	if item_id == "":
		data["decor"].erase(str(plot))
	else:
		data["decor"][str(plot)] = item_id
	mark_dirty()
	EventBus.decor_changed.emit()
	return true


# ------------------------------------------------------------ codex / achievements

func has_codex(codex_id: String) -> bool:
	return data.get("codex", {}).has(codex_id)


func unlock_codex(codex_id: String) -> bool:
	if codex_id == "" or has_codex(codex_id):
		return false
	data["codex"][codex_id] = Time.get_datetime_string_from_system()
	mark_dirty()
	EventBus.codex_unlocked.emit(codex_id)
	return true


func has_achievement(id: String) -> bool:
	return data.get("achievements", {}).has(id)


func record_achievement(id: String) -> void:
	data["achievements"][id] = Time.get_datetime_string_from_system()
	mark_dirty()


# ------------------------------------------------------------ tutorial

func tutorial_done() -> bool:
	return bool(profile().get("tutorial_done", false))


func complete_tutorial() -> void:
	if not has_profile() or tutorial_done():
		return
	data["profile"]["tutorial_done"] = true
	mark_dirty()
	EventBus.stats_changed.emit()
	save_now()
