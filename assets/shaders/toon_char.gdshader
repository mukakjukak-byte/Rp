shader_type spatial;
render_mode cull_back;
// Персонаж: все части в одном атласе (tools/char_atlas.py + tools/bake_character.gd).
// Своё освещение — char_light.gdshaderinc.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec4 albedo_color : source_color = vec4(1.0);
#include "res://assets/shaders/char_light.gdshaderinc"

void vertex() {
	body_h = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - NODE_POSITION_WORLD.y;
}

void fragment() {
	cloud_k = cloud_at(VERTEX, INV_VIEW_MATRIX, TIME);
	vec3 col = texture(albedo_tex, UV).rgb * albedo_color.rgb;
	// белая ткань не «выгорает» в сплошной белый: оставляем запас под свет и тень
	float white = smoothstep(0.75, 0.92, min(col.r, min(col.g, col.b)));
	col *= mix(1.0, 0.8, white);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	// окружающий свет слабее книзу (ноги у земли и под рубашкой) — персонаж «стоит», а не висит
	AO = mix(0.5, 0.8, smoothstep(0.05, 0.9, body_h));
	AO_LIGHT_AFFECT = 0.0;
}
