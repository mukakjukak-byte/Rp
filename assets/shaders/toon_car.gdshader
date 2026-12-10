// Машины: цвет из вершин (у пака однотонные детали), мультяшный свет и блик лака.
shader_type spatial;
render_mode cull_back;
#include "res://assets/shaders/toon_light.gdshaderinc"
varying vec3 wnrm;
void vertex() {
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	cloud_k = cloud_at(VERTEX, INV_VIEW_MATRIX, TIME);
	vec3 col = COLOR.rgb;
	// лак: светлая полоса сверху, как в мультфильмах (только на ярких крашеных деталях)
	float paint = smoothstep(0.08, 0.25, max(col.r, max(col.g, col.b)) - min(col.r, min(col.g, col.b)));
	col *= 1.0 + paint * 0.18 * smoothstep(0.55, 0.95, wnrm.y);
	ALBEDO = col;
	ROUGHNESS = mix(1.0, 0.45, paint);
	SPECULAR = 0.0;
}
