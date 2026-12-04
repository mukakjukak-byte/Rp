extends SceneTree
## Снимки виллы в игровом мире (свет, тени, обводка как в игре).
## godot --rendering-driver opengl3 --resolution 1280x800 -s tools/villa/show.gd -- <outdir>
const ORIGIN := Vector3(-46, 0, 128)
func _init(): process_frame.connect(_go, CONNECT_ONE_SHOT)
func _go():
	var out := OS.get_cmdline_user_args()[0]
	var w = load("res://scenes/world.tscn").instantiate(); w.set("_q_warmup", 1e9); root.add_child(w)
	for i in 10: await physics_frame
	var holder := Node3D.new()
	root.add_child(holder)
	holder.transform = Transform3D(Basis(Vector3.UP, PI / 2), ORIGIN)
	var m: Node3D = load("res://assets/parts/%s.tscn" % (OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else "villa_1")).instantiate()
	holder.add_child(m)
	Toon.convert_tree(holder)
	for p in w.find_children("*", "CharacterBody3D", true, false):
		(p as Node3D).global_position = holder.transform * Vector3(-1.0, 0.8, 4.0)
		(p as Node3D).global_rotation = Vector3(0, PI / 2 + PI, 0)
		break
	for i in 30: await physics_frame
	var cam := Camera3D.new(); root.add_child(cam); cam.far = 2000; cam.fov = 70; cam.current = true
	var views := {
		"7_bug_right": [Vector3(8.5, 2.2, 4.0), Vector3(2, 5.0, -3)],
		"8_bug_left": [Vector3(-3.5, 2.2, 5.0), Vector3(-9, 4.5, -3)],
		"9_bug_c": [Vector3(6.0, 2.0, 6.0), Vector3(6, 6.0, -3)],
	}
	if OS.get_cmdline_user_args().size() > 2:
		views = {}
	var all_views := {
		"1_front34": [Vector3(-24, 9, 38), Vector3(0, 3, 0)],
		"2_gate": [Vector3(0, 2.2, 27), Vector3(0, 4.5, 0)],
		"3_air": [Vector3(-30, 32, 42), Vector3(0, 0, 0)],
		"4_portico": [Vector3(-6, 1.8, 12), Vector3(0, 4.5, -3)],
		"5_pool": [Vector3(-2.5, 3.4, 9.5), Vector3(-12, 0.3, 5)],
		"6_back34": [Vector3(26, 14, -30), Vector3(0, 3, -5)],
	}
	views.merge(all_views)
	for k in views:
		var v: Array = views[k]
		cam.look_at_from_position(holder.transform * v[0], holder.transform * v[1])
		for f in 4: await process_frame
		root.get_viewport().get_texture().get_image().save_png(out + "/" + k + ".png")
	quit()
