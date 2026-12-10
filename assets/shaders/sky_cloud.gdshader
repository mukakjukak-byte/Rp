// Нарисованные облака на горизонте (scripts/world/sky_clouds.gd): картинка с обводкой, без света и тумана.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D clouds : source_color, filter_linear_mipmap;
uniform vec3 horizon : source_color = vec3(0.84, 0.93, 1.0);
varying float hgt;
void vertex() {
	hgt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}
void fragment() {
	vec4 c = texture(clouds, UV);
	// низкие облака чуть растворяются в дымке у горизонта
	float haze = 1.0 - smoothstep(60.0, 200.0, hgt);
	ALBEDO = mix(c.rgb, horizon, haze * 0.35);
	ALPHA = c.a;
}
