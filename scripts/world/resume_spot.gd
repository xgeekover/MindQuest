class_name ResumeSpot
extends Node
## 이어 하기(3.13.0, Joon 2026-12-26 "이어 하기 넣기"): 마지막으로 있던 마을과 자리를 기억했다가, 기록을 열면 거기서 시작한다.
## - 걸어 다니는 곳(마을 여섯 곳·내 집·초록 숲·바닷가)만 적는다. 탈것·모험 지도·섬·보스 방·공방에서는 적지 않으므로,
##   그런 곳에서 껐으면 들어가기 바로 전에 서 있던 문·정류장 앞에서 이어진다.
## - 저장 직전(EventBus.saving)과 지역을 떠나기 직전(RegionHost.leaving)에 적는다.
## - 자리는 지역 기준 좌표다(지역을 놓은 곳이 바뀌어도 그대로 쓴다).

## 이만큼(m) 넘게 걸으면 자동 저장할 것이 생긴 것으로 본다.
const MOVED := 1.0

var host: RegionHost
## 놀이 중일 때만 적는다(처음 화면 뒤의 마을은 적지 않는다).
var active := false


func _init(h: RegionHost) -> void:
	name = "ResumeSpot"
	host = h
	host.leaving.connect(_on_leaving)
	EventBus.saving.connect(capture)
	EventBus.profile_loaded.connect(_on_profile_loaded)
	EventBus.region_changed.connect(_on_region_changed)


## 자리를 기억하는 지역인가
static func allowed(region_id: String) -> bool:
	return region_id in ["town", "home"] or not Content.region(region_id).is_empty() \
		or not Content.town_for_region(region_id).is_empty()


## 지금 자리를 기록에 적는다. 적었으면 true.
func capture() -> bool:
	if not active or not Game.has_profile() or host.current == null or not allowed(host.current_id()):
		return false
	var p := host.current.get_player()
	if p == null or not p.is_inside_tree():
		return false
	Game.state.world.set_resume_spot(host.current_id(), host.current.to_local(p.global_position), p.rotation.y)
	return true


func _on_leaving() -> void:
	if capture():
		Game.mark_dirty()


## 앞 기록에서 서 있던 자리를 새로 연 기록에 적지 않는다. 마을에 들어가면(main.enter_town) 다시 켠다.
func _on_profile_loaded() -> void:
	active = false


## 새 곳에 닿으면 바로 저장한다(닿자마자 꺼져도 그곳에서 이어지게).
func _on_region_changed(_id: String) -> void:
	if capture():
		Game.save_now()


## 마지막으로 적은 자리에서 걸어 나왔으면 자동 저장 대상으로 표시한다.
func check_moved() -> void:
	if not active or Game.dirty or not Game.has_profile() or host.busy or not allowed(host.current_id()):
		return
	var p := host.current.get_player()
	if p == null or not p.is_inside_tree():
		return
	var s := Game.state.world.resume_spot()
	if s.is_empty() or s["region"] != host.current_id() \
			or (s["pos"] as Vector3).distance_to(host.current.to_local(p.global_position)) > MOVED:
		Game.mark_dirty()


## 적어 둔 곳으로 데려간다. 데려간 지역 id를 돌려준다. 기록이 없거나 갈 수 없는 곳이면 ""(마을 광장 그대로).
func restore() -> String:
	var s := Game.state.world.resume_spot() if Game.has_profile() else {}
	if s.is_empty():
		return ""
	var rid := String(s["region"])
	if not allowed(rid) or not host.has_region(rid):
		return ""
	if rid != host.current_id() and not host.switch_to(rid, "", true):
		return ""
	host.current.resume_at(s["pos"], float(s["face"]))
	return rid


## 이어 하기 알림에 쓸 곳 이름
static func place_name(region_id: String) -> String:
	if region_id == "home":
		return "내 집"
	var t := Content.town_for_region(region_id)
	return String((t if not t.is_empty() else Content.region(region_id)).get("name", ""))
