extends Node
## 소리 읽어주기는 X1(2026-12-19, Joon "읽어 주기는 필요 없는 기능이에요. 제거 해주세요")에서 뺐다.
## 다른 화면이 부르는 함수는 남겨 두고 아무것도 하지 않는다(옛 설정 파일의 tts 값은 읽기만 하고 쓰지 않음).


func is_available() -> bool:
	return false


func active() -> bool:
	return false


func speak(_text: String, _force: bool = false) -> void:
	pass


func stop() -> void:
	pass
