class_name PhysicsProps
extends Node
## Физические предметы города: урны, ящики, бочки, баки, конусы, мячи.
## bake_city.gd оставляет их отдельными (узел City/Dynamic); здесь каждый становится RigidBody3D.
## Игрок их толкает (Player._push_bodies), упавшие и укатившиеся далеко сами возвращаются на место.

const VIS_RANGE := 90.0
const RESET_DIST := 70.0     # дальше от игрока — можно вернуть на место незаметно
const RESET_AFTER := 25.0    # через сколько секунд сдвинутый предмет возвращается

## Масса (кг), упругость, трение, затухание — по типу предмета.
const KINDS := {
	"neon_Can": [9.0, 0.1, 0.7, 0.1],
	"carto_crate_03": [7.0, 0.05, 0.8, 0.1],
	"carto_Cube": [9.0, 0.05, 0.8, 0.1],
	"carto_Cylinder_002": [14.0, 0.1, 0.6, 0.1],
	"carto_Cylinder_005": [14.0, 0.1, 0.6, 0.1],
	"mega_trashcontainer01_242": [60.0, 0.0, 0.9, 0.3],
	"mega_trashcontainer02_245": [95.0, 0.0, 0.9, 0.3],
	"cone": [2.0, 0.15, 0.7, 0.2],
	"ball": [0.45, 0.65, 0.5, 0.25],
	"beachball": [0.25, 0.7, 0.4, 0.9],
}

var _bodies: Array[RigidBody3D] = []
var _home: Array[Transform3D] = []
var _moved_time: Array[float] = []
var player: Node3D
var _check := 0.0

func setup(dynamic_root: Node3D) -> void:
	for inst in dynamic_root.get_children():
		var key := String(inst.scene_file_path.get_file().get_basename())
		var props: Array = KINDS.get(key, [10.0, 0.1, 0.7, 0.1])
		var rb := RigidBody3D.new()
		rb.name = key
		rb.mass = props[0]
		var pm := PhysicsMaterial.new()
		pm.bounce = props[1]
		pm.friction = props[2]
		rb.physics_material_override = pm
		rb.linear_damp = props[3]
		rb.angular_damp = 0.4 + props[3]
		rb.can_sleep = true
		rb.continuous_cd = key in ["ball", "beachball"]
		var xf: Transform3D = (inst as Node3D).global_transform
		for c in inst.get_children():
			if c is MeshInstance3D:
				var mi := c.duplicate() as MeshInstance3D
				mi.visibility_range_end = VIS_RANGE
				# тень есть: предмет не «висит» над землёй, а когда катится — видно
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				rb.add_child(mi)
			elif c is StaticBody3D:
				for cs in c.get_children():
					if cs is CollisionShape3D:
						var ncs := CollisionShape3D.new()
						ncs.shape = (cs as CollisionShape3D).shape
						ncs.transform = (c as Node3D).transform * (cs as Node3D).transform
						rb.add_child(ncs)
		Toon.convert_tree(rb)
		add_child(rb)
		rb.global_transform = xf
		rb.sleeping = true    # спят, пока их не задели: физика почти ничего не стоит
		_bodies.append(rb)
		_home.append(xf)
		_moved_time.append(-1.0)
	dynamic_root.queue_free()

func _physics_process(delta: float) -> void:
	_check += delta
	if _check < 1.0:
		return
	var dt := _check
	_check = 0.0
	var pp := player.global_position if player else Vector3.ZERO
	for i in _bodies.size():
		var rb := _bodies[i]
		var moved := rb.global_position.distance_to(_home[i].origin) > 0.3 or rb.global_position.y < -5.0
		if not moved:
			_moved_time[i] = -1.0
			continue
		if _moved_time[i] < 0.0:
			_moved_time[i] = 0.0
		_moved_time[i] += dt
		# «дворник»: возвращаем, когда игрок далеко и не смотрит
		var far := pp.distance_to(rb.global_position) > RESET_DIST and pp.distance_to(_home[i].origin) > RESET_DIST
		if (_moved_time[i] > RESET_AFTER and far) or rb.global_position.y < -5.0:
			rb.linear_velocity = Vector3.ZERO
			rb.angular_velocity = Vector3.ZERO
			rb.global_transform = _home[i]
			rb.sleeping = true
			_moved_time[i] = -1.0
