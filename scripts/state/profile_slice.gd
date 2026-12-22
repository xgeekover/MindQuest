class_name ProfileSlice
extends StateSlice
## profile · avatar · stats


func raw() -> Dictionary:
	return _sec("profile")


func nickname() -> String:
	return String(raw().get("nickname", ""))


func band() -> int:
	var v = raw().get("band", 1)
	return clampi(int(v), 1, 3) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else 1


func set_band(b: int) -> void:
	raw()["band"] = clampi(b, 1, 3)
	# 학년이 새 학년군 밖이면 그 학년군의 낮은 학년으로(Q4)
	if raw().has("grade") and not has_grade():
		raw()["grade"] = low_grade(band())


## Q4(OD-Q02): 학년 1~6. 학년군이 기준이다. 저장된 학년이 없거나 학년군과 어긋나면
## (예: 3.3.0이 set_band로 학년군만 바꿈) 그 학년군의 낮은 학년으로 본다.
func grade() -> int:
	var g = raw().get("grade", 0)
	var gi := int(g) if typeof(g) in [TYPE_INT, TYPE_FLOAT] else 0
	if gi >= 1 and gi <= 6 and band_of_grade(gi) == band():
		return gi
	return low_grade(band())


## 학년이 저장되어 있고 학년군과 맞는지(보호자 화면에서 "학년 모름"을 가르는 데 쓴다)
func has_grade() -> bool:
	var g = raw().get("grade", 0)
	return typeof(g) in [TYPE_INT, TYPE_FLOAT] and int(g) >= 1 and int(g) <= 6 and band_of_grade(int(g)) == band()


func set_grade(g: int) -> void:
	var gi := clampi(g, 1, 6)
	raw()["grade"] = gi
	raw()["band"] = band_of_grade(gi)


static func band_of_grade(g: int) -> int:
	return clampi((clampi(g, 1, 6) + 1) / 2, 1, 3)


static func low_grade(b: int) -> int:
	return clampi(b, 1, 3) * 2 - 1


func level() -> int:
	return int(raw().get("level", 1))


func exp_points() -> int:
	return int(raw().get("exp", 0))


func set_level_exp(lv: int, xp: int) -> void:
	raw()["level"] = max(1, lv)
	raw()["exp"] = max(0, xp)


func coins() -> int:
	return int(raw().get("coins", 0))


## 음수가 되면 바꾸지 않고 false.
func set_coins(v: int) -> bool:
	if v < 0:
		push_warning("ProfileSlice.set_coins: negative %d" % v)
		return false
	raw()["coins"] = v
	return true


func tutorial_done() -> bool:
	return bool(raw().get("tutorial_done", false))


func set_tutorial_done() -> void:
	raw()["tutorial_done"] = true


func add_play_seconds(n: int) -> void:
	raw()["play_seconds"] = int(raw().get("play_seconds", 0)) + n


func touch(now: String) -> void:
	raw()["updated_at"] = now


func avatar() -> Dictionary:
	return _sec("avatar")


func set_avatar_value(key: String, value: String) -> void:
	avatar()[key] = value


func stat(key: String) -> int:
	return int(_sec("stats").get(key, 0))


func add_stat(key: String, n: int = 1) -> void:
	_sec("stats")[key] = stat(key) + n
