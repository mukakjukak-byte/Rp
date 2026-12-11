// Земля: тайлы города, трава вокруг, песок, холмы.
// Поверх текстуры — крупные плавные пятна (по мировым координатам), чтобы трава не выглядела
// одинаковой «плиткой», + тот же мультяшный свет, что у зданий.
shader_type spatial;
render_mode cull_back;
#include "res://assets/shaders/toon_light.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform bool world_uv = false;      // UV по мировым XZ (холмы, большие поля)
uniform float tile_m = 12.0;
uniform float macro = 1.0;          // сила пятен
uniform bool hill = false;          // холм: светлее к вершине

// «Дыры» в земле (спуски в подземные парковки): x0, z0, x1, z1 в мире; нули — нет дыры
global uniform vec4 ground_hole_0;
global uniform vec4 ground_hole_1;
global uniform vec4 ground_hole_2;
global uniform vec4 ground_hole_3;
bool in_hole(vec4 h, vec2 p) { return h.z > h.x && p.x > h.x && p.x < h.z && p.y > h.y && p.y < h.w; }

varying vec3 wpos;
varying float wy_local;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wy_local = VERTEX.y;
}

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	if (in_hole(ground_hole_0, wpos.xz) || in_hole(ground_hole_1, wpos.xz) || in_hole(ground_hole_2, wpos.xz) || in_hole(ground_hole_3, wpos.xz)) {
		discard;
	}
	cloud_k = cloud_at(VERTEX, INV_VIEW_MATRIX, TIME);
	vec2 uv = world_uv ? wpos.xz / tile_m : UV * uv_scale;
	vec3 col = texture(albedo_tex, uv).rgb * tint;
	float n = vnoise(wpos.xz * 0.018) * 0.6 + vnoise(wpos.xz * 0.061 + 7.3) * 0.4;
	float green = smoothstep(0.04, 0.14, col.g - max(col.r, col.b));
	// трава: тёплые солнечные и прохладные пятна, ступенькой (мультяшно)
	float band = smoothstep(0.42, 0.5, n) * 0.6 + smoothstep(0.62, 0.7, n) * 0.4;
	vec3 grass_var = mix(col * vec3(0.84, 0.95, 0.88), col * vec3(1.1, 1.07, 0.86), band);
	col = mix(col, grass_var, green * macro);
	// остальное: лёгкая неравномерность
	col *= mix(1.0, 0.95 + 0.1 * n, (1.0 - green) * macro);
	// асфальт (тёмный и почти серый): крупные пятна старого/свежего покрытия по миру — улицы не «под копирку»,
	// и отражение неба под острым углом — дорога вдали светлеет и голубеет, у улицы появляется глубина
	float mx = max(col.r, max(col.g, col.b));
	float asph = (1.0 - green) * (1.0 - smoothstep(0.30, 0.40, mx)) * (1.0 - smoothstep(0.05, 0.10, mx - min(col.r, min(col.g, col.b))));
	float wear = gfx_lite ? 0.5 : smoothstep(0.35, 0.75, vnoise(wpos.xz * 0.045 + 3.1));
	col = mix(col, col * vec3(1.07, 1.06, 1.03) + 0.012, wear * asph * macro);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	EMISSION = vec3(0.42, 0.52, 0.68) * fres * 0.22 * asph;
	col *= mix(1.0, ground_ao_at(wpos.xz), 0.5);   // контактная тень у домов
	if (hill) {
		col *= mix(0.85, 1.12, smoothstep(0.0, 1.0, wy_local));
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
