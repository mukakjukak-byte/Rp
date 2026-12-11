class_name SpawnPlaza
extends Node3D
## Место появления игрока на центральной площади: напольная роза-медальон, светящееся кольцо спавна,
## флагштоки с флагами города по бокам. Картинки — tools/make_spawn_art.py.
## (Большие буквы с названием проекта были тут в 0.1.19 — убраны: не подошли к площади.)

const MEDALLION := preload("res://assets/textures/spawn_medallion.png")
const FLAG := preload("res://assets/textures/city_flag.png")
const GROUND_SHADER := preload("res://assets/shaders/ground.gdshader")

var _body: StaticBody3D
var _ring_mat: ShaderMaterial

func build(spawn: Vector3) -> void:
	_body = StaticBody3D.new()
	_body.name = "SpawnPlazaBody"
	add_child(_body)
	_medallion(spawn)
	for x: float in [spawn.x - 7.5, spawn.x + 7.5]:
		_flagpole(Vector3(x, 0, spawn.z + 1.5))

# ---------------------------------------------------------------- медальон и кольцо спавна
func _medallion(c: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Medallion"
	var pm := PlaneMesh.new()
	pm.size = Vector2(10, 10)
	mi.mesh = pm
	mi.position = c * Vector3(1, 0, 1) + Vector3(0, 0.025, 0)
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/spawn_medallion.gdshader")
	m.set_shader_parameter("albedo_tex", MEDALLION)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# кольцо: тонкий бортик из камня по краю розы и бегущий свет над ним
	var rim := MeshInstance3D.new()
	rim.name = "SpawnRing"
	var tm := TorusMesh.new()
	tm.inner_radius = 4.92
	tm.outer_radius = 5.22
	tm.rings = 64
	tm.ring_segments = 6
	rim.mesh = tm
	rim.scale = Vector3(1, 0.35, 1)
	rim.position = mi.position + Vector3(0, 0.01, 0)
	_ring_mat = ShaderMaterial.new()
	_ring_mat.shader = load("res://assets/shaders/spawn_ring.gdshader")
	rim.material_override = _ring_mat
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rim)

# ---------------------------------------------------------------- флагштоки
func _flagpole(base: Vector3) -> void:
	var h := 11.0
	var pole := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.07
	cm.bottom_radius = 0.11
	cm.height = h
	cm.radial_segments = 10
	cm.rings = 1
	pole.mesh = cm
	pole.position = base + Vector3(0, h * 0.5, 0)
	pole.material_override = _toon(Color(0.86, 0.88, 0.92))
	add_child(pole)
	_box(base + Vector3(0, 0.25, 0), Vector3(1.1, 0.5, 1.1), Color(0.95, 0.93, 0.88))
	var ball := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.16
	sp.height = 0.32
	ball.mesh = sp
	ball.position = base + Vector3(0, h + 0.1, 0)
	ball.material_override = _toon(Color(1.0, 0.8, 0.2))
	add_child(ball)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.55
	cyl.height = 1.2
	cs.shape = cyl
	cs.position = base + Vector3(0, 0.6, 0)
	_body.add_child(cs)
	# полотнище: сетка с волной в шейдере (крепится к флагштоку левым краем)
	var fm := PlaneMesh.new()
	fm.size = Vector2(3.0, 2.0)
	fm.subdivide_width = 16
	fm.subdivide_depth = 4
	fm.orientation = PlaneMesh.FACE_Z
	var flag := MeshInstance3D.new()
	flag.name = "Flag"
	flag.mesh = fm
	flag.position = base + Vector3(1.6, h - 1.2, 0)
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/flag.gdshader")
	m.set_shader_parameter("albedo_tex", FLAG)
	m.set_shader_parameter("phase", base.x * 0.37)
	flag.material_override = m
	add_child(flag)

# ---------------------------------------------------------------- примитивы
func _toon(c: Color) -> Material:
	var sm := StandardMaterial3D.new()
	sm.albedo_color = c
	return Toon.material(sm)

func _box(c: Vector3, s: Vector3, col: Color, glow := false) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = s
	mi.mesh = bm
	mi.position = c
	if glow:
		var um := StandardMaterial3D.new()
		um.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		um.albedo_color = col * 1.6
		mi.material_override = um
	else:
		mi.material_override = _toon(col)
	add_child(mi)

func _solid(c: Vector3, s: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = s
	cs.shape = b
	cs.position = c
	_body.add_child(cs)
