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
	// (пятна кирпичной кладки убраны: издалека выглядели как грязь — стены чистые, мультяшные)
	return col;
}
