extends SceneTree
## Снимки госзданий уже в городе (склеенный город, как в игре) + проверка, что по спуску можно ходить.
## godot --rendering-driver opengl3 --resolution 1280x800 -s tools/hq/city_shot.gd -- <outdir>
## Положение = tools/city_layout.py HQ(): центр квартала по x минус 3.255, z = низ квартала - 0.5 - 10.695.
const SC := 0.93
func _hq(bx: int, bz: int) -> Vector3:
	return Vector3(24 + bx * 48 + 18 - 3.255, 0, 24 + bz * 48 + 36 - 0.5 - 11.5 * SC)
func _init(): process_frame.connect(_go, CONNECT_ONE_SHOT)
func _go():
	var out := OS.get_cmdline_user_args()[0]
	var HQ := {"police": _hq(4, 1), "usb": _hq(4, 2), "hospital": _hq(4, 3)}
	var w = load("res://scenes/world.tscn").instantiate(); w.set("_q_warmup", 1e9); root.add_child(w)
	for i in 10: await physics_frame
	var pl: Node3D = w.find_children("*", "CharacterBody3D", true, false)[0]
	for k in HQ:
		var o: Vector3 = HQ[k]
		pl.global_position = o + Vector3(18.5, 0.5, -4.5) * SC
		for i in 90: await physics_frame
		print("%s: игрок внизу у ворот парковки y = %.2f (низ ~ %.2f)" % [k, pl.global_position.y, -3.2 * SC])
	pl.global_position = HQ["usb"] + Vector3(-2, 0.8, 13.5) * SC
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
	views.append(["gov_quarter", HQ["usb"] + Vector3(-70, 75, 40), HQ["usb"] + Vector3(5, 0, 0)])
	for v in views:
		cam.look_at_from_position(v[1], v[2])
		for f in 6: await process_frame
		root.get_viewport().get_texture().get_image().save_png(out + "/" + v[0] + ".png")
	quit()
