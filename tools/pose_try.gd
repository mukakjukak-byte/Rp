extends SceneTree
## Подбор поз: godot -s tools/pose_try.gd -- <out.png> <poses.json>
## poses.json — список словарей {кость: [pitch, yaw, roll]}; рисуется каждая поза спереди и сбоку.
func _init():
	process_frame.connect(_go, CONNECT_ONE_SHOT)

func _go():
	create_timer(300.0).timeout.connect(quit)
	var args := OS.get_cmdline_user_args()
	var poses: Array = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.75, 0.85, 1.0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.8, 0.8)
	var we := WorldEnvironment.new(); we.environment = e; root.add_child(we)
	var cam := Camera3D.new(); root.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.2
	cam.current = true
	var man := CharacterModel.new()
	root.add_child(man)
	await process_frame
	var gen := CharAnims.new(man._model, man._model.find_children("*", "Skeleton3D", true, false)[0])
	var lib: AnimationLibrary = man.anim.get_animation_library("")
	var cell := 300
	var out := Image.create(cell * poses.size(), cell * 2, false, Image.FORMAT_RGB8)
	for i in poses.size():
		var d := {}
		for k in poses[i]:
			var v: Array = poses[i][k]
			d[k] = Vector3(v[0], v[1], v[2])
		var nm := "p%d" % i
		lib.add_animation(nm, gen._build(nm, 1.0, 1, false, func(ph): return d))
		man.anim.play(nm, 0.0); man.anim.seek(0.0, true); man.anim.pause()
		for side in 2:
			var dir := Vector3(0, 0, -1) if side == 0 else Vector3(1, 0, 0)
			cam.look_at_from_position(Vector3(0, 1.3, 0) + dir * 5.0, Vector3(0, 1.3, 0))
			for k in 3: await process_frame
			var img := root.get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			var sq := mini(img.get_width(), img.get_height())
			img = img.get_region(Rect2i((img.get_width() - sq) / 2, (img.get_height() - sq) / 2, sq, sq))
			img.resize(cell, cell)
			out.blit_rect(img, Rect2i(0, 0, cell, cell), Vector2i(i * cell, side * cell))
	out.save_png(args[0])
	quit()
