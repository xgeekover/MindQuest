shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_back, blend_mix;
// X6(Joon 2026-12-20): 벽에 가린 캐릭터의 흐린 윤곽. 캐릭터 메시의 material_overlay로 가렸을 때만 붙인다.
// 깊이 시험을 하지 않아 벽 위에 겹쳐 그려지고, 가장자리(빛이 비스듬한 곳)일수록 진해서 윤곽처럼 보인다.

uniform vec4 tint : source_color = vec4(0.62, 0.88, 1.0, 1.0);
uniform float amount = 0.0;

void fragment() {
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = tint.rgb;
	ALPHA = amount * (0.1 + 0.5 * pow(rim, 1.6));
}
