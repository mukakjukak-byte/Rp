// Здания нового города (tools/city2): один материал, атлас фасадов 8x8 ячеек по 512 px (tools/city2/paint.py).
// UV — координаты в модулях 3x3 м (внутри ячейки тайлится), UV2 — номер ячейки (столбец, строка).
// COLOR.rgb — цвет дома: умножается там, где альфа атласа = 1 (стены), окна и двери не красятся.
// COLOR.a < 0.5 — светится (вывески).
shader_type spatial;
render_mode cull_back;
#include "res://assets/shaders/toon_light.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
const float N = 8.0;
const float PADF = 16.0 / 512.0;
varying vec3 wpos;
varying vec3 wnrm;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	cloud_k = cloud_at(VERTEX, INV_VIEW_MATRIX, TIME);
	vec2 t = fract(UV);
	vec2 cell = floor(UV2 + 0.5);
	float k = (1.0 - 2.0 * PADF) / N;
	vec2 auv = (cell + PADF) / N + t * k;
	vec4 tex = textureGrad(atlas, auv, dFdx(UV) * k, dFdy(UV) * k);
	vec3 col = mix(tex.rgb, tex.rgb * COLOR.rgb, tex.a);
	if (abs(wnrm.y) < 0.5) {
		col *= mix(0.84, 1.0, smoothstep(0.0, 1.4, wpos.y));        // у земли темнее
		col *= mix(1.0, ground_ao_at(wpos.xz), 0.0);
	} else if (wnrm.y > 0.5 && wpos.y < 0.8) {
		col *= mix(1.0, ground_ao_at(wpos.xz), 0.5);
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (COLOR.a < 0.5) {
		EMISSION = col * 0.35;
	}
}
