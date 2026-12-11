shader_type spatial;
render_mode cull_disabled;
// Волосы и ресницы персонажа: вырез по альфе атласа (без сортировки прозрачности — дёшево на телефоне).
// Свет — как у тела (char_light.gdshaderinc) + мультяшный блик-полоса на волосах.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform float cut = 0.45;
#include "res://assets/shaders/char_light.gdshaderinc"
varying vec3 hn;
void vertex() {
	body_h = 1.6;
	hn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	cloud_k = cloud_at(VERTEX, INV_VIEW_MATRIX, TIME);
	vec4 c = texture(albedo_tex, UV);
	vec3 col = c.rgb;
	// блик-полоса на макушке: светлее там, где волосы смотрят вверх и к камере
	float band = smoothstep(0.55, 0.75, hn.y) * (1.0 - smoothstep(0.8, 0.95, hn.y));
	col = mix(col, col * 1.45 + vec3(0.04), band * 0.6);
	ALBEDO = col;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = cut;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
