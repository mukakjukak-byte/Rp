extends SceneTree
## Персонаж в игре идёт/бежит по полу с разной скоростью: меряем проскальзывание стоп в мире.
## godot --headless -s tools/gait_game.gd
func _init():
	process_frame.connect(_go, CONNECT_ONE_SHOT)

func _go():
	var floor_b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new(); bx.size = Vector3(400, 1, 400)
	cs.shape = bx; cs.position.y = -0.5
	floor_b.add_child(cs); root.add_child(floor_b)
	var p := Player.new()
	root.add_child(p)
	await physics_frame
	var sk: Skeleton3D = p.find_children("*", "Skeleton3D", true, false)[0]
	var feet := [sk.find_bone("CC_Base_L_Foot_06"), sk.find_bone("CC_Base_R_Foot_022")]
	var toes := [sk.find_bone("CC_Base_L_ToeBase_08"), sk.find_bone("CC_Base_R_ToeBase_023")]
	var tests := [["медленно", 0.4, false], ["шагом", 0.75, false], ["быстрым шагом", 0.9, false], ["трусцой", 0.6, true], ["бегом", 1.0, true], ["разгон-торможение", -1.0, true]]
	for tc in tests:
		GameInput.run_toggle = tc[2]
		GameInput.touch_move = Vector2(0, absf(tc[1]))
		var prev := {}
		var slide := 0.0
		var n := 0
		var mx := 0.0
		var spd := 0.0
		var anims := {}
		for f in 240:
			if tc[1] < 0.0:
				GameInput.touch_move = Vector2(0, 1.0 if (f / 60) % 2 == 0 else 0.35)
			await physics_frame
			await process_frame
			if f < 60:
				continue
			anims[p.model.current()] = true
			spd += Vector2(p.velocity.x, p.velocity.z).length()
			for i in 2:
				var a := (sk.global_transform * sk.get_bone_global_pose(feet[i])).origin
				var t := (sk.global_transform * sk.get_bone_global_pose(toes[i])).origin
				var low := minf(a.y - 0.052, t.y - 0.025) - p.global_position.y
				if prev.has(i):
					var q: Array = prev[i]
					if low < 0.012 and q[2] < 0.012:
						var d := minf(Vector2(a.x - q[0].x, a.z - q[0].z).length(), Vector2(t.x - q[1].x, t.z - q[1].z).length()) * 60.0
						slide += d; n += 1; mx = maxf(mx, d)
				prev[i] = [a, t, low]
		print("%-18s скорость %.2f  анимации %s  скольжение ср %.3f макс %.3f м/с" % [tc[0], spd / 180.0, anims.keys(), slide / maxf(n, 1), mx])
	GameInput.touch_move = Vector2.ZERO
	GameInput.run_toggle = false
	for f in 60: await physics_frame
	print("стоп: ", p.model.current(), " усталость ", p.get("_exertion"))
	quit()
