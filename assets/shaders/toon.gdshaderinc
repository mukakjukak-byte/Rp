// Общий мультяшный материал для всех моделей (заменяет StandardMaterial3D).
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform vec3 emission_color : source_color = vec3(0.0);
uniform sampler2D emission_tex : source_color, hint_default_white;
uniform bool use_emission_tex = false;
// перекраска домов мегапака: белые стены -> wall_tint, красная отделка -> trim_tint
uniform vec3 wall_tint : source_color = vec3(1.0);
uniform vec3 trim_tint : source_color = vec3(1.0);
uniform bool recolor = false;

#include "res://assets/shaders/toon_light.gdshaderinc"

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 col = texture(albedo_tex, uv).rgb * albedo_color.rgb;
	if (recolor) {
		float mx = max(col.r, max(col.g, col.b));
		float mn = min(col.r, min(col.g, col.b));
		float white = smoothstep(0.62, 0.8, mn) * (1.0 - smoothstep(0.08, 0.2, mx - mn));
		float red = smoothstep(0.25, 0.45, col.r - max(col.g, col.b));
		col = mix(col, wall_tint * mx, white);
		col = mix(col, trim_tint * (0.55 + 0.6 * col.r), red);
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	vec3 em = emission_color;
	if (use_emission_tex) em *= texture(emission_tex, uv).rgb;
	EMISSION = em;
}
