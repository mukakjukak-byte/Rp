shader_type spatial;
render_mode cull_disabled;
// Волосы и ресницы персонажа: вырез по альфе атласа (без сортировки прозрачности — дёшево на телефоне).
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform float cut = 0.45;
#include "res://assets/shaders/toon_light.gdshaderinc"
void fragment() {
	cloud_k = cloud_at(VERTEX, INV_VIEW_MATRIX, TIME);
	vec4 c = texture(albedo_tex, UV);
	ALBEDO = c.rgb;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = cut;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
