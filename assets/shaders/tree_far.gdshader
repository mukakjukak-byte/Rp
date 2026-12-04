shader_type spatial;
render_mode cull_back;
// Деревья окрестностей (Scenery): цвет кроны — из экземпляра MultiMesh, ствол — из вершин.
// Крона чуть качается на ветру и светлее сверху — объём без текстур.
#include "res://assets/shaders/toon_light.gdshaderinc"
varying vec3 col;
varying float hgt;

void vertex() {
	// COLOR = цвет вершины × цвет экземпляра; у ствола альфа вершины 0 — он всегда коричневый
	col = COLOR.a > 0.5 ? COLOR.rgb : vec3(0.45, 0.29, 0.17);
	hgt = VERTEX.y;
	float crown = step(2.6, VERTEX.y);
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float ph = wp.x * 0.05 + wp.z * 0.04;
	VERTEX.x += crown * (VERTEX.y - 2.6) * 0.035 * sin(TIME * 1.1 + ph);
	VERTEX.z += crown * (VERTEX.y - 2.6) * 0.025 * cos(TIME * 0.9 + ph);
}

void fragment() {
	cloud_k = cloud_at(VERTEX, INV_VIEW_MATRIX, TIME);
	ALBEDO = col * mix(0.82, 1.08, smoothstep(2.6, 7.0, hgt));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
