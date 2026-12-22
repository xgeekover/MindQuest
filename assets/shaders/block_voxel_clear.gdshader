shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
// W2 블록 땅: 비치는 블록(유리·물) 겉면. block_voxel.gdshader와 같은 모서리 음영에 COLOR.a로 비침 정도.

uniform float roughness_v = 0.18;
uniform float specular_v = 0.6;
uniform float edge_w = 0.09;

// X6(Joon 2026-12-20): 캐릭터를 가리는 벽에 둥근 반투명 구멍. SeeThrough 노드가 매 화면 값을 넣는다.
// 카메라→캐릭터 방향 원기둥(반지름 seethru_radius) 안에서, 캐릭터보다 카메라 쪽에 있고 발보다 높은 면만
// 점무늬로 군데군데 비운다(불투명 그리기 그대로라 정렬 문제가 없다). seethru_amount 0이면 아무것도 안 함.
uniform float seethru_amount = 0.0;
uniform vec3 seethru_pos = vec3(0.0, -10000.0, 0.0);
uniform vec3 seethru_dir = vec3(0.0, 0.0, -1.0);
uniform float seethru_radius = 1.35;
uniform float seethru_feet = -10000.0;

varying float ao;
varying float glow;

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / (1.0 + 0.055)), vec3(2.4)), COLOR.rgb * (1.0 / 12.92), lessThan(COLOR.rgb, vec3(0.04045)));
	}
	ao = UV2.x;
	glow = UV2.y;
}

// 0~1 점무늬 문턱(interleaved gradient noise)
float seethru_noise(vec2 p) {
	return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

// 이 면을 비울 정도(0 = 그대로, 1 = 가장 많이 비움)
float seethru_k(vec3 w) {
	vec3 d = normalize(seethru_dir);
	float along = dot(seethru_pos - w, d);          // 0보다 크면 캐릭터보다 카메라 쪽
	vec3 off = (w - seethru_pos) + d * along;       // 카메라 방향에 수직인 거리
	float r = length(off);
	float k = 1.0 - smoothstep(seethru_radius * 0.55, seethru_radius, r);
	k *= smoothstep(0.25, 0.75, along);
	k *= smoothstep(seethru_feet + 0.05, seethru_feet + 0.3, w.y);
	return k;
}

void fragment() {
	if (seethru_amount > 0.001) {
		float sk = seethru_amount * seethru_k((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
		if (sk > 0.001 && seethru_noise(FRAGCOORD.xy) < sk * 0.68) {
			discard;
		}
	}
	vec2 f = fract(UV);
	vec2 d = min(f, vec2(1.0) - f);
	float e = min(d.x, d.y);
	float rim = smoothstep(0.0, edge_w, e);
	ALBEDO = COLOR.rgb * mix(0.85, 1.0, rim) * ao;
	ALPHA = mix(min(1.0, COLOR.a + 0.25), COLOR.a, rim);
	ROUGHNESS = roughness_v;
	SPECULAR = specular_v;
	EMISSION = COLOR.rgb * glow;
}
