extends SceneTree
## Снимки госзданий уже в городе (склеенный город, как в игре) + проверка, что по спуску можно ходить.
## godot --rendering-driver opengl3 --resolution 1280x800 -s tools/hq/city_shot.gd -- <outdir>
const HQ := {"police": Vector3(230.745, 0, 96.805), "hospital": Vector3(230.745, 0, 192.805)}
const SC := 0.93
func _init(): process_frame.connect(_go, CONNECT_ONE_SHOT)
func _go():
	var out := OS.get_cmdline_user_args()[0]
	var w = load("res://scenes/world.tscn").instantiate(); w.set("_q_warmup", 1e9); root.add_child(w)
	for i in 10: await physics_frame
	var pl: Node3D = w.find_children("*", "CharacterBody3D", true, false)[0]
	# игрок на середине спуска полиции: должен стоять на пандусе (ниже земли), а не провалиться
	var o: Vector3 = HQ["police"]
	pl.global_position = o + Vector3(18.5, 0.5, 2.0) * SC
	for i in 90: await physics_frame
	print("игрок на спуске: y = %.2f (пандус тут ~ %.2f)" % [pl.global_position.y, -3.2 * (8.5 - 2.0) / 9.5 * SC])
	pl.global_position = o + Vector3(18.5, 0.5, -4.5) * SC
	for i in 90: await physics_frame
	print("игрок внизу у ворот: y = %.2f (низ ~ %.2f)" % [pl.global_position.y, -3.2 * SC])
	pl.global_position = o + Vector3(-2, 0.8, 13.5) * SC
	pl.global_rotation = Vector3(0, PI, 0)
	for i in 30: await physics_frame
	var cam := Camera3D.new(); root.add_child(cam); cam.far = 2000; cam.fov = 55; cam.current = true
	var views := []
	for k in HQ:
		var c: Vector3 = HQ[k]
		views.append([k + "_1_street", c + Vector3(-15, 2.2, 17), c + Vector3(1, 6.5, 0)])
		views.append([k + "_0_street", c + Vector3(16, 2.2, 17.5), c + Vector3(-2, 6, 0)])
		views.append([k + "_2_ramp", c + Vector3(17, 3.5, 17), c + Vector3(17, -1.2, -2)])
		views.append([k + "_3_air", c + Vector3(-35, 40, 55), c + Vector3(3, 0, 0)])
	views.append(["police_4_down", o + Vector3(17.2, -1.0, 3.0) * SC, o + Vector3(17.5, -1.8, -6) * SC])
	for v in views:
		cam.look_at_from_position(v[1], v[2])
		for f in 6: await process_frame
		root.get_viewport().get_texture().get_image().save_png(out + "/" + v[0] + ".png")
	quit()
