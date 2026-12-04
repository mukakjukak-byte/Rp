class_name CityKit
extends RefCounted
## Достаёт отдельные детали из паков Sketchfab и нормализует их:
## низ по центру в (0,0,0), единый масштаб пака.
## Ключ детали: "<пак>/<имя узла>", например "carto/Cube_013".

const PACKS := {
	# Low Poly City | CartoCity Pack — DevPoly3D (CC-BY 4.0), единицы — метры
	"carto": {"path": "res://assets/models/city/cartocity.glb", "scale": 1.25},
	# LOWPOLY CITY STREET PACK — haykel1993 (CC-BY 4.0), единицы — сантиметры*
	"neon": {"path": "res://assets/models/city/city_pack.glb", "scale": 0.0065},
}

# --- Каталог -------------------------------------------------------------
const HOUSES := [ # жилые дома и магазины (CartoCity)
	"carto/Cube_001", "carto/Cube_002", "carto/Cube_003", "carto/Cube_004", "carto/Cube_005",
	"carto/Cube_006", "carto/Cube_007", "carto/Cube_008", "carto/Cube_009", "carto/Cube_012",
	"carto/Cube_016", "carto/Cube_017", "carto/Cube_018", "carto/Cube_019", "carto/Cube_023",
	"carto/Cube_024", "carto/Cube_025", "carto/Cube_026", "carto/Cube_027", "carto/Cube_028",
	"carto/Cube_029", "carto/Cube_030", "carto/Cube_031", "carto/Cube_014",
]
const TOWERS := [ # небоскрёбы для центра (неоновый пак)
	"neon/Cube_010", "neon/Cube_012", "neon/Cube_015", "neon/Cube_019", "neon/Cube_023",
	"neon/Cube_032", "neon/Cube_034", "neon/Cube_095", "neon/Cube_097", "neon/Cube_098",
	"neon/Cube_027", "neon/Cube_046",
]
const SPECIAL := {
	"hospital": "carto/Cube_013", "police": "carto/Cube_020", "gas": "carto/Cube_021",
	"bank": "carto/Cube_015", "train": "carto/Cube_010", "hotel": "carto/Cube_011",
	"bakery": "carto/Cube_012", "landmark": "neon/Cube_043", "clock": "neon/Cube_016",
}
const CARS := [
	"carto/Cube_032", "carto/Cube_034", "carto/Cube_035", "carto/Cube_039", "carto/Plane",
	"carto/Cube_036", "carto/Cube_037",
]
const PROPS := {
	"lamp": "neon/Light_01_001", "tree": "neon/Tree_6A_007", "tree2": "neon/Tree_6A_010",
	"bench": "neon/banca_01_004", "trash": "carto/Cube_041", "trash2": "neon/Can",
	"mailbox": "neon/Cube_028", "bus_stop": "carto/Cube_022", "cone": "carto/Cylinder_001",
	"barrel_g": "carto/Cylinder_002", "barrel_y": "carto/Cylinder_003", "barrel_r": "carto/Cylinder_004",
	"barrel_b": "carto/Cylinder_005", "barrel_w": "carto/Cylinder_006", "crate": "carto/crate_03",
	"crate2": "carto/Cube", "barrier": "carto/kw_barriers_stand_white__1_", "stop": "carto/Cube_046",
	"road_block": "carto/Cube_047", "container_b": "carto/Cube_042", "container_g": "carto/Cube_043",
	"container_r": "carto/Cube_044", "container_y": "carto/Cube_045", "bollard": "carto/Cube_040",
	"bleachers": "neon/Cube_001", "stadium_light": "neon/Cube_006", "hoop": "neon/Cube_209",
	"court": "neon/terrain textures 1_004", "scooter": "neon/mainframe_002",
	"scooter2": "neon/mainframe_007", "van": "neon/Cube_014", "wagon": "neon/PROPS_INTERIOR_2_1",
}

static var _pieces := {}   # key -> {node: Node3D, size: Vector3}
static var _loaded := false

static func load_kit() -> void:
	if _loaded:
		return
	_loaded = true
	var wanted := {}
	for k in HOUSES + TOWERS + CARS: wanted[k] = true
	for k in SPECIAL.values(): wanted[k] = true
	for k in PROPS.values(): wanted[k] = true
	for pack in PACKS:
		var path: String = PACKS[pack].path
		if not ResourceLoader.exists(path):
			push_warning("Нет пака: " + path)
			continue
		var root: Node3D = (load(path) as PackedScene).instantiate()
		var rn := root.find_child("RootNode", true, false)
		if rn:
			for c in rn.get_children():
				var key: String = pack + "/" + str(c.name)
				if wanted.has(key):
					_pieces[key] = _extract(root, c, PACKS[pack].scale)
		root.free()

static func _xform_to(root: Node, n: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur := n
	while cur != root and cur != null:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t

static func _extract(root: Node, piece: Node, scale: float) -> Dictionary:
	var meshes := []
	var aabb := AABB()
	var first := true
	for m in piece.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var t := _xform_to(root, mi)
		meshes.append([mi, t])
		var a := t * mi.get_aabb()
		if first:
			aabb = a
			first = false
		else:
			aabb = aabb.merge(a)
	var bottom := Vector3(aabb.get_center().x, aabb.position.y, aabb.get_center().z)
	var norm := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * scale), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -bottom)
	var holder := Node3D.new()
	holder.name = str(piece.name)
	for pair in meshes:
		var src: MeshInstance3D = pair[0]
		var mi := MeshInstance3D.new()
		mi.mesh = src.mesh
		for s in src.get_surface_override_material_count():
			var om := src.get_surface_override_material(s)
			if om:
				mi.set_surface_override_material(s, om)
		mi.transform = norm * pair[1]
		holder.add_child(mi)
	return {"node": holder, "size": (norm * aabb).size.abs()}

static func has(key: String) -> bool:
	return _pieces.has(key)

static func size_of(key: String) -> Vector3:
	return _pieces[key].size if _pieces.has(key) else Vector3.ONE

## Новый экземпляр детали. null, если детали нет.
static func make(key: String) -> Node3D:
	if not _pieces.has(key):
		return null
	return (_pieces[key].node as Node3D).duplicate()

static func available(keys: Array) -> Array:
	return keys.filter(func(k): return _pieces.has(k))
