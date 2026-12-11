// Роза-медальон на площади у спавна: картинка с прозрачным краем, мультяшный свет, тени солнца и облаков.
shader_type spatial;
render_mode cull_back;
#include "res://assets/shaders/toon_light.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
void fragment() {
	cloud_k = cloud_at(VERTEX, INV_VIEW_MATRIX, TIME);
	vec4 c = texture(albedo_tex, UV);
	if (c.a < 0.5) discard;
	ALBEDO = c.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
