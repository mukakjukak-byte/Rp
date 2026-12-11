// Общий мультяшный материал для всех моделей (заменяет StandardMaterial3D).
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform vec3 emission_color : source_color = vec3(0.0);
uniform sampler2D emission_tex : source_color, hint_default_white;
uniform bool use_emission_tex = false;
// склеенный город: все цвета и текстуры зданий в одном атласе (tools/bake_city.gd)
uniform bool use_atlas = false;
global uniform sampler2D city_atlas : filter_linear_mipmap_anisotropic;
// перекраска домов мегапака: белые стены -> wall_tint, красная отделка -> trim_tint
uniform vec3 wall_tint : source_color = vec3(1.0);
uniform vec3 trim_tint : source_color = vec3(1.0);
uniform bool recolor = false;
// фасад здания: тень у земли, светлее к крыше, лёгкое «зерно» штукатурки
uniform bool facade = false;
varying vec3 wpos;
varying vec3 wnrm;

float facade_hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float facade_noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(facade_hash(i), facade_hash(i + vec2(1, 0)), f.x), mix(facade_hash(i + vec2(0, 1)), facade_hash(i + vec2(1, 1)), f.x), f.y);
}

// ветер для деревьев: верхушка качается сильнее, порывы бегут по городу волной
uniform bool wind = false;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (wind) {
		float h = max(wpos.y - 1.0, 0.0);
		float k = h * h * 0.0026;
		float ph = wpos.x * 0.06 + wpos.z * 0.045;
		float gust = 0.65 + 0.35 * sin(TIME * 0.35 + wpos.x * 0.01);
		vec2 off = vec2(sin(TIME * 1.25 + ph) + 0.35 * sin(TIME * 2.7 + ph * 1.7),
			0.6 * cos(TIME * 1.05 + ph * 0.8)) * k * gust;
		// мелкая дрожь листвы в кроне
		float leaf = smoothstep(3.0, 5.0, h) * 0.035 * sin(TIME * 6.5 + wpos.x * 2.3 + wpos.y * 1.7 + wpos.z * 1.9);
		vec3 d = vec3(off.x + leaf, leaf * 0.6, off.y - leaf * 0.5);
		VERTEX += (inverse(MODEL_MATRIX) * vec4(d, 0.0)).xyz;
		wpos += d;
	}
}

#include "res://assets/shaders/toon_light.gdshaderinc"
#include "res://assets/shaders/cartoon_facade.gdshaderinc"

void fragment() {
	cloud_k = cloud_at(VERTEX, INV_VIEW_MATRIX, TIME);
	vec2 uv = UV * uv_scale;
	vec3 col = use_atlas ? texture(city_atlas, UV).rgb : texture(albedo_tex, uv).rgb * albedo_color.rgb;
	if (recolor) {
		float mx = max(col.r, max(col.g, col.b));
		float mn = min(col.r, min(col.g, col.b));
		float white = smoothstep(0.62, 0.8, mn) * (1.0 - smoothstep(0.08, 0.2, mx - mn));
		float red = smoothstep(0.25, 0.45, col.r - max(col.g, col.b));
		col = mix(col, wall_tint * mx, white);
		col = mix(col, trim_tint * (0.55 + 0.6 * col.r), red);
	}
	if (wind) {
		// листва: оливковый -> сочный свежий зелёный, верх кроны светлее (объём под солнцем)
		float leaf = smoothstep(0.03, 0.12, col.g - col.b) * (1.0 - smoothstep(0.12, 0.3, col.r - col.g))
			* smoothstep(-0.02, 0.05, col.g - col.r);   // ствол (коричневый: красного больше зелёного) не зеленеет
		vec3 fresh = vec3(col.g * 0.52, col.g * 1.1 + 0.02, col.b * 0.7 + col.g * 0.2);
		col = mix(col, fresh, leaf);
		col *= 1.0 + leaf * 0.16 * smoothstep(3.0, 7.0, wpos.y);
	}
	if (facade) {
		col *= mix(0.8, 1.0, smoothstep(0.0, 1.8, wpos.y));        // грязь/тень у земли
		col *= 1.0 + 0.07 * smoothstep(3.0, 30.0, wpos.y);           // верх светлее
		if (!gfx_lite) {
			float n = facade_noise(vec2(wpos.x + wpos.z, wpos.y) * 1.7) * 0.6 + facade_noise(vec2(wpos.x - wpos.z, wpos.y) * 7.0) * 0.4;
			col *= 0.975 + 0.05 * n;                                    // штукатурка
		}
		col = cartoon_facade(col, wpos, wnrm);
	}
	if (!facade && !wind && wnrm.y > 0.6 && wpos.y < 0.8) {
		col *= mix(1.0, ground_ao_at(wpos.xz), 0.5 * smoothstep(0.8, 0.35, wpos.y));   // тротуар у стены дома
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	vec3 em = emission_color;
	if (use_emission_tex) em *= texture(emission_tex, uv).rgb;
	EMISSION = em;
}
