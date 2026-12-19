shader_type spatial;
// W2 블록 땅(ADR-020): 드러난 면만 그린 덩어리 메시.
// 블록마다 둥근 메시를 쓰지 않고 면 안쪽 UV로 모서리를 살짝 어둡게·밝게 해 2.2.0 블록처럼 둥글게 보이게 한다.
// UV는 블록 한 칸이 0~1(처음 땅 윗면 한 장은 0~16, fract로 칸마다 모서리).
// UV2.x = 꼭짓점 그늘(이웃 블록이 막을수록 어둡게), UV2.y = 빛 세기(노을 돌·모닥불).
// 색은 꼭짓점 색(sRGB). 십자 모양(묘목·모닥불)은 UV를 가운데(0.5)로 줘 모서리 음영이 없다.

uniform float roughness_v = 0.42;
uniform float specular_v = 0.55;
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
	float shade = mix(0.78, 1.0, rim) + 0.06 * (1.0 - smoothstep(edge_w, edge_w * 2.2, e)) * rim;
	ALBEDO = COLOR.rgb * shade * ao;
	ROUGHNESS = roughness_v;
	SPECULAR = specular_v;
	EMISSION = COLOR.rgb * glow;
}
