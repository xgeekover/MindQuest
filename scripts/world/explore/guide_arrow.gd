class_name GuideArrow
extends Node3D
## X6(Joon 2026-12-20 "어디로 가야 할 지 가끔씩 화살표로"): 탐험 섬에서 캐릭터 발 앞에 다음 목표 쪽 화살표.
## 늘 떠 있지 않고 가끔 몇 초만 보인다.
##  - 구역에 들어왔을 때(trigger("zone"))
##  - 한동안 가만히 서 있을 때(IDLE_SECS)
##  - 목표에서 멀어지는 쪽으로 한동안 걸을 때(AWAY_SECS)
##  한 번 보인 뒤에는 COOLDOWN 동안 저절로 다시 뜨지 않는다(구역에 들어온 때는 바로). 목표 가까이(NEAR)에서는 숨는다.
## 방향은 블록 칸 길찾기(VoxelPath)로 몇 칸 앞 길목을 가리키고, 길이 안 나오면 목표 쪽 곧은 방향.
## 설정 "길 안내 화살표"(Settings.guide_arrow)를 끄면 보이지 않는다. 움직임 줄이기면 앞뒤로 흔들리지 않는다.
## 좌표는 이 노드의 부모(섬 지역) 기준.

const SHOW_SECS := 4.0
const IDLE_SECS := 5.0
const AWAY_SECS := 2.5
const COOLDOWN := 8.0
const NEAR := 2.2
const FADE_SPEED := 4.0
const AHEAD := 1.35
const SIZE := 1.5
const AIM_EVERY := 1.0
const PATH_NODES := 2500
const PATH_LOOK := 10
const COLOR_IN := Color("#ffd75a")
const COLOR_OUT := Color("#ffffff")

var land: LandData
## 목표(부모 기준 발 높이 자리). null이면 없음.
var goal = null
var goal_kind := ""
## 0~1 보이는 정도
var alpha := 0.0
## 마지막으로 뜬 까닭(zone · idle · away)
var last_reason := ""
## 가리키는 방향(수평, 부모 기준)
var dir := Vector3(0, 0, 1)
var _show_left := 0.0
var _cool := 0.0
var _idle := 0.0
var _away := 0.0
var _last_pos = null
var _last_dist := -1.0
var _aim_left := 0.0
var _t := 0.0
var _mat_in: StandardMaterial3D
var _no_path = null          # 길이 안 나온 목표 칸(같은 목표면 다시 찾지 않음, X6 리뷰)
var _zones_seen := {}        # 이번에 들어와서 이미 알려 준 구역(경계에서 오가도 다시 뜨지 않게)
var _mat_out: StandardMaterial3D


func _init() -> void:
	name = "GuideArrow"
	visible = false
	_mat_out = _mat(COLOR_OUT, 10)
	_mat_in = _mat(COLOR_IN, 11)
	var out := MeshInstance3D.new()
	out.name = "Outline"
	out.mesh = arrow_mesh(SIZE * 1.25)
	out.material_override = _mat_out
	out.position = Vector3(0, 0, -0.06)
	add_child(out)
	var inn := MeshInstance3D.new()
	inn.name = "Arrow"
	inn.mesh = arrow_mesh(SIZE)
	inn.material_override = _mat_in
	inn.position = Vector3(0, 0.01, 0)
	add_child(inn)
	for mi in [out, inn]:
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _mat(c: Color, prio: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = true   # 블록 턱·풀에 가려도 보이게
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = prio
	return m


## 바닥에 눕힌 화살표(+Z 쪽을 가리킴, 크기 s배)
static func arrow_mesh(s: float) -> ArrayMesh:
	var pts := [
		Vector2(-0.13, -0.38), Vector2(0.13, -0.38), Vector2(0.13, 0.08),
		Vector2(0.32, 0.08), Vector2(0.0, 0.5), Vector2(-0.32, 0.08), Vector2(-0.13, 0.08),
	]
	var tris := [[0, 1, 2], [0, 2, 6], [3, 4, 5]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for t in tris:
		for i in t:
			var p: Vector2 = pts[i] * s
			st.add_vertex(Vector3(p.x, 0, p.y))
	return st.commit()


func enabled() -> bool:
	return Settings.guide_arrow


## 지금 보이는(또는 보이려는) 중인가
func showing() -> bool:
	return _show_left > 0.0


## 목표를 바꾼다(같은 자리면 그대로)
func set_goal(g: Dictionary) -> void:
	var pos = g.get("pos")
	if pos == null:
		goal = null
		goal_kind = ""
		return
	if goal == null or (goal as Vector3).distance_to(pos) > 0.3:
		_last_dist = -1.0
		_aim_left = 0.0
		_no_path = null
	goal = pos
	goal_kind = String(g.get("kind", ""))


## 몇 초 보이기(설정이 꺼졌거나 목표가 없으면 안 보임)
func trigger(reason: String) -> void:
	if not enabled() or goal == null:
		return
	_show_left = SHOW_SECS
	last_reason = reason
	_aim_left = 0.0


## 구역에 처음 들어왔을 때만 보이기(이번 방문에서 한 번)
func trigger_zone(zi: int) -> void:
	if _zones_seen.has(zi):
		return
	_zones_seen[zi] = true
	trigger("zone")


## 섬에 새로 들어올 때 구역 기억을 지운다
func reset_visit() -> void:
	_zones_seen = {}
	hide_now()


## 바로 숨기기(문제 카드·결과 창이 뜰 때)
func hide_now() -> void:
	_show_left = 0.0
	alpha = 0.0
	visible = false
	_idle = 0.0
	_away = 0.0
	_last_pos = null


## 한 걸음(1/60초 등). pos = 캐릭터 자리(부모 기준)
func tick(delta: float, pos: Vector3) -> void:
	_t += delta
	if not enabled() or goal == null:
		_show_left = 0.0
		_idle = 0.0
		_away = 0.0
		_last_pos = pos
		_last_dist = -1.0
		_fade(delta)
		return
	var g: Vector3 = goal
	var d := Vector2(g.x - pos.x, g.z - pos.z).length()
	var moved := false
	if _last_pos != null:
		moved = Vector2(pos.x - (_last_pos as Vector3).x, pos.z - (_last_pos as Vector3).z).length() > 0.4 * delta
	_idle = 0.0 if moved else _idle + delta
	if moved and _last_dist >= 0.0:
		if d > _last_dist + 0.0001:
			_away += delta
		elif d < _last_dist - 0.0001:
			_away = maxf(0.0, _away - delta * 2.0)
	_last_dist = d
	_last_pos = pos
	if d < NEAR:
		if _show_left > 0.0:
			_show_left = 0.0
			_cool = COOLDOWN
		_away = 0.0
	elif _show_left <= 0.0:
		_cool = maxf(0.0, _cool - delta)
		if _cool <= 0.0:
			if _idle >= IDLE_SECS:
				trigger("idle")
				_idle = 0.0
			elif _away >= AWAY_SECS:
				trigger("away")
				_away = 0.0
	if _show_left > 0.0:
		_show_left -= delta
		if _show_left <= 0.0:
			_cool = COOLDOWN
	if _show_left > 0.0:
		_aim_left -= delta
		if _aim_left <= 0.0:
			_aim_left = AIM_EVERY
			dir = aim(pos)
	_fade(delta)
	_place(pos)


func _fade(delta: float) -> void:
	var want := 1.0 if _show_left > 0.0 else 0.0
	alpha = want if Settings.reduce_motion else move_toward(alpha, want, delta * FADE_SPEED)
	visible = alpha > 0.01
	_mat_in.albedo_color = Color(COLOR_IN, alpha * 0.95)
	_mat_out.albedo_color = Color(COLOR_OUT, alpha * 0.85)


func _place(pos: Vector3) -> void:
	var bob := 0.0 if Settings.reduce_motion else sin(_t * 5.0) * 0.12
	position = pos + dir * (AHEAD + bob) + Vector3(0, 0.12, 0)
	rotation = Vector3(0, atan2(dir.x, dir.z), 0)


## 목표 쪽으로 갈 방향(안 되면 곧은 방향). 길찾기 길에서 PATH_LOOK칸 안, 곧게 걸어갈 수 있는 가장 먼 칸을 가리킨다
## (칸 길찾기는 ㄱ자로 꺾이기 쉬워 바로 다음 칸만 보면 엉뚱한 쪽을 가리킨다).
func aim(pos: Vector3) -> Vector3:
	var g: Vector3 = goal
	var straight := Vector3(g.x - pos.x, 0, g.z - pos.z)
	straight = straight.normalized() if straight.length() > 0.01 else dir
	if land == null:
		return straight
	var a := Vector3i(floori(pos.x), floori(pos.y + 0.05), floori(pos.z))
	var b = _foot_cell(Vector3i(floori(g.x), floori(g.y + 0.05), floori(g.z)))
	if b == null or b == _no_path:
		return straight
	var path := VoxelPath.find(land, a, b, PATH_NODES)
	if path.is_empty():
		_no_path = b
		return straight
	if path.size() < 2:
		return straight
	var w: Vector3i = path[1]
	for i in range(mini(PATH_LOOK, path.size() - 1), 1, -1):
		if straight_ok(land, a, path[i]):
			w = path[i]
			break
	var to := Vector3(w.x + 0.5 - pos.x, 0, w.z + 0.5 - pos.z)
	return to.normalized() if to.length() > 0.05 else straight


## a에서 b까지 곧게 걸어가는 길의 칸이 모두 설 수 있는가(높이는 두 칸 사이를 고르게, 한 칸 위아래까지 봐 줌)
static func straight_ok(l: LandData, a: Vector3i, b: Vector3i) -> bool:
	var fa := Vector3(a.x + 0.5, a.y, a.z + 0.5)
	var fb := Vector3(b.x + 0.5, b.y, b.z + 0.5)
	var n := maxi(1, int(ceil(fa.distance_to(fb) / 0.35)))
	for i in n + 1:
		var q := fa.lerp(fb, float(i) / n)
		var c := Vector3i(floori(q.x), roundi(q.y), floori(q.z))
		if not (VoxelPath.standable(l, c) or VoxelPath.standable(l, c + Vector3i.UP) or VoxelPath.standable(l, c + Vector3i.DOWN)):
			return false
	return true


## 목표 칸 근처에서 설 수 있는 칸(위아래 두 칸까지)
func _foot_cell(c: Vector3i):
	for dy in [0, 1, -1, 2, -2]:
		var t := c + Vector3i(0, dy, 0)
		if VoxelPath.standable(land, t):
			return t
	return null
