class_name JarPanel
extends IciclePanel
## D3: 물항아리 연주(PLAN_D §4). 사막 마을 역 옆 나무 받침의 유리 물항아리 여덟 개(도~높은 도)를 두드려 소리를 낸다.
## 물이 많이 든 항아리일수록 낮은 소리. 예제 곡·내 노래 연주는 고드름 실로폰과 같다(IciclePanel·MusicBoxPlayer 다시 씀).


func _init() -> void:
	title_text = "물항아리 연주"
	accent = Color("#26A69A")


func _create_stage() -> void:
	stage = SnowStage.new(false, true, "desert")
	stage.name = "Jars"
	stage.draggable = false
	stage.spin_mode = "none"
	stage.custom_minimum_size = Vector2(1100, 360)
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.set_view(Vector3(0, 1.0, 0), 3.6, 0.9, 40.0)
	rig = JarRig.new()
	stage.pivot.add_child(rig)


func _spark_color() -> Color:
	return Color("#bff3ff")


func _tip() -> String:
	match Game.band() if Game.has_profile() else 1:
		1: return "항아리를 눌러 보세요. 물이 많이 든 항아리는 낮은 소리, 물이 적은 항아리는 높은 소리가 나요."
		2: return "물이 많을수록 항아리가 천천히 떨려서 낮은 소리가 나요. 도부터 높은 도까지 차례로 눌러 볼까요?"
	return "두드린 그릇은 물이 많을수록 떨리는 부분이 무거워져 느리게 떨려요. 그래서 낮은 소리가 나요."
