shader_type spatial;
// 그래픽 개편 V3: 굽은 블록 한 덩어리를 한 번에 그린다.
// 색은 꼭짓점 색(sRGB), 빛나는 정도는 UV.x(0이면 빛나지 않음)에 담아 빛나는 조각도 같은 메시에 넣는다.
// StandardMaterial3D(꼭짓점 색 sRGB, 거칠기 0.42, 반사 0.55, 빛 = 색 × 세기)와 같은 결과를 낸다.

uniform float roughness_v = 0.42;
uniform float specular_v = 0.55;

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / (1.0 + 0.055)), vec3(2.4)), COLOR.rgb * (1.0 / 12.92), lessThan(COLOR.rgb, vec3(0.04045)));
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = roughness_v;
	SPECULAR = specular_v;
	EMISSION = COLOR.rgb * UV.x;
}
