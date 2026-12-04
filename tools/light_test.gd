extends SceneTree
# Перебор настроек света: godot -s tools/light_test.gd -- <outdir>
func _init():
	process_frame.connect(_go, CONNECT_ONE_SHOT)
func _go():
	var out: String = OS.get_cmdline_user_args()[0]
	var w = load("res://scenes/world.tscn").instantiate()
	root.add_child(w)
	for i in 10: await physics_frame
	var env: Environment = (w.find_child("*", true, false) as Node).get_tree().root.find_children("*", "WorldEnvironment", true, false)[0].environment
	var sun: DirectionalLight3D = w.get_node("Sun")
	var cam := Camera3D.new(); root.add_child(cam); cam.current = true; cam.far = 2000
	var configs := [
		{"tm": Environment.TONE_MAPPER_LINEAR, "sun": 1.0, "amb": 0.5, "src": Environment.AMBIENT_SOURCE_COLOR, "exp": 1.0, "white": 1.0, "glow": 0.1},
		{"tm": Environment.TONE_MAPPER_ACES, "sun": 1.15, "amb": 0.45, "src": Environment.AMBIENT_SOURCE_SKY, "exp": 1.3, "white": 4.0, "glow": 0.15},
		{"tm": Environment.TONE_MAPPER_FILMIC, "sun": 1.1, "amb": 0.4, "src": Environment.AMBIENT_SOURCE_SKY, "exp": 1.15, "white": 3.0, "glow": 0.15},
	]
	var views := [[Vector3(14, 9, 14), Vector3(60, 3, 60)], [Vector3(362, 4, 140), Vector3(392, 1, 186)], [Vector3(228, 4, 186), Vector3(228, 26, 120)]]
	for ci in configs.size():
		var c: Dictionary = configs[ci]
		sun.light_energy = c.sun
		env.tonemap_mode = c.tm
		env.tonemap_white = c.white
		env.ambient_light_source = c.src
		env.ambient_light_color = Color(0.55, 0.65, 0.85)
		env.ambient_light_sky_contribution = 1.0
		env.adjustment_brightness = 1.0
		env.ambient_light_energy = c.amb
		env.tonemap_exposure = c.exp
		env.glow_enabled = c.glow > 0.0
		env.glow_intensity = c.glow
		for vi in views.size():
			cam.look_at_from_position(views[vi][0], views[vi][1])
			for k in 3: await process_frame
			root.get_viewport().get_texture().get_image().save_png("%s/c%d_v%d.png" % [out, ci, vi])
	quit()
