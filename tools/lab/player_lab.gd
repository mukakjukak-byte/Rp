extends SceneTree
## Полигон игрока: godot --headless --audio-driver Dummy --fixed-fps 60 -s tools/lab/player_lab.gd
var p: Player
var rig: Node3D
func _box(pos: Vector3, size: Vector3, rot := Vector3.ZERO) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = size
	cs.shape = bs; b.add_child(cs)
	b.position = pos; b.rotation = rot
	root.add_child(b)
func _init(): process_frame.connect(_go, CONNECT_ONE_SHOT)
func _place(pos: Vector3) -> void:
	p.global_position = pos; p.velocity = Vector3.ZERO
	for i in 30: await physics_frame
	print('  place ', pos, ' -> ', p.global_position.snapped(Vector3(0.01,0.01,0.01)))
func _walk(frames: int, mv: Vector2, run := false) -> void:
	GameInput.touch_move = mv
	for i in frames:
		await physics_frame
	GameInput.touch_move = Vector2.ZERO
func _go():
	for a in ["interact","move_right","move_left","move_forward","move_back","run","wave","dance","jump","horn"]:
		if not InputMap.has_action(a): InputMap.add_action(a)
	_box(Vector3(0, -0.5, 0), Vector3(400, 1, 400))
	# ступеньки поперёк дороги по +z (игрок идёт на -z — «вперёд» при yaw 0)
	var hs := [0.12, 0.2, 0.3, 0.42]
	for i in hs.size():
		_box(Vector3(i * 10.0, hs[i] * 0.5, -5), Vector3(4, hs[i], 2))
	# лестница: 8 ступеней по 0.18 x 0.3
	for k in 8:
		_box(Vector3(50, (k + 1) * 0.09, -4.15 - k * 0.3), Vector3(3, (k + 1) * 0.18, 0.3))
	_box(Vector3(50, 0.72, -8.0), Vector3(3, 1.44, 3))
	# склоны 25° и 40°
	_box(Vector3(70, 0, -10), Vector3(4, 1, 20), Vector3(deg_to_rad(25), 0, 0))
	_box(Vector3(80, 0, -10), Vector3(4, 1, 20), Vector3(deg_to_rad(40), 0, 0))
	# платформа для прыжка с края (койот)
	_box(Vector3(100, 1.0, -2), Vector3(4, 2, 4))
	var w = load("res://scripts/player/player.gd")
	p = Player.new()
	root.add_child(p)
	rig = Node3D.new(); rig.set("yaw", 0.0)
	for i in 10: await physics_frame
	# ступеньки: стоим в 2 м перед ними, идём вперёд 3 с
	for i in hs.size():
		await _place(Vector3(i * 10.0, 0.1, -1))
		var t := 0
		var passed := -1.0
		GameInput.touch_move = Vector2(0, 0.9)
		for f in 60 * 6:
			await physics_frame
			if passed < 0 and p.global_position.z < -6.5: passed = f / 60.0
		GameInput.touch_move = Vector2.ZERO
		print("ступень %.2f м шагом: %s (z %.1f, y %.2f)" % [hs[i], ("прошёл за %.1f c" % passed) if passed > 0 else "ЗАСТРЯЛ", p.global_position.z, p.global_position.y])
	# лестница
	await _place(Vector3(50, 0.1, -1))
	GameInput.touch_move = Vector2(0, 1.0)
	var maxy := 0.0
	for f in 60 * 6:
		await physics_frame
		maxy = maxf(maxy, p.global_position.y)
	GameInput.touch_move = Vector2.ZERO
	print("лестница 18 см бегом: высота %.2f (верх 1.44), z %.1f" % [maxy, p.global_position.z])
	# склоны
	for sl in [[70.0, 25], [80.0, 40]]:
		await _place(Vector3(sl[0], 0.2, 2))
		GameInput.touch_move = Vector2(0, 0.9)
		var y0 := p.global_position.y
		var spd := []
		for f in 60 * 8:
			await physics_frame
		GameInput.touch_move = Vector2.ZERO
		print("склон %d° шагом 5 c: подъём %.2f м, z %.1f" % [sl[1], p.global_position.y - y0, p.global_position.z])
	# прыжок с края: бежим и жмём прыжок через 0.08 c ПОСЛЕ края
	await _place(Vector3(100, 2.1, -0.5))
	GameInput.touch_move = Vector2(0, 1.0)
	var jumped := false
	var left_edge := -1
	var maxy2 := 0.0
	for f in 60 * 2:
		await physics_frame
		if left_edge < 0 and p.global_position.z < -4.0: left_edge = f
		if left_edge >= 0 and f == left_edge + 5: GameInput.jump_requested = true
		maxy2 = maxf(maxy2, p.global_position.y)
	GameInput.touch_move = Vector2.ZERO
	print("прыжок через 0.08 с после края: макс. высота %.2f (край 2.0; без прыжка ≈2.0)" % maxy2)
	# буфер прыжка: жмём за 0.1 с до приземления
	await _place(Vector3(0, 0.1, 30))
	GameInput.jump_requested = true
	await physics_frame
	var land_f := -1
	var second := false
	for f in 60 * 2:
		await physics_frame
		if p.velocity.y < -3.0 and p.global_position.y < 0.45 and not second:
			GameInput.jump_requested = true; second = true
		if second and p.velocity.y > 3.0: land_f = f
	print("буфер прыжка (нажали до касания): повторный прыжок %s" % ("ДА" if land_f > 0 else "нет"))
	# разворот на бегу: сколько до полной скорости назад
	await _place(Vector3(0, 0.1, 60))
	GameInput.touch_move = Vector2(0, 1.0)
	for f in 90: await physics_frame
	GameInput.touch_move = Vector2(0, -1.0)
	var tt := -1.0
	for f in 120:
		await physics_frame
		if tt < 0 and p.velocity.z > 5.5: tt = f / 60.0
	GameInput.touch_move = Vector2.ZERO
	print("разворот на бегу 180°: до полной скорости %.2f c" % tt)
	quit()
