class_name MinigameBase
extends Control
## 미니게임·활동 공통 베이스.
## - 호스트(MinigameHost)가 setup()을 부른 뒤 트리에 붙인다.
## - 채점형(kind == "minigame")은 finish(score, max)로, 창작형(kind == "creation")은 finish_creation()으로 끝낸다.
## - 보상 계산은 Learning.record_minigame / record_creation이 맡는다(미니게임은 점수만 낸다).
## - 시간 제한은 Settings.no_time_limit이 켜져 있으면 쓰지 않는다(has_time_limit()).
## - 자동 테스트용으로 auto_play_for_test()를 구현한다: 모든 라운드를 정답으로 진행해 finish를 부른다.

signal finished(score: int, max_score: int)
signal created

var info: Dictionary = {}
var band := 1
var rng := RandomNumberGenerator.new()
var done := false
var _feedback: Label


func setup(p_info: Dictionary, p_band: int, seed_value: int = -1) -> void:
	info = p_info
	band = clampi(p_band, 1, 3)
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


## 하위 클래스가 UI를 만든다.
func _build() -> void:
	pass


## 테스트용: 정답만 골라 끝까지 진행한다.
func auto_play_for_test() -> void:
	finish(1, 1)


func has_time_limit() -> bool:
	return not Settings.no_time_limit


func finish(score: int, max_score: int) -> void:
	if done:
		return
	done = true
	finished.emit(clampi(score, 0, max_score), max_score)


func finish_creation() -> void:
	if done:
		return
	done = true
	created.emit()


## 1~2학년이면 자동으로 읽어 준다(설정에 따름).
func say(text: String) -> void:
	if Tts.active():
		Tts.speak(text)


## 공통 피드백 줄. 부모 컨테이너에 한 번 붙여 두고 show_feedback()으로 갱신한다.
func make_feedback_label() -> Label:
	_feedback = UiTheme.label("", 2, "ink", "bold")
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback.custom_minimum_size = Vector2(0, 36)
	return _feedback


func show_feedback(ok: bool, text: String) -> void:
	Audio.play_sfx("correct" if ok else "wrong")
	if _feedback:
		_feedback.text = text
		_feedback.add_theme_color_override("font_color", UiTheme.c("success" if ok else "warn"))
