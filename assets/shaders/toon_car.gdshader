// Машины: цвет из вершин (у пака однотонные детали), мультяшный свет и блик лака.
// Стёкла пака — тёмно-синий материал: рисуем мультяшное стекло (belt_y/roof_y — пояс и крыша
// кузова из car.gd, для перелива к крыше). Чёрная отделка и шины — угольные.
shader_type spatial;
render_mode cull_back;
#include "res://assets/shaders/toon_light.gdshaderinc"
instance uniform float belt_y = 99.0;
instance uniform float roof_y = 100.0;
// стоп-сигналы и задний ход (car.gd): задние красные фонари горят при торможении, белые — назад
instance uniform float rear_z = -99.0;
instance uniform float brake_on = 0.0;
instance uniform float reverse_on = 0.0;
varying vec3 wnrm;
varying vec3 lpos;
void vertex() {
	lpos = VERTEX;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	cloud_k = cloud_at(VERTEX, INV_VIEW_MATRIX, TIME);
	vec3 col = COLOR.rgb;
	float mx = max(col.r, max(col.g, col.b));
	float sat = mx - min(col.r, min(col.g, col.b));
	// лак: светлая полоса сверху, как в мультфильмах (только на ярких крашеных деталях)
	float paint = smoothstep(0.08, 0.25, sat);
	col *= 1.0 + paint * 0.22 * smoothstep(0.55, 0.95, wnrm.y);
	float rough = mix(1.0, 0.4, paint);
	if (mx < 0.06) {
		// стёкла пака — тёмно-синий материал (0.107, 0.126, 0.17 в sRGB), отделка — чистый чёрный
		bool glass = mx > 0.006 && col.b > col.r * 1.3;
		if (glass) {
			// стекло: тёмно-синее, сверху отражает небо, косые блики, светлее к крыше
			vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
			float h = clamp((lpos.y - belt_y) / max(roof_y - belt_y, 0.1), 0.0, 1.0);
			col = mix(vec3(0.13, 0.24, 0.42), vec3(0.30, 0.50, 0.74), h);
			col = mix(col, vec3(0.42, 0.62, 0.86), smoothstep(0.35, 0.95, wnrm.y) * 0.55);
			float s = fract(dot(wp, vec3(0.55, 0.35, 0.40)) * 0.9);
			float streak = smoothstep(0.02, 0.05, s) * (1.0 - smoothstep(0.13, 0.16, s))
				+ (smoothstep(0.22, 0.24, s) * (1.0 - smoothstep(0.27, 0.29, s))) * 0.6;
			col = mix(col, vec3(0.85, 0.93, 1.0), streak * 0.7);
			rough = 0.25;
		} else {
			col = vec3(0.035, 0.037, 0.045);   // шины, решётки, пороги: угольный, а не дыра
		}
	} else if (mx > 0.97 && sat < 0.05) {
		EMISSION = vec3(0.35, 0.33, 0.28);   // фары чуть светятся
		if (lpos.z < rear_z + 0.45) EMISSION += vec3(1.6, 1.55, 1.45) * reverse_on;
	}
	// задний красный фонарь: яркий красный у самой кормы
	if (lpos.z < rear_z + 0.45 && col.r > 0.45 && col.g < col.r * 0.45 && col.b < col.r * 0.45 && lpos.y > 0.35) {
		EMISSION += vec3(2.4, 0.18, 0.12) * brake_on + vec3(0.35, 0.02, 0.02);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.0;
}
