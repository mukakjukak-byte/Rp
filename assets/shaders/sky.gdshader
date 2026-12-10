shader_type sky;
// Мультяшное небо: сочный градиент, облака в два тона с чёткой границей и тонкой обводкой,
// солнце-диск с ореолом, два слоя гор-силуэтов на горизонте.

uniform vec3 top_color : source_color = vec3(0.12, 0.38, 0.88);
uniform vec3 mid_color : source_color = vec3(0.33, 0.64, 0.98);
uniform vec3 horizon_color : source_color = vec3(0.80, 0.92, 1.0);
uniform vec3 ground_color : source_color = vec3(0.62, 0.74, 0.80);
uniform vec3 sun_color : source_color = vec3(1.0, 0.95, 0.76);
uniform float sun_size = 0.045;
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform float cloud_cover = 0.72;   // редкие мелкие облачка; большие — картинки (sky_clouds.gd)
uniform float cloud_speed = 0.004;
uniform vec3 cloud_light : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 cloud_shade : source_color = vec3(0.76, 0.82, 0.96);
uniform vec3 cloud_edge : source_color = vec3(0.58, 0.66, 0.88);
uniform vec3 mount_far : source_color = vec3(0.66, 0.78, 0.93);
uniform vec3 mount_near : source_color = vec3(0.50, 0.68, 0.84);

float h11(float x) { return fract(sin(x * 127.1) * 43758.5453); }
float n1(float x) {
	float i = floor(x); float f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(h11(i), h11(i + 1.0), f);
}
// линия гор: высота над горизонтом по азимуту
float ridge(float a, float k, float seed, float hmin, float hmax) {
	float r = n1(a * k + seed) * 0.6 + n1(a * k * 2.3 + seed * 1.7) * 0.3 + n1(a * k * 5.1 + seed) * 0.1;
	return mix(hmin, hmax, r);
}

void sky() {
	vec3 dir = EYEDIR;
	float h = dir.y;
	vec3 col;
	if (h >= 0.0) {
		float t = pow(h, 0.5);
		col = mix(horizon_color, mid_color, smoothstep(0.0, 0.38, t));
		col = mix(col, top_color, smoothstep(0.38, 1.0, t));
	} else {
		col = mix(horizon_color, ground_color, smoothstep(0.0, 0.2, -h));
	}
	vec3 sdir = LIGHT0_DIRECTION;
	float sd = dot(dir, sdir);
	// ореол, кольцо и диск солнца
	col += sun_color * pow(max(sd, 0.0), 18.0) * 0.18;
	col = mix(col, mix(col, sun_color, 0.35), smoothstep(cos(sun_size * 2.2), cos(sun_size * 2.0), sd));
	col = mix(col, sun_color * 1.2, smoothstep(cos(sun_size), cos(sun_size * 0.9), sd));
	if (h > 0.0 && !AT_CUBEMAP_PASS) {
		vec2 uv = dir.xz / (h + 0.12) * 0.16;
		vec2 drift = vec2(TIME * cloud_speed, TIME * cloud_speed * 0.4);
		float a = texture(cloud_noise, uv + drift).r;
		float b = texture(cloud_noise, uv * 2.4 + drift * 1.6 + vec2(0.31, 0.77)).r;
		float n = a * 0.75 + b * 0.25;
		// низ облака — смещённая выборка: если «ниже» облако тоньше, это затенённое брюшко
		float nd = texture(cloud_noise, uv + drift + vec2(0.0, 0.018)).r * 0.75 + b * 0.25;
		float body = smoothstep(cloud_cover, cloud_cover + 0.015, n);
		float core = smoothstep(cloud_cover + 0.06, cloud_cover + 0.075, n);
		float lit = smoothstep(-0.01, 0.01, n - nd + 0.02);
		vec3 cc = mix(cloud_shade, cloud_light, lit * core);
		cc = mix(cloud_edge, cc, smoothstep(cloud_cover + 0.005, cloud_cover + 0.02, n));   // тонкая обводка
		cc += sun_color * pow(max(sd, 0.0), 8.0) * 0.12;
		col = mix(col, cc, body * smoothstep(0.02, 0.16, h));
	}
	// горы на горизонте (поверх облаков у самого горизонта)
	float az = atan(dir.z, dir.x);
	float rf = ridge(az, 3.0, 1.3, 0.025, 0.085);
	float rn = ridge(az, 5.0, 7.1, 0.005, 0.05);
	if (h < rf && h > -0.02) {
		col = mix(col, mount_far, 1.0);
		col = mix(col, horizon_color, 0.25 * (1.0 - smoothstep(0.0, rf, h)));
	}
	if (h < rn && h > -0.02) {
		col = mount_near * mix(0.92, 1.05, smoothstep(0.0, rn, h));
	}
	COLOR = col;
}
