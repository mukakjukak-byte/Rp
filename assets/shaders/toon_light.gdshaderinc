// Мультяшное (cel) освещение: 3 тона вместо плавного перехода, чёткая граница тени,
// жёсткий блик и светлая кромка по контуру на освещённой стороне.
uniform float toon_spec = 0.0;    // сила блика (0 — без блика)
uniform float toon_rim = 0.22;    // сила светлой кромки
// тени облаков плывут по городу (общие для всех материалов; 0 — выключены)
global uniform sampler2D cloud_shadow_tex : filter_linear, repeat_enable;
global uniform float cloud_shadows;
varying float cloud_k;
// мягкие контактные тени у стен домов (tools/city_layout.py -> ground_ao.png): 0.5 м/пиксель, от (-16, -16), 512 м
// слабый телефон (world.gd, _apply_quality): декоративные мелочи шейдеров выключены
global uniform bool gfx_lite;
global uniform sampler2D ground_ao : filter_linear, repeat_disable;
float ground_ao_at(vec2 xz) {
	return texture(ground_ao, (xz - vec2(-300.0, -228.0)) / 768.0).r;
}   // 1 — солнце, меньше — под облаком; пишется в fragment() через cloud_at()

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
	if (LIGHT_IS_DIRECTIONAL) {
		// заполняющий свет в тени: сверху — голубое небо, снизу и сбоку — тёплый отсвет от земли.
		// Теневые стороны получают объём, а не одну плоскую заливку.
		vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		float up = wn.y * 0.5 + 0.5;
		float unlit = 1.0 - l;
		// стена, повёрнутая к стороне солнца, в тени светлее (небо там ярче), отвёрнутая — темнее:
		// две теневые стороны дома различаются, объём читается
		vec3 ws = (INV_VIEW_MATRIX * vec4(LIGHT, 0.0)).xyz;
		float side = 1.0 - abs(wn.y);
		float toward = dot(normalize(wn.xz + vec2(1e-4)), normalize(ws.xz + vec2(1e-4))) * 0.5 + 0.5;
		vec3 fill = vec3(0.5, 0.62, 0.9) * (0.04 * up * up + 0.12 * toward * toward * side)
			+ vec3(1.0, 0.76, 0.55) * 0.06 * (1.0 - up) * (1.0 - up);
		DIFFUSE_LIGHT += LIGHT_COLOR / PI * unlit * fill;
		// на солнечной стороне лёгкий тёплый «перелив» у границы света и тени
		float edge = smoothstep(0.0, 0.08, ndl) * (1.0 - smoothstep(0.08, 0.3, ndl));
		DIFFUSE_LIGHT += LIGHT_COLOR / PI * edge * shadow * vec3(0.10, 0.04, 0.0);
	}
}
