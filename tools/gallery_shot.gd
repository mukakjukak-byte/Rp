extends SceneTree
## Снимки зданий галереи в игровом виде (см. tools/gallery.gd). Человек 1.73 м у фасада — для масштаба.
func _init(): process_frame.connect(_go, CONNECT_ONE_SHOT)
func _go():
	var args := OS.get_cmdline_user_args()
	var only := args[1].split(",") if args.size() > 1 else PackedStringArray()
	var w = load("res://scenes/world.tscn").instantiate()
	w.set("_q_warmup", 1e9)
	root.add_child(w)
	for i in 10: await physics_frame
	var p: Node3D = w.get_node("Player")
	p.process_mode = Node.PROCESS_MODE_DISABLED
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	cam.fov = 60.0
	var man := CharacterModel.new()
	root.add_child(man)
	for line in FileAccess.get_file_as_string("res://gallery/gallery.txt").split("\n"):
		var a := line.split("|")
		if a.size() < 5 or (not only.is_empty() and not a[0] in only):
			continue
		var cx := float(a[1]); var z := float(a[2]); var sx := float(a[3]); var sy := float(a[4])
		man.position = Vector3(cx + minf(sx * 0.3, 3.0), 0, z + 1.2)
		var d := clampf(maxf(sx, sy * 0.7) * 1.05, 9.0, 40.0)
		cam.position = Vector3(cx - d * 0.25, 1.7, z + d)
		cam.look_at(Vector3(cx, minf(sy * 0.4, 8.0), z))
		for i in 6: await process_frame
		var img := root.get_viewport().get_texture().get_image()
		img.save_jpg("%s/%s.jpg" % [args[0], a[0]], 0.85)
	quit()
