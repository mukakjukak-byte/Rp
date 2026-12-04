extends SceneTree
## Подбор позы рук: несколько вариантов опускания рук (roll), вид спереди крупно.
func _init():
	process_frame.connect(_go, CONNECT_ONE_SHOT)

func _go():
	var args := OS.get_cmdline_user_args()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.75, 0.85, 1.0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.8, 0.8)
	var we := WorldEnvironment.new(); we.environment = e; root.add_child(we)
	var cam := Camera3D.new(); root.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.3
	cam.current = true
	var man := CharacterModel.new()
	root.add_child(man)
	await process_frame
	var gen := CharAnims.new(man._model, man._model.find_children("*", "Skeleton3D", true, false)[0])
	var lib: AnimationLibrary = man.anim.get_animation_library("")
	var rolls: PackedStringArray = args[1].split(",")
	var cell := 260
	var out := Image.create(cell * rolls.size(), cell * 2, false, Image.FORMAT_RGB8)
	for i in rolls.size():
		var r := float(rolls[i])
		var nm := "t%d" % i
		lib.add_animation(nm, gen._build(nm, 1.0, 1, false, func(ph):
			return {"l_arm": Vector3(0, 0, -r), "r_arm": Vector3(0, 0, r), "l_fore": Vector3(0, -10, 0), "r_fore": Vector3(0, 10, 0)}))
		man.anim.play(nm, 0.0); man.anim.seek(0.0, true); man.anim.pause()
		for side in 2:
			var dir := Vector3(0, 0, -1) if side == 0 else Vector3(0, 0, 1)
			cam.look_at_from_position(Vector3(0, 1.1, 0) + dir * 5.0, Vector3(0, 1.1, 0))
			for k in 3: await process_frame
			var img := root.get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			var sq := mini(img.get_width(), img.get_height())
			img = img.get_region(Rect2i((img.get_width() - sq) / 2, (img.get_height() - sq) / 2, sq, sq))
			img.resize(cell, cell)
			out.blit_rect(img, Rect2i(0, 0, cell, cell), Vector2i(i * cell, side * cell))
	out.save_png(args[0])
	quit()
