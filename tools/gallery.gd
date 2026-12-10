extends SceneTree
## Галерея зданий: по одному экземпляру каждого типа из города в ряд на пустом поле
## (масштаб как в городе), чтобы снять их после склейки в «игровом» виде.
## 1) godot --headless -s tools/gallery.gd            -> res://gallery/gallery.tscn
## 2) MC_SRC=res://gallery/gallery.tscn MC_OUT=res://gallery/gallery_baked.scn godot --headless -s tools/bake_city.gd
## 3) MC_CITY=res://gallery/gallery_baked.scn godot -s tools/gallery_shot.gd -- <outdir> [ключи]
const Z := -120.0
func _init(): process_frame.connect(_go, CONNECT_ONE_SHOT)
func _go():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://gallery"))
	var src: Node3D = load("res://scenes/city/city.tscn").instantiate()
	var out := Node3D.new()
	out.name = "City"
	for n in ["Ground", "Spawn", "Hills"]:
		var c := src.get_node(n).duplicate()
		if n == "Hills":
			for h in c.get_children():
				c.remove_child(h)
		out.add_child(c)
	var bl := Node3D.new()
	bl.name = "Buildings"
	out.add_child(bl)
	var seen := {}
	var x := -30.0
	var info := []
	var row := 0
	for inst in src.get_node("Buildings").get_children():
		var key: String = inst.scene_file_path.get_file().get_basename()
		if seen.has(key):
			continue
		seen[key] = true
		var b: Node3D = load(inst.scene_file_path).instantiate()
		var sc: Vector3 = (inst as Node3D).transform.basis.get_scale()
		b.scale = sc
		b.name = key
		bl.add_child(b)
		# ширина по сеткам
		var ab := AABB(); var f := true
		for m in b.find_children("*", "MeshInstance3D", true, false):
			var a: AABB = (m as MeshInstance3D).get_aabb()
			var xf: Transform3D = Transform3D(Basis.from_scale(sc)) * _rel(b, m)
			a = xf * a
			if f: ab = a; f = false
			else: ab = ab.merge(a)
		if x < -560.0:
			x = -30.0
			row += 1
		var z := Z - row * 75.0
		x -= ab.end.x + 3.0
		b.position = Vector3(x, 0, z - ab.end.z)
		info.append("%s|%.2f|%.2f|%.2f|%.2f" % [key, x + ab.get_center().x, z, ab.size.x, ab.size.y])
		x += ab.position.x - 3.0
	_own(out, out)
	var ps := PackedScene.new()
	ps.pack(out)
	ResourceSaver.save(ps, "res://gallery/gallery.tscn")
	var fl := FileAccess.open("res://gallery/gallery.txt", FileAccess.WRITE)
	fl.store_string("\n".join(info))
	print("галерея: ", info.size())
	quit()
func _rel(b: Node3D, m: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = m
	while n != b:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	return t
func _own(n: Node, o: Node) -> void:
	for c in n.get_children():
		c.owner = o
		if c.scene_file_path == "":
			_own(c, o)
