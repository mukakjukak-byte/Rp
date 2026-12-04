extends SceneTree
## Снимки вилл ОПГ уже в городе (склеенный город, как в игре).
## godot --rendering-driver opengl3 --resolution 1280x800 -s tools/villa/city_shot.gd -- <outdir>
const V := {"villa_1": [Vector3(42, 0, 42), 0.0], "villa_2": [Vector3(282, 0, 138), -PI / 2], "villa_3": [Vector3(90, 0, 282), PI]}
func _init(): process_frame.connect(_go, CONNECT_ONE_SHOT)
func _go():
	var out := OS.get_cmdline_user_args()[0]
	var w = load("res://scenes/world.tscn").instantiate(); w.set("_q_warmup", 1e9); root.add_child(w)
	for i in 10: await physics_frame
	var pl: Node3D = w.find_children("*", "CharacterBody3D", true, false)[0]
	var cam := Camera3D.new(); root.add_child(cam); cam.far = 3000; cam.fov = 55; cam.current = true
	for k in V:
		var xf := Transform3D(Basis(Vector3.UP, V[k][1]), V[k][0])
		pl.global_position = xf * Vector3(0.5, 0.5, 21.0)
		for i in 20: await physics_frame
		for v in [["street", Vector3(-9, 2.4, 27), Vector3(1, 4, 0)], ["air", Vector3(-30, 30, 48), Vector3(0, 0, 0)]]:
			cam.look_at_from_position(xf * v[1], xf * v[2])
			for f in 6: await process_frame
			root.get_viewport().get_texture().get_image().save_png(out + "/" + k + "_" + v[0] + ".png")
	cam.look_at_from_position(Vector3(160, 330, 420), Vector3(160, 0, 160))
	for f in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png(out + "/0_city.png")
	quit()
