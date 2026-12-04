shader_type spatial;
// Мягкое контактное пятно под ногами: «приземляет» персонажа даже без теней солнца
// (на слабом телефоне авто-качество их выключает) и при прыжке показывает, куда он упадёт.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float strength = 0.62;
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	p.y *= 1.25;               // чуть вытянуто вперёд-назад, как ступни
	float d = length(p);
	ALBEDO = vec3(0.06, 0.07, 0.14);
	ALPHA = strength * (1.0 - smoothstep(0.15, 1.0, d));
}
