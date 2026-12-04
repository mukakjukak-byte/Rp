# Ручная расстановка города -> scenes/city/city.tscn
# Здесь записаны мои решения: какие здания в каком квартале и в каком порядке
# стоят вдоль улиц, где деревья, машины, фонари и т.д.
# Помощник ROW лишь ставит выбранные мной дома вплотную вдоль линии тротуара.
import json, math

S = json.load(open("assets/parts/sizes.json"))
MAP = open("assets/maps/city_map.txt").read().split()
PI = math.pi
YAW = {"N": PI, "S": 0.0, "E": PI / 2, "W": -PI / 2}
items = []
SPECIAL_SIZE = {"fountain": (9, 4, 9), "pond": (14, 1, 14), "pier": (0, 0, 0), "traffic_light": (0.3, 5, 0.3),
                "hydrant": (0.5, 1, 0.5), "planter": (4, 1.3, 1.4), "hedge": (6, 1.3, 1), "kiosk": (3.2, 2.8, 2.4),
                "umbrella": (3, 3, 3), "hill": (1, 1, 1)}
for i in range(5): SPECIAL_SIZE[f"billboard_{i}"] = (0.6, 12, 0.6)

def size(key, s=1.0):
    if key.startswith("special:"):
        w, h, d = SPECIAL_SIZE[key[8:]]
    else:
        w, h, d = S[key]
    return w * s, h * s, d * s

def add(group, key, x, z, yaw, s=1.0, kind="prop", y=0.0, sv=None):
    items.append(dict(group=group, key=key, x=x, z=z, yaw=yaw, s=s, kind=kind, y=y, sv=sv))

def B(key, face, along, line, s=1.0, group="Buildings"):
    w, h, d = size(key, s)
    if face == "N": x, z = along, line + 0.5 + d / 2
    elif face == "S": x, z = along, line - 0.5 - d / 2
    elif face == "E": x, z = line - 0.5 - d / 2, along
    else: x, z = line + 0.5 + d / 2, along
    add(group, key, x, z, YAW[face], s, "building")
    return d

def FULL(k):
    if k.startswith(("neon_", "carto_")): return k
    return "carto_Cube_" + k if k[0].isdigit() else "carto_" + k

def ROW(face, line, a, b, keys, s=1.0):
    """Ставит мои дома по порядку вдоль улицы от a до b, равные промежутки. Возвращает макс. глубину."""
    full = [FULL(k) for k in keys]
    ws = [size(k, s)[0] for k in full]
    span = b - a
    total = sum(ws)
    if total > span + 0.01:
        print(f"!! ряд не помещается: {face} line={line} {a}-{b}: {total:.1f} > {span:.1f}", keys)
    gap = (span - total) / (len(keys) - 1) if len(keys) > 1 else 0
    if gap > 4.0:
        print(f"  ряд с большими промежутками ({gap:.1f} м): {face} line={line}", keys)
    pos = a if len(keys) > 1 else a + (span - total) / 2
    depth = 0
    for k, w in zip(full, ws):
        depth = max(depth, B(k, face, pos + w / 2, line, s))
        pos += w + gap
    return depth + 0.5

def O(key, x, z, yaw_deg=0.0, s=1.0, group="Props", kind="prop", y=0.0):
    add(group, key, x, z, math.radians(yaw_deg), s, kind, y)

def SP(name, x, z, yaw_deg=0.0, s=1.0, group="Props", kind="prop"):
    O("special:" + name, x, z, yaw_deg, s, group, kind)

def CAR(key, x, z, heading):
    key = FULL(key)
    yaw = YAW[heading] + (PI / 2 if key.startswith("neon_") else 0.0)
    add("Vehicles", key, x, z, yaw, 1.0, "car")

def TREE(x, z, s=1.0, alt=False):
    O("neon_Tree_6A_010" if alt else "neon_Tree_6A_007", x, z, (x * 37 + z * 11) % 360, s, "Trees", "tree")

def LAMP(x, z, toward):
    O("neon_Light_01_001", x, z, {"N": 90, "S": -90, "E": 0, "W": 180}[toward], 1.0, "Lamps", "lamp")

def BENCH(x, z, face):
    O("neon_banca_01_004", x, z, {"N": 90, "S": -90, "E": 180, "W": 0}[face], 1.0, "Props")

def BLOCK(bx, bz):
    x0 = 24 + "ABCD".index(bx) * 84
    z0 = 24 + (bz - 1) * 84
    return x0, z0, x0 + 72, z0 + 72

CARS = ["Cube_032", "Cube_034", "Cube_035", "Plane", "Cube_032", "Cube_035", "neon_PROPS_INTERIOR_2_1",
        "Cube_034", "neon_PROPS_INTERIOR_2_1_002", "Cube_039", "neon_Cube_014", "Cube_035"]
_car_i = [0]
def NEXT_CAR():
    _car_i[0] += 1
    return CARS[_car_i[0] % len(CARS)]

def PARKING(x0, z0, x1, z1, rows=2, fill=(1, 1, 0, 1, 1, 1, 0, 1, 1, 1, 0, 1)):
    """Ряды машин на парковке (носом на север/юг)."""
    k = 0
    for r in range(rows):
        z = z0 + 3.0 if r == 0 else z1 - 3.0
        x = x0 + 1.6
        while x < x1 - 1.6:
            if fill[k % len(fill)]:
                CAR(NEXT_CAR(), x, z, "S" if r == 0 else "N")
            k += 1
            x += 2.9

# ======================================================================
# A1 — жилой квартал с садами
x0, z0, x1, z1 = BLOCK("A", 1)
dn = ROW("N", z0, x0, x1, ["001", "002", "005", "029"])
ds = ROW("S", z1, x0, x1, ["027", "001", "003", "028", "027"])
ROW("E", x1, z0 + dn, z1 - ds, ["005", "029", "002"])
ROW("W", x0, z0 + dn, z1 - ds, ["003", "028", "001"])
for (x, z) in [(46, 46), (60, 44), (74, 47), (45, 60), (75, 60), (47, 74), (61, 76), (74, 73)]:
    TREE(x, z, 1.0, (x + z) % 2 == 0)
SP("hedge", 60, 55, 0); SP("hedge", 60, 65, 0); BENCH(55, 60, "E"); BENCH(65, 60, "W")
SP("planter", 52, 52, 0); SP("planter", 68, 68, 0)

# B1 — городской парк: часы, аллеи, клумбы
x0, z0, x1, z1 = BLOCK("B", 1)
O("neon_Cube_016", 144, 60, 0, 1.0, "Landmarks", "building")
for zz in (z0 + 2, z1 - 2):
    for xx in (x0 + 6, x0 + 18, x1 - 18, x1 - 6):
        SP("hedge", xx, zz, 0)
for xx in (x0 + 2, x1 - 2):
    for zz in (z0 + 6, z0 + 18, z1 - 18, z1 - 6):
        SP("hedge", xx, zz, 90)
for qx in (x0 + 12, x1 - 12):
    for qz in (z0 + 12, z1 - 12):
        for (dx, dz) in [(-6, -6), (6, -5), (-5, 6), (6, 6), (0, 0)]:
            TREE(qx + dx, qz + dz, 1.0 + ((dx + dz) % 3) * 0.1, (dx * dz) % 2 == 0)
for (x, z, f) in [(136, 47, "E"), (152, 47, "W"), (136, 73, "E"), (152, 73, "W"), (124, 56, "S"), (124, 64, "N"), (164, 56, "S"), (164, 64, "N")]:
    BENCH(x, z, f)
SP("planter", 144, 50, 0); SP("planter", 144, 70, 0); SP("planter", 134, 60, 90); SP("planter", 154, 60, 90)
SP("kiosk", 128, 50, 180); SP("umbrella", 122, 48); SP("umbrella", 117, 51)
LAMP(137, 53, "E"); LAMP(151, 67, "W"); LAMP(137, 67, "E"); LAMP(151, 53, "W")

# C1 — спорт и рынок: спортзал, площадка, парковка
x0, z0, x1, z1 = BLOCK("C", 1)
dn = ROW("N", z0, x0, x1, ["019", "017", "012", "027"])
ds = ROW("S", z1, x0, x1, ["018", "012"])
ROW("E", x1, z0 + dn, z1 - ds, ["009", "030"])
ROW("W", x0, z0 + dn, z1 - ds, ["009", "026"])
O("neon_terrain_textures_1_004", 227, 59, 90, 1.0, "Props", "flat", 0.07)
O("neon_Cube_209", 216, 59, 90); O("neon_Cube_209", 238, 59, -90)
O("neon_Cube_001", 221, 70.5, 90); O("neon_Cube_001", 233, 70.5, 90)
PARKING(206, 42, 250, 48, rows=1)
TREE(210, 72); TREE(246, 72, 1.0, True)

# D1 — дома у моря
x0, z0, x1, z1 = BLOCK("D", 1)
dn = ROW("N", z0, x0, x1, ["030", "016", "024", "031", "027"])
ds = ROW("S", z1, x0, x1, ["009", "026", "023", "028"])
ROW("E", x1, z0 + dn, z1 - ds, ["005", "029", "003"])
ROW("W", x0, z0 + dn, z1 - ds, ["028", "029", "027"])
for (x, z) in [(300, 52), (312, 48), (324, 52), (304, 66), (320, 66), (312, 58)]:
    TREE(x, z, 1.0, x % 2 == 0)
BENCH(306, 58, "E"); BENCH(318, 58, "W")

# A2 — многоэтажки с парковкой во дворе
x0, z0, x1, z1 = BLOCK("A", 2)
dn = ROW("N", z0, x0, x1, ["007", "009", "026", "004"])
ds = ROW("S", z1, x0, x1, ["007", "025", "006", "030"])
ROW("E", x1, z0 + dn, z1 - ds, ["008", "028", "029"])
ROW("W", x0, z0 + dn, z1 - ds, ["003", "006", "005"])
PARKING(38, 132, 82, 156, rows=2)
TREE(40, 144); TREE(82, 144, 1.0, True); SP("planter", 50, 144, 0); SP("planter", 72, 144, 0)

# B2 — торговый квартал с рынком внутри
x0, z0, x1, z1 = BLOCK("B", 2)
dn = ROW("N", z0, x0, x1, ["017", "012", "023", "026", "027"])
ds = ROW("S", z1, x0, x1, ["018", "012"])
ROW("E", x1, z0 + dn, z1 - ds, ["024", "031", "029"])
ROW("W", x0, z0 + dn, z1 - ds, ["008", "028", "029"])
for (x, z) in [(132, 136), (144, 136), (156, 136)]:
    SP("kiosk", x, z, 0)
for (x, z) in [(132, 148), (144, 148), (156, 148)]:
    SP("umbrella", x, z); BENCH(x + 2.5, z, "W")
TREE(126, 142, 0.9); TREE(162, 142, 0.9, True)

# C2 — центральная площадь
x0, z0, x1, z1 = BLOCK("C", 2)
dn = ROW("N", z0, x0, x1, ["016", "031", "024", "016", "031"])
O("neon_Cube_043", 228, 140, 0, 1.0, "Landmarks", "building")
SP("fountain", 228, 166, 0, 1.4, "Landmarks", "building")
O("neon_Cylinder_002", 200, 134, 0, 1.0, "Landmarks", "building")
for z in range(132, 178, 9):
    TREE(198 if z != 134 else 206, z, 1.0, z % 2 == 0); TREE(258, z, 1.0, z % 2 == 1)
for (x, z) in [(212, 160), (244, 160), (212, 172), (244, 172)]:
    SP("planter", x, z, 90)
for a in range(4):
    ang = a * PI / 2 + PI / 4
    BENCH(228 + math.sin(ang) * 10.5, 166 + math.cos(ang) * 10.5, ["S", "E", "N", "W"][a])
for (x, z) in [(214, 132), (242, 132), (214, 150), (242, 150)]:
    LAMP(x, z, "N")
SP("kiosk", 206, 152, 90); SP("kiosk", 250, 152, -90)
SP("umbrella", 248, 162); SP("umbrella", 248, 170); SP("umbrella", 208, 166)

# D2 — полиция, отель, служебная парковка
x0, z0, x1, z1 = BLOCK("D", 2)
dn = ROW("N", z0, x0, x1, ["020", "007", "030", "027"])
ds = ROW("S", z1, x0, x1, ["011", "009", "006", "027"])
ROW("E", x1, z0 + dn, z1 - ds, ["005", "029"])
ROW("W", x0, z0 + dn, z1 - ds, ["008", "028"])
for x in (291.6, 294.5, 297.4, 300.3, 303.2, 306.1):
    CAR("Cube_039", x, 135, "S")
CAR("Cube_037", 318, 140, "E"); CAR("Cube_039", 330, 137, "N")
O("carto_Cube_047", 288, 142, 0)

# A3 — большой парк с прудом
x0, z0, x1, z1 = BLOCK("A", 3)
SP("pond", 46, 238, 0, 1.4, "Landmarks", "building")
for zz in (z0 + 2, z1 - 2):
    for xx in (x0 + 6, x0 + 18, x1 - 18, x1 - 6):
        SP("hedge", xx, zz, 0)
for xx in (x0 + 2, x1 - 2):
    for zz in (z0 + 6, z1 - 6):
        SP("hedge", xx, zz, 90)
for (x, z) in [(30, 200), (42, 202), (56, 200), (70, 202), (84, 200), (90, 212), (30, 252), (36, 262), (52, 258),
               (66, 256), (80, 258), (90, 250), (72, 238), (88, 236), (64, 222), (78, 222)]:
    TREE(x, z, 1.0 + (x % 3) * 0.1, (x + z) % 2 == 0)
for (x, z, f) in [(60, 238, "W"), (46, 224, "S"), (46, 252, "N"), (32, 238, "E")]:
    BENCH(x, z, f)
SP("kiosk", 72, 216, 180); SP("umbrella", 78, 212); SP("umbrella", 66, 212)
LAMP(36, 220, "E"); LAMP(58, 220, "W"); LAMP(72, 230, "S")

# B3 — деловой центр: банк, отель, небоскрёбы
x0, z0, x1, z1 = BLOCK("B", 3)
ROW("N", z0, x0, x1, ["015", "011", "004"])
ROW("S", z1, x0, x1, ["neon_Cube_034", "neon_Cube_046", "neon_Cube_012", "neon_Cube_015"])
SP("planter", 144, 228, 0); TREE(130, 228, 0.8); TREE(158, 228, 0.8, True)

# C3 — отели и башни
x0, z0, x1, z1 = BLOCK("C", 3)
dn = ROW("N", z0, x0, x1, ["014", "016", "024", "031"])
ds = ROW("S", z1, x0, x1, ["neon_Cube_095", "neon_Cube_097", "neon_Cube_019", "neon_Cube_032"])
ROW("E", x1, z0 + dn, z1 - ds, ["neon_Cube_098", "neon_Cube_010"])
ROW("W", x0, z0 + dn, z1 - ds, ["neon_Cube_002", "neon_Cube_047"])
TREE(228, 228, 0.9); SP("fountain", 228, 228, 0, 0.6, "Landmarks", "building") if False else None

# D3 — больница
x0, z0, x1, z1 = BLOCK("D", 3)
dn = ROW("N", z0, x0, x1, ["013", "024", "031", "027"])
ds = ROW("S", z1, x0, x1, ["009", "026", "023", "025"])
ROW("E", x1, z0 + dn, z1 - ds, ["005", "029"])
ROW("W", x0, z0 + dn, z1 - ds, ["008", "006"])
PARKING(290, 228, 334, 240, rows=2)

# A4 — заправка, рынок, автосалон во дворе
x0, z0, x1, z1 = BLOCK("A", 4)
dn = ROW("N", z0, x0, x1, ["021", "017", "012", "027", "004"])
ds = ROW("S", z1, x0, x1, ["001", "002", "001", "027"])
ROW("E", x1, z0 + dn, z1 - ds, ["005", "029", "003"])
ROW("W", x0, z0 + dn, z1 - ds, ["028", "001", "027"])
PARKING(38, 302, 82, 322, rows=2, fill=(1,))
SP("billboard_3", 60, 297, 0, 1.0, "Props", "building")
for (x, z, k) in [(28, 296, "carto_Cylinder_004"), (29.4, 296.6, "carto_Cylinder_004"), (28.2, 298, "carto_Cylinder_003")]:
    O(k, x + 8, z - 4)

# B4 — вокзал и стоянка такси
x0, z0, x1, z1 = BLOCK("B", 4)
dn = ROW("N", z0, x0, x1, ["017", "010", "012", "016"])
ds = ROW("S", z1, x0, x1, ["030", "006", "008", "003", "027"])
ROW("E", x1, z0 + dn, z1 - ds, ["024", "031", "027"])
ROW("W", x0, z0 + dn, z1 - ds, ["029", "028", "008"])
for x in (128, 131, 134, 137, 140, 143):
    CAR("Plane", x, 309, "S")
SP("kiosk", 156, 312, 0); TREE(122, 318); TREE(160, 320, 1.0, True); SP("planter", 146, 320, 0)

# C4 — жилой квартал
x0, z0, x1, z1 = BLOCK("C", 4)
dn = ROW("N", z0, x0, x1, ["001", "002", "005", "029"])
ds = ROW("S", z1, x0, x1, ["027", "001", "003", "028", "027"])
ROW("E", x1, z0 + dn, z1 - ds, ["005", "029", "002"])
ROW("W", x0, z0 + dn, z1 - ds, ["003", "028", "001"])
for (x, z) in [(212, 300), (226, 296), (240, 300), (212, 324), (244, 324)]:
    TREE(x, z, 1.0, x % 2 == 0)
O("neon_terrain_textures_1_004", 228, 312, 90, 0.7, "Props", "flat", 0.07)
BENCH(220, 304, "S"); BENCH(236, 304, "S")

# D4 — порт: склады из контейнеров
x0, z0, x1, z1 = BLOCK("D", 4)
dn = ROW("N", z0, x0, x1, ["012", "017", "027", "001", "027"])
cont = ["carto_Cube_042", "carto_Cube_043", "carto_Cube_044", "carto_Cube_045"]
i = 0
for z in (302, 320):
    for x in range(282, 346, 4):
        k = cont[i % 4]; i += 1
        O(k, x, z, 0)
        if (x // 4 + z) % 3 != 0:
            O(cont[(i + 1) % 4], x, z, 0, 1.0, "Props", "stack", 3.77)
for (x, z) in [(290, 338), (310, 338)]:
    CAR("Cube_036", x, z, "E")
for (x, z, k) in [(330, 340, "carto_crate_03"), (331.2, 340.4, "carto_Cube"), (330.4, 341.6, "carto_crate_03"),
                  (300, 312, "carto_Cylinder_002"), (301.5, 312.4, "carto_Cylinder_005"), (300.6, 313.8, "carto_Cylinder_002")]:
    O(k, x, z, (x * 13) % 90)

# ======================================================================
# Улицы: фонари, деревья, светофоры, гидранты, урны, остановки, машины
ROADS_X = [12, 96, 180, 264, 348]   # левый край клетки вертикальных дорог
ROADS_Z = [12, 96, 180, 264, 348]
MAIN_X, MAIN_Z = 180, 180
for rz in ROADS_Z:
    for x in range(30, 348, 21):
        if any(abs(x - (rx + 6)) < 9 for rx in ROADS_X):
            continue
        LAMP(x, rz + 1.0, "S") if (x // 21) % 2 == 0 else LAMP(x, rz + 11.0, "N")
        if rz == MAIN_Z and (x // 21) % 2 == 1:
            TREE(x + 10, rz + 1.0, 0.85, True); TREE(x + 10, rz + 11.0, 0.85)
for rx in ROADS_X[:-1]:
    for z in range(30, 348, 21):
        if any(abs(z - (r + 6)) < 9 for r in ROADS_Z):
            continue
        LAMP(rx + 1.0, z, "E") if (z // 21) % 2 == 0 else LAMP(rx + 11.0, z, "W")
        if rx == MAIN_X and (z // 21) % 2 == 1:
            TREE(rx + 1.0, z + 10, 0.85); TREE(rx + 11.0, z + 10, 0.85, True)
# светофоры на перекрёстках (на углах по диагонали)
for rx in ROADS_X[1:-1]:
    for rz in ROADS_Z[1:-1]:
        SP("traffic_light", rx + 0.9, rz + 0.9, 0, 1.0, "Props")
        SP("traffic_light", rx + 11.1, rz + 11.1, 180, 1.0, "Props")
        SP("traffic_light", rx + 11.1, rz + 0.9, 90, 1.0, "Props")
        SP("traffic_light", rx + 0.9, rz + 11.1, -90, 1.0, "Props")
# гидранты, урны, почтовые ящики
k = 0
for rz in ROADS_Z[1:-1]:
    for x in range(40, 340, 42):
        k += 1
        SP("hydrant", x + 5, rz + 1.2) if k % 2 else O("carto_Cube_041", x + 5, rz + 10.8, 180)
        O("neon_Can", x - 8, rz + 10.8) if k % 3 == 0 else None
# остановки на главных улицах
for (x, z, yaw) in [(60, 191.0, 180), (140, 181.0, 0), (300, 191.0, 180), (236, 181.0, 0)]:
    O("carto_Cube_022", x, z, yaw)
for (x, z, yaw) in [(181.0, 60, 90), (191.0, 140, -90), (181.0, 300, 90), (191.0, 250, -90)]:
    O("carto_Cube_022", x, z, yaw)
# рекламные щиты на углах кварталов (смотрят на перекрёсток)
for i, (x, z, yaw) in enumerate([(378, 120, -90), (378, 262, -90), (92, 198, 135), (112, 92, -45), (172, 26, 225)]):
    SP(f"billboard_{i}", x, z, yaw, 1.0, "Props")
# машины у тротуаров вдоль всех улиц (полоса у бордюра)
k = 0
for rz in ROADS_Z:
    for x in range(34, 344, 13):
        k += 1
        if any(abs(x - (rx + 6)) < 12 for rx in ROADS_X) or k % 3 == 0:
            continue
        if k % 2:
            CAR(NEXT_CAR(), x, rz + 3.3, "W")
        else:
            CAR(NEXT_CAR(), x, rz + 8.7, "E")
for rx in ROADS_X[:-1]:
    for z in range(34, 344, 13):
        k += 1
        if any(abs(z - (r + 6)) < 12 for r in ROADS_Z) or k % 3 == 0:
            continue
        if k % 2:
            CAR(NEXT_CAR(), rx + 3.3, z, "S")
        else:
            CAR(NEXT_CAR(), rx + 8.7, z, "N")
CAR("neon_mainframe_002", 186, 200, "N"); CAR("neon_mainframe_007", 100, 186, "E")

# ======================================================================
# Набережная, пляж, пирс
SHORE = 384
SP("pier", SHORE - 8, 186, 0, 1.0, "Landmarks", "pier")
for z in range(18, 372, 16):
    if abs(z - 186) > 10:
        LAMP(361, z, "W")
        BENCH(363, z + 8, "E")
for z in range(26, 372, 22):
    if abs(z - 186) > 14:
        SP("umbrella", 374, z, z * 7 % 360); TREE(368, z + 11, 0.9, z % 2 == 0)
SP("kiosk", 370, 170, -90); SP("kiosk", 370, 202, -90)
LAMP(SHORE + 2, 182, "S"); LAMP(SHORE + 2, 190, "N"); LAMP(SHORE + 28, 182, "S"); LAMP(SHORE + 28, 190, "N")
LAMP(SHORE + 58, 178, "S"); LAMP(SHORE + 58, 194, "N")

# ======================================================================
# Окрестности: лес и горы
for t in range(-20, 400, 9):
    j = (t * 7) % 5
    TREE(-8 - j, t, 1.2 + j * 0.08, t % 3 == 0)
    TREE(-20 - j * 2, t + 4, 1.4 + j * 0.06, t % 3 == 1)
    if t < 356:
        TREE(t + j, -8 - j, 1.2 + j * 0.07, t % 3 == 1)
        TREE(t + 4, -20 - j * 2, 1.4, t % 3 == 2)
        TREE(t - j, 392 + j, 1.2 + j * 0.06, t % 3 == 2)
        TREE(t + 4, 404 + j * 2, 1.4, t % 3 == 0)
for (x, z, r, h) in [(-160, -120, 220, 70), (-220, 140, 260, 95), (-150, 420, 240, 80), (60, -220, 260, 90),
                     (260, -230, 240, 75), (120, 560, 300, 85), (340, 520, 220, 60), (-60, 640, 280, 110), (-380, 250, 300, 130)]:
    add("Hills", "special:hill", x, z, 0.0, 1.0, "hill", 0.0, (r, h, r))

# ======================================================================
# Проверки
def footprint(it):
    w, h, d = size(it["key"], it["s"])
    if abs(math.sin(it["yaw"])) > 0.7: w, d = d, w
    return (it["x"] - w / 2, it["z"] - d / 2, it["x"] + w / 2, it["z"] + d / 2)

def cell(x, z):
    cx, cz = int(x // 12), int(z // 12)
    if 0 <= cz < len(MAP) and 0 <= cx < len(MAP[cz]):
        return MAP[cz][cx]
    return "."

problems = 0
blds = [it for it in items if it["kind"] == "building"]
for i in range(len(blds)):
    a = footprint(blds[i])
    bad = False
    for px in (a[0] + 0.3, (a[0] + a[2]) / 2, a[2] - 0.3):
        for pz in (a[1] + 0.3, (a[1] + a[3]) / 2, a[3] - 0.3):
            if cell(px, pz) == "#": bad = True
    if bad:
        print("НА ДОРОГЕ:", blds[i]["key"], round(blds[i]["x"], 1), round(blds[i]["z"], 1)); problems += 1
    for j in range(i + 1, len(blds)):
        b = footprint(blds[j])
        if a[0] < b[2] - 0.05 and b[0] < a[2] - 0.05 and a[1] < b[3] - 0.05 and b[1] < a[3] - 0.05:
            print("ПЕРЕСЕЧЕНИЕ:", blds[i]["key"], [round(v, 1) for v in a], blds[j]["key"], [round(v, 1) for v in b]); problems += 1
# предметы не должны стоять внутри зданий
for it in items:
    if it["kind"] in ("building", "hill", "pier", "flat"): continue
    for b in blds:
        f = footprint(b)
        if f[0] + 0.2 < it["x"] < f[2] - 0.2 and f[1] + 0.2 < it["z"] < f[3] - 0.2:
            print("ВНУТРИ ЗДАНИЯ:", it["key"], round(it["x"], 1), round(it["z"], 1), "в", b["key"]); problems += 1; break
from collections import Counter
print("объектов:", len(items), Counter(it["group"] for it in items), "проблем:", problems)

# ======================================================================
# Запись сцены
keys = sorted({it["key"] for it in items})
ext = {}
lines = []
for i, k in enumerate(keys):
    path = f"res://scenes/city/special/{k[8:]}.tscn" if k.startswith("special:") else f"res://assets/parts/{k}.tscn"
    ext[k] = i + 2
    lines.append(f'[ext_resource type="PackedScene" path="{path}" id="{i + 2}"]')
out = [f"[gd_scene load_steps={len(keys) + 2} format=3]", "",
       '[ext_resource type="Script" path="res://scripts/world/city_ground.gd" id="1"]'] + lines + [""]
out += ['[node name="City" type="Node3D"]', "", '[node name="Ground" type="Node3D" parent="."]', 'script = ExtResource("1")', ""]
out += ['[node name="Spawn" type="Marker3D" parent="."]', "transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 228, 0.2, 177)", ""]
groups = []
for it in items:
    if it["group"] not in groups: groups.append(it["group"])
for g in groups:
    out += [f'[node name="{g}" type="Node3D" parent="."]', ""]
count = {}
for it in items:
    nm = it["key"].replace("special:", "").replace("neon_", "").replace("carto_", "")
    count[nm] = count.get(nm, 0) + 1
    s, yaw = it["s"], it["yaw"]
    sx, sy, sz = it["sv"] if it["sv"] else (s, s, s)
    c, sn = math.cos(yaw), math.sin(yaw)
    y = it["y"]
    out += [f'[node name="{nm}_{count[nm]}" parent="{it["group"]}" instance=ExtResource("{ext[it["key"]]}")]',
            f"transform = Transform3D({c * sx:.5f}, 0, {sn * sz:.5f}, 0, {sy:.5f}, 0, {-sn * sx:.5f}, 0, {c * sz:.5f}, {it['x']:.2f}, {y:.2f}, {it['z']:.2f})", ""]
open("scenes/city/city.tscn", "w").write("\n".join(out))
