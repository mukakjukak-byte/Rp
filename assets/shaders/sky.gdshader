shader_type sky;
// Мультяшное небо в стиле города: сочный градиент со светлой полосой у горизонта,
// солнце-диск с «тушевой» обводкой и ступенчатыми кольцами ореола, облачка в вышине в три тона
// с контуром, на горизонте — два ряда гор и ряд зелёных холмов, тоже с контуром.
// Неосвещённое небо проходит тонмаппинг: цвета заданы с запасом (boost), чтобы не тускнеть.

uniform vec3 top_color : source_color = vec3(0.09, 0.33, 0.86);
uniform vec3 mid_color : source_color = vec3(0.25, 0.58, 0.98);
uniform vec3 horizon_color : source_color = vec3(0.66, 0.88, 1.0);
uniform vec3 glow_color : source_color = vec3(0.92, 0.97, 1.0);
uniform vec3 ground_color : source_color = vec3(0.56, 0.72, 0.84);
uniform vec3 sun_color : source_color = vec3(1.0, 0.96, 0.72);
uniform vec3 sun_rim : source_color = vec3(1.0, 0.78, 0.32);
uniform float sun_size = 0.05;
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform bool noise_clouds = false;   // облачка из шума: контур рваный, рядом с нарисованными смотрятся грязно
uniform float cloud_cover = 0.70;
uniform float cloud_speed = 0.004;
uniform vec3 cloud_light : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 cloud_mid : source_color = vec3(0.84, 0.90, 1.0);
uniform vec3 cloud_shade : source_color = vec3(0.66, 0.74, 0.96);
uniform vec3 ink : source_color = vec3(0.17, 0.24, 0.49);
uniform vec3 mount_far : source_color = vec3(0.62, 0.74, 0.95);
uniform vec3 mount_mid : source_color = vec3(0.47, 0.63, 0.88);
uniform vec3 hills_near : source_color = vec3(0.42, 0.70, 0.52);
uniform float boost = 1.32;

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
// горы с острыми вершинами: |шум| вместо гладкого
float peaks(float a, float k, float seed, float hmin, float hmax) {
	float r = 1.0 - abs(n1(a * k + seed) * 2.0 - 1.0);
	r = r * 0.7 + n1(a * k * 3.1 + seed * 2.3) * 0.3;
	return mix(hmin, hmax, r);
}

// слой силуэта: цвет, обводка по верху, лёгкая светлая кромка со стороны солнца
vec3 layer(vec3 col, float h, float top, vec3 c, float lw, float lit) {
	if (h < top && h > -0.03) {
		col = c * mix(0.9, 1.06, smoothstep(-0.01, top, h)) * mix(1.0, 1.08, lit);
		if (h > top - lw) col = ink;
	}
	return col;
}

void sky() {
	vec3 dir = EYEDIR;
	float h = dir.y;
	vec3 sdir = LIGHT0_DIRECTION;
	float sd = dot(dir, sdir);
	float toward = clamp(dot(normalize(dir.xz + 1e-4), normalize(sdir.xz + 1e-4)), 0.0, 1.0);
	vec3 col;
	if (h >= 0.0) {
		float t = pow(h, 0.55);
		col = mix(horizon_color, mid_color, smoothstep(0.02, 0.4, t));
		col = mix(col, top_color, smoothstep(0.4, 1.0, t));
		// светлая полоса у самого горизонта, со стороны солнца — тёплее
		col = mix(col, mix(glow_color, vec3(1.0, 0.95, 0.84), toward * 0.6), (1.0 - smoothstep(0.0, 0.09, h)) * 0.75);
	} else {
		col = mix(horizon_color, ground_color, smoothstep(0.0, 0.2, -h));
	}
	// ореол: мягкое свечение + два ступенчатых кольца (мультяшно)
	float glow = pow(max(sd, 0.0), 14.0);
	col += sun_color * glow * 0.16;
	col = mix(col, mix(col, sun_color, 0.22), smoothstep(cos(sun_size * 3.3), cos(sun_size * 3.2), sd));
	col = mix(col, mix(col, sun_color, 0.42), smoothstep(cos(sun_size * 2.1), cos(sun_size * 2.0), sd));
	// диск: обводка, тёплый край и светлый центр
	col = mix(col, sun_rim, smoothstep(cos(sun_size * 1.16), cos(sun_size * 1.12), sd));
	col = mix(col, sun_color * 1.25, smoothstep(cos(sun_size * 0.98), cos(sun_size * 0.94), sd));
	col = mix(col, vec3(1.0, 1.0, 0.94) * 1.3, smoothstep(cos(sun_size * 0.55), cos(sun_size * 0.5), sd));
	if (noise_clouds && h > 0.0 && !AT_CUBEMAP_PASS) {
		vec2 uv = dir.xz / (h + 0.12) * 0.15;
		vec2 drift = vec2(TIME * cloud_speed, TIME * cloud_speed * 0.4);
		float a = texture(cloud_noise, uv + drift).r;
		float b = texture(cloud_noise, uv * 2.4 + drift * 1.6 + vec2(0.31, 0.77)).r;
		float n = a * 0.75 + b * 0.25;
		// «низ» облака: смещённая выборка — где облако ниже тоньше, там затенённое брюшко
		float nd = texture(cloud_noise, uv + drift + vec2(0.0, 0.02)).r * 0.75 + b * 0.25;
		float edge_w = 0.012;
		float body = smoothstep(cloud_cover, cloud_cover + 0.006, n);
		float inside = smoothstep(cloud_cover + edge_w, cloud_cover + edge_w + 0.006, n);
		float lit = smoothstep(-0.006, 0.006, n - nd + 0.015);
		float hi = smoothstep(cloud_cover + 0.07, cloud_cover + 0.076, n);
		vec3 cc = mix(cloud_shade, cloud_mid, lit);
		cc = mix(cc, cloud_light, lit * hi);
		cc = mix(ink, cc, inside);                                   // тушевой контур
		cc = mix(cc, cc * vec3(1.0, 0.96, 0.86), toward * toward * 0.5 * lit);
		col = mix(col, cc, body * smoothstep(0.03, 0.15, h));
	}
	// горизонт: дальние острые горы, средний хребет, ближние зелёные холмы
	float az = atan(dir.z, dir.x);
	col = layer(col, h, peaks(az, 4.0, 1.3, 0.03, 0.095), mount_far, 0.0016, toward);
	col = layer(col, h, ridge(az, 6.0, 4.4, 0.015, 0.055), mount_mid, 0.0016, toward);
	col = layer(col, h, ridge(az, 11.0, 7.1, 0.004, 0.026), hills_near, 0.0016, toward);
	// у горизонта без подъёма: там небо встречается с туманом (fog_light_color в world.gd)
	COLOR = col * mix(1.0, boost, smoothstep(0.02, 0.3, h));
}
