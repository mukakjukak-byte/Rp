extends SceneTree
# Скриншоты игры: godot -s tools/shot.gd -- <outdir> [только_виды]
var out: String
func _init():
	process_frame.connect(_go, CONNECT_ONE_SHOT)
func _snap(name: String) -> void:
	for i in 3: await process_frame
	root.get_viewport().get_texture().get_image().save_png(out + "/" + name + ".png")
	print("shot %s  draw calls: %d  objects: %d  prims: %d" % [name,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
func _go():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	var only_views := args.size() > 1 and args[1] == "views"
	var t0 := Time.get_ticks_msec()
	var w = load("res://scenes/world.tscn").instantiate()
	w.set("_q_warmup", 1e9)   # автокачество выключено: снимки в полном качестве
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
		"10_overview": [Vector3(-60, 150, 420), Vector3(160, 0, 160)],
		"11_plaza": [Vector3(162, 2.5, 155), Vector3(162, 16, 125)],
		"12_avenue": [Vector3(14, 2.5, 162), Vector3(150, 4, 162)],
		"13_mainstreet": [Vector3(162, 2.5, 318), Vector3(162, 5, 200)],
		"14_downtown": [Vector3(60, 2.5, 210), Vector3(200, 16, 190)],
		"15_beach": [Vector3(314, 3, 120), Vector3(340, 1, 162)],
		"16_pier": [Vector3(400, 8, 190), Vector3(326, 5, 160)],
		"17_residential": [Vector3(18, 2.5, 66), Vector3(110, 3, 66)],
		"18_park": [Vector3(117, 3, 63), Vector3(138, 7, 42)],
		"19_port": [Vector3(250, 14, 318), Vector3(290, 2, 270)],
		"20_fountain": [Vector3(146, 4, 150), Vector3(137, 0.5, 139)],
		"21_corner": [Vector3(66, 2.5, 114), Vector3(90, 6, 78)],
		"22_hotels": [Vector3(300, 3, 118), Vector3(270, 8, 86)],
		"23_wall_close": [Vector3(68, 4.5, 105.3), Vector3(72.5, 4.5, 105.3)],
		"24_cottages": [Vector3(16, 3, 16), Vector3(50, 3, 34)],
		"25_towers": [Vector3(166, 2.5, 216), Vector3(138, 18, 186)],
		"26_shops": [Vector3(258, 2.5, 214), Vector3(282, 5, 192)],
		"27_playground": [Vector3(90, 16, 168), Vector3(90, 0, 140)],
		"28_cars": [Vector3(66, 1.8, 92), Vector3(66, 1.2, 60)],
		"29_oldtown": [Vector3(138, 3, 150), Vector3(138, 7, 100)],
		"30_seafront": [Vector3(306, 2.5, 166), Vector3(284, 4, 136)],
		"31_suburb": [Vector3(66, 3, 18), Vector3(92, 3, 42)],
		"32_shopping": [Vector3(66, 2.5, 210), Vector3(92, 4, 234)],
		"33_offices": [Vector3(18, 2.5, 162), Vector3(44, 10, 188)],
		"34_brick": [Vector3(210, 2.5, 18), Vector3(236, 4, 42)],
		"35_gov": [Vector3(210, 2.5, 66), Vector3(236, 4, 92)],
		"36_bridge_beach": [Vector3(322, 2.2, 214), Vector3(430, 12, 262)],
		"37_bridge_aerial": [Vector3(360, 70, 170), Vector3(540, 0, 262)],
		"38_bridge_deck": [Vector3(392, 9.7, 255.2), Vector3(470, 12, 255.5)],
		"39_island": [Vector3(640, 150, 90), Vector3(790, 0, 250)],
		"40_bridge_entry": [Vector3(262, 2.5, 255.5), Vector3(340, 5, 258)],
		"41_village": [Vector3(640, 3.2, 254), Vector3(760, 3, 258)],
		"42_farm": [Vector3(760, 22, 240), Vector3(800, 4, 170)],
		"43_barn": [Vector3(780, 3.0, 205), Vector3(798, 7, 160)],
		"44_houses": [Vector3(700, 3.5, 247), Vector3(678, 4, 226)],
		"48_house_front": [Vector3(689, 2.4, 257.5), Vector3(692, 3.0, 242)],
		"49_yard": [Vector3(678, 9, 263), Vector3(692, 0.5, 284)],
		"45_pond": [Vector3(784, 7, 300), Vector3(800, 1, 335)],
		"46_cows": [Vector3(748, 4, 185), Vector3(715, 1, 150)],
		"47_square": [Vector3(790, 3, 250), Vector3(760, 3, 268)],
	}
	var pick: PackedStringArray = args[2].split(",") if args.size() > 2 else PackedStringArray()
	for k in views:
		if not pick.is_empty() and not String(k).left(2) in pick:
			continue
		cam.look_at_from_position(views[k][0], views[k][1])
		await _snap(k)
	quit()
