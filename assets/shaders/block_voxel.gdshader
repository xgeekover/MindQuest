shader_type spatial;
// W2 블록 땅(ADR-020): 드러난 면만 그린 덩어리 메시.
// 블록마다 둥근 메시를 쓰지 않고 면 안쪽 UV로 모서리를 살짝 어둡게·밝게 해 2.2.0 블록처럼 둥글게 보이게 한다.
// UV는 블록 한 칸이 0~1(처음 땅 윗면 한 장은 0~16, fract로 칸마다 모서리).
// UV2.x = 꼭짓점 그늘(이웃 블록이 막을수록 어둡게), UV2.y = 빛 세기(노을 돌·모닥불).
// 색은 꼭짓점 색(sRGB). 십자 모양(묘목·모닥불)은 UV를 가운데(0.5)로 줘 모서리 음영이 없다.

uniform float roughness_v = 0.42;
uniform float specular_v = 0.55;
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
// Y5: 윗면 이음 비트(꼭짓점 색 알파 = 1 - 비트/15, LandMesher), 칸마다 색 조금 다르게(월드 좌표)
varying float seams;
varying vec3 wpos;
varying float up;
uniform float cell_vary = 0.05;

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / (1.0 + 0.055)), vec3(2.4)), COLOR.rgb * (1.0 / 12.92), lessThan(COLOR.rgb, vec3(0.04045)));
	}
	ao = UV2.x;
	glow = UV2.y;
	seams = floor((1.0 - COLOR.a) * 15.0 + 0.5);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = (MODEL_MATRIX * vec4(NORMAL, 0.0)).y;
}

float cell_hash(vec2 c) {
	return fract(sin(dot(c, vec2(12.9898, 78.233))) * 43758.5453);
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
	int sm = int(seams + 0.5);
	float ex0 = (sm & 1) != 0 ? 1.0 : f.x;
	float ex1 = (sm & 2) != 0 ? 1.0 : 1.0 - f.x;
	float ey0 = (sm & 4) != 0 ? 1.0 : f.y;
	float ey1 = (sm & 8) != 0 ? 1.0 : 1.0 - f.y;
	float e = min(min(ex0, ex1), min(ey0, ey1));
	float rim = smoothstep(0.0, edge_w, e);
	float shade = mix(0.78, 1.0, rim) + 0.06 * (1.0 - smoothstep(edge_w, edge_w * 2.2, e)) * rim;
	if (up > 0.5) {
		// 윗면은 칸마다 밝기를 조금 다르게(이어 붙인 넓은 면이 한 색 판처럼 보이지 않게)
		shade *= 1.0 - cell_vary * 0.5 + cell_vary * cell_hash(floor(wpos.xz + vec2(0.001)));
	}
	ALBEDO = COLOR.rgb * shade * ao;
	ROUGHNESS = roughness_v;
	SPECULAR = specular_v;
	EMISSION = COLOR.rgb * glow;
}
