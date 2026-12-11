// Освещение персонажа (тело и волосы). Мультяшное, но с объёмом:
//  - граница света и тени чёткая, а внутри светлой стороны — мягкий спад (рубашка не «плоский белый»);
//  - кожа у границы тени теплеет (подповерхностный отсвет);
//  - теневая сторона: голубое небо сверху, тёплый отсвет земли снизу;
//  - кромка по силуэту: на солнце — тёплая, в тени — голубая (персонаж отделяется от фона);
//  - тени облаков — как у города.
uniform float toon_rim = 0.3;
global uniform sampler2D cloud_shadow_tex : filter_linear, repeat_enable;
global uniform float cloud_shadows;
varying float cloud_k;
varying float body_h;   // высота над стопами, м (для затенения книзу)

float cloud_at(vec3 view_pos, mat4 inv_view, float time) {
	if (cloud_shadows <= 0.0) return 1.0;
	vec2 wxz = (inv_view * vec4(view_pos, 1.0)).xz;
	float cl = texture(cloud_shadow_tex, (wxz + time * vec2(2.6, 1.1)) / 300.0).r;
	return 1.0 - cloud_shadows * smoothstep(0.52, 0.66, cl);
}

float skin_of(vec3 a) {
	return smoothstep(0.12, 0.22, a.r - a.b) * smoothstep(0.35, 0.5, a.r) * (1.0 - smoothstep(0.55, 0.7, a.g - a.b + 0.3));
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(-0.02, 0.07, ndl);
	float form = mix(0.66, 1.0, smoothstep(0.08, 0.8, ndl));          // спад внутри светлой стороны
	float shadow = smoothstep(0.35, 0.65, ATTENUATION) * cloud_k;
	float l = lit * shadow;
	DIFFUSE_LIGHT += LIGHT_COLOR * l * form / PI;
	float skin = skin_of(ALBEDO);
	float term = smoothstep(-0.2, 0.0, ndl) * (1.0 - smoothstep(0.02, 0.25, ndl));
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * term * shadow * skin * vec3(0.32, 0.07, 0.02);
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		float up = wn.y * 0.5 + 0.5;
		float unlit = 1.0 - l;
		vec3 fill = vec3(0.52, 0.66, 1.0) * (0.10 * up * up + 0.05)
			+ vec3(1.0, 0.74, 0.52) * 0.10 * (1.0 - up) * (1.0 - up);
		DIFFUSE_LIGHT += LIGHT_COLOR / PI * unlit * fill;
		float fres = 1.0 - max(dot(NORMAL, VIEW), 0.0);
		float rim = smoothstep(0.5, 0.66, fres) * smoothstep(-0.2, 0.4, wn.y + 0.3);
		vec3 rim_col = mix(vec3(0.50, 0.68, 1.0) * 0.85, vec3(1.0, 0.92, 0.78), l);
		DIFFUSE_LIGHT += LIGHT_COLOR / PI * rim * toon_rim * 2.2 * rim_col;
	}
}
