extends RefCounted
## Какие детали паков превращать в сцены и с какой коллизией.
const B := {}                                  # здание: коробка, без отсечения
const P := {"vis": 140.0, "noshadow": true}    # мелкий предмет
const CAR := {"vis": 220.0}
const CATALOG := {
	"packs": {
		"carto": {"path": "res://assets/models/city/cartocity.glb", "scale": 1.25},
		"neon": {"path": "res://assets/models/city/city_pack.glb", "scale": 0.0065},
	},
	"pieces": {
		# --- CartoCity: здания
		"carto_Cube_001": B, "carto_Cube_002": B, "carto_Cube_003": B, "carto_Cube_004": B,
		"carto_Cube_005": B, "carto_Cube_006": B, "carto_Cube_007": B, "carto_Cube_008": B,
		"carto_Cube_009": B, "carto_Cube_010": B, "carto_Cube_011": B, "carto_Cube_012": B,
		"carto_Cube_013": B, "carto_Cube_014": B, "carto_Cube_015": B, "carto_Cube_016": B,
		"carto_Cube_017": B, "carto_Cube_018": B, "carto_Cube_019": B, "carto_Cube_020": B,
		"carto_Cube_021": {"col": "none"}, "carto_Cube_022": {"col": "none"},
		"carto_Cube_023": B, "carto_Cube_024": B, "carto_Cube_025": B, "carto_Cube_026": B,
		"carto_Cube_027": B, "carto_Cube_028": B, "carto_Cube_029": B, "carto_Cube_030": B,
		"carto_Cube_031": B,
		# --- CartoCity: машины и предметы
		"carto_Cube_032": CAR, "carto_Cube_034": CAR, "carto_Cube_035": CAR, "carto_Cube_036": CAR,
		"carto_Cube_037": CAR, "carto_Cube_039": CAR, "carto_Plane": CAR,
		"carto_Cube_042": B, "carto_Cube_043": B, "carto_Cube_044": B, "carto_Cube_045": B,
		"carto_Cube": P, "carto_crate_03": P, "carto_Cube_041": P, "carto_Cube_040": P,
		"carto_Cube_046": P, "carto_Cube_047": P, "carto_Cube_033": P,
		"carto_Cylinder_001": {"vis": 120.0, "noshadow": true, "col": "cyl", "r": 0.25},
		"carto_Cylinder_002": {"vis": 140.0, "col": "cyl", "r": 0.5},
		"carto_Cylinder_003": {"vis": 140.0, "col": "cyl", "r": 0.5},
		"carto_Cylinder_004": {"vis": 140.0, "col": "cyl", "r": 0.5},
		"carto_Cylinder_005": {"vis": 140.0, "col": "cyl", "r": 0.5},
		"carto_Cylinder_006": {"vis": 140.0, "col": "cyl", "r": 0.5},
		"carto_kw_barriers_stand_white__1_": P,
		# --- Неоновый пак: небоскрёбы и достопримечательности
		"neon_Cube_010": B, "neon_Cube_012": B, "neon_Cube_015": B, "neon_Cube_019": B,
		"neon_Cube_023": B, "neon_Cube_032": B, "neon_Cube_034": B, "neon_Cube_095": B,
		"neon_Cube_097": B, "neon_Cube_098": B, "neon_Cube_027": B, "neon_Cube_046": B,
		"neon_Cube_043": B, "neon_Cube_016": B, "neon_Cube_003": B, "neon_Cube_002": B,
		"neon_Cube_044": B, "neon_Cube_047": B, "neon_Cube_017": B, "neon_Cube_021": B,
		"neon_Cylinder_002": {"col": "cyl", "r": 1.0},
		# --- Неоновый пак: улица
		"neon_Light_01_001": {"vis": 200.0, "col": "cyl", "r": 0.15},
		"neon_Tree_6A_007": {"vis": 260.0, "col": "cyl", "r": 0.3},
		"neon_Tree_6A_010": {"vis": 260.0, "col": "cyl", "r": 0.3},
		"neon_banca_01_004": P, "neon_Can": P, "neon_Cube_028": P, "neon_Cube_026": P,
		"neon_Cube_001": {"vis": 160.0}, "neon_Cube_006": {"vis": 220.0, "col": "cyl", "r": 0.3},
		"neon_Cube_209": {"vis": 160.0, "col": "cyl", "r": 0.2},
		"neon_terrain_textures_1_004": {"col": "none", "noshadow": true},
		"neon_mainframe_002": CAR, "neon_mainframe_007": CAR, "neon_Cube_014": CAR,
		"neon_PROPS_INTERIOR_2_1": CAR, "neon_PROPS_INTERIOR_2_1_002": CAR,
		"neon_Cylinder": P, "neon_Cylinder_008": P,
	},
}
