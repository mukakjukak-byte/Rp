shader_type sky;
// Мультяшное небо: мягкий градиент, солнце с ореолом, плывущие облака.

uniform vec3 top_color : source_color = vec3(0.24, 0.47, 0.86);
uniform vec3 mid_color : source_color = vec3(0.47, 0.70, 0.96);
uniform vec3 horizon_color : source_color = vec3(0.80, 0.89, 0.98);
uniform vec3 ground_color : source_color = vec3(0.55, 0.66, 0.74);
uniform vec3 sun_color : source_color = vec3(1.0, 0.93, 0.78);
uniform float sun_size = 0.035;
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform float cloud_cover = 0.52;
uniform float cloud_speed = 0.004;
uniform vec3 cloud_light : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 cloud_shade : source_color = vec3(0.74, 0.80, 0.92);

void sky() {
	vec3 dir = EYEDIR;
	float h = dir.y;
	vec3 col;
	if (h >= 0.0) {
		float t = pow(h, 0.45);
		col = mix(horizon_color, mid_color, smoothstep(0.0, 0.45, t));
		col = mix(col, top_color, smoothstep(0.45, 1.0, t));
	} else {
		col = mix(horizon_color, ground_color, smoothstep(0.0, 0.25, -h));
	}
	vec3 sdir = LIGHT0_DIRECTION;
	float sd = dot(dir, sdir);
	// ореол и диск солнца (мягкий, не слепящий)
	col += sun_color * pow(max(sd, 0.0), 24.0) * 0.22;
	col += sun_color * pow(max(sd, 0.0), 300.0) * 0.35;
	float disk = smoothstep(cos(sun_size), cos(sun_size * 0.8), sd);
	col = mix(col, sun_color * 1.25, disk);
	if (h > 0.0 && !AT_CUBEMAP_PASS) {
		vec2 uv = dir.xz / (h + 0.12) * 0.18;
		vec2 drift = vec2(TIME * cloud_speed, TIME * cloud_speed * 0.4);
		float n1 = texture(cloud_noise, uv + drift).r;
		float n2 = texture(cloud_noise, uv * 2.7 + drift * 1.7 + vec2(0.31, 0.77)).r;
		float n = n1 * 0.72 + n2 * 0.28;
		float c = smoothstep(cloud_cover, cloud_cover + 0.1, n);
		c *= smoothstep(0.0, 0.2, h);
		// подсветка облаков со стороны солнца + затенённое основание
		float shade = smoothstep(cloud_cover, cloud_cover + 0.35, n1);
		vec3 cc = mix(cloud_shade, cloud_light, shade);
		cc += sun_color * pow(max(sd, 0.0), 6.0) * 0.18;
		col = mix(col, cc, c * 0.96);
	}
	COLOR = col;
}
