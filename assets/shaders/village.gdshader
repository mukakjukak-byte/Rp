// Деревня на острове (scripts/world/village.gd): один материал на всё — атлас 8x8 (tools/make_village_atlas.py).
// UV — координаты в «плитках» (тайлится внутри ячейки), UV2 — номер ячейки (столбец, строка).
// COLOR — покраска (умножается на ячейку), альфа < 0.5 — светится (фонари, окна вечером).
shader_type spatial;
render_mode cull_disabled;
#include "res://assets/shaders/toon_light.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
const float N = 8.0;
const float PADF = 8.0 / 256.0;
void fragment() {
	cloud_k = cloud_at(VERTEX, INV_VIEW_MATRIX, TIME);
	vec2 t = fract(UV);
	vec2 cell = floor(UV2 + 0.5);
	float k = (1.0 - 2.0 * PADF) / N;
	vec2 auv = (cell + PADF) / N + t * k;
	vec4 tex = textureGrad(atlas, auv, dFdx(UV) * k, dFdy(UV) * k);
	vec3 col = tex.rgb * COLOR.rgb;
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (COLOR.a < 0.5) {
		EMISSION = col * 0.8;
	}
}
