extends SceneTree
# Скриншоты игры: godot -s tools/shot.gd -- <outdir>
var out: String
func _init():
	process_frame.connect(_go, CONNECT_ONE_SHOT)
func _snap(name: String) -> void:
	await process_frame
	await process_frame
	root.get_viewport().get_texture().get_image().save_png(out + "/" + name + ".png")
	print("shot ", name)
func _go():
	out = OS.get_cmdline_user_args()[0]
	var t0 := Time.get_ticks_msec()
	var w = load("res://scenes/world.tscn").instantiate()
	root.add_child(w)
	print("world built in ", Time.get_ticks_msec() - t0, " ms")
	for i in 30: await physics_frame
	await _snap("01_spawn")
	var rig = w.rig
	var p = w.player
	# идём вперёд пешком
	GameInput.touch_move = Vector2(0, 0.6)
	for i in 50: await physics_frame
	await _snap("02_walk")
	# бег вправо-вперёд
	GameInput.touch_move = Vector2(0.0, 1.0)
	rig.yaw = PI * 0.5
	for i in 40: await physics_frame
	await _snap("03_run")
	GameInput.jump_requested = true
	for i in 12: await physics_frame
	await _snap("04_jump")
	GameInput.touch_move = Vector2.ZERO
	for i in 60: await physics_frame
	# вид сверху на город
	rig.pitch = -1.2
	rig.distance = 9.0
	for i in 30: await process_frame
	await _snap("05_high")
	print("player pos ", p.global_position)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.far = 1500
	cam.look_at_from_position(Vector3(190, 150, 190), Vector3(0, 0, 0))
	cam.current = true
	await _snap("06_overview")
	cam.look_at_from_position(Vector3(-40, 20, 60), Vector3(0, 6, 0))
	await _snap("07_street")
	cam.look_at_from_position(Vector3(-60, 1.7, -112), Vector3(-60, 6, -60))
	await _snap("08_ground")
	quit()
