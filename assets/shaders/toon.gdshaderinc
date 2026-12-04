// Общий мультяшный материал для всех моделей (заменяет StandardMaterial3D).
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform vec3 emission_color : source_color = vec3(0.0);
uniform sampler2D emission_tex : source_color, hint_default_white;
uniform bool use_emission_tex = false;

#include "res://assets/shaders/toon_light.gdshaderinc"

void fragment() {
	vec2 uv = UV * uv_scale;
	ALBEDO = texture(albedo_tex, uv).rgb * albedo_color.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	vec3 em = emission_color;
	if (use_emission_tex) em *= texture(emission_tex, uv).rgb;
	EMISSION = em;
}
