// 블록 캐릭터 얼굴(그래픽 개편 V1, ADR-019). 얼굴 부품 그림을 순서대로 겹친다.
// 피부색 위에 볼터치 → 주근깨 → 홍채(눈 색) → 눈 → 속눈썹 → 눈썹(머리색 어둡게) → 입.
// 모든 부품은 같은 512x512 판의 같은 자리에 그려져 있다(tools/gen_face_parts.py).
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D blush_tex : source_color, hint_default_transparent, filter_linear_mipmap_anisotropic;
uniform sampler2D freckles_tex : source_color, hint_default_transparent, filter_linear_mipmap_anisotropic;
uniform sampler2D iris_tex : source_color, hint_default_transparent, filter_linear_mipmap_anisotropic;
uniform sampler2D eyes_tex : source_color, hint_default_transparent, filter_linear_mipmap_anisotropic;
uniform sampler2D lashes_tex : source_color, hint_default_transparent, filter_linear_mipmap_anisotropic;
uniform sampler2D brows_tex : source_color, hint_default_transparent, filter_linear_mipmap_anisotropic;
uniform sampler2D mouth_tex : source_color, hint_default_transparent, filter_linear_mipmap_anisotropic;
uniform vec4 eye_color : source_color = vec4(0.23, 0.16, 0.12, 1.0);
uniform vec4 brow_color : source_color = vec4(0.2, 0.15, 0.12, 1.0);
uniform float use_blush = 1.0;
uniform float use_freckles = 0.0;
uniform float use_lashes = 0.0;

uniform vec4 skin_color : source_color = vec4(0.95, 0.78, 0.63, 1.0);

// 색은 피부색 위에 차례로 섞고, 덮는 정도(coverage)는 따로 모은다. 알파 시저를 쓰므로
// 반투명 볼터치는 덮는 정도를 1로 해서 피부색과 섞인 색이 그대로 보이게 한다.
void layer(inout vec3 rgb, inout float cov, vec4 src, bool soft) {
	rgb = mix(rgb, src.rgb, src.a);
	cov = max(cov, soft ? step(0.02, src.a) : src.a);
}

void fragment() {
	vec2 uv = UV;
	vec3 rgb = skin_color.rgb;
	float cov = 0.0;
	layer(rgb, cov, texture(blush_tex, uv) * vec4(1.0, 1.0, 1.0, use_blush), true);
	layer(rgb, cov, texture(freckles_tex, uv) * vec4(1.0, 1.0, 1.0, use_freckles), true);
	vec4 ir = texture(iris_tex, uv);
	layer(rgb, cov, vec4(ir.rgb * eye_color.rgb, ir.a), false);
	layer(rgb, cov, texture(eyes_tex, uv), false);
	layer(rgb, cov, texture(lashes_tex, uv) * vec4(1.0, 1.0, 1.0, use_lashes), false);
	vec4 br = texture(brows_tex, uv);
	layer(rgb, cov, vec4(br.rgb * brow_color.rgb, br.a), false);
	layer(rgb, cov, texture(mouth_tex, uv), false);
	ALBEDO = rgb;
	ALPHA = cov;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(512.0);
	ROUGHNESS = 0.6;
	SPECULAR = 0.3;
}
