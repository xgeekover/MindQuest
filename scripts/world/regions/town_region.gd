class_name TownRegion
extends RegionBase
## 1.x 마을(TownWorld)을 지역으로 감싼다. TownWorld의 동작은 바꾸지 않는다 (ADR-011 3항).
## 마을은 허브라서 다른 지역에 가 있는 동안에도 메모리에 남기고, 숨기고 멈춰 둔다.
## (돌아올 때 마을을 다시 짓지 않고, 마을이 받는 진행 시그널도 놓치지 않는다.)

var town: TownWorld


func _init(t: TownWorld = null) -> void:
	region_id = "town"
	name = "TownRegion"
	town = t if t else TownWorld.new()


func _ready() -> void:
	add_to_group("town_region")   # N1: 가방의 마을 지도가 어디서든 마을을 찾는다
	if town.get_parent() == null:
		add_child(town)


func spawn_point(gate: String = "") -> Vector3:
	if gate == TownTravel.ARRIVE_GATE:   # S1: 기차에서 내리면 기차역 승강장 앞(광장 쪽)에 선다
		var st := TownWorld.STATION_POS
		return st - Vector3(st.x, 0, st.z).normalized() * 6.4
	if gate == TownTravel.HARBOR_GATE:   # O1: 잠수함에서 내리면 항구 앞(광장 쪽)에 선다
		var hb := TownWorld.HARBOR_POS
		return hb - Vector3(hb.x, 0, hb.z).normalized() * 5.2
	if gate == TownTravel.TIMEPORT_GATE:   # J1: 타임머신에서 내리면 정류장 앞(광장 쪽)에 선다
		var tp := TownWorld.TIMEPORT_POS
		return tp - Vector3(tp.x, 0, tp.z).normalized() * 4.6
	if gate == TownTravel.BALLOONPORT_GATE:   # 3.12.1: 열기구에서 내리면 열기구 정류장 앞(광장 쪽)에 선다
		var bp := TownWorld.BALLOONPORT_POS
		return bp - Vector3(bp.x, 0, bp.z).normalized() * 5.0
	if gate == TownTravel.TUNNELPORT_GATE:   # U1: 지하터널 열차에서 내리면 지하철역 앞(광장 쪽)에 선다
		var up := TownWorld.TUNNELPORT_POS
		return up - Vector3(up.x, 0, up.z).normalized() * 5.4
	if gate == "home":   # 내 집에서 나오면 오두막 문 앞에 선다(E5)
		var hg := TownWorld.HOME_GATE_POS
		return hg - Vector3(hg.x, 0, hg.z).normalized() * 2.2
	if gate == MakerRegion.ID:   # 공방에서 돌아오면 공방 문 안쪽에 선다(M1)
		var m := TownWorld.MAKER_GATE_POS
		return m - Vector3(m.x, 0, m.z).normalized() * 2.6
	if gate == "from_adv":   # 모험 지도에서 돌아오면 모험 문 안쪽에 선다(A4)
		var a := TownWorld.ADV_GATE_POS
		return a - Vector3(a.x, 0, a.z).normalized() * 2.6
	if not Content.region(gate).is_empty():   # 탐험 지역에서 돌아오면 그 길 입구 안쪽에 선다(E7)
		var g := TownWorld.region_gate_pos(gate)
		return g - Vector3(g.x, 0, g.z).normalized() * 2.6
	return TownWorld.SPAWN


func get_player() -> PlayerController:
	return town.player


func get_rig() -> CameraRig:
	return town.rig


func set_input_enabled(on: bool) -> void:
	town.set_input_enabled(on)


func on_enter(gate: String = "") -> void:
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	town.refresh_all()
	super.on_enter(gate)


func on_exit() -> void:
	super.on_exit()
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED


# ------------------------------------------------------------------ 미니맵(N1)

const MAP_BOUNDS := Rect2(-40, -38, 80, 78)   # 3.11.1: 둘레길 바깥 장소(34m)와 기차역 선로까지, 3.12.0: 남쪽 타임머신 정류장 공터까지
const MAP_PPU := 4
var _map_tex: ImageTexture


## 마을 바닥 그림: 풀밭·길·광장(TownWorld._ground_kind와 같은 모양). 한 번 그려 둔다.
func _map_base() -> ImageTexture:
	if _map_tex:
		return _map_tex
	var b := MAP_BOUNDS
	var img := MinimapMath.new_base(b, MAP_PPU, Color("#9ccc65"))
	for to in town._roads:
		var t := Vector2((to as Vector3).x, (to as Vector3).z)
		if t.length() < 8.0:
			continue
		var dir := t.normalized()
		MinimapMath.segment(img, b, MAP_PPU, dir * 7.0, t - dir * 1.0, 3.2, Color("#d7c7a5"))
	# 3.11.1: 둘레길·나들이 길·바깥 장소 공터·배움터 앞마당
	var prev := Vector2(TownLayout.RING_R, 0)
	for i in range(1, 73):
		var a := TAU * float(i) / 72.0
		var cur := Vector2(cos(a), sin(a)) * TownLayout.RING_R
		MinimapMath.segment(img, b, MAP_PPU, prev, cur, TownLayout.RING_HALF * 2.0, Color("#d7c7a5"))
		prev = cur
	for pl in town._places:
		var d3 := TownLayout.dir(float(pl[1]))
		var d2 := Vector2(d3.x, d3.z)
		MinimapMath.segment(img, b, MAP_PPU, d2 * TownLayout.RING_R, d2 * float(pl[4]), TownLayout.TRAIL_HALF * 2.0, Color("#c9bfa6"))
		MinimapMath.disc(img, b, MAP_PPU, d2 * float(pl[3]), TownLayout.CLEAR_R, Color(String(pl[2])))
	MinimapMath.disc(img, b, MAP_PPU, Vector2.ZERO, 7.9, Color("#cbb994"))
	MinimapMath.disc(img, b, MAP_PPU, Vector2.ZERO, 7.0, Color("#e8dcc4"))
	_map_tex = ImageTexture.create_from_image(img)
	return _map_tex


func minimap_info() -> Dictionary:
	var pts: Array = []
	var goal := String(Missions.current_main().get("target", "")) if Game.has_profile() else ""
	pts.append({"id": "plaza", "pos": Vector2.ZERO, "icon": "plaza", "color": Color("#64b5f6"), "label": "광장"})
	for f in Content.town_facilities():
		var p: Array = f.get("pos", [0, 0])
		var fid := String(f["id"])
		pts.append({"id": fid, "pos": Vector2(float(p[0]), float(p[1])), "icon": "facility",
			"color": Color(String(f.get("color", "#888888"))), "label": String(f["name"]), "goal": fid == goal})
	var h := TownWorld.HOME_HOUSE_POS
	pts.append({"id": "region:home", "pos": Vector2(h.x, h.z), "icon": "home", "color": Color("#ffb74d"), "label": "내 집"})
	for r in Content.regions():
		var rid := String(r["id"])
		var g := TownWorld.region_gate_pos(rid)
		var open := Explore.is_open(rid)
		var txt := "%s 길" % r.get("name", rid)
		if not open:
			txt += "\n발전 %d단계에 열려요" % int(r.get("unlock", {}).get("n", 1))
		var col := Color("#66bb6a") if String(r.get("theme", "forest")) == "forest" else Color("#4fc3f7")
		pts.append({"id": "region:" + rid, "pos": Vector2(g.x, g.z), "icon": "gate", "color": col, "label": txt, "dim": not open})
	if Adventure.enabled():
		var a := TownWorld.ADV_GATE_POS
		var a_open := Adventure.any_world_open()
		pts.append({"id": "adventure", "pos": Vector2(a.x, a.z), "icon": "gate", "color": Color("#9575cd"),
			"label": "모험 문" if a_open else "모험 문\n배움터 1단계에 열려요", "dim": not a_open})
		var m := TownWorld.MAKER_GATE_POS
		var m_open := Maker.is_open()
		pts.append({"id": "maker", "pos": Vector2(m.x, m.z), "icon": "gate", "color": Color("#26a69a"),
			"label": "섬 공방" if m_open else "섬 공방\n섬에서 첫 등불을 켜면 열려요", "dim": not m_open})
	if town.station:
		var sp := TownWorld.STATION_POS - TownWorld.STATION_POS.normalized() * 3.0
		var s_open := town.station.is_active()
		pts.append({"id": "station", "pos": Vector2(sp.x, sp.z), "icon": "gate", "color": Color("#5c7fb8"),
			"label": "기차역" if s_open else "기차역\n여섯 배움터 1단계에 달려요", "dim": not s_open})
	if town.harbor:   # O1 잠수함 항구
		var hp := TownWorld.HARBOR_POS
		var h_open := town.harbor.is_active()
		pts.append({"id": "harbor", "pos": Vector2(hp.x, hp.z), "icon": "gate", "color": Color("#1f8fb3"),
			"label": "잠수함 항구" if h_open else "잠수함 항구\n구름 마을 배움터 1단계에 떠나요", "dim": not h_open})
	if town.timeport:   # J1 타임머신 정류장
		var tpp := TownWorld.TIMEPORT_POS
		var t_open := town.timeport.is_active()
		pts.append({"id": "timeport", "pos": Vector2(tpp.x, tpp.z), "icon": "gate", "color": Color("#00897b"),
			"label": "타임머신 정류장" if t_open else "타임머신 정류장\n바닷속 마을 배움터 1단계에 떠나요", "dim": not t_open})
	if town.balloonport:   # 3.12.1 열기구 정류장
		var bpp := TownWorld.BALLOONPORT_POS
		var b_open := town.balloonport.is_active()
		pts.append({"id": "balloonport", "pos": Vector2(bpp.x, bpp.z), "icon": "gate", "color": Color("#7e57c2"),
			"label": "열기구 정류장" if b_open else "열기구 정류장\n사막 마을 배움터 1단계에 떠나요", "dim": not b_open})
	if town.tunnelport:   # U1 지하철역
		var upp := TownWorld.TUNNELPORT_POS
		var u_open := town.tunnelport.is_active()
		pts.append({"id": "tunnelport", "pos": Vector2(upp.x, upp.z), "icon": "gate", "color": Color("#8d5a2b"),
			"label": "지하철역" if u_open else "지하철역\n쥐라기 마을 배움터 1단계에 떠나요", "dim": not u_open})
	for bd in [[TownWorld.BOARD_POS, "마을 게시판", "#8d6e63"], [TownWorld.PROJECT_BOARD_POS, "프로젝트 게시판", "#2e7d32"],
			[TownWorld.GALLERY_POS, "우리 작품 게시판", "#bf360c"]]:
		var bp: Vector3 = bd[0]
		pts.append({"id": "board", "pos": Vector2(bp.x, bp.z), "icon": "board", "color": Color(String(bd[2])), "label": String(bd[1])})
	if goal != "" and town.npcs.has(goal):
		var n: Node3D = town.npcs[goal]
		pts.append({"id": goal, "pos": Vector2(n.position.x, n.position.z), "icon": "start", "color": Color("#64b5f6"),
			"label": String(Content.npc(goal).get("name", "")), "goal": true})
	return {"title": "마을", "bounds": MAP_BOUNDS, "tex": _map_base(), "bg": Color("#9ccc65"), "span": 38.0, "points": pts,
		"legend": "● 배움터   ▲ 길·문   ■ 집·게시판   ★ 지금 목표"}
