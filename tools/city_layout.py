# Ручная расстановка города -> scenes/city/city.tscn
# Каждая строка ниже — моё решение, где стоит здание/предмет.
# Координаты в метрах; карта: клетка 12 м, (0,0) — северо-западный угол.
# Функции-помощники лишь считают центр здания по линии фасада.
import json, math

S = json.load(open("assets/parts/sizes.json"))
MAP = open("assets/maps/city_map.txt").read().split()
PI = math.pi
YAW = {"N": PI, "S": 0.0, "E": PI / 2, "W": -PI / 2}
items = []      # (group, key, x, z, yaw, scale, kind)

def size(key, s=1.0):
    w, h, d = S[key]
    return w * s, h * s, d * s

def B(key, face, along, line, s=1.0, group="Buildings"):
    """Здание фасадом к улице: face — куда смотрит фасад, line — край квартала (линия тротуара)."""
    w, h, d = size(key, s)
    if face == "N": x, z = along, line + 0.5 + d / 2
    elif face == "S": x, z = along, line - 0.5 - d / 2
    elif face == "E": x, z = line - 0.5 - d / 2, along
    else: x, z = line + 0.5 + d / 2, along
    items.append((group, key, x, z, YAW[face], s, "building"))

def O(key, x, z, yaw_deg=0.0, s=1.0, group="Props", kind="prop"):
    items.append((group, key, x, z, math.radians(yaw_deg), s, kind))

CAR_SCALE = {"carto_Cube_032": 0.6, "carto_Cube_034": 0.5, "carto_Cube_035": 0.62, "carto_Cube_039": 0.82,
             "carto_Plane": 0.72, "carto_Cube_036": 0.6, "carto_Cube_037": 0.6,
             "neon_PROPS_INTERIOR_2_1": 0.56, "neon_PROPS_INTERIOR_2_1_002": 0.56, "neon_Cube_014": 0.75,
             "neon_mainframe_002": 0.62, "neon_mainframe_007": 0.62}

def CAR(key, x, z, heading):
    yaw = YAW[heading] + (PI / 2 if key.startswith("neon_") else 0.0)
    items.append(("Vehicles", key, x, z, yaw, CAR_SCALE[key], "car"))

def TREE(x, z, s=1.0, alt=False):
    O("neon_Tree_6A_010" if alt else "neon_Tree_6A_007", x, z, (x * 37 + z * 11) % 360, s, "Trees", "tree")

def LAMP(x, z, toward):
    # фонарь: плафон в сторону дороги
    yaw = {"N": 90, "S": -90, "E": 0, "W": 180}[toward]
    O("neon_Light_01_001", x, z, yaw, 1.0, "Lamps", "lamp")

def BENCH(x, z, face):
    yaw = {"N": 90, "S": -90, "E": 180, "W": 0}[face]
    O("neon_banca_01_004", x, z, yaw, 1.0, "Props")

# ======================================================================
# Кварталы: A x[24,72] B x[84,144] C x[156,216] D x[228,300]
#           1 z[24,72] 2 z[84,156] 3 z[168,228] 4 z[240,300]
# ======================================================================

# ---- A1: тихий жилой квартал с лужайками --------------------------------
B("carto_Cube_001", "N", 33, 24); B("carto_Cube_002", "N", 47, 24); B("carto_Cube_005", "N", 60, 24)
B("carto_Cube_027", "S", 31, 72); B("carto_Cube_029", "S", 42, 72); B("carto_Cube_001", "S", 55, 72)
B("carto_Cube_028", "W", 43, 24); B("carto_Cube_003", "W", 55, 24)
B("carto_Cube_002", "E", 44, 72); B("carto_Cube_027", "E", 57, 72)
TREE(26.5, 26.5); TREE(68, 27, 0.9, True); TREE(41, 44); TREE(52, 52, 1.1, True); TREE(66.5, 68.5, 0.9)
BENCH(46, 47, "S"); BENCH(46, 50, "N")

# ---- B1: городской парк с часами в центре ---------------------------------
O("neon_Cube_016", 114, 54, 0, 1.6, "Landmarks", "building")
for (x, z) in [(90, 30), (100, 31), (128, 30), (138, 31), (90, 42), (138, 43), (91, 66), (101, 66), (128, 66), (138, 66), (97, 40), (131, 40)]:
    TREE(x, z, 0.9 + ((x + z) % 3) * 0.12, (x + z) % 2 == 0)
BENCH(106, 40, "E"); BENCH(122, 40, "W"); BENCH(106, 64, "E"); BENCH(122, 64, "W")
BENCH(96, 47, "S"); BENCH(132, 47, "S"); BENCH(96, 61, "N"); BENCH(132, 61, "N")
O("neon_Can", 107, 47, 0); O("neon_Can", 121, 61, 0)
LAMP(107, 50, "E"); LAMP(121, 58, "W")

# ---- C1: спорт: спортзал и баскетбольная площадка --------------------------
B("carto_Cube_019", "N", 186, 24)
O("neon_terrain_textures_1_004", 186, 50, 90, 1.6, "Props", "flat")
O("neon_Cube_209", 166.5, 50, 90, 1.3); O("neon_Cube_209", 205.5, 50, -90, 1.3)
O("neon_Cube_001", 178, 64.5, 90, 1.8); O("neon_Cube_001", 194, 64.5, 90, 1.8)
for (x, z) in [(163, 39), (209, 39), (163, 62), (209, 62)]:
    O("neon_Cube_006", x, z, 0, 1.2, "Lamps")
TREE(160, 27); TREE(212, 28, 1.0, True); TREE(160, 69, 0.9, True); TREE(212, 69)
BENCH(172, 38, "S"); BENCH(200, 38, "S")

# ---- D1: жилой квартал у моря --------------------------------------------
for k, x in [("carto_Cube_030", 236), ("carto_Cube_028", 250), ("carto_Cube_029", 262), ("carto_Cube_003", 274), ("carto_Cube_005", 287)]:
    B(k, "N", x, 24)
for k, x in [("carto_Cube_001", 238), ("carto_Cube_002", 252), ("carto_Cube_027", 264), ("carto_Cube_001", 280)]:
    B(k, "S", x, 72)
B("carto_Cube_006", "E", 44, 300); B("carto_Cube_008", "E", 56, 300)
B("carto_Cube_029", "W", 48, 228)
TREE(296, 27, 0.9); TREE(255, 46); TREE(268, 50, 1.1, True); TREE(293, 68.5, 0.9, True); TREE(245, 49, 0.9, True)

# ---- A2: жилой квартал, высокие дома -------------------------------------
B("carto_Cube_007", "N", 34, 84); B("carto_Cube_025", "N", 48, 84); B("carto_Cube_004", "N", 60, 84)
B("carto_Cube_009", "S", 33, 156); B("carto_Cube_026", "S", 47, 156); B("carto_Cube_023", "S", 60, 156)
B("carto_Cube_008", "W", 101, 24); B("carto_Cube_006", "W", 114, 24); B("carto_Cube_028", "W", 128, 24); B("carto_Cube_029", "W", 140, 24)
B("carto_Cube_024", "E", 104, 72); B("carto_Cube_031", "E", 124, 72); B("carto_Cube_030", "E", 139, 72)
TREE(46, 108); TREE(51, 126, 1.1, True); TREE(45, 140, 0.9)
BENCH(50, 116, "W")

# ---- B2 север: торговая улица --------------------------------------------
B("carto_Cube_017", "N", 92, 84); B("carto_Cube_012", "N", 104, 84); B("carto_Cube_023", "N", 116, 84)
B("carto_Cube_026", "N", 129, 84); B("carto_Cube_004", "N", 139.2, 84)
B("carto_Cube_006", "S", 92, 120); B("carto_Cube_008", "S", 104, 120); B("carto_Cube_025", "S", 116, 120); B("carto_Cube_007", "S", 130, 120)
# ---- B2 юг: ряд магазинов на главной улице
B("carto_Cube_027", "N", 92, 132); B("carto_Cube_029", "N", 104, 132); B("carto_Cube_003", "N", 116, 132); B("carto_Cube_028", "N", 128, 132)
B("carto_Cube_018", "S", 114, 156); B("carto_Cube_017", "S", 139, 156); B("carto_Cube_012", "S", 89.4, 156)

# ---- C2: центральная площадь ---------------------------------------------
O("neon_Cube_043", 186, 102, 0, 1.5, "Landmarks", "building")
O("special:fountain", 186, 132, 0, 1.0, "Landmarks", "building")
O("neon_Cylinder_002", 163, 91, 0, 1.4, "Landmarks", "building")
for (x, z) in [(163, 122), (209, 122), (163, 150), (209, 150), (209, 91)]:
    TREE(x, z, 1.0, (x + z) % 2 == 0)
for a in range(4):
    ang = a * PI / 2
    BENCH(186 + math.sin(ang) * 7.5, 132 + math.cos(ang) * 7.5, {0: "S", 1: "E", 2: "N", 3: "W"}[a])
for (x, z) in [(172, 118), (200, 118), (172, 146), (200, 146)]:
    LAMP(x, z, "N")
O("neon_Can", 176, 140); O("neon_Can", 196, 124)

# ---- D2: полицейский участок и парковка ----------------------------------
B("carto_Cube_020", "N", 246, 84, 1.3)
B("carto_Cube_014", "E", 100, 300)
B("carto_Cube_024", "W", 118, 228)
B("carto_Cube_009", "S", 236, 156); B("carto_Cube_030", "S", 250, 156)
for k, x in enumerate([266.2, 271.8, 277.4]):
    CAR("carto_Cube_039", x, 122.5, "S")
CAR("carto_Cube_035", 288.6, 122.5, "S"); CAR("carto_Cube_032", 277.4, 153.5, "N"); CAR("carto_Plane", 291.4, 153.5, "N")
O("carto_Cube_047", 262, 128, 90); O("carto_Cube_047", 262, 148, 90)
TREE(256, 108, 0.9); TREE(264, 112, 1.0, True)

# ---- A3: большой парк с прудом -------------------------------------------
O("special:pond", 36, 214, 0, 1.0, "Landmarks", "building")
for (x, z) in [(28, 172), (40, 174), (64, 172), (70, 182), (29, 186), (40, 186), (66, 214), (68, 226), (28, 226), (46, 222), (64, 196)]:
    TREE(x, z, 0.9 + ((x * z) % 4) * 0.1, (x + z) % 2 == 1)
BENCH(46, 205, "W"); BENCH(26.5, 214, "E"); BENCH(61, 186, "E"); BENCH(61, 178, "E")
LAMP(47, 190, "E"); LAMP(61, 206, "W")
O("neon_Can", 47, 206)

# ---- B3: деловой центр: отель, банк, небоскрёбы ---------------------------
B("carto_Cube_011", "N", 95, 168); B("carto_Cube_015", "N", 121, 168); B("carto_Cube_004", "N", 139.3, 168)
B("neon_Cube_034", "S", 96, 228, 1.8); B("neon_Cube_027", "S", 114, 228, 1.8); B("neon_Cube_046", "S", 133, 228, 1.8)
B("neon_Cube_095", "W", 200, 84, 1.8); B("neon_Cube_097", "E", 196, 144, 1.8)
TREE(110, 200, 0.9); TREE(120, 196, 1.0, True)

# ---- C3: отели и башни --------------------------------------------------
B("carto_Cube_014", "N", 165, 168); B("carto_Cube_016", "N", 181, 168); B("carto_Cube_024", "N", 196, 168); B("carto_Cube_031", "N", 209.5, 168)
for k, x in [("neon_Cube_012", 162), ("neon_Cube_019", 174), ("neon_Cube_015", 186), ("neon_Cube_032", 198), ("neon_Cube_023", 209.5)]:
    B(k, "S", x, 228, 2.0)
O("special:fountain", 186, 200, 0, 0.7, "Landmarks", "building")
TREE(170, 198, 0.9, True); TREE(202, 198, 0.9)
BENCH(178, 207, "N"); BENCH(194, 207, "N")

# ---- D3: больница ---------------------------------------------------------
B("carto_Cube_013", "N", 246, 168, 1.2)
B("carto_Cube_007", "E", 182, 300); B("carto_Cube_009", "E", 200, 300)
B("carto_Cube_026", "S", 262, 228); B("carto_Cube_025", "S", 276, 228); B("carto_Cube_023", "S", 289, 228)
CAR("carto_Cube_034", 231.4, 207, "S"); CAR("carto_Cube_032", 237, 207, "S"); CAR("carto_Cube_035", 248.2, 225, "N")
TREE(262, 196, 1.0, True); TREE(274, 204)

# ---- A4: заправка и дома -------------------------------------------------
B("carto_Cube_021", "N", 36, 240, 1.4)
O("carto_Cylinder_004", 27, 258); O("carto_Cylinder_004", 28.6, 258.6); O("carto_Cylinder_003", 27.4, 260.3)
O("carto_crate_03", 45, 258); O("carto_crate_03", 45.9, 258.2, 20); O("carto_Cube", 45.4, 259.1, 10)
CAR("carto_Plane", 36, 262, "W")
B("carto_Cube_002", "E", 256, 72); B("carto_Cube_001", "E", 280, 72)
B("carto_Cube_027", "S", 56, 300); B("carto_Cube_029", "S", 34, 300)
TREE(55, 246, 1.0, True); TREE(64, 293); TREE(42, 280, 0.9)

# ---- B4: вокзал ------------------------------------------------------------
B("carto_Cube_010", "N", 114, 240, 1.6)
B("carto_Cube_017", "N", 92, 240); B("carto_Cube_012", "N", 137, 240)
for k, x in [("carto_Cube_030", 95), ("carto_Cube_006", 110), ("carto_Cube_008", 124), ("carto_Cube_003", 137)]:
    B(k, "S", x, 300)
O("carto_Cube_022", 102, 241.4, 180); O("carto_Cube_022", 126, 241.4, 180)
TREE(90, 270, 0.9); TREE(138, 270, 1.0, True)

# ---- C4: жилой квартал ------------------------------------------------------
for k, x in [("carto_Cube_001", 165), ("carto_Cube_002", 179), ("carto_Cube_005", 192), ("carto_Cube_027", 205)]:
    B(k, "N", x, 240)
for k, x in [("carto_Cube_029", 164), ("carto_Cube_028", 177), ("carto_Cube_003", 190), ("carto_Cube_030", 204)]:
    B(k, "S", x, 300)
TREE(172, 270); TREE(186, 266, 1.1, True); TREE(200, 272, 0.9)
BENCH(186, 274, "N")

# ---- D4: пекарня и порт с контейнерами -----------------------------------
B("carto_Cube_012", "N", 240, 240); B("carto_Cube_027", "S", 240, 300)
for i, k in enumerate(["carto_Cube_042", "carto_Cube_043", "carto_Cube_044", "carto_Cube_045"]):
    O(k, 270 + i * 3.0, 252, 0); O(k, 270 + i * 3.0, 264, 0)
O("carto_Cube_045", 271.5, 252, 0, 1.0, "Props", "stack"); O("carto_Cube_042", 277.5, 264, 0, 1.0, "Props", "stack")
for i, k in enumerate(["carto_Cube_044", "carto_Cube_042", "carto_Cube_043"]):
    O(k, 288 + i * 3.0, 256, 0)
CAR("carto_Cube_036", 282, 286, "W")
for (x, z, k) in [(268, 276, "carto_Cylinder_002"), (269.6, 276.4, "carto_Cylinder_005"), (268.6, 277.9, "carto_Cylinder_002"),
                  (296, 247, "carto_crate_03"), (296.9, 247.3, "carto_Cube"), (296.4, 248.2, "carto_crate_03")]:
    O(k, x, z, (x * 13) % 90)
O("carto_kw_barriers_stand_white__1_", 270, 296, 0)

# ======================================================================
# Улицы: фонари на главной улице и проспекте, машины у тротуаров, остановки
# ======================================================================
for x in range(30, 300, 24):
    if abs(x - 150) > 8 and (x // 12) not in (6, 12, 18, 25):
        LAMP(x, 157, "S"); LAMP(x + 12, 167, "N")
for z in range(30, 300, 24):
    if abs(z - 162) > 8:
        LAMP(145, z, "E"); LAMP(155, z + 12, "W")
# набережная
for z in range(18, 330, 18):
    if abs(z - 162) > 6:
        LAMP(313, z, "W")
# остановки на главной улице (у края квартала)
O("carto_Cube_022", 102, 155.5 + 0.0, 0); O("carto_Cube_022", 240, 168.6, 180); O("carto_Cube_022", 60, 168.6, 180)
# машины у тротуаров
CAR("carto_Cube_034", 96, 159.4, "W"); CAR("carto_Cube_035", 128, 164.6, "E"); CAR("neon_PROPS_INTERIOR_2_1", 172, 159.4, "W")
CAR("carto_Cube_032", 205, 164.6, "E"); CAR("carto_Plane", 262, 159.4, "W"); CAR("neon_Cube_014", 285, 164.6, "E")
CAR("carto_Cube_039", 147.4, 110, "S"); CAR("neon_PROPS_INTERIOR_2_1_002", 152.6, 200, "N"); CAR("carto_Cube_035", 147.4, 262, "S")
CAR("carto_Cube_037", 86, 74.6, "E"); CAR("carto_Cube_032", 41, 18.6, "E"); CAR("carto_Cube_034", 302, 110, "S")
CAR("carto_Plane", 309.4, 200, "N"); CAR("neon_mainframe_002", 108, 81.6, "E"); CAR("neon_mainframe_007", 225.4, 100, "N")
CAR("carto_Cube_035", 75.4, 200, "S"); CAR("carto_Cube_039", 230, 237.4, "E")

# ======================================================================
# Пляж и окраины
# ======================================================================
O("special:pier", 328, 162, 0, 1.0, "Landmarks", "pier")
for z in list(range(10, 150, 26)) + list(range(180, 330, 26)):
    BENCH(318, z, "E")
for z in range(22, 330, 34):
    if abs(z - 162) > 12:
        TREE(324, z, 0.9, z % 2 == 0)
LAMP(330, 158, "S"); LAMP(330, 166, "N"); LAMP(356, 158, "S"); LAMP(356, 166, "N")
LAMP(386, 156, "S"); LAMP(386, 168, "N")
# лес вокруг города (за границей карты), два ряда вразнобой
for t in range(-20, 360, 9):
    j = (t * 7) % 5
    TREE(-17 - j, t, 1.2 + j * 0.08, t % 3 == 0)
    if t < 310:
        TREE(t + j, -17 - j, 1.2 + j * 0.07, t % 3 == 1)
        TREE(t - j, 353 + j, 1.2 + j * 0.06, t % 3 == 2)
# пояс деревьев вокруг города (за границей)
for t in range(-6, 340, 11):
    TREE(-7 + (t % 3), t, 1.1 + (t % 4) * 0.12, t % 2 == 0)
    if t < 306:
        TREE(t, -7 + (t % 2), 1.1 + (t % 5) * 0.1, t % 2 == 1)
        TREE(t, 343 - (t % 3), 1.1 + (t % 4) * 0.1, t % 2 == 0)

# ======================================================================
# Проверки
# ======================================================================
def footprint(it):
    g, key, x, z, yaw, s, kind = it
    if key.startswith("special:"):
        r = {"fountain": 4.5, "pond": 7.0, "pier": 0}[key[8:]] * s
        return (x - r, z - r, x + r, z + r)
    w, h, d = size(key, s)
    if abs(math.sin(yaw)) > 0.7: w, d = d, w
    return (x - w / 2, z - d / 2, x + w / 2, z + d / 2)

def cell(x, z):
    cx, cz = int(x // 12), int(z // 12)
    if 0 <= cz < len(MAP) and 0 <= cx < len(MAP[cz]):
        return MAP[cz][cx]
    return "."

problems = 0
blds = [it for it in items if it[6] == "building"]
for i in range(len(blds)):
    a = footprint(blds[i])
    for px in (a[0] + 0.3, (a[0] + a[2]) / 2, a[2] - 0.3):
        for pz in (a[1] + 0.3, (a[1] + a[3]) / 2, a[3] - 0.3):
            if cell(px, pz) == "#":
                print("НА ДОРОГЕ:", blds[i][1], blds[i][2:4]); problems += 1; break
        else: continue
        break
    for j in range(i + 1, len(blds)):
        b = footprint(blds[j])
        if a[0] < b[2] - 0.05 and b[0] < a[2] - 0.05 and a[1] < b[3] - 0.05 and b[1] < a[3] - 0.05:
            print("ПЕРЕСЕЧЕНИЕ:", blds[i][1], [round(v, 1) for v in a], blds[j][1], [round(v, 1) for v in b]); problems += 1
print("объектов:", len(items), "проблем:", problems)

# ======================================================================
# Запись сцены
# ======================================================================
keys = sorted({it[1] for it in items})
ext = {}
lines = []
for i, k in enumerate(keys):
    path = f"res://scenes/city/special/{k[8:]}.tscn" if k.startswith("special:") else f"res://assets/parts/{k}.tscn"
    ext[k] = i + 2
    lines.append(f'[ext_resource type="PackedScene" path="{path}" id="{i + 2}"]')
out = [f"[gd_scene load_steps={len(keys) + 2} format=3]", "",
       '[ext_resource type="Script" path="res://scripts/world/city_ground.gd" id="1"]'] + lines + [""]
out += ['[node name="City" type="Node3D"]', "", '[node name="Ground" type="Node3D" parent="."]', 'script = ExtResource("1")', ""]
out += ['[node name="Spawn" type="Marker3D" parent="."]', "transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 186, 0.2, 148)", ""]
groups = []
for it in items:
    if it[0] not in groups: groups.append(it[0])
for g in groups:
    out += [f'[node name="{g}" type="Node3D" parent="."]', ""]
count = {}
for g, key, x, z, yaw, s, kind in items:
    nm = key.replace("special:", "").replace("neon_", "").replace("carto_", "")
    count[nm] = count.get(nm, 0) + 1
    c, sn = math.cos(yaw) * s, math.sin(yaw) * s
    y = 3.0 if kind == "stack" else (0.07 if kind == "flat" else 0.0)
    out += [f'[node name="{nm}_{count[nm]}" parent="{g}" instance=ExtResource("{ext[key]}")]',
            f"transform = Transform3D({c:.5f}, 0, {sn:.5f}, 0, {s:.5f}, 0, {-sn:.5f}, 0, {c:.5f}, {x:.2f}, {y:.2f}, {z:.2f})", ""]
open("scenes/city/city.tscn", "w").write("\n".join(out))
