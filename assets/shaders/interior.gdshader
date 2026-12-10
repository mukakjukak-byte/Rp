// Интерьеры (scripts/world/gang_hq.gd): тот же атлас-подход, что у деревни (UV — плитки, UV2 — ячейка 8x8,
// COLOR — покраска, альфа < 0.5 — светится). Солнца внутри нет: мультяшный свет считается здесь же —
// три тона по направлению грани + тёплые «пятна» от ламп (ступенькой, как cel-тень). Дёшево на телефоне.
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 lamps[40];          // xyz — лампа в координатах сетки, w — радиус пятна
uniform int lamp_count = 0;
uniform vec3 lamp_color : source_color = vec3(1.0, 0.86, 0.62);
uniform float ambient = 0.8;
uniform float pool = 0.44;
const float N = 8.0;
const float PADF = 8.0 / 256.0;
varying vec3 lp;
varying vec3 ln;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

void fragment() {
	vec2 t = fract(UV);
	vec2 cell = floor(UV2 + 0.5);
	float k = (1.0 - 2.0 * PADF) / N;
	vec2 auv = (cell + PADF) / N + t * k;
	vec4 tex = textureGrad(atlas, auv, dFdx(UV) * k, dFdy(UV) * k);
	vec3 col = tex.rgb * COLOR.rgb;
	vec3 n = normalize(ln);
	// «солнце» изнутри: пол светлый, стены двух тонов, низ мебели темнее
	float face = n.y > 0.5 ? 1.0 : (n.y < -0.5 ? 0.97 : (abs(n.x) > abs(n.z) ? 0.93 : 0.86));
	float ceil_k = n.y < -0.5 ? 0.35 : 1.0;   // потолок от лампы светлеет слабо — без пятен
	float l = 0.0;
	for (int i = 0; i < lamp_count; i++) {
		vec3 d = lamps[i].xyz - lp;
		float r = lamps[i].w;
		float dist = length(d);
		float lit = 1.0 - dist / r;
		// две ступеньки: широкое мягкое пятно и яркое ядро
		float s = smoothstep(0.0, 0.06, lit) * 0.55 + smoothstep(0.45, 0.5, lit) * 0.45;
		float facing = smoothstep(-0.2, 0.25, dot(n, d / max(dist, 0.001)));
		l += s * facing * ceil_k;
	}
	l = min(l, 1.4);
	vec3 light = vec3(ambient * face) + lamp_color * pool * l;
	if (COLOR.a < 0.5) {
		light = vec3(1.25);   // экраны, плафоны, аквариум, неон
	}
	ALBEDO = col * light;
}
