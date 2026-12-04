class_name CityBuilder
extends RefCounted
## Процедурный город. Детерминированный (одинаковый сид = одинаковый город).

const GRID := 5          # кварталов по каждой оси
const BLOCK := 44.0      # размер квартала (м)
const ROAD := 12.0       # ширина дороги
const WALK := 4.0        # ширина тротуара
const PITCH := BLOCK + ROAD
const SEED := 20261204
const ROW_DEPTH := 12.0  # максимальная глубина дома в ряду

var root: Node3D
var statics: StaticBody3D
var rng := RandomNumberGenerator.new()
var info := {"spawn": Vector3.ZERO, "size": 0.0}

var _mat := {}
var _dash_xf: Array[Transform3D] = []
var _zebra_xf: Array[Transform3D] = []

# особые здания: квартал -> [ключ, сторона]
var _special := {
	Vector2i(1, 1): ["hospital"], Vector2i(3, 3): ["police"], Vector2i(2, 1): ["bank"],
	Vector2i(4, 2): ["train"], Vector2i(2, 3): ["hotel"], Vector2i(0, 0): ["gas"],
	Vector2i(1, 2): ["bakery"],
}

func build(parent: Node3D) -> Dictionary:
	rng.seed = SEED
	CityKit.load_kit()
	root = Node3D.new()
	root.name = "City"
	parent.add_child(root)
	statics = StaticBody3D.new()
	statics.name = "Static"
	root.add_child(statics)
	_make_materials()
	var half := (GRID * PITCH + ROAD) * 0.5
	info.size = half * 2.0
	_ground(half)
	for i in GRID:
		for j in GRID:
			_block(i, j)
	_road_marks(half)
	_bounds(half)
	return info

# ---------------------------------------------------------------- helpers

func _make_materials() -> void:
	_mat.asphalt = _flat(Color(0.27, 0.29, 0.35))
	_mat.walk = _flat(Color(0.70, 0.68, 0.66))
	_mat.curb = _flat(Color(0.66, 0.64, 0.62))
	_mat.grass = _flat(Color(0.45, 0.76, 0.34))
	_mat.paint = _flat(Color(0.98, 0.96, 0.88))
	_mat.plaza = _flat(Color(0.86, 0.62, 0.50))
	_mat.water = _flat(Color(0.33, 0.72, 0.98))
	_mat.dirt = _flat(Color(0.66, 0.52, 0.38))

func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	return m

func block_origin(i: int, j: int) -> Vector3:
	var half := (GRID * PITCH + ROAD) * 0.5
	return Vector3(-half + ROAD + i * PITCH + BLOCK * 0.5, 0, -half + ROAD + j * PITCH + BLOCK * 0.5)

func _box(size: Vector3, pos: Vector3, mat: Material, shadow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi

func _collider(size: Vector3, xf: Transform3D) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = xf
	statics.add_child(cs)

func _cyl_collider(radius: float, height: float, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = radius
	s.height = height
	cs.shape = s
	cs.position = pos + Vector3(0, height * 0.5, 0)
	statics.add_child(cs)

## Ставит деталь. col: "box" — коробка по габаритам, "cyl" — тонкий столб, "" — без коллизии.
func _place(key: String, pos: Vector3, yaw: float, s := 1.0, col := "box") -> Node3D:
	var n := CityKit.make(key)
	if n == null:
		return null
	n.scale = Vector3.ONE * s
	n.position = pos
	n.rotation.y = yaw
	root.add_child(n)
	var sz := CityKit.size_of(key) * s
	# дальность прорисовки: мелочь пропадает раньше (экономия на телефоне)
	var vis := 0.0 if sz.y > 6.0 else clampf(maxf(sz.y, maxf(sz.x, sz.z)) * 14.0, 60.0, 200.0)
	for m in n.get_children():
		if m is GeometryInstance3D:
			m.visibility_range_end = vis
			m.visibility_range_end_margin = 8.0
			if sz.y < 2.5:
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	match col:
		"box":
			_collider(sz, Transform3D(Basis(Vector3.UP, yaw), pos + Vector3(0, sz.y * 0.5, 0)))
		"cyl":
			_cyl_collider(0.18, sz.y, pos)
	return n

static func _yaw_to(dir: Vector3) -> float:
	# поворот, при котором +Z детали смотрит в dir
	return atan2(dir.x, dir.z)

# ---------------------------------------------------------------- ground / roads

func _ground(half: float) -> void:
	_box(Vector3(half * 2.0, 0.2, half * 2.0), Vector3(0, -0.1, 0), _mat.asphalt)
	var far := 600.0
	for sx in [-1, 1]:
		_box(Vector3(far, 0.2, half * 2.0 + far * 2.0), Vector3(sx * (half + far * 0.5), -0.11, 0), _mat.grass)
		_box(Vector3(half * 2.0, 0.2, far), Vector3(0, -0.11, sx * (half + far * 0.5)), _mat.grass)
	_collider(Vector3(half * 2.0 + far * 2.0, 1.0, half * 2.0 + far * 2.0), Transform3D(Basis.IDENTITY, Vector3(0, -0.5, 0)))

func _bounds(half: float) -> void:
	var h := 40.0
	var e := half + 20.0
	for sx in [-1, 1]:
		_collider(Vector3(2, h, e * 2), Transform3D(Basis.IDENTITY, Vector3(sx * e, h * 0.5, 0)))
		_collider(Vector3(e * 2, h, 2), Transform3D(Basis.IDENTITY, Vector3(0, h * 0.5, sx * e)))
	# деревья по краю, чтобы граница выглядела естественно
	var t := -e
	while t <= e:
		for p in [Vector3(t, 0, e + 4), Vector3(t, 0, -e - 4), Vector3(e + 4, 0, t), Vector3(-e - 4, 0, t)]:
			_place(CityKit.PROPS["tree" if rng.randf() < 0.5 else "tree2"], p, rng.randf() * TAU, rng.randf_range(1.0, 1.5), "")
		t += 9.0

func _road_marks(half: float) -> void:
	for k in GRID + 1:
		var c := -half + ROAD * 0.5 + k * PITCH
		var t := -half
		while t < half:
			var mid := t + 1.5
			if not _near_intersection(mid, half):
				_dash_xf.append(Transform3D(Basis.IDENTITY, Vector3(c, 0.012, mid)))
				_dash_xf.append(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(mid, 0.012, c)))
			t += 5.0
		for m in GRID + 1:
			var c2 := -half + ROAD * 0.5 + m * PITCH
			for dir in [-1.0, 1.0]:
				var off: float = dir * (ROAD * 0.5 + 1.6)
				for s in 6:
					var lat := -ROAD * 0.5 + 1.0 + s * 2.0
					if absf(c2 + off) < half:
						_zebra_xf.append(Transform3D(Basis.IDENTITY, Vector3(c + lat, 0.012, c2 + off)))
					if absf(c2 + off) < half:
						_zebra_xf.append(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(c2 + off, 0.012, c + lat)))
	_multimesh(Vector3(0.25, 0.02, 3.0), _dash_xf, _mat.paint)
	_multimesh(Vector3(1.0, 0.02, 2.8), _zebra_xf, _mat.paint)

func _near_intersection(t: float, half: float) -> bool:
	var local := fposmod(t + half, PITCH)
	return local < ROAD + 4.0 or local > PITCH - 1.0

func _multimesh(size: Vector3, xfs: Array[Transform3D], mat: Material) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mm.mesh = bm
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)

# ---------------------------------------------------------------- blocks

func _block(i: int, j: int) -> void:
	var o := block_origin(i, j)
	var c := GRID / 2
	_box(Vector3(BLOCK, 0.06, BLOCK), o + Vector3(0, 0.03, 0), _mat.walk)
	_curbs(o)
	if i == c and j == c:
		_plaza(o)
	elif (i == 1 and j == 3) or (i == 3 and j == 1):
		_park(o, i == 1)
	else:
		_city_block(o, Vector2i(i, j))
	_street_props(o)

func _curbs(o: Vector3) -> void:
	var h := BLOCK * 0.5
	for s in [-1, 1]:
		_box(Vector3(0.3, 0.12, BLOCK), o + Vector3(s * h, 0.06, 0), _mat.curb)
		_box(Vector3(BLOCK, 0.12, 0.3), o + Vector3(0, 0.06, s * h), _mat.curb)

func _city_block(o: Vector3, b: Vector2i) -> void:
	var inner := BLOCK * 0.5 - WALK  # 18
	var c := GRID / 2
	var downtown := maxi(absi(b.x - c), absi(b.y - c)) == 1
	var houses := CityKit.available(CityKit.HOUSES)
	var towers := CityKit.available(CityKit.TOWERS)
	if houses.is_empty():
		_fallback_buildings(o)
		return
	var special: Array = _special.get(b, [])
	# стороны: N/S — во всю длину, E/W — в середине (углы заняты рядами N/S)
	var sides := [
		{"out": Vector3(0, 0, -1), "from": -inner, "to": inner},
		{"out": Vector3(0, 0, 1), "from": -inner, "to": inner},
		{"out": Vector3(1, 0, 0), "from": -inner + ROW_DEPTH, "to": inner - ROW_DEPTH},
		{"out": Vector3(-1, 0, 0), "from": -inner + ROW_DEPTH, "to": inner - ROW_DEPTH},
	]
	for si in sides.size():
		var side: Dictionary = sides[si]
		var out: Vector3 = side.out
		var tang := Vector3(-out.z, 0, out.x)
		var yaw := _yaw_to(out)
		var cursor: float = side.from
		var first := true
		while true:
			var key := ""
			var s := 1.0
			var w := 0.0
			var d := 0.0
			for attempt in 8:
				var cand: String
				if first and si == 0 and not special.is_empty():
					cand = CityKit.SPECIAL[special[0]]
				elif downtown and not towers.is_empty() and rng.randf() < 0.45:
					cand = towers[rng.randi() % towers.size()]
				else:
					cand = houses[rng.randi() % houses.size()]
				if not CityKit.has(cand):
					continue
				var sz := CityKit.size_of(cand)
				var cs := minf(1.0, ROW_DEPTH / maxf(sz.z, 0.1))
				# слишком широкий дом — тоже ужимаем
				cs = minf(cs, (side.to - side.from) / maxf(sz.x, 0.1))
				if cursor + sz.x * cs <= side.to + 0.01:
					key = cand
					s = cs
					w = sz.x * cs
					d = sz.z * cs
					break
			first = false
			if key == "":
				break
			var along := cursor + w * 0.5
			var edge := inner  # фасад у края тротуара
			var pos := o + out * (edge - d * 0.5) + tang * along
			_place(key, pos, yaw, s)
			cursor += w + rng.randf_range(0.4, 1.2)
		# остаток ряда — дерево
		if side.to - cursor > 2.5:
			var mid: float = (cursor + side.to) * 0.5
			_tree(o + out * (inner - 2.0) + tang * mid)
	# дворик
	_box(Vector3(10, 0.07, 10), o + Vector3(0, 0.035, 0), _mat.grass)
	_tree(o)

func _fallback_buildings(o: Vector3) -> void:
	for k in 4:
		var p := o + Vector3((k % 2) * 20 - 10, 0, (k / 2) * 20 - 10)
		var h := rng.randf_range(8, 30)
		var c := Color.from_hsv(rng.randf(), 0.45, 0.95)
		_box(Vector3(14, h, 14), p + Vector3(0, h * 0.5, 0), _flat(c), true)
		_collider(Vector3(14, h, 14), Transform3D(Basis.IDENTITY, p + Vector3(0, h * 0.5, 0)))

func _tree(pos: Vector3) -> void:
	var key: String = CityKit.PROPS["tree" if rng.randf() < 0.5 else "tree2"]
	if _place(key, pos, rng.randf() * TAU, rng.randf_range(0.85, 1.15), "") != null:
		_cyl_collider(0.3, 3.0, pos)

func _plaza(o: Vector3) -> void:
	_box(Vector3(BLOCK - WALK * 2, 0.08, BLOCK - WALK * 2), o + Vector3(0, 0.04, 0), _mat.plaza)
	_place(CityKit.SPECIAL.landmark, o + Vector3(0, 0, -9), 0.0)
	_place(CityKit.SPECIAL.clock, o + Vector3(-12, 0, -12), 0.0)
	# фонтан
	_box(Vector3(7, 0.6, 7), o + Vector3(0, 0.3, 8), _mat.curb, true)
	_box(Vector3(6.2, 0.1, 6.2), o + Vector3(0, 0.62, 8), _mat.water)
	_collider(Vector3(7, 0.6, 7), Transform3D(Basis.IDENTITY, o + Vector3(0, 0.3, 8)))
	for k in 4:
		var a := k * PI / 2.0
		var p := o + Vector3(0, 0, 8) + Vector3(sin(a), 0, cos(a)) * 6.0
		_place(CityKit.PROPS.bench, p, a + PI / 2.0)
	for p in [Vector3(14, 0, -14), Vector3(-14, 0, 14), Vector3(14, 0, 14)]:
		_tree(o + p)
	info.spawn = o + Vector3(0, 0.3, 17.5)

func _park(o: Vector3, sport: bool) -> void:
	_box(Vector3(BLOCK - WALK * 2, 0.08, BLOCK - WALK * 2), o + Vector3(0, 0.04, 0), _mat.grass)
	if sport:
		var court_key: String = CityKit.PROPS.court
		if _place(court_key, o + Vector3(0, 0.09, -4), PI / 2.0, 1.0, "") != null:
			var csz := CityKit.size_of(court_key)
			var half_len := maxf(csz.x, csz.z) * 0.5
			for d in [-1.0, 1.0]:
				_place(CityKit.PROPS.hoop, o + Vector3(d * (half_len - 0.8), 0.09, -4), -d * PI / 2.0, 1.0, "cyl")
			_place(CityKit.PROPS.bleachers, o + Vector3(0, 0.09, 6.5), PI)
			for p in [Vector3(-13, 0, -13), Vector3(13, 0, -13)]:
				_place(CityKit.PROPS.stadium_light, o + p, 0.0, 1.0, "cyl")
	else:
		# сквер с дорожками и лавочками
		_box(Vector3(3, 0.09, BLOCK - WALK * 2), o + Vector3(0, 0.045, 0), _mat.dirt)
		_box(Vector3(BLOCK - WALK * 2, 0.09, 3), o + Vector3(0, 0.045, 0), _mat.dirt)
		for p in [Vector3(3, 0, 8), Vector3(-3, 0, -8)]:
			_place(CityKit.PROPS.bench, o + p, PI / 2.0 if p.x < 0 else -PI / 2.0)
		for p in [Vector3(8, 0, 3), Vector3(-8, 0, -3)]:
			_place(CityKit.PROPS.bench, o + p, 0.0 if p.z < 0 else PI)
	for k in 12:
		var a := k * TAU / 12.0 + 0.2
		_tree(o + Vector3(sin(a) * 15.5, 0, cos(a) * 15.5))

func _street_props(o: Vector3) -> void:
	var h := BLOCK * 0.5 - 1.0
	for p in [Vector3(h, 0, h), Vector3(-h, 0, h), Vector3(h, 0, -h), Vector3(-h, 0, -h)]:
		_place(CityKit.PROPS.lamp, o + p, atan2(p.x, p.z) + PI / 2.0, 1.0, "cyl")
	for side in 4:
		var a := side * PI / 2.0
		var dir := Vector3(sin(a), 0, cos(a))
		var tang := Vector3(dir.z, 0, -dir.x)
		var r := rng.randf()
		if r < 0.35:
			_place(CityKit.PROPS.trash, o + dir * (h + 0.2) + tang * 9.0, a, 1.0)
		elif r < 0.55:
			_place(CityKit.PROPS.bus_stop, o + dir * (h - 0.3) + tang * -6.0, a)
		elif r < 0.7:
			_place(CityKit.PROPS.mailbox, o + dir * (h + 0.3) + tang * 5.0, a)
		# дерево посреди тротуара
		if rng.randf() < 0.6:
			_tree(o + dir * (h - 0.2) + tang * rng.randf_range(-3.0, 3.0))
		# припаркованная машина у тротуара
		if rng.randf() < 0.45:
			var cars := CityKit.available(CityKit.CARS)
			if not cars.is_empty():
				var key: String = cars[rng.randi() % cars.size()]
				var sz := CityKit.size_of(key)
				var cp := o + dir * (BLOCK * 0.5 + 0.4 + sz.x * 0.5 + 0.3) + tang * rng.randf_range(-10.0, 10.0)
				var fw := tang if rng.randf() < 0.5 else -tang
				_place(key, cp, _yaw_to(fw))
	# немного «уличного мусора» у некоторых кварталов
	if rng.randf() < 0.35:
		var p := o + Vector3(rng.randf_range(-h, h), 0, h + 0.2)
		for k in 3:
			var keys := ["cone", "barrel_r", "barrel_b", "crate", "barrel_y"]
			_place(CityKit.PROPS[keys[rng.randi() % keys.size()]], p + Vector3(k * 0.9, 0, 0), rng.randf() * TAU, 1.0)
