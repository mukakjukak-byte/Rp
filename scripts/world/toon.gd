class_name Toon
## Мультяшная графика: замена StandardMaterial3D на cel-шейдер (assets/shaders/toon*.gdshader).
## Используется при склейке города (tools/bake_city.gd) и в игре для земли, холмов и персонажа.

const SHADER := preload("res://assets/shaders/toon.gdshader")
const SHADER_DOUBLE := preload("res://assets/shaders/toon_double.gdshader")

static var _cache := {}

## Мультяшная версия материала (или сам материал, если менять не нужно).
static func material(m: Material) -> Material:
	if not (m is BaseMaterial3D):
		return m
	if _cache.has(m):
		return _cache[m]
	var b := m as BaseMaterial3D
	# неоновые «без освещения» и прозрачные оставляем как есть
	if b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		_cache[m] = m
		return m
	var sm := ShaderMaterial.new()
	sm.shader = SHADER_DOUBLE if b.cull_mode == BaseMaterial3D.CULL_DISABLED else SHADER
	if b.albedo_texture:
		sm.set_shader_parameter("albedo_tex", b.albedo_texture)
	sm.set_shader_parameter("albedo_color", b.albedo_color)
	sm.set_shader_parameter("uv_scale", Vector2(b.uv1_scale.x, b.uv1_scale.y))
	if b.emission_enabled:
		sm.set_shader_parameter("emission_color", b.emission * b.emission_energy_multiplier)
		if b.emission_texture:
			sm.set_shader_parameter("emission_tex", b.emission_texture)
			sm.set_shader_parameter("use_emission_tex", true)
	sm.resource_name = b.resource_name
	_cache[m] = sm
	return sm

## Перевести все модели внутри узла на мультяшные материалы.
static func convert_tree(root: Node) -> void:
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		if gi.material_override:
			gi.material_override = material(gi.material_override)
			continue
		var mi := gi as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var src := mi.get_active_material(s)
			var t := material(src)
			if t != src:
				mi.set_surface_override_material(s, t)
