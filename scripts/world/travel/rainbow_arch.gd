class_name RainbowArch
extends Node3D
## C2: 구름 마을 광장의 무지개 다리. 무지개 등급(0~3)에 따라 색 띠가 돌아온다.
## 0 잿빛 띠 일곱 · 1 빨강·주황 두 줄 · 2 다섯 줄 · 3 일곱 줄 모두 + 반짝임(움직임 줄이기면 반짝이 없음).
## 띠는 반원 모양으로 블록을 이어 붙인 새 모양이다. 아래 받침은 구름 두 덩이.

const BANDS := ["#ef5350", "#ffa726", "#ffee58", "#66bb6a", "#42a5f5", "#5c6bc0", "#ab47bc"]
const LIT_BY_LEVEL := [0, 2, 5, 7]
const R_OUT := 4.4
const BAND_W := 0.34
const SEGS := 18

var level := -1
var _bands: Node3D
var _spark: CPUParticles3D


func _ready() -> void:
	name = "RainbowArch"
	var n := Node3D.new()
	for sx in [-1.0, 1.0]:
		for k in 3:
			var c := MeshKit.sphere(0.9 - 0.15 * float(k), Color("#ffffff"), Vector3(sx * (R_OUT - 1.1) + 0.4 * float(k) * sx, 0.3 + 0.3 * float(k), 0.4 * float(k % 2)), 0.0, 12)
			c.scale = Vector3(1.4, 0.8, 1.1)
			n.add_child(c)
	add_child(BlockKit.bake_blocks(n))
	MeshKit.static_box(self, Vector3(1.4, 1.6, 1.4), Vector3(-(R_OUT - 1.1), 0.8, 0))
	MeshKit.static_box(self, Vector3(1.4, 1.6, 1.4), Vector3(R_OUT - 1.1, 0.8, 0))
	set_level(0)


func lit_count() -> int:
	return LIT_BY_LEVEL[clampi(level, 0, 3)]


func set_level(l: int) -> void:
	l = clampi(l, 0, 3)
	if l == level:
		return
	level = l
	if _bands:
		_bands.queue_free()
	var n := Node3D.new()
	var lit := lit_count()
	for b in BANDS.size():
		var r := R_OUT - BAND_W * float(b)
		var on := b < lit
		var col := Color(BANDS[b]) if on else Color("#c9ccd4")
		for k in SEGS:
			var a0 := PI * float(k) / float(SEGS)
			var a1 := PI * float(k + 1) / float(SEGS)
			var am := (a0 + a1) * 0.5
			var seg_len := r * (a1 - a0) + 0.04
			var p := Vector3(cos(am) * r, sin(am) * r + 0.6, 0)
			var blk := MeshKit.box(Vector3(BAND_W, seg_len, 0.5), col, p, 0.35 if on else 0.0)
			blk.rotation.z = am
			n.add_child(blk)
	_bands = BlockKit.bake_blocks(n)
	_bands.name = "Bands"
	add_child(_bands)
	if _spark:
		_spark.queue_free()
		_spark = null
	if l >= 3 and not Settings.reduce_motion:
		_spark = CPUParticles3D.new()
		_spark.name = "Sparkle"
		_spark.amount = 24
		_spark.lifetime = 1.6
		_spark.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_spark.emission_box_extents = Vector3(R_OUT, 1.0, 0.4)
		_spark.position = Vector3(0, R_OUT * 0.75, 0)
		_spark.direction = Vector3(0, 1, 0)
		_spark.gravity = Vector3(0, -0.4, 0)
		_spark.initial_velocity_min = 0.2
		_spark.initial_velocity_max = 0.6
		var q := QuadMesh.new()
		q.size = Vector2(0.12, 0.12)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.albedo_color = Color("#fffbe0")
		m.emission_enabled = true
		m.emission = Color("#fff3a0")
		m.emission_energy_multiplier = 2.0
		q.material = m
		_spark.mesh = q
		add_child(_spark)
