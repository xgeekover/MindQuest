shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
// W2 블록 땅: 비치는 블록(유리·물) 겉면. block_voxel.gdshader와 같은 모서리 음영에 COLOR.a로 비침 정도.

uniform float roughness_v = 0.18;
uniform float specular_v = 0.6;
uniform float edge_w = 0.09;

varying float ao;
varying float glow;

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / (1.0 + 0.055)), vec3(2.4)), COLOR.rgb * (1.0 / 12.92), lessThan(COLOR.rgb, vec3(0.04045)));
	}
	ao = UV2.x;
	glow = UV2.y;
}

void fragment() {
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
