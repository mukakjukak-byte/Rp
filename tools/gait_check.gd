extends SceneTree
## Проверка походки: модель «едет» вперёд с естественной скоростью цикла, считаем, как стопы
## ведут себя относительно земли: проскальзывание опорной стопы, проникание в землю, подъём носка.
## godot --headless -s tools/gait_check.gd -- walk,jog,run
func _init():
	process_frame.connect(_go, CONNECT_ONE_SHOT)

func _go():
	var names: PackedStringArray = OS.get_cmdline_user_args()[0].split(",")
	var man := CharacterModel.new()
	root.add_child(man)
	await process_frame
	var sk: Skeleton3D = man.find_children("*", "Skeleton3D", true, false)[0]
	var model: Node3D = sk.get_parent()
	while model.get_parent() != man:
		model = model.get_parent()
	var gs := {"walk": CharAnims.WALK, "walk_slow": CharAnims.WALK_SLOW, "jog": CharAnims.JOG, "run": CharAnims.RUN}
	var heel := {"l": sk.find_bone("CC_Base_L_Foot_06"), "r": sk.find_bone("CC_Base_R_Foot_022")}
	var toe := {"l": sk.find_bone("CC_Base_L_ToeBase_08"), "r": sk.find_bone("CC_Base_R_ToeBase_023")}
	for nm in names:
		var a: Animation = man.anim.get_animation(nm)
		var v: float = CharAnims.natural_speed(gs[nm]) if gs.has(nm) else 0.0
		man.anim.play(nm, 0.0)
		var n := 120
		var prev := {}
		var slide := 0.0
		var slide_n := 0
		var max_slide := 0.0
		var pen := 0.0
		var swing_min := 9.0
		var hip_min := 9.0
		var hip_max := -9.0
		for i in n + 1:
			var t := a.length * float(i) / n
			man.anim.seek(t, true)
			man.anim.pause()
			var hipy := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("CC_Base_Hip_02"))).origin.y
			hip_min = minf(hip_min, hipy); hip_max = maxf(hip_max, hipy)
			for s in ["l", "r"]:
				# модель смотрит в -Z мира; едет вперёд со скоростью v
				var off := Vector3(0, 0, -v * t)
				var ank := (sk.global_transform * sk.get_bone_global_pose(heel[s])).origin + off
				var tb := (sk.global_transform * sk.get_bone_global_pose(toe[s])).origin + off
				var low := minf(ank.y - 0.052, tb.y - 0.025)    # низ стопы ≈ земля
				pen = minf(pen, low)
				if prev.has(s) and i > 0:
					var p: Array = prev[s]
					if low < 0.012 and p[2] < 0.012:
						# опора: двигаться должна та точка, вокруг которой перекат — берём медленнейшую
						var d := minf(Vector2(ank.x - p[0].x, ank.z - p[0].z).length(), Vector2(tb.x - p[1].x, tb.z - p[1].z).length())
						var sp := d / (a.length / n)
						slide += sp; slide_n += 1
						max_slide = maxf(max_slide, sp)
					elif low > 0.03:
						swing_min = minf(swing_min, low)
				prev[s] = [ank, tb, low]
		print("%-10s v=%.2f м/с  скольжение ср %.3f макс %.3f м/с (кадров опоры %d)  проникание %.3f м  таз %.3f..%.3f" % [nm, v, slide / maxf(slide_n, 1), max_slide, slide_n, pen, hip_min, hip_max])
	quit()
