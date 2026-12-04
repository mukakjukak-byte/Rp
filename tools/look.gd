extends SceneTree
## Быстрая проверка картинки: 4 вида в одном листе (для настройки цвета, теней, обводки).
## godot --rendering-driver opengl3 --resolution 960x540 -s tools/look.gd -- <out.png>
const VIEWS := [
	[Vector3(162, 2.2, 158.5), Vector3(162, 1.0, 152.0)],   # игрок крупно (спавн)
	[Vector3(162, 3.2, 158), Vector3(162, 2, 132)],
	[Vector3(146, 4, 150), Vector3(137, 0.5, 139)],
	[Vector3(-60, 150, 420), Vector3(160, 0, 160)],
]
func _init(): process_frame.connect(_go, CONNECT_ONE_SHOT)
func _go():
	create_timer(600).timeout.connect(quit)
	var w = load("res://scenes/world.tscn").instantiate(); w.set("_q_warmup", 1e9); root.add_child(w)
	for i in 20: await physics_frame
	var cam := Camera3D.new(); root.add_child(cam); cam.far = 2000; cam.fov = 60; cam.current = true
	var vs := root.get_viewport().get_visible_rect().size
	var out := Image.create(int(vs.x), int(vs.y), false, Image.FORMAT_RGB8)
	for i in VIEWS.size():
		cam.look_at_from_position(VIEWS[i][0], VIEWS[i][1])
		for k in 3: await process_frame
		var img := root.get_viewport().get_texture().get_image(); img.convert(Image.FORMAT_RGB8)
		img.resize(int(vs.x / 2), int(vs.y / 2), Image.INTERPOLATE_BILINEAR)
		out.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i((i % 2) * int(vs.x / 2), (i / 2) * int(vs.y / 2)))
	out.save_png(OS.get_cmdline_user_args()[0])
	quit()
