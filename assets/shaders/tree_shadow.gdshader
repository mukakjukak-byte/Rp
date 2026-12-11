shader_type spatial;
// Тень дерева окрестностей: деревья лесов (MultiMesh) теней не отбрасывают — это дорого на телефоне.
// Вместо неё — пятно на земле, вытянутое от солнца: мультяшно, с мягким краем.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float strength = 0.5;
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d = length(p);
	ALBEDO = vec3(0.04, 0.10, 0.12);
	ALPHA = strength * (1.0 - smoothstep(0.62, 1.0, d));
}
