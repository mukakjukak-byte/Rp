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
		"10_overview": [Vector3(-90, 210, 560), Vector3(200, 0, 190)],
		"11_plaza": [Vector3(228, 4, 186), Vector3(228, 26, 120)],
		"12_avenue": [Vector3(20, 4, 186), Vector3(170, 8, 186)],
		"13_mainstreet": [Vector3(186, 4, 368), Vector3(186, 12, 200)],
		"14_downtown": [Vector3(150, 3, 270), Vector3(130, 32, 230)],
		"15_beach": [Vector3(362, 4, 140), Vector3(392, 1, 186)],
		"16_pier": [Vector3(450, 9, 220), Vector3(370, 6, 180)],
		"17_residential": [Vector3(14, 9, 14), Vector3(60, 3, 60)],
		"18_park": [Vector3(104, 5, 104), Vector3(144, 6, 60)],
		"19_port": [Vector3(270, 14, 365), Vector3(312, 2, 312)],
	}
	for k in views:
		cam.look_at_from_position(views[k][0], views[k][1])
		await _snap(k)
	quit()
