extends SceneTree
## Баг «персонаж пропадает, когда стоит»: стоим 60 с, каждый кадр проверяем кости (NaN, нулевой масштаб,
## улёт далеко от тела) и попадает ли модель в кадр.
## godot --rendering-driver opengl3 -s tools/idle_watch.gd
func _init(): process_frame.connect(_go, CONNECT_ONE_SHOT)
func _go():
	create_timer(300).timeout.connect(quit)
	var w = load("res://scenes/world.tscn").instantiate(); w.set("_q_warmup", 1e9); root.add_child(w)
	for i in 20: await physics_frame
	var p: Player = w.get_node("Player")
	var sk: Skeleton3D = p.model.find_children("*", "Skeleton3D", true, false)[0]
	var mi: MeshInstance3D = p.model.find_children("*", "MeshInstance3D", true, false)[0]
	var bad := 0
	var last := ""
	var hips := sk.find_bone("CC_Base_Hip")
	for f in 3600:
		await process_frame
		var cur := p.model.current()
		if cur != last:
			print("%.1f с: %s" % [f / 60.0, cur]); last = cur
		for b in sk.get_bone_count():
			var g := sk.global_transform * sk.get_bone_global_pose(b)
			var ok := g.origin.is_finite() and g.basis.is_finite() and absf(g.basis.determinant()) > 1e-12 \
				and g.origin.distance_to(p.global_position) < 3.0
			if not ok:
				bad += 1
				if bad < 15:
					print("  кадр %d (%s): кость %s = %s" % [f, cur, sk.get_bone_name(b), g])
				break
		var aabb := mi.global_transform * mi.get_aabb()
		if not aabb.has_point(p.global_position + Vector3(0, 1, 0)):
			bad += 1
			if bad < 15: print("  кадр %d: AABB меша не содержит тело: %s" % [f, aabb])
		if not mi.is_visible_in_tree():
			bad += 1
			if bad < 15: print("  кадр %d: меш скрыт" % f)
	print("плохих кадров стоя: ", bad)
	# все анимации подряд, шаг 1/240 с: таз и кости не должны улетать
	var ap: AnimationPlayer = p.model.anim
	p.set_physics_process(false)
	p.model.look.weight = 0.0
	for an in ap.get_animation_list():
		var a := ap.get_animation(an)
		ap.play(an, 0.0)
		var worst := 0.0
		var t := 0.0
		while t <= a.length * 2.0:
			ap.seek(fmod(t, a.length) if a.loop_mode != Animation.LOOP_NONE else minf(t, a.length), true)
			for b in sk.get_bone_count():
				var g := sk.global_transform * sk.get_bone_global_pose(b)
				worst = maxf(worst, g.origin.distance_to(p.global_position) if g.origin.is_finite() else 1e9)
			t += 1.0 / 240.0
		print("%-14s макс. удаление кости от игрока %.2f м %s" % [an, worst, "ОШИБКА" if worst > 2.5 else "ок"])
	quit()
