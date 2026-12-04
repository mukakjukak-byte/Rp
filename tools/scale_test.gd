extends SceneTree
# Проверка пропорций: каждое здание (спереди и сзади) рядом с персонажем 1.73 м.
# godot -s tools/scale_test.gd -- <out_dir> key1,key2,...
func _init():
	process_frame.connect(_go, CONNECT_ONE_SHOT)

func _go():
	var args := OS.get_cmdline_user_args()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.6, 0.8, 1.0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.9, 0.9, 0.9)
	var we := WorldEnvironment.new(); we.environment = e; root.add_child(we)
	var cam := Camera3D.new(); root.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.current = true
	for k in args[1].split(","):
		var b: Node3D = load("res://assets/parts/%s.tscn" % k).instantiate()
		root.add_child(b)
		var ab := AABB(); var f := true
		for m in b.find_children("*", "MeshInstance3D", true, false):
			var a: AABB = m.global_transform * m.get_aabb()
			if f: ab = a; f = false
			else: ab = ab.merge(a)
		var men := []
		for side in [1.0, -1.0]:
			var man := CharacterModel.new()
			root.add_child(man)
			man.position = Vector3(ab.get_center().x, 0, ab.get_center().z + side * (ab.size.z / 2 + 1.0))
			man.rotation.y = 0.0 if side > 0 else PI
			men.append(man)
		var h: float = max(ab.size.y, ab.size.x * 0.75) * 1.05
		cam.size = h
		for side in [1.0, -1.0]:
			cam.position = Vector3(ab.get_center().x, h / 2 - 0.5, ab.get_center().z + side * 100)
			cam.rotation = Vector3(0, 0 if side > 0 else PI, 0)
			for i in 4: await process_frame
			root.get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [args[0], k, "f" if side > 0 else "b"])
		b.queue_free()
		for m in men: m.queue_free()
		await process_frame
	quit()
