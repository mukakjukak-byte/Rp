extends SceneTree
## Снимки образца участка в игровом мире (свет, тени, обводка как в игре).
## godot --rendering-driver opengl3 --resolution 1280x800 -s tools/hq/show.gd -- <outdir> police_station|hospital
const ORIGIN := Vector3(-46, 0, 128)
func _init(): process_frame.connect(_go, CONNECT_ONE_SHOT)
func _go():
	var out := OS.get_cmdline_user_args()[0]
	var w = load("res://scenes/world.tscn").instantiate(); w.set("_q_warmup", 1e9); root.add_child(w)
	for i in 10: await physics_frame
	var holder := Node3D.new()
	root.add_child(holder)
	holder.transform = Transform3D(Basis(Vector3.UP, PI / 2), ORIGIN)
	var m: Node3D = load("res://assets/parts/%s.tscn" % OS.get_cmdline_user_args()[1]).instantiate()
	m.position.y = 0.05
	holder.add_child(m)
	# площадка из плитки вокруг участка (кроме траншеи спуска)
	var pm := StandardMaterial3D.new(); pm.albedo_color = Color(0.78, 0.75, 0.72)
	for r in [Rect2(-18, -11, 33.6, 25), Rect2(15.6, 8.7, 8.4, 5), Rect2(15.6, -11, 8.4, 4.8), Rect2(21.4, -6.2, 2.6, 14.9)]:
		var pave := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(r.size.x, 0.1, r.size.y)
		pave.mesh = bm
		pave.material_override = pm
		pave.position = Vector3(r.get_center().x, 0.0, r.get_center().y)
		holder.add_child(pave)
	# дыра в земле над спуском
	var hr: Rect2 = m.get_meta("ground_hole")
	var a := holder.transform * Vector3(hr.position.x, 0, hr.position.y)
	var b := holder.transform * Vector3(hr.end.x, 0, hr.end.y)
	RenderingServer.global_shader_parameter_set("ground_hole_0", Vector4(minf(a.x, b.x), minf(a.z, b.z), maxf(a.x, b.x), maxf(a.z, b.z)))
	Toon.convert_tree(holder)
	# персонаж у входа — для масштаба
	for p in w.find_children("*", "CharacterBody3D", true, false):
		(p as Node3D).global_position = holder.transform * Vector3(-1.2, 0.6, 12.5)
		(p as Node3D).global_rotation = Vector3(0, PI / 2 + PI, 0)
		break
	for i in 30: await physics_frame
	var cam := Camera3D.new(); root.add_child(cam); cam.far = 2000; cam.fov = 55; cam.current = true
	var views := {
		"1_front34": [Vector3(-26, 7, 32), Vector3(1, 6, 0)],
		"2_front": [Vector3(2, 4.5, 34), Vector3(2, 6.5, 0)],
		"3_right34": [Vector3(34, 8, 26), Vector3(6, 3, 0)],
		"4_back34": [Vector3(-22, 17, -27), Vector3(2, 4, 0)],
		"5_entrance": [Vector3(-5.5, 1.8, 18), Vector3(0, 4, 6)],
		"6_top": [Vector3(-30, 38, 38), Vector3(3, 2, 0)],
		"7_ramp": [Vector3(18.5, 3.2, 15.5), Vector3(18.5, -1.5, -3)],
		"8_portal": [Vector3(17.2, -1.4, 3.5), Vector3(18.6, -1.8, -6)],
	}
	for k in views:
		var v: Array = views[k]
		cam.look_at_from_position(holder.transform * v[0], holder.transform * v[1])
		for f in 4: await process_frame
		root.get_viewport().get_texture().get_image().save_png(out + "/" + k + ".png")
	quit()
