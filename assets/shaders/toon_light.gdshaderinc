// Мультяшное (cel) освещение: 3 тона вместо плавного перехода, чёткая граница тени,
// жёсткий блик и светлая кромка по контуру на освещённой стороне.
uniform float toon_spec = 0.0;    // сила блика (0 — без блика)
uniform float toon_rim = 0.22;    // сила светлой кромки
// тени облаков плывут по городу (общие для всех материалов; 0 — выключены)
global uniform sampler2D cloud_shadow_tex : filter_linear, repeat_enable;
global uniform float cloud_shadows;
varying float cloud_k;   // 1 — солнце, меньше — под облаком; пишется в fragment() через cloud_at()

float cloud_at(vec3 view_pos, mat4 inv_view, float time) {
	if (cloud_shadows <= 0.0) return 1.0;
	vec2 wxz = (inv_view * vec4(view_pos, 1.0)).xz;
	float cl = texture(cloud_shadow_tex, (wxz + time * vec2(2.6, 1.1)) / 300.0).r;
	return 1.0 - cloud_shadows * smoothstep(0.52, 0.66, cl);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float tone = smoothstep(0.0, 0.03, ndl) * 0.72 + smoothstep(0.38, 0.42, ndl) * 0.28;
	float shadow = smoothstep(0.42, 0.58, ATTENUATION);
	shadow *= cloud_k;
	float l = tone * shadow;
	DIFFUSE_LIGHT += LIGHT_COLOR * l / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float s = pow(max(dot(NORMAL, h), 0.0), 48.0);
	SPECULAR_LIGHT += LIGHT_COLOR * smoothstep(0.55, 0.6, s) * toon_spec * shadow / PI;
	float rim = smoothstep(0.62, 0.66, 1.0 - max(dot(NORMAL, VIEW), 0.0));
	DIFFUSE_LIGHT += LIGHT_COLOR * rim * l * toon_rim / PI;
}
