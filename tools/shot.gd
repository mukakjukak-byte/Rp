extends SceneTree
# Скриншоты игры: godot -s tools/shot.gd -- <outdir> [только_виды]
var out: String
func _init():
	process_frame.connect(_go, CONNECT_ONE_SHOT)
func _snap(name: String) -> void:
	for i in 3: await process_frame
	root.get_viewport().get_texture().get_image().save_png(out + "/" + name + ".png")
	print("shot ", name)
func _go():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	var only_views := args.size() > 1 and args[1] == "views"
	var t0 := Time.get_ticks_msec()
	var w = load("res://scenes/world.tscn").instantiate()
	root.add_child(w)
	print("world built in ", Time.get_ticks_msec() - t0, " ms")
	for i in 20: await physics_frame
	if not only_views:
		await _snap("01_spawn")
		GameInput.touch_move = Vector2(0, 1.0)
		for i in 50: await physics_frame
		await _snap("02_run")
		GameInput.touch_move = Vector2.ZERO
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.far = 2000
	cam.fov = 60
	cam.current = true
	var views := {
		"10_overview": [Vector3(-60, 170, 420), Vector3(170, 0, 170)],
		"11_plaza": [Vector3(186, 5, 160), Vector3(186, 14, 100)],
		"12_avenue": [Vector3(30, 4, 162), Vector3(150, 6, 162)],
		"13_downtown": [Vector3(150, 3, 240), Vector3(130, 14, 190)],
		"14_beach": [Vector3(318, 3.5, 120), Vector3(345, 1, 165)],
		"18_pier": [Vector3(395, 6, 185), Vector3(320, 2, 160)],
		"15_residential": [Vector3(20, 6, 20), Vector3(60, 2, 60)],
		"16_park": [Vector3(100, 4, 30), Vector3(118, 4, 56)],
		"17_port": [Vector3(250, 10, 312), Vector3(282, 2, 262)],
	}
	for k in views:
		cam.look_at_from_position(views[k][0], views[k][1])
		await _snap(k)
	quit()
