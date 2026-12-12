@tool
class_name CityGround
extends Node3D
## Земля города по нарисованной карте assets/maps/city_map.txt (клетка 12x12 м).
## '#' дорога, '.' трава, '=' плитка, 'd' дорожка, 'P' парковка, 's' песок,
## '~' берег (песок с пеной), 'w' море. Работает и в редакторе.

const CELL := 12.0
## Левый верхний угол карты в мире (tools/city2/make_map.py): город вырос на запад и север.
const ORIGIN := Vector2(-288.0, -216.0)
const BRIDGE_Z := 258.0   # ось моста на остров (ряд улицы у южного пляжа)
const HIGHWAY_ROW := 31   # ряд улицы, из которой на запад выходит трасса М-1 (z = 162)
## Середина пирса по Z: в береговой стене здесь проход шириной 10 м.
@export var pier_center := 186.0
const MAP_PATH := "res://assets/maps/city_map.txt"
const ATLAS := "res://assets/textures/ground_atlas.png"
const TILE_PX := 640.0
const CELL_PX := 672.0
const PAD_PX := 16.0
const ATLAS_PX := 4096.0
const COLS := 6
const TILE := {".": 22, "=": 23, "s": 24, "~": 25, "d": 26, "P": 27}

## Дыры в земле (мир, x/z): над спусками в подземные парковки госзданий. Заполняет tools/bake_city.gd.
## Шейдер земли их не рисует (до 4 штук), коллизия земли их обходит.
@export var holes: Array[Rect2] = []

var rows: PackedStringArray

func _ready() -> void:
	for c in get_children():
		c.queue_free()
	var f := FileAccess.open(MAP_PATH, FileAccess.READ)
	if f == null:
		return
	rows = f.get_as_text().strip_edges().split("\n")
	for i in 4:
		var h: Rect2 = holes[i] if i < holes.size() else Rect2()
		RenderingServer.global_shader_parameter_set("ground_hole_%d" % i, Vector4(h.position.x, h.position.y, h.end.x, h.end.y) if h.has_area() else Vector4.ZERO)
	_build_tiles()
	_build_outer()
	_build_water()
	if not Engine.is_editor_hint():
		_build_collision()

func size() -> Vector2:
	return Vector2(rows[0].length() * CELL, rows.size() * CELL)

## Прямоугольник карты в мире.
func world_rect() -> Rect2:
	return Rect2(ORIGIN, size())

func at(x: int, z: int) -> String:
	if z < 0 or z >= rows.size() or x < 0 or x >= rows[z].length():
		return ""
	return rows[z][x]

func _is_road(x: int, z: int) -> bool:
	if x < 0 and z == HIGHWAY_ROW:
		return true   # за западным краем карты улица продолжается трассой М-1
	return at(x, z) == "#"

func _degree(x: int, z: int) -> int:
	var n := 0
	for d in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
		if _is_road(x + d.x, z + d.y):
			n += 1
	return n

func _tile_index(x: int, z: int) -> int:
	var ch := at(x, z)
	if ch != "#":
		return TILE.get(ch, 22)
	var mask := 0
	if _is_road(x, z - 1): mask |= 1
	if _is_road(x + 1, z): mask |= 2
	if _is_road(x, z + 1): mask |= 4
	if _is_road(x - 1, z): mask |= 8
	if mask == 5:
		var cr := 0
		if _degree(x, z - 1) >= 3: cr |= 1
		if _degree(x, z + 1) >= 3: cr |= 4
		if cr != 0:
			return {1: 16, 4: 17, 5: 18}[cr]
	elif mask == 10:
		var cr := 0
		if _degree(x + 1, z) >= 3: cr |= 2
		if _degree(x - 1, z) >= 3: cr |= 8
		if cr != 0:
			return {2: 19, 8: 20, 10: 21}[cr]
	return mask

func _uv_rect(i: int) -> Rect2:
	var cx := (i % COLS) * CELL_PX + PAD_PX
	var cy := (i / COLS) * CELL_PX + PAD_PX
	return Rect2(cx / ATLAS_PX, cy / ATLAS_PX, TILE_PX / ATLAS_PX, TILE_PX / ATLAS_PX)

func _build_tiles() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for z in rows.size():
		for x in rows[z].length():
			var ch := at(x, z)
			if ch == "w":
				continue
			var r := _uv_rect(_tile_index(x, z))
			var p := Vector3(ORIGIN.x + x * CELL, 0.0, ORIGIN.y + z * CELL)
			_quad(st, p, p + Vector3(CELL, 0, 0), p + Vector3(CELL, 0, CELL), p + Vector3(0, 0, CELL), r)
			if ch == "~" and at(x + 1, z) == "w":
				# обрыв берега к воде
				var r2 := _uv_rect(24)
				var a := p + Vector3(CELL, 0, 0)
				_quad(st, a, a + Vector3(0, 0, CELL), a + Vector3(0, -1.2, CELL), a + Vector3(0, -1.2, 0), r2, Vector3.RIGHT)
	st.index()
	var mi := MeshInstance3D.new()
	mi.name = "Tiles"
	mi.mesh = st.commit()
	mi.material_override = ground_material(load(ATLAS))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, r: Rect2, n := Vector3.UP) -> void:
	var uv := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var v := [a, b, c, d]
	st.set_normal(n)
	for k in [0, 1, 2, 0, 2, 3]:
		st.set_uv(uv[k])
		st.add_vertex(v[k])

func _tiled_plane(name: String, rect: Rect2, y: float, tex: String, tile_m: float) -> void:
	var mi := MeshInstance3D.new()
	mi.name = name
	var pm := PlaneMesh.new()
	pm.size = rect.size
	mi.mesh = pm
	mi.position = Vector3(rect.get_center().x, y, rect.get_center().y)
	var mat := ground_material(load(tex))
	mat.set_shader_parameter("world_uv", true)
	mat.set_shader_parameter("tile_m", tile_m)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

## Материал земли (assets/shaders/ground.gdshader): текстура + крупные пятна + мультяшный свет.
static func ground_material(tex: Texture2D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/ground.gdshader")
	mat.set_shader_parameter("albedo_tex", tex)
	mat.set_shader_parameter("tint", Color(0.9, 0.9, 0.9))
	return mat

func _shore_x() -> float:
	# первая клетка воды в верхнем ряду
	return ORIGIN.x + float(rows[0].find("w")) * CELL

func _build_outer() -> void:
	var s := size()
	var shore := _shore_x()
	var far := 1500.0
	_tiled_plane("OuterGrass", Rect2(-far, -far, far + shore - CELL * 2.0, far * 2.0 + s.y), -0.03, "res://assets/textures/grass.png", 12.0)
	_tiled_plane("OuterSand", Rect2(shore - CELL * 2.0, -far, CELL * 2.0, s.y + far * 2.0), -0.02, "res://assets/textures/sand.png", 12.0)

func _build_water() -> void:
	var shore := _shore_x()
	var mi := MeshInstance3D.new()
	mi.name = "Sea"
	var pm := PlaneMesh.new()
	pm.size = Vector2(1800, 3200)
	pm.subdivide_width = 90
	pm.subdivide_depth = 160
	mi.mesh = pm
	mi.position = Vector3(shore + 900.0, -0.45, ORIGIN.y + size().y * 0.5)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/water.gdshader")
	var nt := NoiseTexture2D.new()
	nt.seamless = true
	nt.width = 256
	nt.height = 256
	var fn := FastNoiseLite.new()
	fn.frequency = 0.02
	nt.noise = fn
	mat.set_shader_parameter("wave_noise", nt)
	mat.set_shader_parameter("shore_x", shore)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _build_collision() -> void:
	var s := size()
	var shore := _shore_x()
	var body := StaticBody3D.new()
	body.name = "GroundBody"
	add_child(body)
	# земля: город и поле вокруг (по полю идёт трасса М-1, scripts/world/highway.gd)
	var x0 := ORIGIN.x - 450.0
	var z0 := ORIGIN.y - 400.0
	var z1 := ORIGIN.y + s.y + 400.0
	_ground_boxes(body, Rect2(x0, z0, shore + 200.0 - x0, z1 - z0))
	# невидимые границы карты: далеко в поле
	var h := 30.0
	_box(body, Vector3(2, h, z1 - z0), Vector3(x0 + 1.0, h * 0.5, (z0 + z1) * 0.5))
	_box(body, Vector3(shore - x0 + 4, h, 2), Vector3((x0 + shore) * 0.5, h * 0.5, z0 + 1.0))
	_box(body, Vector3(shore - x0 + 4, h, 2), Vector3((x0 + shore) * 0.5, h * 0.5, z1 - 1.0))
	# у воды: стена с проходами на пирс (пирс в ряду главной улицы), на мост (scripts/world/bridge.gd)
	# и под эстакадой трассы; под мостами стенка низкая — до плиты
	var hw := Highway.shore_crossing()
	var gaps := [[pier_center - 5.0, pier_center + 5.0, 0.0], [BRIDGE_Z - Bridge.EDGE - 0.2, BRIDGE_Z + Bridge.EDGE + 0.2, Bridge.y_at(shore) - 1.3],
		[hw.x - 12.0, hw.x + 12.0, hw.y - 1.3]]
	gaps.sort_custom(func(a, b): return a[0] < b[0])
	var zc := z0
	for g in gaps:
		_box(body, Vector3(2, h, g[0] - zc), Vector3(shore + 0.6, h * 0.5, (zc + g[0]) * 0.5))
		if g[2] > 0.0:
			_box(body, Vector3(2, g[2], g[1] - g[0]), Vector3(shore + 0.6, g[2] * 0.5, (g[0] + g[1]) * 0.5))
		zc = g[1]
	_box(body, Vector3(2, h, z1 - zc), Vector3(shore + 0.6, h * 0.5, (zc + z1) * 0.5))

## Плита земли толщиной 2 м (верх y = 0), разрезанная сеткой по краям дыр; клетки внутри дыр пропускаются.
func _ground_boxes(body: StaticBody3D, r: Rect2) -> void:
	var xs := [r.position.x, r.end.x]
	var zs := [r.position.y, r.end.y]
	for h in holes:
		xs.append_array([h.position.x, h.end.x])
		zs.append_array([h.position.y, h.end.y])
	xs.sort()
	zs.sort()
	for i in xs.size() - 1:
		# полоса по x: склеиваем подряд идущие клетки без дыр в одну коробку
		var z_start := -1
		for j in zs.size():
			var solid := false
			if j < zs.size() - 1 and xs[i + 1] - xs[i] > 0.01 and zs[j + 1] - zs[j] > 0.01:
				var c := Vector2((xs[i] + xs[i + 1]) * 0.5, (zs[j] + zs[j + 1]) * 0.5)
				solid = true
				for h in holes:
					if h.has_point(c):
						solid = false
			if solid and z_start < 0:
				z_start = j
			elif not solid and z_start >= 0:
				var w: float = xs[i + 1] - xs[i]
				var d: float = zs[j] - zs[z_start]
				_box(body, Vector3(w, 2.0, d), Vector3(xs[i] + w * 0.5, -1.0, zs[z_start] + d * 0.5))
				z_start = -1

func _box(body: StaticBody3D, sz: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = sz
	cs.shape = b
	cs.position = pos
	body.add_child(cs)
