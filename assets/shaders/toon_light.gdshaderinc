// Мультяшное (cel) освещение: 3 тона вместо плавного перехода, чёткая граница тени,
// жёсткий блик и светлая кромка по контуру на освещённой стороне.
uniform float toon_spec = 0.0;    // сила блика (0 — без блика)
uniform float toon_rim = 0.22;    // сила светлой кромки

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float tone = smoothstep(0.0, 0.03, ndl) * 0.72 + smoothstep(0.38, 0.42, ndl) * 0.28;
	float shadow = smoothstep(0.42, 0.58, ATTENUATION);
	float l = tone * shadow;
	DIFFUSE_LIGHT += LIGHT_COLOR * l / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float s = pow(max(dot(NORMAL, h), 0.0), 48.0);
	SPECULAR_LIGHT += LIGHT_COLOR * smoothstep(0.55, 0.6, s) * toon_spec * shadow / PI;
	float rim = smoothstep(0.62, 0.66, 1.0 - max(dot(NORMAL, VIEW), 0.0));
	DIFFUSE_LIGHT += LIGHT_COLOR * rim * l * toon_rim / PI;
}
