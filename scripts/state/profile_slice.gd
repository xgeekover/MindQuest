class_name ProfileSlice
extends StateSlice
## profile · avatar · stats


func raw() -> Dictionary:
	return _sec("profile")


func nickname() -> String:
	return String(raw().get("nickname", ""))


func band() -> int:
	return int(raw().get("band", 1))


func set_band(b: int) -> void:
	raw()["band"] = clampi(b, 1, 3)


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
