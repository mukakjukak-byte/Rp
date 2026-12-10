class_name CityLife
extends Node3D
## Жизнь города: стаи птиц над крышами, чайки над морем, струи фонтанов.
## Птицы — один MultiMesh (один вызов отрисовки), взмахи крыльев считает шейдер.

const BIRD_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 color : source_color = vec3(0.18, 0.2, 0.26);
varying float gull;
void vertex() {
	gull = INSTANCE_CUSTOM.z;
	// крылья (|x| > 0.1) машут: фаза своя у каждой птицы (INSTANCE_CUSTOM.x), иногда парят
	float ph = INSTANCE_CUSTOM.x * 6.2831;
	float speed = INSTANCE_CUSTOM.y;
	float flap = sin(TIME * speed + ph);
	float glide = smoothstep(0.2, 0.6, sin(TIME * 0.4 + ph));
	float wing = smoothstep(0.08, 0.6, abs(VERTEX.x));
	VERTEX.y += flap * (1.0 - glide * 0.85) * wing * abs(VERTEX.x) * 0.9;
}
void fragment() {
	ALBEDO = gull > 0.5 ? vec3(0.96, 0.97, 1.0) : color;
}
"""

## Лист: силуэт «лодочкой» вырезается по UV, светлая прожилка посередине.
const LEAF_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float w = 1.0 - p.x * p.x;              // ширина листа вдоль длины
	if (abs(p.y) > w * 0.95) discard;
	float vein = 1.0 - smoothstep(0.0, 0.12, abs(p.y));
	ALBEDO = COLOR.rgb * (0.85 + 0.15 * (1.0 - abs(p.y))) + vec3(0.08) * vein;
}
"""

## Стаи: центр круга, радиус, высота, скорость по кругу (рад/с), число птиц, чайки (белые)?
const FLOCKS := [
	[Vector3(160, 0, 150), 90.0, 48.0, 0.07, 7, false],
	[Vector3(90, 0, 80), 55.0, 38.0, -0.09, 5, false],
	[Vector3(230, 0, 240), 70.0, 42.0, 0.08, 6, false],
	[Vector3(380, 0, 170), 60.0, 22.0, -0.06, 6, true],
	[Vector3(420, 0, 90), 45.0, 18.0, 0.05, 4, true],
]

var _mm: MultiMesh
var _leaves: CPUParticles3D
## За кем летают листья (игрок): частицы в мировых координатах, источник следует за ним.
var follow: Node3D
var _birds := []   # [стая, угол, смещение по радиусу, смещение по высоте]
var _t := 0.0

func setup(city: Node3D) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # птицы/листья двигаются в _process
	_make_birds()
	_make_leaves()
	var fx := city.get_node_or_null("FX")
	if fx:
		for m in fx.get_children():
			_make_fountain((m as Node3D).global_position)

func _make_birds() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# тело и два крыла чайкой («галочкой»), размах ~1.4 м, клюв вперёд (-Z)
	var pts := [
		Vector3(0, 0, -0.35), Vector3(-0.08, 0, 0.25), Vector3(0.08, 0, 0.25),     # тело
		Vector3(-0.06, 0, -0.1), Vector3(-0.7, 0.12, 0.05), Vector3(-0.06, 0, 0.15), # левое крыло
		Vector3(0.06, 0, -0.1), Vector3(0.06, 0, 0.15), Vector3(0.7, 0.12, 0.05),    # правое крыло
	]
	for p in pts:
		st.add_vertex(p)
	var mesh := st.commit()
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = BIRD_SHADER
	mat.shader = sh
	mesh.surface_set_material(0, mat)
	var total := 0
	for f in FLOCKS:
		total += f[4]
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	_mm.mesh = mesh
	_mm.instance_count = total
	var i := 0
	for fi in FLOCKS.size():
		var f: Array = FLOCKS[fi]
		for b in f[4]:
			_birds.append([fi, randf() * 0.5 + b * 0.09, randf_range(-6.0, 6.0), randf_range(-3.0, 3.0)])
			_mm.set_instance_custom_data(i, Color(randf(), randf_range(9.0, 12.0), 1.0 if f[5] else 0.0, 0))
			i += 1
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Birds"
	mmi.multimesh = _mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-200, -50, -200), Vector3(900, 200, 900))
	add_child(mmi)

## Листья и лепестки, которые ветер носит по улице вокруг игрока: мир не «застывший».
func _make_leaves() -> void:
	var p := CPUParticles3D.new()
	p.name = "Leaves"
	p.amount = 36
	p.lifetime = 8.0
	p.preprocess = 8.0
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(16, 3.5, 16)
	p.direction = Vector3(1.0, 0.15, 0.45)
	p.spread = 25.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 2.2
	p.gravity = Vector3(0, -0.22, 0)
	p.angular_velocity_min = -260.0
	p.angular_velocity_max = 260.0
	p.angle_max = 360.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	var g := Gradient.new()
	g.set_color(0, Color(0.55, 0.78, 0.25))
	g.set_color(1, Color(0.98, 0.72, 0.25))
	p.color_initial_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(0.14, 0.09)
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = LEAF_SHADER
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	_leaves = p

func _process(delta: float) -> void:
	if _leaves and follow:
		_leaves.global_position = follow.global_position + Vector3(0, 3.0, 0)
	if _mm == null:
		return
	_t += delta
	for i in _birds.size():
		var b: Array = _birds[i]
		var f: Array = FLOCKS[b[0]]
		var a: float = b[1] + _t * f[3]
		var r: float = f[1] + b[2] + 4.0 * sin(_t * 0.3 + i)
		var c: Vector3 = f[0]
		var pos := Vector3(c.x + cos(a) * r, f[2] + b[3] + 2.0 * sin(_t * 0.5 + i * 1.3), c.z + sin(a) * r)
		# направление полёта — касательная к кругу
		var dir := Vector3(-sin(a), 0, cos(a)) * signf(f[3])
		var basis := Basis.looking_at(dir, Vector3.UP)
		basis = basis.rotated(dir.normalized(), -signf(f[3]) * 0.25)   # крен в повороте
		_mm.set_instance_transform(i, Transform3D(basis.scaled(Vector3.ONE * 2.0), pos))

func _make_fountain(p: Vector3) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.82, 0.94, 1.0, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	var drop := SphereMesh.new()
	drop.radius = 0.07
	drop.height = 0.14
	drop.radial_segments = 6
	drop.rings = 3
	drop.material = mat
	# струя вверх из носика
	var jet := CPUParticles3D.new()
	jet.name = "Jet"
	jet.mesh = drop
	jet.amount = 70
	jet.lifetime = 1.15
	jet.direction = Vector3.UP
	jet.spread = 9.0
	jet.initial_velocity_min = 4.6
	jet.initial_velocity_max = 5.2
	jet.gravity = Vector3(0, -9.8, 0)
	jet.scale_amount_min = 0.7
	jet.scale_amount_max = 1.3
	jet.position = p + Vector3(0, 3.6, 0)
	jet.visibility_range_end = 120.0
	add_child(jet)
	# капли, стекающие с края чаши в бассейн
	var rim := CPUParticles3D.new()
	rim.name = "Rim"
	rim.mesh = drop
	rim.amount = 60
	rim.lifetime = 0.55
	rim.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	rim.emission_ring_axis = Vector3.UP
	rim.emission_ring_radius = 1.8
	rim.emission_ring_inner_radius = 1.7
	rim.emission_ring_height = 0.0
	rim.direction = Vector3.DOWN
	rim.spread = 5.0
	rim.initial_velocity_min = 0.3
	rim.initial_velocity_max = 0.6
	rim.gravity = Vector3(0, -9.8, 0)
	rim.position = p + Vector3(0, 2.1, 0)
	rim.visibility_range_end = 120.0
	add_child(rim)
