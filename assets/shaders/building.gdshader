// Здания: цвет из атласа + нарисованные мультяшные окна, витражи и двери (единый стиль всего города).
// Роли треугольников размечает tools/bake_city.gd (COLOR.r):
//   > 0.5        — стена с нарисованными окнами: 0.5 + доля высоты окна / 2, COLOR.g = верх стены / 64,
//                  COLOR.b = высота этажа / 4, COLOR.a = (сдвиг этажей + 2) / 4;
//                  UV2.x — расстояние вдоль стены, UV2.y — длина стены (< 0 — дверь посередине внизу).
//   0.45 .. 0.5  — стена без нарисованных окон, но с дверью посередине (UV2 как выше).
//   0.3 .. 0.45  — витраж (большое стекло): поэтажные панели; COLOR.g / COLOR.b = низ / верх / 64,
//                  UV2 = (от левого края, ширина; < 0 — стеклянная дверь посередине).
//   0.15 .. 0.3  — стеклянный фасад небоскрёба (панели 1.6 x 3.2 м).
//   0.05 .. 0.15 — окно модели: стекло с переплётом, шторами и бликом; COLOR.g / COLOR.b = низ / верх / 64,
//                  UV2 = (от левого края, ширина).
//   < 0.05       — обычная стена: мультяшная доработка (cartoon_facade).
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
const float INK_W = 0.045;   // толщина «туши» вокруг окон и дверей
const vec3 INK = vec3(0.15, 0.12, 0.23);
const vec3 FRAME_COL = vec3(0.97, 0.95, 0.90);

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Мультяшное стекло окна: u, v — метры от левого нижнего угла стекла, w, h — размер, id — номер окна.
// Возвращает цвет; glow — свет изнутри (горит не везде).
vec3 window_glass(float u, float v, float w, float h, float id, out float glow) {
	float gy = clamp(v / max(h, 0.01), 0.0, 1.0);
	vec3 sky = mix(vec3(0.20, 0.47, 0.82), vec3(0.50, 0.80, 0.98), gy);      // отражение неба: светлее вверху
	vec3 col = sky;
	glow = 0.0;
	float hu = u / max(w, 0.01);
	if (id > 0.9) {                                                         // тёплый свет в комнате
		col = mix(vec3(1.0, 0.78, 0.40), vec3(1.0, 0.92, 0.62), gy);
		glow = 0.5;
	}
	// шторы по бокам (через одно-два окна), в цвет из небольшой палитры
	if (id > 0.42 && id <= 0.9 && w > 0.7) {
		vec3 cur = id > 0.75 ? vec3(0.95, 0.40, 0.38) : (id > 0.6 ? vec3(0.99, 0.82, 0.40) : vec3(0.98, 0.62, 0.72));
		float side = min(hu, 1.0 - hu);
		float cw = 0.2 + 0.08 * (1.0 - gy);                                 // шторы подхвачены книзу
		if (side < cw) {
			float fold = step(0.5, fract(u * 3.5));
			col = cur * mix(0.88, 1.0, fold);
		}
	}
	// диагональные блики на стекле
	float d = fract((u + v * 0.9) * 0.55 + id * 3.0);
	float band = step(0.10, d) * step(d, 0.22) + 0.6 * step(0.30, d) * step(d, 0.36);
	col = mix(col, min(col + vec3(0.35), vec3(1.0)), band * 0.55 * step(id, 0.9));
	// тень от рамы вверху стекла
	col *= mix(1.0, 0.78, step(h - 0.1, v));
	// переплёт: крест (у узких окон — только перекладина)
	float mx = abs(u - w * 0.5);
	if ((w > 0.85 && mx < 0.035) || abs(v - h * 0.62) < 0.035)
		col = FRAME_COL;
	// тушь по краю стекла
	if (min(min(u, w - u), min(v, h - v)) < INK_W)
		col = INK;
	return col;
}

// Нарисованное окно на стене: lx — от середины окна по горизонтали, ly — высота внутри этажа,
// y0 / y1 — низ и верх стекла в этаже. Возвращает vec4(цвет, маска); glow — свет изнутри.
vec4 wall_window(vec3 base, float lx, float ly, float y0, float y1, float id, out float glow) {
	glow = 0.0;
	float ax = abs(lx);
	float o = WIN_W + FRAME;
	vec4 r = vec4(0.0);
	if (ax < o + 0.1 && ly > y0 - FRAME - 0.14 && ly < y0 - FRAME)
		r = vec4(mix(FRAME_COL, base, 0.15), 1.0);                       // подоконник
	if (ax < o + 0.1 + INK_W && ly > y0 - FRAME - 0.14 - INK_W && ly < y0 - FRAME - 0.14)
		r = vec4(INK, 1.0);
	if (ax < o + INK_W && ly > y0 - FRAME - INK_W && ly < y1 + FRAME + INK_W)
		r = vec4(INK, 1.0);
	if (ax < o && ly > y0 - FRAME && ly < y1 + FRAME)
		r = vec4(mix(FRAME_COL, base * 0.6, 0.25), 1.0);                // рама
	if (ax < WIN_W && ly > y0 && ly < y1)
		r = vec4(window_glass(lx + WIN_W, ly - y0, WIN_W * 2.0, y1 - y0, id, glow), 1.0);
	return r;
}

// Дверь: x — метры от середины двери, y — от низа; возвращает vec4(цвет, маска).
vec4 draw_door(float x, float y, vec3 wall, float id) {
	const float DW = 0.62;      // половина ширины проёма с рамой
	const float DH = 2.35;      // высота с рамой (игрок 1.73 м)
	float ax = abs(x);
	if (ax > DW + INK_W || y > DH + INK_W || y < 0.0)
		return vec4(0.0);
	if (ax > DW || y > DH)
		return vec4(INK, 1.0);
	vec3 wood = mix(vec3(0.62, 0.34, 0.20), vec3(0.20, 0.52, 0.56), step(0.5, id));   // дерево или крашеная
	wood = mix(wood, vec3(0.80, 0.25, 0.22), step(0.8, id));
	vec3 col = FRAME_COL;
	if (ax < DW - 0.1 && y < DH - 0.1) {
		col = wood;
		// филёнки и окошко вверху
		float px = ax - 0.12; float py = y;
		if (ax > 0.1 && ax < DW - 0.18 && py > 0.25 && py < 1.2)
			col = wood * 0.86;
		if (ax < DW - 0.2 && py > 1.45 && py < DH - 0.3) {
			float gl;
			col = window_glass(x + DW - 0.2, py - 1.45, (DW - 0.2) * 2.0, DH - 0.3 - 1.45, 0.3, gl);
		}
		if (abs(ax - (DW - 0.2)) < 0.02 && py > 0.2 && py < DH - 0.25)
			col = INK;
		// ручка
		if (length(vec2(x - (DW - 0.24), y - 1.05)) < 0.05)
			col = vec3(0.98, 0.82, 0.35);
	}
	// козырёк-тень над дверью
	return vec4(col, 1.0);
}

void fragment() {
	cloud_k = cloud_at(VERTEX, INV_VIEW_MATRIX, TIME);
	vec3 base = use_atlas ? texture(city_atlas, UV).rgb : texture(albedo_tex, UV).rgb * albedo_color.rgb;
	vec3 col = base;
	vec3 glow = vec3(0.0);
	vec3 n = normalize(wnorm);
	vec3 tng = normalize(cross(vec3(0.0, 1.0, 0.0), n) + vec3(1e-4, 0.0, 0.0));
	float role = COLOR.r;
	if (role > 0.45) {
		bool door = UV2.y < 0.0;
		float len = abs(UV2.y);
		float x = UV2.x;
		float far = smoothstep(0.06, 0.22, fwidth(UV2.x));
		vec3 near = base;
		if (role > 0.5) {
			float top = COLOR.g * 64.0;
			float nw = floor((len - 0.6) / SPACING);
			float fh = COLOR.b * 4.0;
			float off = COLOR.a * 4.0 - 2.0;
			float ws = (role - 0.5) * 2.0;
			float WIN_Y0 = 0.54 * fh - 0.25 * fh * ws;
			float WIN_Y1 = 0.54 * fh + 0.25 * fh * ws;
			float nf = floor((top - 0.3 - off - WIN_Y1 - FRAME - 0.001) / fh) + 1.0;
			float xw = x - (len - nw * SPACING) * 0.5;
			float y = wpos.y - off;
			float fl = floor(y / fh);
			float ly = y - fl * fh;
			float cx = floor(xw / SPACING);
			float lx = xw - cx * SPACING - SPACING * 0.5;
			bool skip = door && fl < 0.5 && abs(x - len * 0.5) < 1.6;          // у двери окон нет
			if (!skip && nw >= 1.0 && nf >= 1.0 && xw > 0.0 && xw < nw * SPACING && fl >= 0.0 && fl < nf) {
				float id = hash(vec2(cx + len * 3.17, fl + top * 1.31));
				float gl;
				vec4 wc = wall_window(base, lx, ly, WIN_Y0, WIN_Y1, id, gl);
				near = mix(near, wc.rgb, wc.a);
				glow = wc.rgb * gl * wc.a * (1.0 - far);
			}
		}
		if (door) {
			float id = hash(vec2(len * 1.7, COLOR.g * 91.0));
			vec4 d = draw_door(x - len * 0.5, wpos.y - 0.0, base, id);
			// ступенька и козырёк
			if (abs(x - len * 0.5) < 0.95 && wpos.y > 2.42 && wpos.y < 2.62)
				d = vec4(mix(base * 0.55, INK, 0.3), 1.0);
			if (abs(x - len * 0.5) < 0.95 + INK_W && wpos.y > 2.62 && wpos.y < 2.62 + INK_W)
				d = vec4(INK, 1.0);
			near = mix(near, d.rgb, d.a);
		}
		vec3 avg = mix(base, vec3(0.2, 0.5, 0.8), role > 0.5 ? 0.25 : 0.0);
		col = mix(near, avg, far);
		if (role < 0.5) col = cartoon_facade(col, wpos, n);
	} else if (role > 0.3) {
		// витраж: поэтажные панели, светлые импосты, тушь по краям, дверь
		float y0 = COLOR.g * 64.0;
		float y1 = COLOR.b * 64.0;
		float w = abs(UV2.y);
		float u = UV2.x;
		float v = wpos.y - y0;
		float fh = 3.2;
		float cols = max(1.0, floor(w / 1.5 + 0.5));
		float pw = w / cols;
		float cx = floor(u / pw);
		float fl = floor(v / fh);
		float lu = u - cx * pw;
		float lv = v - fl * fh;
		float far = smoothstep(0.05, 0.16, fwidth(u));
		// номер стены — по сетке 6 м (не по плавающей координате: иначе hash менялся от пикселя к пикселю — «рябь» в стекле)
		vec2 wall_id = floor((wpos.xz - tng.xz * u) / 6.0 + 0.5);
		float id = hash(vec2(cx + y0 * 3.1 + w * 1.7 + wall_id.x * 0.37, fl + wall_id.y * 0.53));
		float gl;
		float pid = id > 0.82 ? (id - 0.82) / 0.18 * 0.6 + 0.4 : 0.2;   // в витражах шторы и свет — редко
		if (id > 0.97) pid = 0.95;
		vec3 pane = window_glass(lu - 0.06, lv - 0.3, pw - 0.12, fh - 0.42, pid, gl);
		// межэтажная плита и импосты
		vec3 slab = mix(base, vec3(0.86, 0.90, 0.95), 0.6);
		if (lv < 0.3) pane = slab;
		if (lv < 0.3 + INK_W && lv > 0.3 - INK_W * 0.5) pane = INK;
		if (lu < 0.06 || lu > pw - 0.06) pane = mix(slab, INK, 0.2);
		vec3 near = pane;
		glow = pane * gl * 0.8 * (1.0 - far);
		if (UV2.y < 0.0) {
			// стеклянная дверь
			float dx = u - w * 0.5;
			if (abs(dx) < 0.95 && v < 2.45) {
				near = window_glass(abs(dx) < 0.03 ? 0.0 : abs(dx), v, 0.95, 2.45, 0.2, gl);
				if (abs(dx) < 0.04 || abs(dx) > 0.9 || v > 2.38) near = INK;
				if (abs(abs(dx) - 0.18) < 0.025 && v > 0.8 && v < 1.4) near = vec3(0.85, 0.86, 0.9);
				glow = vec3(0.0);
			}
		}
		if (min(u, w - u) < INK_W || v < INK_W || y1 - wpos.y < INK_W) near = INK;
		col = mix(near, mix(vec3(0.22, 0.48, 0.80), slab, 0.25), far);
	} else if (role > 0.15) {
		// небоскрёб: стеклянные панели 1.6 x 3.2 м
		float a = dot(wpos, tng);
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
	} else if (role > 0.05) {
		// окно модели: стекло с переплётом, шторами и бликом
		float y0 = COLOR.g * 64.0;
		float y1 = COLOR.b * 64.0;
		float w = UV2.y;
		// номер окна — по точке его левого края, округлённой до сетки 1.5 м (раньше hash брал «сырую»
		// координату, и на гнутых стенах номер, а с ним шторы и свет, менялся от пикселя к пикселю)
		vec2 left = floor((wpos.xz - tng.xz * UV2.x) / 1.5 + 0.5);
		float id = hash(vec2(left.x * 1.31 + left.y * 0.71, y0 * 2.17));
		float far = smoothstep(0.05, 0.16, fwidth(UV2.x));
		float gl;
		vec3 near = window_glass(UV2.x, wpos.y - y0, w, y1 - y0, id, gl);
		glow = near * gl * (1.0 - far);
		col = mix(near, vec3(0.30, 0.58, 0.88), far);
	} else if (COLOR.b > 0.05) {
		// кривая стена (круглые башни): окна по мировым координатам, этажи как у здания
		float top = COLOR.g * 64.0;
		float fh = COLOR.b * 4.0;
		float off = COLOR.a * 4.0 - 2.0;
		float a = dot(wpos, tng);
		float cx = floor(a / SPACING);
		float lx = a - cx * SPACING - SPACING * 0.5;
		float y = wpos.y - off;
		float fl = floor(y / fh);
		float ly = y - fl * fh;
		float far = smoothstep(0.06, 0.22, fwidth(a));
		float y0 = 0.36 * fh; float y1 = 0.74 * fh;
		vec3 near = base;
		if (fl >= 0.0 && wpos.y + 0.2 < top - (fh - y1) * 0.5 - FRAME) {
			float gl;
			vec4 wc = wall_window(base, lx, ly, y0, y1, hash(vec2(cx, fl + top)), gl);
			near = mix(base, wc.rgb, wc.a);
			glow = wc.rgb * gl * wc.a * (1.0 - far);
		}
		col = mix(near, mix(base, vec3(0.2, 0.5, 0.8), 0.25), far);
	} else {
		col = cartoon_facade(col, wpos, n);
	}
	// мягкое затемнение у земли — здания «стоят» на тротуаре
	col *= mix(0.82, 1.0, smoothstep(0.0, 1.2, wpos.y));
	col *= 1.0 + 0.06 * smoothstep(4.0, 40.0, wpos.y);              // верх домов чуть светлее (воздух)
	ALBEDO = col;
	EMISSION = glow;
	ROUGHNESS = 1.0;
}
