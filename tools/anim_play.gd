extends SceneTree
## Снимки персонажа в игре (камера сбоку, клетчатый пол): сценарий движения → лист кадров.
## xvfb-run godot --rendering-driver opengl3 --fixed-fps 60 -s tools/anim_play.gd -- out.png
func _init():
	process_frame.connect(_go, CONNECT_ONE_SHOT)

func _go():
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.75, 0.85, 1.0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.7, 0.75)
	var we := WorldEnvironment.new(); we.environment = e; root.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 40, 0); sun.shadow_enabled = true; root.add_child(sun)
	var floor_b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new(); bx.size = Vector3(400, 1, 400)
	cs.shape = bx; cs.position.y = -0.5
	floor_b.add_child(cs); root.add_child(floor_b)
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(400, 400)
	mi.mesh = pm
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			img.set_pixel(x, y, Color(0.55, 0.62, 0.5) if ((x / 32) + (y / 32)) % 2 == 0 else Color(0.62, 0.7, 0.56))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.uv1_scale = Vector3(400, 400, 1)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mi.material_override = mat
	root.add_child(mi)
	var p := Player.new()
	root.add_child(p)
	var cam := Camera3D.new(); root.add_child(cam); cam.current = true; cam.fov = 40
	await physics_frame
	# сценарий: [кадр, джойстик y, бег, прыжок]
	var script := [[0, 0.7, false], [60, 1.0, true], [170, 0.0, false], [300, 0.0, false]]
	var shots := [20, 40, 70, 90, 110, 130, 172, 176, 180, 186, 194, 205, 240, 270, 300, 330, 345, 352, 360, 372, 385, 400, 415, 430]
	var cell := 320
	var out := Image.create(cell * 6, cell * 4, false, Image.FORMAT_RGB8)
	var k := 0
	for f in 440:
		for sc in script:
			if f == sc[0]:
				GameInput.touch_move = Vector2(0, sc[1])
				GameInput.run_toggle = sc[2]
		if f == 330:
			GameInput.jump_requested = true
		await physics_frame
		await process_frame
		var c := p.global_position + Vector3(0, 0.95, 0)
		cam.look_at_from_position(c + Vector3(4.2, 0.4, 0), c)
		if f in shots:
			await process_frame
			var im := root.get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			var sq := mini(im.get_width(), im.get_height())
			im = im.get_region(Rect2i((im.get_width() - sq) / 2, (im.get_height() - sq) / 2, sq, sq))
			im.resize(cell, cell)
			out.blit_rect(im, Rect2i(0, 0, cell, cell), Vector2i((k % 6) * cell, (k / 6) * cell))
			print("кадр ", f, " ", p.model.current(), " v=", snappedf(Vector2(p.velocity.x, p.velocity.z).length(), 0.01))
			k += 1
	out.save_png(OS.get_cmdline_user_args()[0])
	quit()
