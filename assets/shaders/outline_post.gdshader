// Мультяшные контуры: один полноэкранный проход по буферу глубины.
// Линия там, где обратная глубина 1/z «ломается» (на ровной плоскости она меняется линейно,
// поэтому на земле и стенах линий нет, а на силуэтах и углах — есть).
shader_type spatial;
render_mode unshaded, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 line_color : source_color = vec4(0.08, 0.06, 0.12, 0.95);
uniform float thickness = 1.6;
uniform float sensitivity = 0.035;
uniform float fade_start = 70.0;
uniform float fade_end = 150.0;
// лёгкая виньетка в том же проходе (бесплатно): края кадра чуть темнее — взгляд к центру
uniform float vignette = 0.22;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

float inv_depth(float d, vec2 uv, mat4 inv_proj) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv, d) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, d);
#endif
	vec4 v = inv_proj * vec4(ndc, 1.0);
	return max(-v.w / v.z, 0.0);   // 1 / расстояние; небо -> 0
}

void fragment() {
	vec2 px = thickness * max(VIEWPORT_SIZE.y / 720.0, 1.0) / VIEWPORT_SIZE;
	vec2 uv_c = SCREEN_UV;
	float c = inv_depth(texture(depth_tex, uv_c).r, uv_c, INV_PROJECTION_MATRIX);
	vec2 uv_l = SCREEN_UV - vec2(px.x, 0.0);
	float l = inv_depth(texture(depth_tex, uv_l).r, uv_l, INV_PROJECTION_MATRIX);
	vec2 uv_r = SCREEN_UV + vec2(px.x, 0.0);
	float r = inv_depth(texture(depth_tex, uv_r).r, uv_r, INV_PROJECTION_MATRIX);
	vec2 uv_u = SCREEN_UV - vec2(0.0, px.y);
	float u = inv_depth(texture(depth_tex, uv_u).r, uv_u, INV_PROJECTION_MATRIX);
	vec2 uv_d = SCREEN_UV + vec2(0.0, px.y);
	float d = inv_depth(texture(depth_tex, uv_d).r, uv_d, INV_PROJECTION_MATRIX);
	float w = max(max(c, l), max(r, max(u, d)));
	float lap = (abs(l + r - 2.0 * c) + abs(u + d - 2.0 * c)) / max(w, 1e-6);
	float e = smoothstep(sensitivity, sensitivity * 2.0, lap);
	float dist = 1.0 / max(w, 1e-6);
	e *= 1.0 - smoothstep(fade_start, fade_end, dist);
	vec2 q = SCREEN_UV - 0.5;
	float vig = vignette * smoothstep(0.25, 0.85, dot(q, q) * 2.2);
	float a_line = e * line_color.a;
	ALPHA = max(a_line, vig);
	ALBEDO = mix(vec3(0.05, 0.06, 0.14), line_color.rgb, a_line / max(ALPHA, 1e-4));
}
