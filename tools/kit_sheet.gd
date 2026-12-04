extends SceneTree
# Renders each top-level piece of a kit GLB to its own PNG for review.
func _init():
	process_frame.connect(_go, CONNECT_ONE_SHOT)

func _go():
	var args := OS.get_cmdline_user_args()
	var inst: Node3D = load(args[0]).instantiate()
	var outdir: String = args[1]
	root.add_child(inst)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.85, 0.9, 1.0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.8, 0.8)
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation_degrees = Vector3(-50, 30, 0)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	var rn = inst.find_child("RootNode", true, false)
	var pieces: Array = rn.get_children()
	for p in pieces: p.visible = false
	for p in pieces:
		var ab := AABB(); var f := true
		for m in p.find_children("*", "MeshInstance3D", true, false):
			var a: AABB = m.global_transform * m.get_aabb()
			if f: ab = a; f = false
			else: ab = ab.merge(a)
		var mn: float = float(args[2]) if args.size() > 2 else 250.0
		if ab.size.length() < mn or ab.size.length() > mn * 80.0: continue
		p.visible = true
		var c := ab.get_center()
		var r := ab.size.length() * 0.75
		cam.far = r * 10
		cam.look_at_from_position(c + Vector3(r * 0.8, r * 0.55, r * 0.9), c)
		for i in 3: await process_frame
		root.get_viewport().get_texture().get_image().save_png(outdir + "/" + str(p.name) + ".png")
		p.visible = false
	quit()
