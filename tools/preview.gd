extends SceneTree
# Usage: godot -s tools/preview.gd -- <res://path.glb> <out.png> [mode]
func _init():
	process_frame.connect(_go, CONNECT_ONE_SHOT)

func _go():
	var args := OS.get_cmdline_user_args()
	var path: String = args[0]
	var out: String = args[1]
	var mode: String = args[2] if args.size() > 2 else "angle"
	var inst: Node3D = load(path).instantiate()
	root.add_child(inst)
	var aabb := AABB()
	var first := true
	var list := []
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = m.global_transform * m.get_aabb()
		if first: aabb = a; first = false
		else: aabb = aabb.merge(a)
	if mode == "list":
		var rn = inst.find_child("RootNode", true, false)
		for c in rn.get_children():
			var ab := AABB(); var f := true
			for m in c.find_children("*", "MeshInstance3D", true, false):
				var a: AABB = m.global_transform * m.get_aabb()
				if f: ab = a; f = false
				else: ab = ab.merge(a)
			print("%s pos=%s size=%s" % [c.name, ab.get_center().snapped(Vector3.ONE*0.1), ab.size.snapped(Vector3.ONE*0.1)])
	print("AABB ", aabb)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.6, 0.8, 1.0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.7, 0.7)
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	root.add_child(sun)
	var cam := Camera3D.new()
	root.add_child(cam)
	var c := aabb.get_center()
	var r := aabb.size.length() * 0.6
	if mode == "top":
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = max(aabb.size.x, aabb.size.z) * 1.05
		cam.position = c + Vector3(0, r * 2, 0)
		cam.look_at(c, Vector3(0, 0, -1))
		cam.far = r * 5
	elif mode == "front":
		cam.position = c + Vector3(0, aabb.size.y*0.1, r * 1.2)
		cam.look_at(c)
	else:
		cam.position = c + Vector3(r * 0.7, r * 0.6, r * 0.7)
		cam.look_at(c)
		cam.far = r * 5
	cam.current = true
	for i in 8:
		await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(out)
	quit()
