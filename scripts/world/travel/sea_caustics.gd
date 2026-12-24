class_name SeaCaustics
## 3.11.1 바닷속 마을 물결 빛(PLAN_P §3): 바닥 위에 일렁이는 물결 무늬 빛을 더한다(셰이더 한 장, 드로우콜 1).
## 움직임 줄이기를 켜면 무늬가 멈춘다. 가장자리로 갈수록 옅어진다.

const SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float strength = 0.2;
uniform float speed = 0.3;
uniform float scale = 0.085;
uniform float radius = 34.0;
uniform vec3 tint : source_color = vec3(0.78, 0.96, 1.0);
varying vec2 lpos;

void vertex() {
	lpos = VERTEX.xz;
}

float caustic(vec2 uv, float t) {
	vec2 p = mod(uv * 6.2831, 6.2831) - 250.0;
	vec2 i = p;
	float c = 1.0;
	float inten = 0.005;
	for (int n = 0; n < 4; n++) {
		float tt = t * (1.0 - (3.5 / float(n + 1)));
		i = p + vec2(cos(tt - i.x) + sin(tt + i.y), sin(tt - i.y) + cos(tt + i.x));
		c += 1.0 / length(vec2(p.x / (sin(i.x + tt) / inten), p.y / (cos(i.y + tt) / inten)));
	}
	c /= 4.0;
	c = 1.17 - pow(c, 1.4);
	return clamp(pow(abs(c), 8.0), 0.0, 1.0);
}

void fragment() {
	float t = TIME * speed + 23.0;
	float c = caustic(lpos * scale, t);
	float fade = 1.0 - smoothstep(radius * 0.7, radius, length(lpos));
	ALBEDO = tint * c * strength * fade;
}
"""


## 바닥 위 y 높이에 깔리는 물결 빛 판. size는 한 변 길이(m).
static func build(size: float, radius: float, y := 0.04) -> MeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = Vector2(size, size)
	pm.subdivide_width = 0
	pm.subdivide_depth = 0
	var sh := Shader.new()
	sh.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("radius", radius)
	mat.set_shader_parameter("speed", 0.0 if Settings.reduce_motion else 0.3)
	var mi := MeshInstance3D.new()
	mi.name = "Caustics"
	mi.mesh = pm
	mi.material_override = mat
	mi.position = Vector3(0, y, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## 천천히 떠다니는 바다 눈(작은 하얀 알갱이). 움직임 줄이기에서는 만들지 않는다.
static func sea_snow(extent: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "SeaSnow"
	p.amount = 90
	p.lifetime = 14.0
	p.preprocess = 14.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(extent, 3.0, extent)
	p.position = Vector3(0, 4.5, 0)
	p.direction = Vector3(0.3, -1, 0.1)
	p.spread = 25.0
	p.gravity = Vector3(0, -0.05, 0)
	p.initial_velocity_min = 0.08
	p.initial_velocity_max = 0.22
	var qm := QuadMesh.new()
	qm.size = Vector2(0.09, 0.09)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.92, 0.99, 1.0, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.material = m
	p.mesh = qm
	return p
