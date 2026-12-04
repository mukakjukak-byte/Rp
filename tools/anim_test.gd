extends SceneTree
## Снимки анимаций персонажа: для каждой анимации N фаз, вид спереди и сбоку.
## godot --rendering-driver opengl3 -s tools/anim_test.gd -- <out.png> anim1,anim2 [фаз]
func _init():
	process_frame.connect(_go, CONNECT_ONE_SHOT)

func _go():
	create_timer(600.0).timeout.connect(quit)   # не зависать при ошибке скрипта
	var args := OS.get_cmdline_user_args()
	var names: PackedStringArray = args[1].split(",")
	var phases := int(args[2]) if args.size() > 2 else 4
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.75, 0.85, 1.0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.7, 0.75)
	var we := WorldEnvironment.new(); we.environment = e; root.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 30, 0); root.add_child(sun)
	var cam := Camera3D.new(); root.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.3
	cam.current = true
	var man := CharacterModel.new()
	root.add_child(man)
	await process_frame
	var vp := root.get_viewport()
	var cell := 220
	var out := Image.create(cell * phases * 2, cell * names.size(), false, Image.FORMAT_RGB8)
	for row in names.size():
		var a: Animation = man.anim.get_animation(names[row])
		man.anim.play(names[row], 0.0)
		for ph in phases:
			man.anim.seek(a.length * float(ph) / phases, true)
			man.anim.pause()
			for side in 2:
				# спереди (модель смотрит в -Z) и сбоку (справа)
				var dir := Vector3(0, 0, -1) if side == 0 else Vector3(1, 0, 0)
				cam.look_at_from_position(Vector3(0, 0.95, 0) + dir * 5.0, Vector3(0, 0.95, 0))
				for i in 3: await process_frame
				var img := vp.get_texture().get_image()
				img.convert(Image.FORMAT_RGB8)
				var sq := mini(img.get_width(), img.get_height())
				img = img.get_region(Rect2i((img.get_width() - sq) / 2, (img.get_height() - sq) / 2, sq, sq))
				img.resize(cell, cell)
				out.blit_rect(img, Rect2i(0, 0, cell, cell), Vector2i((ph * 2 + side) * cell, row * cell))
	out.save_png(args[0])
	quit()
