extends SceneTree
## Вокзал в городе (квартал (2,4), фасадом на север). godot ... -s tools/station/city_shot.gd -- <outdir>
const C := Vector3(138, 0, 234)
func _init(): process_frame.connect(_go, CONNECT_ONE_SHOT)
func _go():
	var out := OS.get_cmdline_user_args()[0]
	var w = load("res://scenes/world.tscn").instantiate(); w.set("_q_warmup", 1e9); root.add_child(w)
	for i in 10: await physics_frame
	var xf := Transform3D(Basis(Vector3.UP, PI), C)
	var pl: Node3D = w.find_children("*", "CharacterBody3D", true, false)[0]
	pl.global_position = xf * Vector3(-1.5, 0.8, 12.0)
	for i in 30: await physics_frame
	var cam := Camera3D.new(); root.add_child(cam); cam.far = 2000; cam.fov = 55; cam.current = true
	for v in [["street", Vector3(-12, 2.3, 26), Vector3(0, 7, 0)], ["air", Vector3(-38, 40, 48), Vector3(0, 0, -2)], ["back", Vector3(20, 6, -28), Vector3(0, 3, -12)]]:
		cam.look_at_from_position(xf * v[1], xf * v[2])
		for f in 6: await process_frame
		root.get_viewport().get_texture().get_image().save_png(out + "/station_" + v[0] + ".png")
	quit()
