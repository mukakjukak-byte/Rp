shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// Мультяшная вода: мягкие волны, бирюзовый цвет у берега, блики.

uniform vec3 shallow_color : source_color = vec3(0.30, 0.78, 0.86);
uniform vec3 deep_color : source_color = vec3(0.10, 0.42, 0.68);
uniform vec3 foam_color : source_color = vec3(0.95, 0.98, 1.0);
uniform sampler2D wave_noise : repeat_enable, filter_linear_mipmap;
uniform float shore_x = 336.0;
uniform float shallow_width = 60.0;
uniform float wave_height = 0.12;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = sin(world_pos.x * 0.15 + TIME * 1.2) * 0.5 + sin(world_pos.z * 0.21 + TIME * 0.9) * 0.5;
	VERTEX.y += w * wave_height;
}

void fragment() {
	vec2 uv = world_pos.xz * 0.02;
	float n1 = texture(wave_noise, uv + vec2(TIME * 0.012, TIME * 0.007)).r;
	float n2 = texture(wave_noise, uv * 1.9 - vec2(TIME * 0.009, -TIME * 0.011)).r;
	float n = (n1 + n2) * 0.5;
	float dist = clamp((world_pos.x - shore_x) / shallow_width, 0.0, 1.0);
	vec3 col = mix(shallow_color, deep_color, smoothstep(0.0, 1.0, dist));
	// светлые «барашки» узором
	float crest = smoothstep(0.64, 0.70, n);
	col = mix(col, foam_color, crest * 0.18);
	// пена у самого берега
	float shore_foam = (1.0 - smoothstep(0.0, 0.06, dist)) * (0.6 + 0.4 * sin(TIME * 1.5 + world_pos.z * 0.3));
	col = mix(col, foam_color, clamp(shore_foam, 0.0, 1.0) * 0.6);
	ALBEDO = col;
	ROUGHNESS = 0.18;
	METALLIC = 0.0;
	SPECULAR = 0.45;
	vec3 nrm = normalize(vec3((n1 - 0.5) * 0.6, 1.0, (n2 - 0.5) * 0.6));
	NORMAL = normalize((VIEW_MATRIX * vec4(nrm, 0.0)).xyz);
}
