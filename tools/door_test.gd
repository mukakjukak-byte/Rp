extends SceneTree
# Фасад каждого здания (нижние 9 м) с тремя персонажами 1.73 м у стены.
func _init(): process_frame.connect(_go, CONNECT_ONE_SHOT)
func _go():
	var args := OS.get_cmdline_user_args()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.6, 0.8, 1.0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.9, 0.9, 0.9)
	var we := WorldEnvironment.new(); we.environment = e; root.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.8, 0.4, 0); root.add_child(sun)
	var cam := Camera3D.new(); root.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.current = true
	cam.size = 9.0
	var flip := args[2].split(",")
	for k in args[1].split(","):
		var b: Node3D = load("res://assets/parts/%s.tscn" % k).instantiate()
		root.add_child(b)
		var ab := AABB(); var f := true
		for m in b.find_children("*", "MeshInstance3D", true, false):
			var a: AABB = m.global_transform * m.get_aabb()
			if f: ab = a; f = false
			else: ab = ab.merge(a)
		var side := -1.0 if k in flip else 1.0
		var men := []
		for i in 3:
			var man := CharacterModel.new()
			root.add_child(man)
			man.position = Vector3(ab.get_center().x + (i - 1) * ab.size.x * 0.3, ab.position.y, ab.get_center().z + side * (ab.size.z / 2 + 0.4))
			man.rotation.y = 0.0 if side > 0 else PI
			men.append(man)
		cam.position = Vector3(ab.get_center().x, ab.position.y + 4.3, ab.get_center().z + side * 100)
		cam.rotation = Vector3(0, 0 if side > 0 else PI, 0)
		for i in 4: await process_frame
		var img := root.get_viewport().get_texture().get_image()
		img.resize(800, 300)
		img.save_png("%s/%s.png" % [args[0], k])
		b.queue_free()
		for m in men: m.queue_free()
		await process_frame
	quit()
