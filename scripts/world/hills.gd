class_name Hills
## Холмы вокруг города: плавный «колокол» (без отвесного края, как у полусферы), край слегка неровный,
## по ним можно ходить и ездить (коллизия по той же сетке), деревья встают на склоны.
## Холм в сцене города — узел с масштабом (радиус, высота, радиус); сетку заменяем на свою.

const RINGS := 18
const SEGS := 56

## Профиль: d = 0 вершина, d = 1 подножие. Пологий у подножия и на вершине.
static func profile(d: float) -> float:
	if d >= 1.0:
		return 0.0
	var k := 1.0 - d * d
	return k * k

static func _phase(c: Vector2) -> float:
	return fposmod(c.x * 0.013 + c.y * 0.029, TAU)

## Неровный край: множитель радиуса по направлению.
static func wobble(a: float, ph: float) -> float:
	return 1.0 + 0.09 * sin(3.0 * a + ph) + 0.05 * sin(5.0 * a + ph * 2.0) + 0.03 * sin(9.0 * a + ph * 3.0)

## Высота земли на холмах в точке p: hills — [[x, z, радиус, высота], ...]
static func height_at(p: Vector2, hills: Array) -> float:
	var y := 0.0
	for h in hills:
		var c := Vector2(h[0], h[1])
		var v := p - c
		var r: float = h[2]
		if v.length() > r * 1.2:
			continue
		var d := v.length() / (r * wobble(v.angle(), _phase(c)))
		y = maxf(y, h[3] * profile(d))
	return y

## Сетка холма в единичных размерах (радиус 1, высота 1).
static func make_mesh(c: Vector2) -> ArrayMesh:
	var ph := _phase(c)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := []
	for k in RINGS + 1:
		var d := pow(float(k) / RINGS, 0.8)   # кольца гуще к подножию: там перелом
		var ring := []
		for j in SEGS:
			var a := TAU * j / SEGS
			var w := wobble(a, ph)
			ring.append(Vector3(cos(a) * d * w, profile(d), sin(a) * d * w))
		pts.append(ring)
	for k in RINGS:
		for j in SEGS:
			var j1 := (j + 1) % SEGS
			var a: Vector3 = pts[k][j]
			var b: Vector3 = pts[k][j1]
			var cc: Vector3 = pts[k + 1][j1]
			var dd: Vector3 = pts[k + 1][j]
			for v in [a, cc, b, a, dd, cc]:
				st.set_uv(Vector2(v.x, v.z))
				st.add_vertex(v)
	st.generate_normals()
	st.index()
	return st.commit()

## Заменить сетки холмов и добавить коллизию. Возвращает [[x, z, радиус, высота], ...].
static func setup(hills_root: Node3D, parent: Node) -> Array:
	var list := []
	var body := StaticBody3D.new()
	body.name = "HillsBody"
	parent.add_child(body)
	for h in hills_root.get_children():
		var hn := h as Node3D
		hn.position.y = -0.06   # край чуть ниже травы: без щели и мерцания
		var c := Vector2(hn.position.x, hn.position.z)
		var mesh := make_mesh(c)
		var mis := hn.find_children("*", "MeshInstance3D", true, false)
		if hn is MeshInstance3D:
			mis.append(hn)
		var mat: Material = null
		for mi in mis:
			mat = (mi as MeshInstance3D).material_override
			(mi as MeshInstance3D).mesh = mesh
		# коллизия: те же треугольники в мировых координатах (масштаб у формы не бывает неравномерным)
		var xf := hn.global_transform if hn.is_inside_tree() else hn.transform
		var arr := mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var faces := PackedVector3Array()
		faces.resize(idx.size())
		for i in idx.size():
			faces[i] = xf * verts[idx[i]]
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		shape.backface_collision = true
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)
		list.append([c.x, c.y, hn.scale.x, hn.scale.y])
	return list
