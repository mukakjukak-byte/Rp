# Ручная расстановка города -> scenes/city/city.tscn
# Здесь записаны мои решения: какие здания в каком квартале и в каком порядке
# стоят вдоль улиц, где деревья, машины, фонари и т.д.
# Помощник ROW лишь ставит выбранные мной дома вплотную вдоль линии тротуара.
import json, math, re

S = json.load(open("assets/parts/sizes.json"))
MAP = open("assets/maps/city_map.txt").read().split()
PI = math.pi
YAW = {"N": PI, "S": 0.0, "E": PI / 2, "W": -PI / 2}
items = []
PLINTH_H = 0.32   # высота цоколя зданий (= tools/make_special_scenes.py)
SPECIAL_SIZE = {"fountain": (9, 4, 9), "pond": (14, 1, 14), "pier": (0, 0, 0), "traffic_light": (0.3, 5, 0.3),
                "hydrant": (0.5, 1, 0.5), "planter": (4, 0.9, 1.4), "hedge": (6, 0.85, 1), "kiosk": (3.2, 2.8, 2.4),
                "umbrella": (3, 3, 3), "hill": (1, 1, 1), "bench": (0.6, 1, 1.8),
                "monument": (9, 22, 9), "gazebo": (10.4, 8.5, 10.4), "tvtower": (12, 69, 12),
                "cone": (0.46, 0.75, 0.46), "plinth": (1, 1, 1), "steps": (1, 0.32, 0.7), "ball": (0.44, 0.44, 0.44), "beachball": (0.8, 0.8, 0.8)}
for i in range(5): SPECIAL_SIZE[f"billboard_{i}"] = (0.6, 12, 0.6)

# Подгонка паков под рост игрока (1.73 м), дверь должна быть ~2.1-2.5 м — проверено по снимкам фасадов
# (tools/door_test.gd): у мегапака двери ровно в рост человека, заправка игрушечная,
# у кафе icity двери под 4 м, у кирпичных urban — около 3 м.
def KS(key):
    if key.startswith("mega_"): return 1.2
    if key == "carto_Cube_021": return 1.35          # заправка
    if key in ("icity_tenda_005", "icity_tenda_006", "icity_vetro_016"): return 0.7
    if key.startswith("urban_Building"): return 0.8
    return 1.0

def size(key, s=1.0):
    if key.startswith("special:"):
        w, h, d = SPECIAL_SIZE[key[8:]]
    else:
        w, h, d = S[key]
    s *= KS(key)
    return w * s, h * s, d * s

def add(group, key, x, z, yaw, s=1.0, kind="prop", y=0.0, sv=None):
    items.append(dict(group=group, key=key, x=x, z=z, yaw=yaw, s=s, kind=kind, y=y, sv=sv))

# у этих моделей вход/вывеска на «задней» стороне — разворачиваю фасадом к улице (проверено scale_test)
FLIP = {"carto_Cube_017", "gr_Commercial_10_9", "gr_Commercial_11_10", "gr_Commercial_3_4", "gr_Commercial_6_6",
        "gr_Commercial_7_7", "gr_Residential_10_001_490", "gr_Residential_6_001_373", "gr_Residential_8_001_488",
        "gr_Modern_Office_001_42", "icity_vetro_016"}

def B(key, face, along, line, s=1.0, group="Buildings"):
    w, h, d = size(key, s)
    if face == "N": x, z = along, line + 0.5 + d / 2
    elif face == "S": x, z = along, line - 0.5 - d / 2
    elif face == "E": x, z = line - 0.5 - d / 2, along
    else: x, z = line + 0.5 + d / 2, along
    # здание стоит на каменном цоколе, к улице спускается лестница в две ступени
    add(group, key, x, z, YAW[face] + (PI if key in FLIP else 0.0), s, "building", PLINTH_H)
    yaw = YAW[face]
    add("Props", "special:plinth", x, z, yaw, 1.0, "flat", 0.0, (w + 0.2, PLINTH_H, d + 0.2))
    fx, fz = math.sin(yaw), math.cos(yaw)          # куда смотрит фасад
    sw = max(1.8, min(w * 0.6, 4.0))
    off = 0.0
    if key.startswith("ref_"):
        # лестница там, где на рисунке дверь (и нарисованы ступеньки)
        off, sw = REF_META[key[4:]]["door"]
    lx, lz = math.cos(yaw), -math.sin(yaw)          # «вправо» по фасаду
    add("Props", "special:steps", x + fx * (d / 2 + 0.1) + lx * off, z + fz * (d / 2 + 0.1) + lz * off, yaw, 1.0, "flat", 0.0, (sw, 1.0, 1.0))
    return d

# здания по рисунку пользователя (tools/ref_buildings.py) вместо похожих из пака
REF = {"carto_Cube_012": "ref_bakery", "carto_Cube_017": "ref_restaurant", "carto_Cube_004": "ref_purple"}
REF_META = json.load(open("tools/ref/ref_buildings.json"))

def FULL(k):
    k = _FULL(k)
    return REF.get(k, k)

def _FULL(k):
    if k.startswith(("neon_", "carto_", "mega_", "cars_", "icity_", "gr_", "simple_", "town_", "msk_", "urban_", "ref_")): return k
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
    pos = a if len(keys) > 1 else a + (span - total) / 2
    depth = 0
    for i, (k, w) in enumerate(zip(full, ws)):
        depth = max(depth, B(k, face, pos + w / 2, line, s))
        pos += w + gap
        if gap > 3.5 and i < len(keys) - 1:
            GAP_GREEN(face, line, pos - gap / 2, gap)
    return depth + 0.5

def GAP_GREEN(face, line, along, gap):
    """Промежуток между домами — маленький сквер: дерево и изгородь вдоль тротуара."""
    inward = {"N": 1, "S": -1, "E": -1, "W": 1}[face]
    big = gap > 5.0      # крупное дерево влезает только в широкий промежуток
    if face in ("N", "S"):
        if big: TREE(along, line + inward * 4.0, 0.6, int(along) % 2 == 0)
        else: BUSH(along, line + inward * 3.5, True, 0.8)
        if gap > 4.5:
            BUSH(along - 1.7, line + inward * 3.6, int(along) % 3 == 0, 0.75); BUSH(along + 1.7, line + inward * 3.4, False, 0.7)
        if gap > 5.5: HEDGE(along, line + inward * 1.0, 0, min(gap - 1.5, 6) / 6)
    else:
        if big: TREE(line + inward * 4.0, along, 0.6, int(along) % 2 == 0)
        else: BUSH(line + inward * 3.5, along, True, 0.8)
        if gap > 4.5:
            BUSH(line + inward * 3.6, along - 1.7, int(along) % 3 == 0, 0.75); BUSH(line + inward * 3.4, along + 1.7, False, 0.7)
        if gap > 5.5: HEDGE(line + inward * 1.0, along, 90, min(gap - 1.5, 6) / 6)

def O(key, x, z, yaw_deg=0.0, s=1.0, group="Props", kind="prop", y=0.0):
    add(group, key, x, z, math.radians(yaw_deg), s, kind, y)

def SP(name, x, z, yaw_deg=0.0, s=1.0, group="Props", kind="prop"):
    O("special:" + name, x, z, yaw_deg, s, group, kind)

def CAR(key, x, z, heading):
    key = FULL(key)
    yaw = YAW[heading] + (PI / 2 if key.startswith("neon_") else 0.0) + (PI if key.startswith("cars_") else 0.0)
    add("Vehicles", key, x, z, yaw, 1.0, "car")

def TREE(x, z, s=1.0, alt=False):
    """Дерево города: мои мультяшные круглые (tools/veg), два вида крон; размер как у прежних деревьев пака."""
    O("veg_tree2" if alt else "veg_tree", x, z, (x * 37 + z * 11) % 360, s * 1.8, "Trees", "tree")

# своя мультяшная зелень (tools/veg): куст, цветущий куст, кипарис, круглое дерево
S.update({"veg_bush": [1.72, 1.13, 1.54], "veg_bush_flower": [1.47, 0.96, 1.31],
          "veg_cypress": [1.13, 2.79, 1.15], "veg_tree": [3.76, 5.35, 3.06], "veg_hedge": [6.0, 0.85, 1.0], "veg_tree2": [2.6, 6.4, 2.5], "veg_palm": [1.0, 7.0, 1.0]})
def PALM(x, z, s=1.0):
    """Пальма (tools/veg/palm.gd) — пляж и набережная."""
    O("veg_palm", x, z, (x * 41 + z * 13) % 360, s, "Trees", "tree")

def HEDGE(x, z, yaw=0.0, s=1.0):
    """Живая изгородь из комков листвы (tools/veg) — в одном стиле с кустами."""
    O("veg_hedge", x, z, yaw, s, "Bushes", "bush")
def BUSH(x, z, flower=False, s=1.0):
    O("veg_bush_flower" if flower else "veg_bush", x, z, (x * 53 + z * 29) % 360, s, "Bushes", "bush")

def CYPRESS(x, z, s=1.0):
    O("veg_cypress", x, z, (x * 17 + z * 7) % 360, s, "Bushes", "tree")

def RTREE(x, z, s=0.85):
    O("veg_tree", x, z, (x * 37 + z * 11) % 360, s, "Trees", "tree")

def FREE(x, z, r=1.0):
    """Место свободно: рядом нет предметов, и оно не внутри здания/ориентира."""
    for it in items:
        if it["kind"] in ("flat", "hill"): continue
        if it["kind"] in ("building",) or it["group"] == "Landmarks":
            if "fp" in it: f = it["fp"]
            else:
                w, h, d = size(it["key"], it["s"])
                if abs(math.sin(it["yaw"])) > 0.7: w, d = d, w
                f = (it["x"] - w / 2, it["z"] - d / 2, it["x"] + w / 2, it["z"] + d / 2)
            if f[0] - r < x < f[2] + r and f[1] - r < z < f[3] + r: return False
        elif math.hypot(it["x"] - x, it["z"] - z) < r + 0.4:
            return False
    return True

def PARK_GREEN(x0, z0, x1, z1):
    """Парк: цветущие кусты по углам, кипарисы по сторонам входов, кусты у деревьев."""
    for (x, z) in [(x0 + 1.8, z0 + 1.8), (x1 - 1.8, z0 + 1.8), (x0 + 1.8, z1 - 1.8), (x1 - 1.8, z1 - 1.8)]:
        if FREE(x, z, 0.8): BUSH(x, z, True)
    mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
    for d in (-3.4, 3.4):
        CYPRESS(mx + d, z0 + 1.2, 0.9); CYPRESS(mx + d, z1 - 1.2, 0.9)
        CYPRESS(x0 + 1.2, mz + d, 0.9); CYPRESS(x1 - 1.2, mz + d, 0.9)
    for it in [i for i in items if i["kind"] == "tree" and i["key"].startswith("veg_tree")
               and x0 + 3 < i["x"] < x1 - 3 and z0 + 3 < i["z"] < z1 - 3]:
        k = int(it["x"] + it["z"])
        bx, bz = it["x"] + (1.7 if k % 2 else -1.7), it["z"] + 0.9
        if FREE(bx, bz, 0.8):
            BUSH(bx, bz, k % 3 == 0, 0.8)

def LAMP(x, z, toward):
    O("neon_Light_01_001", x, z, {"N": 90, "S": -90, "E": 0, "W": 180}[toward], 1.0, "Lamps", "lamp")

def BENCH(x, z, face):
    """Скамейка; face — куда смотрит сидящий."""
    SP("bench", x, z, {"N": -90, "S": 90, "E": 180, "W": 0}[face], 1.0, "Props")

def BENCH_TO(x, z, tx, tz):
    """Скамейка, повёрнутая к точке (tx, tz)."""
    dx, dz = tx - x, tz - z
    O("special:bench", x, z, math.degrees(math.atan2(dz, -dx)), 1.0, "Props")

def BLOCK(bx, bz):
    """Квартал 36x36 м между улицами (bx, bz = 0..5 с северо-запада)."""
    x0 = 24 + bx * 48
    z0 = 24 + bz * 48
    return x0, z0, x0 + 36, z0 + 36

# машины — только из пака пользователя (Ultimate Low-Poly Car Pack); машины из паков города убраны
CARS = ["cars_Mercedes", "cars_Ford", "cars_Land_Rover", "cars_Ferrari_001", "cars_Artura", "cars_Sterrato",
        "cars_Mercedes_001", "cars_Ford_001", "cars_Land_Rover_001", "cars_Artura_001", "cars_Ferrari", "cars_Sterrato_001",
        "cars_Zenvo", "cars_Zenvo_001"]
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
# Мои наборы домов. Ширина фасадов при масштабе 0.9: дома 5.5–8.6 м, многоэтажки 6–10 м.
HOUSES = ["001", "005", "029", "002", "030", "027", "028", "003"]
APTS = ["007", "009", "006", "008", "026", "004", "023", "025"]
TALL = ["026", "023", "004", "025"]
HOTELS = ["016", "024", "031", "014"]
SHOPS = ["012", "017", "027"]
# Мегапак (масштаб 1.2): коттеджи, жилые дома, магазины, офисные башни
def M(name):
    """Ключ детали мегапака по имени модели (dh001, a019_type2, c004v2...)."""
    return next(k for k in S if re.fullmatch(r"mega_%s_\d+" % name, k))
DH = [M("dh%03d" % i) for i in range(1, 22)]
MAPT = [M("a%03d" % i) for i in range(1, 21)] + [M("a019_type%d" % i) for i in (2, 3, 4)]
MSHOP = [M("c%03d" % i) for i in (2, 7, 12, 13, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31)]
MTOWER = [M("c%03d" % i) for i in (1, 3, 5, 6, 8, 9, 10, 11, 14, 15, 16, 17, 18, 19, 20,
                                   32, 33, 35, 36, 37, 38, 39, 40, 41)] + [M("c004"), M("c004v2")]
# Новые паки (только здания)
# простые дома gr_ с голыми стенами (2, 4, 5, 7, 9) убраны — вместо них мультяшные домики мегапака
GR_HOUSE = ["gr_Residential_8_001_488", M("dh004"), "gr_Residential_10_001_490", M("dh007"),
            "gr_Residential_6_001_373", M("dh013"), M("dh002"), M("dh009")]
IC_HOUSE = ["icity_casa_006", "icity_Icosphere_008", "icity_base_casa_002"]
IC_CAFE = ["icity_tenda_005", "icity_pizzeria", "icity_tenda_006", "icity_vetro_016", "icity_barber_shop"]
# магазины с пустыми фасадами и чёрными провалами (1_1, 3_4, 10_9, 5_5) заменены
GR_SHOP = ["gr_Commercial_6_6", "icity_tenda_005", "gr_Commercial_7_7", "icity_vetro_016", "gr_Commercial_11_10",
           "icity_tenda_006", "gr_Commercial_2_002_3", "icity_pizzeria"]
URBAN = ["urban_Building_%d" % i for i in (4, 2, 6, 3, 5, 7, 9, 8, 1)]
# голые панельки simple_Apartment заменены кирпичными домами urban_
SAPT = ["urban_Building_%d" % i for i in (7, 5, 9, 2, 6, 4)]
STOWER = ["simple_Skyscraper%d" % i for i in (1, 3, 5, 2, 4)]
TOWN = ["town_Building%s" % s for s in ("12_4", "3_15", "11_3", "20_13", "15_7", "13_5", "2_12", "18_10", "4_16",
                                         "10_2", "16_8", "5_17", "7_19", "21_14", "1_1", "8_20", "17_9")]

TOWN_TALL = ["town_Building%s" % s for s in ("1_1", "8_20", "7_19", "17_9", "2_12", "11_3")]

def P(pool, start, n):
    """n домов из набора подряд, начиная с start (по кругу)."""
    return [pool[(start + i) % len(pool)] for i in range(n)]

def FILLROW(face, line, a, b, pool, start=0, gap=0.8):
    """Ставит дома из моего набора по порядку вдоль стороны квартала так, чтобы не было дыр."""
    if not pool or b - a < 5:
        return 0.0
    full = [FULL(k) for k in pool]
    span = b - a
    chosen, total, i = [], 0.0, start
    while True:
        k = full[i % len(full)]
        need = size(k)[0] + (gap if chosen else 0)
        if total + need <= span:
            chosen.append(k); total += need; i += 1
            continue
        fits = [q for q in full if total + size(q)[0] + (gap if chosen else 0) <= span]
        if not fits:
            break
        q = max(fits, key=lambda q: size(q)[0])
        total += size(q)[0] + (gap if chosen else 0); chosen.append(q)
    return ROW(face, line, a, b, chosen) if chosen else 0.0

GAS_ZONES = []
GAS_D = 0.0
def GAS(x0, z0):
    """Заправка на углу квартала: своя площадка без цоколя и лестниц, перед навесом пусто (заезд машин).
    Возвращает ширину участка вдоль улицы."""
    global GAS_D
    w, h, d = size("carto_Cube_021")
    lot_w = w + 5.0
    x, z = x0 + 0.5 + lot_w / 2, z0 + 0.5 + 1.5 + d / 2
    add("Props", "special:plinth", x, z - 0.5, YAW["N"], 1.0, "flat", 0.0, (lot_w, 0.06, d + 3.0))
    add("Buildings", "carto_Cube_021", x, z, YAW["N"], 1.0, "building", 0.06)
    GAS_D = d + 3.5
    # перед заправкой и на тротуаре у въезда ничего не ставим
    GAS_ZONES.append((x0, z0 - 4.0, x0 + 0.5 + lot_w, z0 + GAS_D))
    return lot_w + 1.0

def BLK(bx, bz, n, s, e, w, start=0):
    """Квартал: дома по 4 сторонам. Возвращает внутренний двор (x0, z0, x1, z1)."""
    x0, z0, x1, z1 = BLOCK(bx, bz)
    dn = FILLROW("N", z0, x0, x1, n, start)
    ds = FILLROW("S", z1, x0, x1, s, start + 1)
    de = FILLROW("E", x1, z0 + dn, z1 - ds, e, start + 2)
    dw = FILLROW("W", x0, z0 + dn, z1 - ds, w, start + 3)
    return (x0 + dw + 1.0, z0 + dn + 1.0, x1 - de - 1.0, z1 - ds - 1.0)

def YARD(r, kind="garden"):
    """Двор внутри квартала."""
    ix0, iz0, ix1, iz1 = r
    cx, cz = (ix0 + ix1) / 2, (iz0 + iz1) / 2
    w, d = ix1 - ix0, iz1 - iz0
    if w < 6 or d < 6:
        return
    if kind == "parking":
        PARKING(ix0 + 1, cz - 7.5, ix1 - 1, cz + 7.5, rows=2)
        if w > 14: TREE(ix0 + 3.5, cz, 0.7); TREE(ix1 - 3.5, cz, 0.7, True)
        for dx in (-1.2, 0.0, 1.2):   # конусы на проезде парковки (их можно сбить)
            SP("cone", cx + dx, cz)
        return
    if kind == "court" and w > 25 and d > 14:
        O("neon_terrain_textures_1_004", cx, cz, 90, 1.0, "Props", "flat", 0.07)
        O("neon_Cube_209", cx - 10.5, cz, 90); O("neon_Cube_209", cx + 10.5, cz, -90)
        SP("ball", cx + 0.5, cz + 0.3)   # мяч в центре поля
        return
    if kind == "market":
        for i, x in enumerate([cx - 7, cx, cx + 7]):
            SP("kiosk", x, cz - 3.5, 0)
            SP("umbrella", x, cz + 3.5); BENCH(x + 2.2, cz + 3.5, "W")
        return
    if kind == "playground" and w > 12 and d > 10:
        O("mega_playground_slide_251", cx - 4, cz - 2, 90); O("mega_playground_swing_252", cx + 3, cz - 2.5, 0)
        O("mega_playground_seesaw_249", cx - 3, cz + 3, 0); O("mega_trashcontainer02_245", cx + 3.5, cz + 3, 0)
        BENCH(ix0 + 2, cz, "E"); BENCH(ix1 - 2, cz, "W")
        TREE(ix0 + 3.5, iz0 + 3.5, 0.75)
        if w > 18: TREE(ix1 - 3.5, iz1 - 3.5, 0.75, True)
        O("mega_trashcontainer01_242", ix1 - 1.5, iz0 + 1.5, 0)
        SP("ball", cx + 0.5, cz + 0.4)
        return
    if kind == "picnic" and w > 10 and d > 10:
        O("mega_picnictable01_254", cx - 3, cz, 0); O("mega_picnictable01_254", cx + 3, cz, 0)
        O("mega_sunshade01_260", cx, cz - 3.5, 0); O("mega_hot_dog_seller_259", cx, cz + 4, 180)
        TREE(ix0 + 3.5, iz0 + 3.5, 0.75); TREE(ix1 - 3.5, iz1 - 3.5, 0.75, True)
        TREE(ix0 + 3.5, iz1 - 3.5, 0.7, True); TREE(ix1 - 3.5, iz0 + 3.5, 0.7)
        return
    # сад: деревья по углам, клумбы, скамейки, живая изгородь
    for (fx, fz) in [(0.18, 0.2), (0.82, 0.2), (0.18, 0.8), (0.82, 0.8)]:
        TREE(ix0 + w * fx, iz0 + d * fz, 0.75 + (fx + fz) * 0.1, fx > 0.5)
        BUSH(ix0 + w * fx + (1.6 if fx < 0.5 else -1.6), iz0 + d * fz + (1.4 if fz < 0.5 else -1.4), fz > 0.5, 0.8)
    if w > 14:
        HEDGE(cx, cz - 1.5, 0); BENCH(cx - 2, cz + 1.2, "S"); BENCH(cx + 2, cz + 1.2, "S")
    else:
        BENCH(cx, cz, "E")
    if d > 14:
        SP("planter", cx, iz0 + 2.5, 0); SP("planter", cx, iz1 - 2.5, 0)

# большое госздание (tools/hq/build.gd): модель x -15.3..22.3 (справа спуск в парковку), z -8.4..11.5, фасад +Z
HQ_BOX = (-15.3, -8.4, 22.3, 11.5)
def HQ(key, bx, bz, north, s=0.93):
    """Госздание на южной стороне квартала, по северной — ряд домов, между ними двор с деревьями."""
    x0, z0, x1, z1 = BLOCK(bx, bz)
    mx0, mz0, mx1, mz1 = HQ_BOX
    cx = (x0 + x1) / 2 - (mx0 + mx1) / 2 * s
    cz = z1 - 0.5 - mz1 * s
    add("Buildings", key, cx, cz, 0.0, s, "building", 0.0)
    items[-1]["fp"] = (cx + mx0 * s, cz + mz0 * s, cx + mx1 * s, cz + mz1 * s)
    dn = FILLROW("N", z0, x0, x1, north)
    yz = (z0 + dn + cz + mz0 * s) / 2           # середина двора между домами и задним фасадом
    if cz + mz0 * s - (z0 + dn) > 4:
        for k, x in enumerate((x0 + 4, x0 + 13, x1 - 13, x1 - 4)):
            TREE(x, yz, 0.7, k % 2 == 1)
        for k, x in enumerate((x0 + 8.5, x1 - 8.5)):
            BUSH(x, yz, k == 0, 0.85)
    return cx, cz

# вилла ОПГ (tools/villa/build.gd): участок 35 x 34 м за кованым забором — весь квартал; ворота к улице face
def VILLA(key, bx, bz, face):
    x0, z0, x1, z1 = BLOCK(bx, bz)
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    add("Buildings", key, cx, cz, YAW[face], 1.0, "building", 0.0)
    items[-1]["fp"] = (cx - 17.8, cz - 17.8, cx + 17.8, cz + 17.8)
    yaw = YAW[face]
    GATES.append((cx + math.sin(yaw) * 21.0, cz + math.cos(yaw) * 21.0))   # середина улицы перед воротами

GATES = []

def WHOLE_BLOCK(key, bx, bz, face):
    """Здание на весь квартал (своя модель 35 x 35 м с площадью и двором), фасадом к улице face."""
    x0, z0, x1, z1 = BLOCK(bx, bz)
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    add("Buildings", key, cx, cz, YAW[face], 1.0, "building", 0.0)
    items[-1]["fp"] = (cx - 17.8, cz - 17.8, cx + 17.8, cz + 17.8)

def PARK_EDGE(x0, z0, x1, z1):
    """Живая изгородь по краю парка с проходами посередине."""
    for zz in (z0 + 1.2, z1 - 1.2):
        for xx in (x0 + 5, x0 + 11, x1 - 11, x1 - 5):
            HEDGE(xx, zz, 0)
    for xx in (x0 + 1.2, x1 - 1.2):
        for zz in (z0 + 5, z0 + 11, z1 - 11, z1 - 5):
            HEDGE(xx, zz, 90)

# ======================================================================
# Ряд 0 (север)
# (0,0) вилла ОПГ 1
VILLA("villa_1", 0, 0, "S")   # ОПГ 1 — северо-запад
# (1,0) пригород: семейные дома с садами
YARD(BLK(1, 0, P(GR_HOUSE, 0, 4), P(GR_HOUSE, 4, 4), P(IC_HOUSE, 0, 2), P(GR_HOUSE, 2, 2)), "playground")
# (2,0) городской парк с часовой башней
x0, z0, x1, z1 = BLOCK(2, 0)
SP("gazebo", 138, 42, 0, 1.0, "Landmarks", "building")   # ротонда в центре парка
PARK_EDGE(x0, z0, x1, z1)
for (x, z) in [(127, 31), (149, 31), (127, 53), (149, 53), (131, 44), (145, 40), (128, 41), (148, 46)]:
    TREE(x, z, 0.85 + (x % 3) * 0.1, (x + z) % 2 == 0)
for (x, z, f) in [(138, 33, "S"), (138, 51, "N"), (130, 42, "E"), (146, 42, "W")]:
    BENCH(x, z, f)
SP("planter", 138, 35.3, 0); SP("planter", 138, 48.7, 0)
PARK_GREEN(x0, z0, x1, z1)
LAMP(131.5, 35.5, "E"); LAMP(144.5, 48.5, "W")
SP("kiosk", 150, 56, 180); SP("umbrella", 145, 56)
# (3,0) спортзал, пекарня, ресторан + баскетбольная площадка во дворе
YARD(BLK(3, 0, ["019", "012", "017"], ["009", "026", "008", "004"], ["012", "027"], ["023", "025"]), "court")
# (4,0) цветные кирпичные малоэтажки
YARD(BLK(4, 0, P(URBAN, 0, 3), P(URBAN, 3, 3), P(URBAN, 6, 2), P(URBAN, 8, 2)), "playground")
# (5,0) отели у моря
YARD(BLK(5, 0, ["016", "024", "031", "014"], ["030", "028", "029", "003"], ["016", "031", "024"], ["027", "029"]))

# Ряд 1
# (0,1) жилые дома из мегапака
YARD(BLK(0, 1, P(MAPT, 0, 4), P(MAPT, 4, 4), P(MAPT, 8, 2), P(MAPT, 10, 2)), "parking")
# (1,1) спальный район: панельки и мультяшные многоэтажки
YARD(BLK(1, 1, P(SAPT, 0, 4), ["026", "023", "025", "004"], P(SAPT, 4, 2), ["007", "009"]), "court")
# (2,1) старый город: сталинки фасадом на главную площадь, рынок во дворе
YARD(BLK(2, 1, ["msk_building_001", "012"], ["msk_building_004"], ["017", "027"], ["012", "028"]), "market")
# (3,1) отели у главной площади
YARD(BLK(3, 1, ["011", "014", "016"], ["031", "024", "016", "031", "024"], ["024", "031"], ["016"]))
# (4,1) полицейское управление (tools/hq) фасадом на юг, со спуском в подземную парковку; за ним — дома
HQ("police_station", 4, 1, ["005", "025", "027", "029"])   # старый маленький участок (020) убран — дубль
YARD(BLK(5, 1, ["011", "016", "031"], ["014", "024", "031"], ["016", "024"], ["027", "029"]))

# Ряд 2
# (0,2) парк с прудом
x0, z0, x1, z1 = BLOCK(0, 2)
SP("pond", 42, 138, 0, 1.15, "Landmarks", "building")
PARK_EDGE(x0, z0, x1, z1)
for (x, z) in [(29, 125), (55, 125), (29, 151), (55, 151), (42, 125), (29, 138), (55, 140), (42, 152)]:
    TREE(x, z, 0.85 + (z % 3) * 0.1, (x + z) % 2 == 1)
for (x, z, f) in [(42, 129, "S"), (42, 147, "N"), (33, 138, "E"), (51, 138, "W")]:
    BENCH(x, z, f)
LAMP(33, 129, "E"); LAMP(51, 147, "W")
PARK_GREEN(x0, z0, x1, z1)
YARD(BLK(1, 2, P(MAPT, 12, 4), P(MAPT, 16, 4), P(MAPT, 20, 2), P(MAPT, 1, 2)), "playground")
# (2,2)+(3,2) центральная площадь 84x36 м (проспект перекрыт)
PX0, PZ0, PX1, PZ1 = 120, 120, 204, 156
SP("monument", 162, 132, 0, 1.0, "Landmarks", "building")
SP("fountain", 137, 139, 0, 1.0, "Landmarks", "building")
SP("fountain", 187, 139, 0, 1.0, "Landmarks", "building")
for x in range(126, 200, 12):
    if abs(x - 162) > 8:
        TREE(x, 123, 0.8, x % 2 == 0)
for z in (128, 140, 152):
    TREE(123, z, 0.8); TREE(201, z, 0.8, True)
for fx in (137, 187):
    for a in range(4):
        ang = a * PI / 2 + PI / 4
        BENCH_TO(fx + math.sin(ang) * 7.5, 139 + math.cos(ang) * 7.5, fx, 139)
for (x, z) in [(150, 146), (174, 146), (128, 146), (196, 146)]:
    SP("planter", x, z, 90)
for (x, z) in [(150, 126), (174, 126), (150, 152), (174, 152), (128, 132), (196, 132)]:
    LAMP(x, z, "N")
# у памятника: клумбы и скамейки лицом к нему (площадь у спавна была пустой); проход от спавна свободен
for (x, z, yaw) in [(152, 132, 90), (172, 132, 90), (155, 142, 0), (169, 142, 0)]:
    SP("planter", x, z, yaw)
for (x, z) in [(150, 138), (174, 138), (153, 125), (171, 125)]:
    BENCH_TO(x, z, 162, 132)
for (x, z) in [(145, 147), (179, 147)]:   # скамейки у медальона спавна
    BENCH_TO(x, z, 162, 152)
SP("kiosk", 128, 153, 0); SP("kiosk", 196, 153, 0)
SP("umbrella", 133, 153); SP("umbrella", 191, 153)
SP("billboard_0", 202.5, 154.5, 135, 1.0, "Props")
# (4,2) УСБ, за ним банк и офисные башни
HQ("usb_hq", 4, 2, ["015"] + P(STOWER, 0, 2))   # УСБ — в госквартале между полицией и больницей
# (5,2) вилла ОПГ 2
VILLA("villa_2", 5, 2, "W")   # ОПГ 2 — восток, у набережной

# Ряд 3 — деловой центр
# (0,3) офисы и бизнес-центры
YARD(BLK(0, 3, P(TOWN, 0, 3), P(TOWN, 3, 3), P(TOWN, 6, 2), P(TOWN, 8, 2)), "court")
r = BLK(1, 3, ["gr_Modern_Office_001_42"] + P(MTOWER, 14, 3), P(MTOWER, 17, 4), P(MTOWER, 21, 2), P(MTOWER, 23, 2))
TREE(r[0] + 4, (r[1] + r[3]) / 2, 0.8); TREE(r[2] - 4, (r[1] + r[3]) / 2, 0.8, True)
# (2,3) квартал офисных башен из мегапака
r = BLK(2, 3, P(MTOWER, 0, 4), P(MTOWER, 4, 4), P(MTOWER, 8, 2), P(MTOWER, 10, 2))
TREE((r[0] + r[2]) / 2, (r[1] + r[3]) / 2, 0.8)
BLK(3, 3, P(STOWER, 1, 4), P(STOWER, 3, 4), P(TOWN_TALL, 1, 2), P(TOWN_TALL, 3, 2))
# (4,3) больница с парковкой
HQ("hospital", 4, 3, ["024", "009", "031"])   # старая больница (013) убрана — дубль
# (5,3) торговый квартал из мегапака
YARD(BLK(5, 3, P(MSHOP, 0, 3), P(MSHOP, 3, 3), P(MSHOP, 6, 2), P(MSHOP, 8, 2)), "picnic")

# Ряд 4
# (0,4) заправка, магазины и автосалон во дворе
# заправка — отдельный участок на углу: бетонная площадка, заезд с улицы, по 2+ м до соседей
x0, z0, x1, z1 = BLOCK(0, 4)
GAS_W = GAS(x0, z0)
dn = FILLROW("N", z0, x0 + GAS_W, x1, ["012", "027", "017"], 0)
ds = FILLROW("S", z1, x0, x1, ["001", "002", "030", "005"], 1)
de = FILLROW("E", x1, z0 + dn, z1 - ds, ["028"], 2)
dw = FILLROW("W", x0, z0 + GAS_D, z1 - ds, ["029"], 3)
r = (x0 + GAS_W + 1.0, z0 + dn + 1.0, x1 - de - 1.0, z1 - ds - 1.0)
PARKING(r[0] + 1, r[1] + 3, r[2] - 1, r[3] - 3, rows=2, fill=(1,))
SP("billboard_3", (r[0] + r[2]) / 2, (r[1] + r[3]) / 2, 0, 1.0, "Props")
# (1,4) торговая улица: магазины, кафе, рынок во дворе
YARD(BLK(1, 4, P(GR_SHOP, 0, 3), P(GR_SHOP, 3, 3), ["icity_pizzeria", "012"], P(GR_SHOP, 6, 2)), "market")
# (2,4) жилой квартал с садом во дворе (вокзал убран)
YARD(BLK(2, 4, P(MAPT, 14, 3), P(TOWN, 5, 3), P(MSHOP, 4, 2), P(MAPT, 18, 2)), "garden")
YARD(BLK(3, 4, P(TOWN, 10, 3), P(MAPT, 5, 4), P(MSHOP, 10, 2), P(TOWN, 13, 2)), "court")
# (4,4) супермаркет с парковкой
YARD(BLK(4, 4, ["018", "027"], ["001", "002", "005", "030"], ["029"], ["028"]), "parking")

# Порт: контейнеры, грузовики
cont = ["carto_Cube_042", "carto_Cube_043", "carto_Cube_044", "carto_Cube_045"]
ci = 0
for (bx, bz) in [(5, 4), (4, 5), (5, 5)]:
    x0, z0, x1, z1 = BLOCK(bx, bz)
    for zc in (z0 + 5.5, z0 + 15.5):
        for x in [x0 + 2 + i * 2.6 for i in range(13)]:
            k = cont[ci % 4]; ci += 1
            O(k, x, zc, 0)
            if (ci * 7) % 3 != 0:
                O(cont[(ci + 1) % 4], x, zc, 0, 1.0, "Props", "stack", 2.48)
    CAR(NEXT_CAR(), x0 + 10, z0 + 27, "E"); CAR(NEXT_CAR(), x0 + 26, z0 + 31, "W")
    for (dx, dz, k) in [(2, 26, "carto_crate_03"), (3.2, 26.3, "carto_Cube"), (2.4, 27.4, "carto_crate_03"),
                        (33, 25, "carto_Cylinder_002"), (34.2, 25.4, "carto_Cylinder_005"), (33.5, 26.6, "carto_Cylinder_002")]:
        O(k, x0 + dx, z0 + dz, (dx * 37) % 90)

# Ряд 5 (юг)
YARD(BLK(0, 5, ["005", "029", "001", "028"], ["027", "030", "002", "003"], ["001", "005"], ["029", "027"], 1))
VILLA("villa_3", 1, 5, "N")   # ОПГ 3 — юго-запад
# (2,5) южный парк с телебашней
x0, z0, x1, z1 = BLOCK(2, 5)
SP("tvtower", 138, 282, 0, 1.0, "Landmarks", "building")
PARK_EDGE(x0, z0, x1, z1)
for (x, z) in [(127, 270), (149, 270), (127, 294), (149, 294), (126, 282), (146.5, 274), (138, 292)]:
    TREE(x, z, 0.9, x % 2 == 0)
for (x, z, f) in [(138, 272, "S"), (129, 282, "E"), (147, 282, "W")]:
    BENCH(x, z, f)
PARK_GREEN(x0, z0, x1, z1)
SP("billboard_4", 122.5, 266, 135, 1.0, "Props")
# (3,5) частный сектор у порта
YARD(BLK(3, 5, P(GR_HOUSE, 3, 4), P(DH, 2, 5), P(IC_HOUSE, 1, 2), P(GR_HOUSE, 6, 2)), "picnic")

# ======================================================================
# Улицы
ROADS = [12, 60, 108, 156, 204, 252, 300]   # край клетки дороги (и по X, и по Z)
MAIN = 156
def is_road(x, z):
    cx, cz = int(x // 12), int(z // 12)
    return 0 <= cz < len(MAP) and 0 <= cx < len(MAP[cz]) and MAP[cz][cx] == "#"
SEG = [24 + i * 48 for i in range(6)]      # начала кварталов
k = 0
for rz in ROADS:
    for sx in SEG:
        if not is_road(sx + 18, rz + 6):
            continue
        # фонари: по два с одной стороны, один с другой
        LAMP(sx + 6, rz + 1.0, "S"); LAMP(sx + 30, rz + 1.0, "S"); LAMP(sx + 18, rz + 11.0, "N")
        # деревьев на тротуаре нет — не мешают ходить; зелень во дворах, скверах между домами и парках
        for dx in range(3, 34, 6):
            k += 1
            if k % 2 == 0: continue   # половина мест у тротуара свободна
            pass   # у тротуара машины не стоят: дорога узкая (8 м), им место на парковках во дворах
        k += 1
        SP("hydrant", sx + 12, rz + 11.0) if k % 2 else O("carto_Cube_041", sx + 24, rz + 1.0, 0)
        if k % 3 == 0: O("neon_Can", sx + 33, rz + 11.0)
for rx in ROADS[:-1]:
    for sz in SEG:
        if not is_road(rx + 6, sz + 18):
            continue
        LAMP(rx + 1.0, sz + 6, "E"); LAMP(rx + 1.0, sz + 30, "E"); LAMP(rx + 11.0, sz + 18, "W")
        for dz in range(3, 34, 6):
            k += 1
            if k % 2 == 0: continue
            pass   # у тротуара машины не стоят: дорога узкая (8 м), им место на парковках во дворах
        k += 1
        SP("hydrant", rx + 11.0, sz + 12) if k % 2 else O("carto_Cube_041", rx + 1.0, sz + 24, 90)
# светофоры на перекрёстках
for rx in ROADS:
    for rz in ROADS:
        n = sum(is_road(rx + 6 + dx, rz + 6 + dz) for dx, dz in [(12, 0), (-12, 0), (0, 12), (0, -12)])
        if n >= 3 and 12 < rx < 300 and 12 < rz < 300:
            SP("traffic_light", rx + 0.9, rz + 0.9, 0, 1.0, "Props")
            SP("traffic_light", rx + 11.1, rz + 11.1, 180, 1.0, "Props")
# остановки на проспекте
for (x, z, yaw) in [(86 + 0, MAIN + 1.0, 0), (240 + 6, MAIN + 11.0, 180), (MAIN + 1.0, 72 + 18, 90), (MAIN + 11.0, 216 + 30, -90)]:
    O("carto_Cube_022", x, z, yaw)
SP("billboard_1", 58.5, 121.5, 135, 1.0, "Props")
SP("billboard_2", 318, 110, -90, 1.0, "Props")

# ======================================================================
# Набережная, пляж, пирс
SHORE = 336
PIER_Z = MAIN + 6
SP("pier", SHORE - 8, PIER_Z, 0, 1.0, "Landmarks", "pier")
BRIDGE_Z = 258   # мост на остров (scripts/world/bridge.gd, CityGround.BRIDGE_Z): на въезде пусто
for z in range(18, 320, 16):
    if abs(z - PIER_Z) > 10:
        if abs(z - BRIDGE_Z) > 10: LAMP(313, z, "W")
        if abs(z + 8 - BRIDGE_Z) > 10: BENCH(315, z + 8, "E")
for z in range(26, 320, 22):
    if abs(z - PIER_Z) > 14:
        SP("umbrella", 326, z, z * 7 % 360)
        if abs(z + 11 - BRIDGE_Z) > 11: PALM(320, z + 11, 0.9 + (z % 3) * 0.1)
        if z % 44 == 4: PALM(331, z + 6, 0.85)
SP("kiosk", 322, PIER_Z - 16, -90); SP("kiosk", 322, PIER_Z + 16, -90)
for z in (60, 110, 215, 268):   # пляжные мячи
    SP("beachball", 329 + (z % 3), z)
LAMP(SHORE + 2, PIER_Z - 4, "S"); LAMP(SHORE + 2, PIER_Z + 4, "N"); LAMP(SHORE + 28, PIER_Z - 4, "S"); LAMP(SHORE + 28, PIER_Z + 4, "N")
LAMP(SHORE + 58, PIER_Z - 8, "S"); LAMP(SHORE + 58, PIER_Z + 8, "N")
SPAWN = (162, 152)
# машины у спавна: вдоль бордюров улицы перед площадью (параллельная парковка) — в них можно сразу сесть
for cx in (127.0, 133.5):
    CAR(NEXT_CAR(), cx, 165.0, "E"); items[-1]["keep"] = True
for cx in (189.0, 195.5):
    CAR(NEXT_CAR(), cx, 159.0, "W"); items[-1]["keep"] = True

# ======================================================================
# Окрестности: лес и горы
for t in range(-20, 345, 15):
    j = (t * 7) % 5
    if abs(t - 162) > 12:   # здесь из города выходит трасса М-1 (scripts/world/highway.gd)
        TREE(-10 - j, t, 1.3 + j * 0.08, t % 2 == 0)
    if t < 306:
        TREE(t + j, -10 - j, 1.3 + j * 0.07, t % 2 == 1)
        TREE(t - j, 334 + j, 1.3 + j * 0.06, t % 2 == 0)
for (x, z, r, h) in [(-260, -180, 180, 55), (-300, 160, 200, 70), (-260, 480, 190, 60), (60, -290, 200, 65),
                     (260, -270, 170, 50), (120, 580, 210, 60), (300, 550, 170, 45), (-80, 720, 240, 85), (-520, 250, 260, 100)]:
    add("Hills", "special:hill", x, z, 0.0, 1.0, "hill", 0.0, (r, h, r))

# машины не паркуются перед воротами вилл
items[:] = [it for it in items if not (it["kind"] == "car" and any(math.hypot(it["x"] - gx, it["z"] - gz) < 8.0 for gx, gz in GATES))]
# куст не ставим вплотную к тому, что расставлено позже (рекламные щиты, скамейки и т.п.)
_props = [it for it in items if it["group"] in ("Props", "Lamps") and it["kind"] not in ("flat",)]
items[:] = [it for it in items if not (it["kind"] == "bush" and any(math.hypot(it["x"] - p["x"], it["z"] - p["z"]) < 1.2 for p in _props))]
# заправка: на въезде и площадке не должно быть деревьев, фонарей, гидрантов, машин
def _in_gas(it):
    return any(g[0] < it["x"] < g[2] and g[1] < it["z"] < g[3] for g in GAS_ZONES)
items[:] = [it for it in items if not (_in_gas(it) and it["kind"] not in ("building", "flat") and it["key"] != "carto_Cube_021")]
# машин было ~390 (больше половины треугольников города): каждая третья убрана — для телефона
_cars = [it for it in items if it["kind"] == "car" and not it.get("keep")]
_drop = {id(it) for i, it in enumerate(_cars) if i % 3 == 2}
items[:] = [it for it in items if id(it) not in _drop]
# в любую машину можно сесть (scripts/vehicle/car.gd): все легковушки — точки DriveCars,
# world.gd ставит на них настоящие машины (далёкие «заморожены», см. _stream_cars)
for it in items:
    if it["kind"] == "car" and it["key"].startswith("cars_"):
        it["group"] = "DriveCars"

# ======================================================================
# Проверки
def footprint(it):
    if "fp" in it: return it["fp"]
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
# лестницы не должны упираться в деревья, фонари, скамейки, машины и т.п.
def steps_rect(it):
    sw = it["sv"][0]
    c, sn = math.cos(it["yaw"]), math.sin(it["yaw"])
    pts = [(it["x"] + c * lx + sn * lz, it["z"] - sn * lx + c * lz) for lx in (-sw / 2, sw / 2) for lz in (0.0, 0.75)]
    return (min(p[0] for p in pts), min(p[1] for p in pts), max(p[0] for p in pts), max(p[1] for p in pts))
for st in [it for it in items if it["key"] == "special:steps"]:
    r = steps_rect(st)
    for it in items:
        if it["kind"] in ("building", "hill", "pier", "flat"): continue
        w, h, d = size(it["key"], it["s"])
        rad = 0.35 if it["kind"] in ("tree", "lamp") else max(min(w, d) / 2, 0.3)
        if r[0] - rad < it["x"] < r[2] + rad and r[1] - rad < it["z"] < r[3] + rad:
            print("ЛЕСТНИЦА ЗАДЕВАЕТ:", it["key"], round(it["x"], 1), round(it["z"], 1)); problems += 1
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
out += ['[node name="City" type="Node3D"]', "", '[node name="Ground" type="Node3D" parent="."]', 'script = ExtResource("1")', f"pier_center = {PIER_Z:.1f}", ""]
out += ['[node name="Spawn" type="Marker3D" parent="."]', f"transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {SPAWN[0]}, 0.2, {SPAWN[1]})", ""]
groups = []
for it in items:
    if it["group"] not in groups: groups.append(it["group"])
for g in groups:
    out += [f'[node name="{g}" type="Node3D" parent="."]', ""]
count = {}
for it in items:
    nm = it["key"].replace("special:", "").replace("neon_", "").replace("carto_", "")
    count[nm] = count.get(nm, 0) + 1
    s, yaw = it["s"] * KS(it["key"]), it["yaw"]
    sx, sy, sz = it["sv"] if it["sv"] else (s, s, s)
    c, sn = math.cos(yaw), math.sin(yaw)
    y = it["y"]
    out += [f'[node name="{nm}_{count[nm]}" parent="{it["group"]}" instance=ExtResource("{ext[it["key"]]}")]',
            f"transform = Transform3D({c * sx:.5f}, 0, {sn * sz:.5f}, 0, {sy:.5f}, 0, {-sn * sx:.5f}, 0, {c * sz:.5f}, {it['x']:.2f}, {y:.2f}, {it['z']:.2f})", ""]
open("scenes/city/city.tscn", "w").write("\n".join(out))

# ======================================================================
# Карта мягких контактных теней у стен домов (assets/textures/ground_ao.png):
# 0.5 м на пиксель, начало (-16, -16), 1024 x 1024 = 512 м. Шейдеры земли и тротуаров
# темнеют рядом с домами — здания «стоят» на земле, а не висят над асфальтом.
from PIL import Image as _Img, ImageDraw as _Draw, ImageFilter as _Flt
AO_O, AO_PX, AO_N = -16.0, 0.5, 1024
_mask = _Img.new("L", (AO_N, AO_N), 0)
_md = _Draw.Draw(_mask)
for it in items:
    if it["kind"] != "building" or it["key"].startswith("villa_") or it["group"] == "Landmarks":
        continue
    f = footprint(it)
    if (f[2] - f[0]) * (f[3] - f[1]) > 900:   # участок на весь квартал (госздания) — по нему двор, не стена
        continue
    _md.rectangle([(f[0] - AO_O) / AO_PX, (f[1] - AO_O) / AO_PX, (f[2] - AO_O) / AO_PX - 1, (f[3] - AO_O) / AO_PX - 1], fill=255)
near = _mask.filter(_Flt.GaussianBlur(2.2))     # плотная тень у самой стены (~1 м)
wide = _mask.filter(_Flt.GaussianBlur(7.0))     # широкий мягкий ореол (~3-4 м)
import numpy as _np
a = _np.maximum(_np.asarray(near, _np.float32) / 255.0 * 0.85, _np.asarray(wide, _np.float32) / 255.0 * 0.55)
_Img.fromarray((255 - _np.clip(a, 0, 1) * 255).astype(_np.uint8)).save("assets/textures/ground_ao.png")
print("ground_ao.png сохранена")
