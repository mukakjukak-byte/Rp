// Мультяшные контуры: один полноэкранный проход по буферу глубины.
// Линия там, где обратная глубина 1/z «ломается» (на ровной плоскости она меняется линейно,
// поэтому на земле и стенах линий нет, а на силуэтах и углах — есть).
shader_type spatial;
render_mode unshaded, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 line_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float thickness = 3.3;
uniform float sensitivity = 0.018;
uniform float fade_start = 130.0;
uniform float fade_end = 320.0;
// лёгкая виньетка в том же проходе (бесплатно): края кадра чуть темнее — взгляд к центру
uniform float vignette = 0.22;
// слабый телефон: только крест из 4 соседей (5 чтений глубины вместо 13)
uniform bool cheap = false;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

float inv_depth(float d, vec2 uv, mat4 inv_proj) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv, d) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, d);
#endif
	vec4 v = inv_proj * vec4(ndc, 1.0);
	return max(-v.w / v.z, 0.0);   // 1 / расстояние; небо -> 0
}

// макрос, а не функция: в Compatibility буфер глубины читается только прямо в fragment()
#define DEP(uv) inv_depth(texture(depth_tex, uv).r, uv, INV_PROJECTION_MATRIX)

void fragment() {
	// Сначала глубина в центре: вблизи линия толще, вдали тоньше (дальние дома не «рябят» обводкой).
	float c = DEP(SCREEN_UV);
	float dist_c = 1.0 / max(c, 1e-6);
	float k = thickness * max(VIEWPORT_SIZE.y / 720.0, 1.0) * mix(1.0, 0.72, smoothstep(14.0, 90.0, dist_c));
	vec2 px = k / VIEWPORT_SIZE;
	// 3x3: крест + диагонали — линия ровной толщины под любым углом (на одном кресте наклонные
	// края получались «лесенкой», а тонкие столбы — пунктиром)
	float l = DEP(SCREEN_UV - vec2(px.x, 0.0));
	float r = DEP(SCREEN_UV + vec2(px.x, 0.0));
	float u = DEP(SCREEN_UV - vec2(0.0, px.y));
	float d = DEP(SCREEN_UV + vec2(0.0, px.y));
	float w;
	float e;
	if (cheap) {
		w = max(max(c, l), max(r, max(u, d)));
		float lap = (l + r + u + d - 4.0 * c) / max(w, 1e-6);
		float outer = smoothstep(sensitivity * 0.6, sensitivity * 1.3, lap);
		float inner = smoothstep(sensitivity * 0.6, sensitivity * 1.3, -lap) * (1.0 - smoothstep(0.1, 0.25, -lap));
		e = max(outer, inner);
	} else {
		vec2 pd = px * 0.7071;
		float ul = DEP(SCREEN_UV + vec2(-pd.x, -pd.y));
		float ur = DEP(SCREEN_UV + vec2(pd.x, -pd.y));
		float dl = DEP(SCREEN_UV + vec2(-pd.x, pd.y));
		float dr = DEP(SCREEN_UV + vec2(pd.x, pd.y));
		w = max(max(max(c, l), max(r, u)), max(max(d, ul), max(max(ur, dl), dr)));
		// Знак «лапласиана» 1/z: > 0 — пиксель позади соседей (фон у силуэта или вогнутый угол),
		// < 0 — пиксель ближе соседей (край самого предмета или выпуклое ребро).
		float lap = (l + r + u + d - 4.0 * c + 0.5 * (ul + ur + dl + dr - 4.0 * c)) / max(w, 1e-6);
		// Силуэт обводим СНАРУЖИ: на самом предмете у силуэта скачок огромный — там линию не рисуем,
		// иначе мелкие и далёкие предметы (человек вдали, тонкий столб) заливались чёрным целиком.
		// Рёбра внутри формы (скачок небольшой) обводим как раньше.
		float outer = smoothstep(sensitivity * 0.7, sensitivity * 1.5, lap);
		float inner = smoothstep(sensitivity * 0.7, sensitivity * 1.5, -lap) * (1.0 - smoothstep(0.12, 0.3, -lap));
		// второе, ближнее кольцо (полшага): внешний край линии — полупрозрачный, линия «гаснет» мягко,
		// а не обрывается пиксельной ступенькой
		vec2 ph = px * 0.5;
		float l2 = DEP(SCREEN_UV - vec2(ph.x, 0.0));
		float r2 = DEP(SCREEN_UV + vec2(ph.x, 0.0));
		float u2 = DEP(SCREEN_UV - vec2(0.0, ph.y));
		float d2 = DEP(SCREEN_UV + vec2(0.0, ph.y));
		float w2 = max(max(c, l2), max(r2, max(u2, d2)));
		float lap2 = (l2 + r2 + u2 + d2 - 4.0 * c) / max(w2, 1e-6);
		float outer2 = smoothstep(sensitivity * 0.6, sensitivity * 2.0, lap2);
		// внутренние рёбра (окна, карнизы) вдали гаснут: высотки не «рябят» сеткой линий; силуэты остаются
		e = max(outer * mix(0.8, 1.0, outer2), inner * (1.0 - smoothstep(35.0, 110.0, dist_c)));
	}
	float dist = 1.0 / max(w, 1e-6);
	e *= 1.0 - smoothstep(fade_start, fade_end, dist);
	vec2 q = SCREEN_UV - 0.5;
	float vig = vignette * smoothstep(0.25, 0.85, dot(q, q) * 2.2);
	float a_line = e * line_color.a;
	ALPHA = max(a_line, vig);
	ALBEDO = mix(vec3(0.05, 0.06, 0.14), line_color.rgb, a_line / max(ALPHA, 1e-4));
}
