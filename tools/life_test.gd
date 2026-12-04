extends SceneTree
## Проверка «живости»: толкает ли игрок предметы, играются ли idle-вариации, смотрит ли голова в камеру.
## godot -s tools/life_test.gd -- <outdir>
var out: String
func _init():
	process_frame.connect(_go, CONNECT_ONE_SHOT)

func _snap(name: String) -> void:
	for i in 2: await process_frame
	root.get_viewport().get_texture().get_image().save_png(out + "/" + name + ".png")

func _go():
	create_timer(900.0).timeout.connect(quit)
	out = OS.get_cmdline_user_args()[0]
	var w = load("res://scenes/world.tscn").instantiate()
	w.set("_q_warmup", 1e9)
	root.add_child(w)
	for i in 10: await physics_frame
	var player: Player = w.get_node("Player")
	var rig: CameraRig = w.get_node("CameraRig")
	var props: PhysicsProps = w.get_node("PhysicsProps")
	for key in ["beachball", "ball", "neon_Can", "cone", "carto_crate_03", "mega_trashcontainer02_245"]:
		var rb: RigidBody3D = null
		for b in props.get_children():
			if String(b.name).begins_with(key):
				rb = b
				break
		if rb == null:
			print("нет предмета ", key); continue
		var start := rb.global_position
		var dir := Vector3(1, 0, 0.3).normalized()
		player.global_position = start - dir * 3.0 + Vector3(0, 0.1, 0)
		player.velocity = Vector3.ZERO
		rig.yaw = atan2(-dir.x, -dir.z)
		rig.snap()
		GameInput.run_toggle = true
		GameInput.touch_move = Vector2(0, 1)
		var vmin := 0.0
		var p0 := player.global_position
		for i in 45:
			await physics_frame
			if i == 25: p0 = player.global_position
		vmin = Vector2(player.global_position.x - p0.x, player.global_position.z - p0.z).length() / (19.0 / 60.0)
		GameInput.touch_move = Vector2.ZERO
		GameInput.run_toggle = false
		for i in 60: await physics_frame
		print("%s: сдвинулся на %.2f м, макс. высота %.2f, наклон %.0f°, средняя скорость игрока в конце толчка %.1f" % [key, rb.global_position.distance_to(start), rb.global_position.y - start.y, rad_to_deg(rb.global_basis.y.angle_to(Vector3.UP)), vmin])
		await _snap("push_" + key)
	# стоим: логируем анимации
	player.global_position = player.spawn_point
	player.velocity = Vector3.ZERO
	rig.yaw = 0.0
	var seen := {}
	var t := 0.0
	var shots := 0
	while t < 40.0:
		await physics_frame
		t += 1.0 / 60.0
		var c := player.model.current()
		if not seen.has(c):
			seen[c] = t
			print("%.1f с: %s" % [t, c])
			if c.begins_with("idle_") and shots < 3:
				shots += 1
				for i in 50: await physics_frame
				t += 50.0 / 60.0
				await _snap("idle_%d_%s" % [shots, c])
	# камера спереди: голова должна смотреть в камеру
	rig.yaw = player.model.rotation.y + PI
	for i in 60: await physics_frame
	await _snap("look_front")
	rig.yaw = player.model.rotation.y + 1.0
	for i in 60: await physics_frame
	await _snap("look_side")
	quit()
