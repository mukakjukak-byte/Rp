// Флаг: волна бежит от древка к свободному краю, мультяшный свет, видно с обеих сторон.
shader_type spatial;
render_mode cull_disabled;
#include "res://assets/shaders/toon_light.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform float phase = 0.0;
void vertex() {
	float u = UV.x;                       // 0 у древка, 1 на краю
	float t = TIME * 3.2 + phase;
	float w = sin(u * 7.0 - t) * 0.16 + sin(u * 13.0 - t * 1.7 + UV.y * 2.0) * 0.05;
	VERTEX.z += w * u;
	VERTEX.y -= u * u * 0.12;             // свободный край чуть провисает
	NORMAL = normalize(vec3(-cos(u * 7.0 - t) * 0.16 * 7.0 * u / 3.0, 0.0, 1.0));
}
void fragment() {
	cloud_k = cloud_at(VERTEX, INV_VIEW_MATRIX, TIME);
	ALBEDO = texture(albedo_tex, UV).rgb;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
