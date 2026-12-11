// Мультяшная доработка фасадов (общая для всех зданий города, один стиль):
//  * стёкла (голубые пиксели атласа) — диагональные блики, как в мультфильмах;
//  * на гладкой штукатурке местами проступает нарисованная кирпичная кладка
//    (только на ровных участках, не поверх окон и вывесок).
// col — цвет из атласа, wp/wn — мировые позиция и нормаль.
float cf_hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float cf_noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(cf_hash(i), cf_hash(i + vec2(1, 0)), f.x), mix(cf_hash(i + vec2(0, 1)), cf_hash(i + vec2(1, 1)), f.x), f.y);
}

vec3 cartoon_facade(vec3 col, vec3 wp, vec3 wn) {
	float wall_side = 1.0 - smoothstep(0.35, 0.6, abs(wn.y));        // вертикальные стены
	if (wall_side < 0.01 || gfx_lite) return col;
	vec2 pl = vec2(abs(wn.x) > abs(wn.z) ? wp.z : wp.x, wp.y);       // координаты на плоскости стены
	float far = smoothstep(0.05, 0.16, length(fwidth(pl)));         // вдали детали гаснут (без ряби)
	float mx = max(col.r, max(col.g, col.b));
	float mn = min(col.r, min(col.g, col.b));
	// --- стекло
	float glass = smoothstep(0.06, 0.16, col.b - max(col.r, col.g * 0.92)) * smoothstep(0.42, 0.55, mx);
	float d = fract((pl.x + pl.y * 0.9) * 0.42);
	float band = smoothstep(0.0, 0.02, d) * (1.0 - smoothstep(0.09, 0.11, d))
		+ 0.55 * smoothstep(0.16, 0.175, d) * (1.0 - smoothstep(0.205, 0.22, d));
	col = mix(col, min(col + vec3(0.32, 0.34, 0.3), vec3(1.0)), glass * band * 0.75 * wall_side * (1.0 - far * 0.6));
	// --- кирпичная кладка пятнами на ровной штукатурке
	float flat_area = 1.0 - smoothstep(0.015, 0.05, length(fwidth(col)));
	float not_blue = 1.0 - smoothstep(-0.02, 0.06, col.b - max(col.r, col.g));   // стекло/витрины без кирпича
	float plaster = (1.0 - glass) * not_blue * flat_area * smoothstep(0.3, 0.45, mx) * wall_side * (1.0 - far);
	if (plaster > 0.01) {
		vec2 b = vec2(pl.x / 0.62, pl.y / 0.26);
		float row = floor(b.y);
		b.x += mod(row, 2.0) * 0.5;
		vec2 cell = floor(b);
		vec2 f = fract(b);
		float patch = cf_noise(pl * 0.55 + vec2(wp.x * 0.013, 0.0)) + cf_hash(cell) * 0.12;
		float show = smoothstep(0.90, 0.93, patch) * step(0.45, wp.y);   // редкие аккуратные пятна кладки — стены чистые   // не у самой земли
		float mortar = 1.0 - smoothstep(0.035, 0.07, min(min(f.x, 1.0 - f.x) * 0.62, min(f.y, 1.0 - f.y) * 0.26) / 0.26 * 3.0);
		vec3 brick = col * mix(0.86, 0.94, cf_hash(cell + 7.0)) * vec3(1.03, 0.97, 0.94);
		vec3 bc = mix(brick, col * 0.7, mortar);
		col = mix(col, bc, show * plaster);
	}
	return col;
}
