extends SceneTree
## Снимки вокзала в игровом мире (свет, тени, обводка как в игре).
## godot --rendering-driver opengl3 --resolution 1280x800 -s tools/station/show.gd -- <outdir>
const ORIGIN := Vector3(-46, 0, 128)
func _init(): process_frame.connect(_go, CONNECT_ONE_SHOT)
func _go():
	var out := OS.get_cmdline_user_args()[0]
	var w = load("res://scenes/world.tscn").instantiate(); w.set("_q_warmup", 1e9); root.add_child(w)
	for i in 10: await physics_frame
	var holder := Node3D.new()
	root.add_child(holder)
	holder.transform = Transform3D(Basis(Vector3.UP, PI / 2), ORIGIN)
	var m: Node3D = load("res://assets/parts/station.tscn").instantiate()
	holder.add_child(m)
	Toon.convert_tree(holder)
	for p in w.find_children("*", "CharacterBody3D", true, false):
		(p as Node3D).global_position = holder.transform * Vector3(-1.5, 0.8, 11.0)
		(p as Node3D).global_rotation = Vector3(0, PI / 2 + PI, 0)
		break
	for i in 30: await physics_frame
	var cam := Camera3D.new(); root.add_child(cam); cam.far = 2000; cam.fov = 55; cam.current = true
	var views := {
		"1_front34": [Vector3(-26, 9, 36), Vector3(0, 6, 0)],
		"2_front": [Vector3(4, 2.5, 30), Vector3(0, 8, 0)],
		"3_air": [Vector3(-34, 34, 40), Vector3(0, 2, -2)],
		"4_entrance": [Vector3(-7, 1.8, 15), Vector3(0, 5, 5)],
		"5_platform": [Vector3(-16, 2.8, -7), Vector3(4, 2, -14)],
		"6_back34": [Vector3(28, 12, -34), Vector3(0, 3, -8)],
	}
	for k in views:
		var v: Array = views[k]
		cam.look_at_from_position(holder.transform * v[0], holder.transform * v[1])
		for f in 4: await process_frame
		root.get_viewport().get_texture().get_image().save_png(out + "/" + k + ".png")
	quit()
