extends Node
## 소리 읽어주기(접근성). 운영체제 음성(Windows SAPI 등)을 사용하며, 지원하지 않으면 조용히 무시한다.

var _voice_id := ""
var _available := false


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var voices := DisplayServer.tts_get_voices_for_language("ko")
	if voices.is_empty():
		voices = DisplayServer.tts_get_voices_for_language("ko_KR")
	if not voices.is_empty():
		_voice_id = voices[0]
		_available = true


func is_available() -> bool:
	return _available


func active() -> bool:
	return _available and Game.has_profile() and Settings.tts_active_for_band(Game.band())


## 설정이 꺼져 있어도 🔊 버튼을 누르면 force=true로 읽어 준다.
func speak(text: String, force: bool = false) -> void:
	if not _available:
		return
	if not force and not active():
		return
	DisplayServer.tts_stop()
	DisplayServer.tts_speak(_clean(text), _voice_id, 60, 1.0, Settings.tts_rate)


func stop() -> void:
	if _available:
		DisplayServer.tts_stop()


static func _clean(text: String) -> String:
	var t := text
	for pair in [["= ?", " 는 얼마일까요"], ["×", " 곱하기 "], ["÷", " 나누기 "], ["=", " 는 "], ["■", " 네모 "], ["cm²", " 제곱센티미터"], ["°", " 도"], ["%", " 퍼센트"]]:
		t = t.replace(pair[0], pair[1])
	return t
