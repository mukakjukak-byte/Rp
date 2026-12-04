extends SceneTree
## Игрок поднимается по лестнице на цоколь здания (пандус в коллизии) и не застревает.
## godot --headless -s tools/steps_test.gd
func _init(): process_frame.connect(_go, CONNECT_ONE_SHOT)
func _go():
	create_timer(300).timeout.connect(quit)
	var src: Node = load("res://scenes/city/city.tscn").instantiate()
	var marks := []
	for n in src.get_node("Props").get_children():
		if String(n.name).begins_with("steps_") and marks.size() < 6:
			marks.append((n as Node3D).transform)
	src.free()
	var w = load("res://scenes/world.tscn").instantiate(); root.add_child(w)
	for i in 10: await physics_frame
	var p: Player = w.get_node("Player")
	var rig: CameraRig = w.get_node("CameraRig")
	var ok := 0
	for xf in marks:
		var fwd: Vector3 = xf.basis.z.normalized()           # от здания к улице
		p.global_position = xf.origin + fwd * 2.5 + Vector3(0, 0.05, 0)
		p.velocity = Vector3.ZERO
		rig.yaw = atan2(fwd.x, fwd.z)                          # камера смотрит на здание
		GameInput.touch_move = Vector2(0, 0.6)
		var maxy := 0.0
		for i in 120:
			await physics_frame
			maxy = maxf(maxy, p.global_position.y)
		GameInput.touch_move = Vector2.ZERO
		print("лестница %s: поднялся до %.2f м" % [xf.origin.snapped(Vector3.ONE * 0.1), maxy])
		if maxy > 0.2: ok += 1   # у стены капсула (r 0.32) стоит на верху пандуса
	print("поднялся на %d из %d" % [ok, marks.size()])
	quit()
