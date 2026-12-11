// Нарисованные облака вокруг города (scripts/world/sky_clouds.gd): картинка с обводкой, без света и тумана.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D clouds : source_color, filter_linear_mipmap;
uniform vec3 horizon : source_color = vec3(0.80, 0.92, 1.0);
uniform vec3 sun_tint : source_color = vec3(1.0, 0.93, 0.78);
// неосвещённые объекты проходят тонмаппинг: белый 1.0 стал бы серым — поднимаем до «бумажно-белого»
uniform float boost = 1.75;
varying float hgt;
varying vec3 wdir;
void vertex() {
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
	hgt = w.y;
	wdir = normalize(w.xyz - (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
}
void fragment() {
	vec4 c = texture(clouds, UV);
	vec3 col = c.rgb;
	// облака со стороны солнца — тёплые, светлые места чуть желтеют
	vec3 sdir = normalize(vec3(-0.447, 0.719, -0.532));   // на солнце (world.gd: Sun -46°, -140°)
	float toward = clamp(dot(normalize(vec3(wdir.x, 0.0, wdir.z)), normalize(vec3(sdir.x, 0.0, sdir.z))), 0.0, 1.0);
	float bright = smoothstep(0.75, 1.0, dot(col, vec3(0.33)));
	col = mix(col, col * sun_tint, toward * toward * bright * 0.6);
	// низкие облака чуть растворяются в дымке у горизонта (только светлые части, контур остаётся)
	float haze = 1.0 - smoothstep(80.0, 220.0, hgt);
	col = mix(col, horizon, haze * 0.22 * bright);
	ALBEDO = col * boost;
	ALPHA = c.a;
}
