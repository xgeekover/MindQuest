shader_type spatial;
// W0 시안: 짓기 땅 블록. 블록마다 둥근 모서리 메시를 쓰면 삼각형이 너무 많아서,
// 드러난 면만 그리고 면 안쪽 UV(0~1)로 모서리를 살짝 어둡게·밝게 해 둥근 블록처럼 보이게 한다.
// UV2.x = 꼭짓점 그늘(이웃 블록이 막을수록 어둡게).

uniform float roughness_v = 0.42;
uniform float specular_v = 0.55;
uniform float edge_w = 0.09;

varying float ao;

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / (1.0 + 0.055)), vec3(2.4)), COLOR.rgb * (1.0 / 12.92), lessThan(COLOR.rgb, vec3(0.04045)));
	}
	ao = UV2.x;
}

void fragment() {
	vec2 d = min(UV, vec2(1.0) - UV);
	float e = min(d.x, d.y);
	float rim = smoothstep(0.0, edge_w, e);
	// 모서리 바로 안쪽은 밝게(빛 받는 둥근 면), 맨 끝은 어둡게(틈)
	float shade = mix(0.78, 1.0, rim) + 0.06 * (1.0 - smoothstep(edge_w, edge_w * 2.2, e)) * rim;
	ALBEDO = COLOR.rgb * shade * mix(0.62, 1.0, ao);
	ROUGHNESS = roughness_v;
	SPECULAR = specular_v;
}
