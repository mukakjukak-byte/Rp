// Кольцо спавна: светится и «бежит» по кругу, мягко пульсирует (без освещения).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
uniform vec3 color_a : source_color = vec3(0.35, 0.85, 1.0);
uniform vec3 color_b : source_color = vec3(1.0, 0.85, 0.3);
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	float a = atan(lp.z, lp.x);
	float run = 0.5 + 0.5 * sin(a * 6.0 - TIME * 2.2);
	float pulse = 0.85 + 0.15 * sin(TIME * 3.0);
	vec3 c = mix(color_a, color_b, smoothstep(0.55, 0.9, run));
	ALBEDO = c * pulse * 1.5;
}
