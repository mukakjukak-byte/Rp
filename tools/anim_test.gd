extends SceneTree
# Рендерит кадры анимаций: godot -s tools/anim_test.gd -- <outdir> anim1,anim2
func _init():
	process_frame.connect(_go, CONNECT_ONE_SHOT)
func _go():
	var args := OS.get_cmdline_user_args()
	var outdir: String = args[0]
	var names: PackedStringArray = args[1].split(",")
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.75, 0.85, 1.0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.6, 0.6)
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation_degrees = Vector3(-40, 40, 0)
	var cm = load("res://scripts/character/character_model.gd").new()
	root.add_child(cm)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	cam.fov = 40
	for n in names:
		cm.play(n, 0.0)
		var a: Animation = cm.anim.get_animation(n)
		for i in 4:
			var t := a.length * i / 4.0
			cm.anim.seek(t, true)
			for view in ["side", "front"]:
				if view == "side":
					cam.look_at_from_position(Vector3(4.5, 1.0, 0), Vector3(0, 0.9, 0))
				else:
					cam.look_at_from_position(Vector3(1.5, 1.2, -4.2), Vector3(0, 0.9, 0))
				await process_frame
				await process_frame
				root.get_viewport().get_texture().get_image().save_png("%s/%s_%d_%s.png" % [outdir, n, i, view])
	quit()
