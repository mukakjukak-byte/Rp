// Здания: текстура фасада из модели + нарисованные окна на глухих боковых/задних стенах.
// Какие треугольники — глухие стены, отмечает tools/bake_city.gd:
//   COLOR.r > 0.5 — стена с окнами (0.5 + доля высоты окна / 2), COLOR.g = высота верха стены / 64,
//   COLOR.b = высота этажа / 4, COLOR.a = (сдвиг этажей + 2) / 4 — подобраны так, чтобы окна
//   не пересекались с карнизами модели,
//   UV2.x — расстояние вдоль стены от её начала, UV2.y — длина стены (м).
//   COLOR.r ~ 0.25 — стеклянный фасад небоскрёба: сетка импостов поверх цвета модели.
shader_type spatial;
render_mode cull_disabled;
#include "res://assets/shaders/toon_light.gdshaderinc"
#include "res://assets/shaders/cartoon_facade.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform float roughness = 0.9;
uniform bool use_atlas = false;
global uniform sampler2D city_atlas : filter_linear_mipmap_anisotropic;

const float SPACING = 2.6;   // шаг окон по горизонтали
const float WIN_W = 0.55;    // половина ширины окна
const float FRAME = 0.11;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	cloud_k = cloud_at(VERTEX, INV_VIEW_MATRIX, TIME);
	vec3 base = use_atlas ? texture(city_atlas, UV).rgb : texture(albedo_tex, UV).rgb * albedo_color.rgb;
	vec3 col = base;
	vec3 glow = vec3(0.0);
	if (COLOR.r > 0.5) {
		float len = UV2.y;
		float top = COLOR.g * 64.0;
		float n = floor((len - 0.6) / SPACING);
		float fh = COLOR.b * 4.0;
		float off = COLOR.a * 4.0 - 2.0;
		float ws = (COLOR.r - 0.5) * 2.0;
		float WIN_Y0 = 0.54 * fh - 0.25 * fh * ws;
		float WIN_Y1 = 0.54 * fh + 0.25 * fh * ws;
		float nf = floor((top - 0.3 - off - WIN_Y1 - FRAME - 0.001) / fh) + 1.0;
		float x = UV2.x - (len - n * SPACING) * 0.5;
		float y = wpos.y - off;
		// вдали окна сливаются в средний цвет — без мерцания
		float far = smoothstep(0.06, 0.22, fwidth(UV2.x));
		vec3 avg = mix(base, vec3(0.2, 0.5, 0.8), 0.25);
		vec3 near = base;
		float fl = floor(y / fh);
		float ly = y - fl * fh;
		vec3 trim = mix(base * 0.55, vec3(0.12, 0.2, 0.35), 0.35);
		if (n >= 1.0 && nf >= 1.0 && x > 0.0 && x < n * SPACING && fl >= 0.0 && fl < nf) {
			float cx = floor(x / SPACING);
			float lx = x - cx * SPACING - SPACING * 0.5;
			float ax = abs(lx);
			if (ax < WIN_W + FRAME + 0.08 && ly > WIN_Y0 - FRAME - 0.12 && ly < WIN_Y0 - FRAME)
				near = mix(base, vec3(1.0, 0.97, 0.92), 0.6);           // подоконник
			if (ax < WIN_W + FRAME && ly > WIN_Y0 - FRAME && ly < WIN_Y1 + FRAME)
				near = trim;                                            // рама
			if (ax < WIN_W && ly > WIN_Y0 && ly < WIN_Y1) {
				float h = hash(vec2(cx + len * 3.17, fl + top * 1.31));
				vec3 glass = vec3(0.16, 0.55, 0.86);
				if (h > 0.86) glass = vec3(1.0, 0.85, 0.5);             // свет в окне
				else if (h > 0.7) glass = vec3(0.32, 0.68, 0.92);
				float gy = (ly - WIN_Y0) / (WIN_Y1 - WIN_Y0);
				if (h > 0.45 && h <= 0.7 && ax > WIN_W * 0.5)               // шторы по бокам
					glass = mix(vec3(0.95, 0.45, 0.4), vec3(0.98, 0.85, 0.55), step(0.58, h));
				glass = mix(glass * 1.12, glass * 0.85, gy);            // градиент стекла
				float d = (lx + (ly - WIN_Y0)) * 1.3;
				glass += 0.18 * (step(0.55, fract(d)) - step(0.72, fract(d))) * step(h, 0.86) * step(ax, WIN_W * 0.5 + step(h, 0.45));
				if (abs(lx) < 0.035 || abs(gy - 0.62) < 0.03)
					glass = trim;                                       // переплёт
				near = glass;
				if (h > 0.86) glow = glass * 0.55 * (1.0 - far);       // свет изнутри не гаснет в тени
			}
		}
		col = mix(near, avg, far);
	} else if (COLOR.r > 0.15) {
		// небоскрёб: стеклянные панели 1.6 x 3.2 м
		vec3 n = normalize(wnorm);
		vec3 t = normalize(cross(vec3(0.0, 1.0, 0.0), n) + vec3(1e-4, 0.0, 0.0));
		float a = dot(wpos, t);
		vec2 g = vec2(a / 1.6, wpos.y / 3.2);
		vec2 f = fract(g);
		float far = smoothstep(0.03, 0.12, fwidth(a));
		float h = hash(floor(g) + floor(wpos.xz * 0.02) * 7.0);
		vec3 pane = base * (0.9 + 0.25 * h);
		float d = fract((f.x * 1.6 + f.y * 3.2) * 0.35 + h);
		pane += vec3(0.12) * (step(0.62, d) - step(0.7, d));          // отблеск на стекле
		float mull = max(step(f.x, 0.05), step(f.y, 0.07));
		vec3 near = mix(pane, base * 0.45 + vec3(0.03), mull);
		if (h > 0.94 && mull < 0.5) glow = vec3(1.0, 0.85, 0.55) * 0.35 * (1.0 - far);
		col = mix(near, base * 0.95, far);
	}
	if (COLOR.r < 0.15) col = cartoon_facade(col, wpos, normalize(wnorm));   // небоскрёбам — свои панели
	// мягкое затемнение у земли — здания «стоят» на тротуаре
	col *= mix(0.8, 1.0, smoothstep(0.0, 1.4, wpos.y));
	ALBEDO = col;
	EMISSION = glow;
	ROUGHNESS = 1.0;
}
