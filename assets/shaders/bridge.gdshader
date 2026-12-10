// Мост и остров (scripts/world/bridge.gd): цвет в вершинах, мультяшный свет.
// Альфа вершины 0 — светится (фонари, лампа маяка). Двусторонний: сетка строится кодом.
shader_type spatial;
render_mode cull_disabled;
#include "res://assets/shaders/toon_light.gdshaderinc"
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	cloud_k = cloud_at(VERTEX, INV_VIEW_MATRIX, TIME);
	vec3 col = COLOR.rgb;
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// лёгкое зерно на асфальте и бетоне
	float g = hash(floor(wp.xz * 6.0)) * 0.06 - 0.03;
	col *= 1.0 + g * step(0.5, COLOR.a);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (COLOR.a < 0.5) {
		EMISSION = col * 0.9;
	}
}
