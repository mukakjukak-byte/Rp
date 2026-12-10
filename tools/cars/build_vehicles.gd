extends SceneTree
## Управляемые машины из пака (assets/parts/cars_*.tscn) -> assets/vehicles/<имя>.tscn.
## Все детали у пака — однотонные материалы, поэтому цвет уходит в вершины:
## кузов = 1 сетка, каждое колесо = своя сетка вокруг своей оси (VehicleWheel3D крутит и поворачивает её).
## Итого 5 вызовов отрисовки на машину. Колёса у пака склеены по 4 в одной сетке (узлы с масштабом ≠ 1) —
## делим их по четвертям (лево/право, перед/зад).
## Запуск: godot --headless -s tools/cars/build_vehicles.gd
const SRC := "res://assets/parts/"
const OUT := "res://assets/vehicles/"
const CAR_SCRIPT := "res://scripts/vehicle/car.gd"
const REST := 0.16   # длина подвески в покое

func _init() -> void:
	for f in DirAccess.get_files_at(SRC):
		if f.begins_with("cars_") and f.ends_with(".tscn"):
			_build(f.get_basename())
	quit()

func _col(mi: MeshInstance3D, s: int) -> Color:
	var m := mi.get_active_material(s)
	var c := (m as BaseMaterial3D).albedo_color if m is BaseMaterial3D else Color.WHITE
	return c.srgb_to_linear()

func _build(name: String) -> void:
	var src: Node3D = load(SRC + name + ".tscn").instantiate()
	var body := SurfaceTool.new()
	body.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quads := {}      # Vector2i(сторона, перед) -> [вершины, нормали, цвета]
	var wheel_pts := []
	for mi in src.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		# у VehicleBody3D «вперёд» = +Z, у моделей пака перед смотрит в -Z: разворачиваем на 180°
		var xf := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * m.transform
		for s in m.mesh.get_surface_count():
			var arr: Array = m.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			if idx.is_empty(): idx = PackedInt32Array(range(v.size()))
			var c := _col(m, s)
			# колёса у пака — общие сетки с масштабом ~1.1-1.2 (кузов — масштаб 1)
			var is_wheel: bool = absf(xf.basis.get_scale().x - 1.0) > 0.02
			for t in range(0, idx.size(), 3):
				var p := [xf * v[idx[t]], xf * v[idx[t + 1]], xf * v[idx[t + 2]]]
				var nn := [(xf.basis * n[idx[t]]).normalized(), (xf.basis * n[idx[t + 1]]).normalized(), (xf.basis * n[idx[t + 2]]).normalized()]
				if is_wheel:
					var cen: Vector3 = (p[0] + p[1] + p[2]) / 3.0
					wheel_pts.append([cen, p, nn, c])
				else:
					for k in 3:
						body.set_color(c); body.set_normal(nn[k]); body.add_vertex(p[k])
	# граница перед/зад колёс — середина по Z
	var zmin := 1e9; var zmax := -1e9
	for w in wheel_pts:
		zmin = minf(zmin, w[0].z); zmax = maxf(zmax, w[0].z)
	var zmid := (zmin + zmax) * 0.5
	for w in wheel_pts:
		var key := Vector2i(1 if w[0].x > 0.0 else 0, 1 if w[0].z > zmid else 0)   # перед = +Z
		if not quads.has(key): quads[key] = []
		quads[key].append(w)
	var car := VehicleBody3D.new()
	car.name = name
	car.mass = 1150.0
	car.set_script(load(CAR_SCRIPT))
	car.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/toon_car.gdshader")
	mat.set_shader_parameter("toon_spec", 0.35)
	mat.set_shader_parameter("toon_rim", 0.3)
	var bm := body.commit()
	bm.surface_set_material(0, mat)
	var bmi := MeshInstance3D.new(); bmi.name = "Body"; bmi.mesh = bm
	bmi.visibility_range_end = 150.0
	bmi.visibility_range_end_margin = 10.0
	car.add_child(bmi)
	var aabb := bm.get_aabb()
	var radius := 0.33
	var wheel_y := 0.33
	for key in quads:
		var lst: Array = quads[key]
		var lo := Vector3(1e9, 1e9, 1e9); var hi := -lo
		for w in lst:
			for p in w[1]:
				lo = lo.min(p); hi = hi.max(p)
		var cen := (lo + hi) * 0.5
		radius = (hi.y - lo.y) * 0.5
		wheel_y = cen.y
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for w in lst:
			for k in 3:
				st.set_color(w[3]); st.set_normal(w[2][k]); st.add_vertex(w[1][k] - cen)
		var wm := st.commit()
		wm.surface_set_material(0, mat)
		var wh := VehicleWheel3D.new()
		var front: bool = key.y == 1
		wh.name = ("F" if front else "R") + ("R" if key.x == 1 else "L")
		wh.position = cen + Vector3(0, REST, 0)
		wh.use_as_steering = front
		wh.use_as_traction = not front
		wh.wheel_radius = radius
		wh.wheel_rest_length = REST
		wh.suspension_travel = 0.22
		wh.suspension_stiffness = 42.0
		wh.suspension_max_force = 9000.0
		wh.damping_compression = 2.2
		wh.damping_relaxation = 2.8
		wh.wheel_friction_slip = 3.2 if front else 2.9
		wh.wheel_roll_influence = 0.25
		var wmi := MeshInstance3D.new(); wmi.name = "Mesh"; wmi.mesh = wm
		wmi.visibility_range_end = 70.0   # колёса вдали не видны под кузовом
		wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wh.add_child(wmi)
		car.add_child(wh)
	car.center_of_mass = Vector3(0, wheel_y + 0.05, (aabb.position.z + aabb.end.z) * 0.5)
	# корпус: от оси колёс до крыши (колёса висят ниже — их держит подвеска)
	var cs := CollisionShape3D.new(); cs.name = "Shape"
	var box := BoxShape3D.new()
	var y0 := wheel_y + 0.02
	box.size = Vector3(aabb.size.x * 0.96, aabb.end.y - y0, aabb.size.z * 0.97)
	cs.shape = box
	cs.position = Vector3((aabb.position.x + aabb.end.x) * 0.5, (y0 + aabb.end.y) * 0.5, (aabb.position.z + aabb.end.z) * 0.5)
	car.add_child(cs)
	car.set_meta("length", aabb.size.z)
	car.set_meta("width", aabb.size.x)
	_own(car, car)
	var ps := PackedScene.new(); ps.pack(car)
	var err := ResourceSaver.save(ps, OUT + name + ".tscn")
	print("%s: колёс %d, радиус %.2f, кузов %d тр., %s" % [name, quads.size(), radius, bm.get_faces().size() / 3, error_string(err)])
	src.free()

func _own(n: Node, root: Node) -> void:
	for c in n.get_children():
		c.owner = root
		_own(c, root)
