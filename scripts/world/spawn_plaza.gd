class_name SpawnPlaza
extends Node3D
## Место появления игрока на центральной площади: напольная роза-медальон, светящееся кольцо спавна,
## большие объёмные буквы «МУЛЬТИ СИТИ» на постаменте (лицом к спавну, между ними — вид на памятник),
## флагштоки с флагами города по бокам и подсветка букв. Картинки — tools/make_spawn_art.py.

const FONT := preload("res://assets/fonts/InterDisplay-Black.otf")
const MEDALLION := preload("res://assets/textures/spawn_medallion.png")
const FLAG := preload("res://assets/textures/city_flag.png")
const GROUND_SHADER := preload("res://assets/shaders/ground.gdshader")

const WORDS := [["МУЛЬТИ", 153.0], ["СИТИ", 171.0]]      # слово и центр по x
const LETTERS_Z := 138.0                                  # линия букв (смотрят на юг, к спавну)
const LETTER_H := 2.3
const COLORS := [Color(0.95, 0.30, 0.28), Color(1.0, 0.58, 0.18), Color(1.0, 0.82, 0.22), Color(0.36, 0.78, 0.36),
	Color(0.26, 0.64, 0.95), Color(0.58, 0.42, 0.92), Color(0.98, 0.45, 0.70), Color(0.22, 0.78, 0.76), Color(0.95, 0.30, 0.28), Color(1.0, 0.82, 0.22)]

var _body: StaticBody3D
var _ring_mat: ShaderMaterial

func build(spawn: Vector3) -> void:
	_body = StaticBody3D.new()
	_body.name = "SpawnPlazaBody"
	add_child(_body)
	_medallion(spawn)
	_letters()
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

# ---------------------------------------------------------------- буквы «МУЛЬТИ СИТИ»
func _letters() -> void:
	var k := 0
	for wdef in WORDS:
		var word: String = wdef[0]
		var cx: float = wdef[1]
		var metas := []
		var total := 0.0
		for ch in word:
			var tm := TextMesh.new()
			tm.text = ch
			tm.font = FONT
			tm.font_size = 128
			tm.pixel_size = LETTER_H / 128.0 / 0.73   # высота заглавной ~0.73 кегля
			tm.depth = 0.7
			tm.curve_step = 1.0
			tm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tm.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			var w := tm.get_aabb().size.x
			metas.append([tm, w])
			total += w + 0.25
		total -= 0.25
		# постамент под словом: белый камень с синей полосой
		var plinth_w := total + 1.6
		_box(Vector3(cx, 0.3, LETTERS_Z), Vector3(plinth_w, 0.6, 2.2), Color(0.95, 0.93, 0.88))
		_box(Vector3(cx, 0.48, LETTERS_Z + 1.11), Vector3(plinth_w, 0.16, 0.04), Color(0.26, 0.5, 0.9))
		_box(Vector3(cx, 0.48, LETTERS_Z - 1.11), Vector3(plinth_w, 0.16, 0.04), Color(0.26, 0.5, 0.9))
		_solid(Vector3(cx, 0.3, LETTERS_Z), Vector3(plinth_w, 0.6, 2.2))
		var x := cx - total * 0.5
		for mt in metas:
			var tm: TextMesh = mt[0]
			var w: float = mt[1]
			var li := MeshInstance3D.new()
			li.name = "Letter_%d" % k
			li.mesh = tm
			# лицом на юг (+z): TextMesh смотрит в +z сам; лёгкий разнобой наклона — мультяшно
			li.position = Vector3(x + w * 0.5, 0.6, LETTERS_Z)
			li.rotation = Vector3(0, 0, deg_to_rad([-3.0, 2.0, -1.5, 3.0, -2.5, 1.5][k % 6]))
			var sm := StandardMaterial3D.new()
			sm.albedo_color = COLORS[k % COLORS.size()]
			li.material_override = Toon.material(sm)
			add_child(li)
			_solid(Vector3(x + w * 0.5, 0.6 + LETTER_H * 0.5, LETTERS_Z), Vector3(w, LETTER_H, 0.7))
			x += w + 0.25
			k += 1
		# прожекторы у постамента — светящиеся «линзы», направленные на буквы
		for sx: float in [-plinth_w * 0.5 + 0.6, plinth_w * 0.5 - 0.6]:
			var lp := Vector3(cx + sx, 0, LETTERS_Z + 2.1)
			_box(lp + Vector3(0, 0.18, 0), Vector3(0.5, 0.36, 0.4), Color(0.25, 0.27, 0.32))
			_box(lp + Vector3(0, 0.22, -0.21), Vector3(0.36, 0.24, 0.03), Color(1.0, 0.95, 0.7), true)
	# подсветка надписи (ночью и в тени — живее): два мягких прожектора
	for wdef in WORDS:
		var sl := OmniLight3D.new()
		sl.position = Vector3(wdef[1], 1.4, LETTERS_Z + 3.0)
		sl.light_color = Color(1.0, 0.92, 0.75)
		sl.light_energy = 0.6
		sl.omni_range = 7.0
		sl.shadow_enabled = false
		add_child(sl)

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
