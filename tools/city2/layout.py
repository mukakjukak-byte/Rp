# Новый город (CRMP-стиль): районы по кварталам карты tools/city2/blocks.json -> scenes/city/city.tscn
# Свои здания — узлы группы "BGen" с описанием (metadata/bgen), их строит tools/bake_city.gd через
# tools/city2/bgen.gd. Фонари, деревья, скамейки, машины, госздания и виллы — готовые сцены из assets/parts.
# Запуск: python3 tools/city2/make_map.py && python3 tools/city2/layout.py && godot --headless -s tools/bake_city.gd
import json, math, random
from collections import Counter

R = random.Random(2026)
S = json.load(open("assets/parts/sizes.json"))
S.update({"veg_bush": [1.72, 1.13, 1.54], "veg_bush_flower": [1.47, 0.96, 1.31], "veg_cypress": [1.13, 2.79, 1.15],
          "veg_tree": [3.76, 5.35, 3.06], "veg_hedge": [6.0, 0.85, 1.0], "veg_tree2": [2.6, 6.4, 2.5], "veg_palm": [1.0, 7.0, 1.0]})
M = json.load(open("tools/city2/blocks.json"))
OX, OZ = M["origin"]
CELL = M["cell"]
MAP = open("assets/maps/city_map.txt").read().split()
PI = math.pi
YAW = {"N": PI, "S": 0.0, "E": PI / 2, "W": -PI / 2}
SPECIAL_SIZE = {"fountain": (9, 4, 9), "pond": (14, 1, 14), "pier": (0, 0, 0), "traffic_light": (0.3, 5, 0.3),
                "hydrant": (0.5, 1, 0.5), "planter": (4, 0.9, 1.4), "hedge": (6, 0.85, 1), "kiosk": (3.2, 2.8, 2.4),
                "umbrella": (3, 3, 3), "hill": (1, 1, 1), "bench": (0.6, 1, 1.8), "monument": (9, 22, 9),
                "gazebo": (10.4, 8.5, 10.4), "tvtower": (12, 69, 12), "cone": (0.46, 0.75, 0.46), "plinth": (1, 1, 1),
                "steps": (1, 0.32, 0.7), "ball": (0.44, 0.44, 0.44), "beachball": (0.8, 0.8, 0.8)}
for i in range(5): SPECIAL_SIZE[f"billboard_{i}"] = (0.6, 12, 0.6)
HQ_BOX = (-15.3, -8.4, 22.3, 11.5)     # госздания tools/hq при масштабе 1 (фасад на юг)
SHORE = 336
PIER_Z = 186
BRIDGE_Z = 258
HIGHWAY_Z = 162

items = []

def add(group, key, x, z, yaw, s=1.0, kind="prop", y=0.0, sv=None, **kw):
    it = dict(group=group, key=key, x=x, z=z, yaw=yaw, s=s, kind=kind, y=y, sv=sv)
    it.update(kw)
    items.append(it)
    return it

def size(key, s=1.0):
    if key.startswith("special:"):
        w, h, d = SPECIAL_SIZE[key[8:]]
    else:
        w, h, d = S[key]
    return w * s, h * s, d * s

def O(key, x, z, yaw_deg=0.0, s=1.0, group="Props", kind="prop"):
    return add(group, key, x, z, math.radians(yaw_deg), s, kind)

def SP(name, x, z, yaw_deg=0.0, s=1.0, group="Props", kind="prop"):
    return O("special:" + name, x, z, yaw_deg, s, group, kind)

def TREE(x, z, s=1.0, alt=None):
    alt = R.random() < 0.5 if alt is None else alt
    O("veg_tree2" if alt else "veg_tree", x, z, (x * 37 + z * 11) % 360, s * 1.8, "Trees", "tree")

def BUSH(x, z, flower=False, s=1.0):
    O("veg_bush_flower" if flower else "veg_bush", x, z, (x * 53 + z * 29) % 360, s, "Bushes", "bush")

def HEDGE(x, z, yaw=0.0, s=1.0):
    O("veg_hedge", x, z, yaw, s, "Bushes", "bush")

def PALM(x, z, s=1.0):
    O("veg_palm", x, z, (x * 41 + z * 13) % 360, s, "Trees", "tree")

def LAMP(x, z, toward):
    O("neon_Light_01_001", x, z, {"N": 90, "S": -90, "E": 0, "W": 180}[toward], 1.0, "Lamps", "lamp")

def BENCH(x, z, face):
    SP("bench", x, z, {"N": -90, "S": 90, "E": 180, "W": 0}[face], 1.0, "Props")

CARS = ["cars_Mercedes", "cars_Ford", "cars_Land_Rover", "cars_Ferrari_001", "cars_Artura", "cars_Sterrato",
        "cars_Mercedes_001", "cars_Ford_001", "cars_Land_Rover_001", "cars_Artura_001", "cars_Ferrari", "cars_Sterrato_001",
        "cars_Zenvo", "cars_Zenvo_001"]
_ci = [0]
def CAR(x, z, heading, key=None, keep=False):
    """Машина: keep — настоящая (в неё можно сесть, группа DriveCars), иначе каждая 6-я настоящая,
    остальные стоят «декорацией» и склеиваются с городом (дёшево для телефона)."""
    _ci[0] += 1
    key = key or CARS[_ci[0] % len(CARS)]
    drive = keep or _ci[0] % 6 == 0
    return add("DriveCars" if drive else "Vehicles", key, x, z, YAW[heading] + PI, 1.0, "car", keep=keep)

def PARK_ROW(x0, x1, z, heading, every=2.9, fill=0.75):
    fill *= 0.7
    x = x0 + 1.5
    while x < x1 - 1.5:
        if R.random() < fill:
            CAR(x, z, heading)
        x += every

def PARK_COL(z0, z1, x, heading, every=2.9, fill=0.75):
    fill *= 0.7
    z = z0 + 1.5
    while z < z1 - 1.5:
        if R.random() < fill:
            CAR(x, z, heading)
        z += every

# ---------------------------------------------------------------- свои здания (tools/city2/bgen.gd)
def BG(typ, cx, cz, face, w, d, **params):
    """Здание генератора: (cx, cz) — центр, face — куда смотрит фасад, w x d — размер (вдоль фасада x вглубь)."""
    yaw = YAW[face]
    if face in ("E", "W"):
        fp = (cx - d / 2, cz - w / 2, cx + d / 2, cz + w / 2)
    else:
        fp = (cx - w / 2, cz - d / 2, cx + w / 2, cz + d / 2)
    return add("BGen", "bgen:" + typ, cx, cz, yaw, 1.0, "building", fp=fp, bgen=dict(type=typ, **params))

def FENCE(pts, kind, col=(1, 1, 1), gate=-1.0):
    """Забор по ломаной (мир). Узел в центре первой точки, точки — относительно него."""
    x0, z0 = pts[0]
    rel = [[round(x - x0, 2), round(z - z0, 2)] for x, z in pts]
    return add("BGen", "bgen:fence", x0, z0, 0.0, 1.0, "fence", bgen=dict(type="fence", pts=rel, kind=kind, col=list(col), gate=gate))

def PAD(x0, z0, x1, z1, cell="rubber", col=(1, 1, 1)):
    """Покрытие на земле (резина площадки, бетон)."""
    return add("BGen", "bgen:pad", (x0 + x1) / 2, (z0 + z1) / 2, 0.0, 1.0, "flat", bgen=dict(type="pad", w=x1 - x0, d=z1 - z0, cell=cell, col=list(col)))

# ---------------------------------------------------------------- яркие мультяшные модели (как в прежнем городе)
import re
PLINTH_H = 0.32
FLIP = {"carto_Cube_017", "gr_Commercial_10_9", "gr_Commercial_11_10", "gr_Commercial_3_4", "gr_Commercial_6_6",
        "gr_Commercial_7_7", "gr_Residential_10_001_490", "gr_Residential_6_001_373", "gr_Residential_8_001_488",
        "gr_Modern_Office_001_42", "icity_vetro_016"}
REF = {"carto_Cube_012": "ref_bakery", "carto_Cube_017": "ref_restaurant", "carto_Cube_004": "ref_purple"}
REF_META = json.load(open("tools/ref/ref_buildings.json"))

def KS(key):
    """Подгонка паков под рост игрока (двери 2.1–2.5 м, проверено tools/door_test.gd)."""
    if key.startswith("mega_"): return 1.2
    if key in ("icity_tenda_005", "icity_tenda_006", "icity_vetro_016"): return 0.7
    if key.startswith("urban_Building"): return 0.8
    return 1.0

def FULL(k):
    if not k.startswith(("carto_", "mega_", "icity_", "gr_", "simple_", "town_", "urban_", "ref_")):
        k = "carto_Cube_" + k
    return REF.get(k, k)

def msize(key):
    w, h, d = S[key]
    k = KS(key)
    return w * k, h * k, d * k

def MB(key, face, along, line):
    """Модель дома фасадом к улице face (line — край квартала), на цоколе, к улице — ступени. -> глубина."""
    w, h, d = msize(key)
    if face == "N": x, z = along, line + 0.5 + d / 2
    elif face == "S": x, z = along, line - 0.5 - d / 2
    elif face == "E": x, z = line - 0.5 - d / 2, along
    else: x, z = line + 0.5 + d / 2, along
    yaw = YAW[face]
    f = (x - w / 2, z - d / 2, x + w / 2, z + d / 2) if face in ("N", "S") else (x - d / 2, z - w / 2, x + d / 2, z + w / 2)
    add("Buildings", key, x, z, yaw + (PI if key in FLIP else 0.0), KS(key), "building", PLINTH_H, fp=f)
    add("Props", "special:plinth", x, z, yaw, 1.0, "flat", 0.0, (w + 0.2, PLINTH_H, d + 0.2))
    fx, fz = math.sin(yaw), math.cos(yaw)
    sw, off = max(1.8, min(w * 0.6, 4.0)), 0.0
    if key.startswith("ref_"):
        off, sw = REF_META[key[4:]]["door"]
    lx, lz = math.cos(yaw), -math.sin(yaw)
    add("Props", "special:steps", x + fx * (d / 2 + 0.1) + lx * off, z + fz * (d / 2 + 0.1) + lz * off, yaw, 1.0, "flat", 0.0, (sw, 1.0, 1.0))
    return d

def MROW(face, line, a, b, pool, start=0, gap=1.0, maxd=99.0):
    """Дома из набора вдоль стороны квартала от a до b без дыр; зазоры — кусты. -> макс. глубина."""
    full = [FULL(k) for k in pool if msize(FULL(k))[2] <= maxd]
    chosen, total, i = [], 0.0, start
    while True:
        k = full[i % len(full)]
        need = msize(k)[0] + (gap if chosen else 0)
        if total + need <= b - a:
            chosen.append(k); total += need; i += 1
            continue
        fits = [q for q in full if total + msize(q)[0] + (gap if chosen else 0) <= b - a]
        if not fits:
            break
        q = max(fits, key=lambda q: msize(q)[0])
        total += msize(q)[0] + (gap if chosen else 0); chosen.append(q)
    if not chosen:
        return 0.0
    g = (b - a - sum(msize(k)[0] for k in chosen)) / max(1, len(chosen) - 1)
    pos = a if len(chosen) > 1 else a + (b - a - msize(chosen[0])[0]) / 2
    depth = 0.0
    inward = {"N": 1, "S": -1, "E": -1, "W": 1}[face]
    for j, k in enumerate(chosen):
        w = msize(k)[0]
        depth = max(depth, MB(k, face, pos + w / 2, line))
        pos += w + g
        if g > 2.2 and j < len(chosen) - 1:
            m_ = pos - g / 2
            if face in ("N", "S"): BUSH(m_, line + inward * 2.5, j % 2 == 0, 0.8)
            else: BUSH(line + inward * 2.5, m_, j % 2 == 0, 0.8)
    return depth + 0.5

def MG(name): return next(k for k in S if re.fullmatch(r"mega_%s_\d+" % name, k))
DH = [MG("dh%03d" % i) for i in range(1, 22)]
MAPT = [MG("a%03d" % i) for i in range(1, 21)] + [MG("a019_type%d" % i) for i in (2, 3, 4)]
MSHOP = [MG("c%03d" % i) for i in (2, 7, 12, 13, 21, 22, 23, 24, 25, 26, 27, 29, 30, 31)]   # c028 — пустая тёмная вывеска
MTOWER = [MG("c%03d" % i) for i in (1, 3, 5, 6, 8, 9, 10, 11, 14, 15, 16, 17, 18, 19, 20, 32, 33, 35, 36, 37, 38, 39, 40, 41)]
C_HOUSES = ["001", "005", "029", "002", "030", "027", "028", "003"]
C_APTS = ["007", "009", "006", "008", "026", "004", "023", "025"]
C_HOTELS = ["016", "024", "031", "014"]
C_SHOPS = ["012", "017", "027"]
GR_HOUSE = ["gr_Residential_8_001_488", "gr_Residential_10_001_490", "gr_Residential_6_001_373"]
IC_CAFE = ["icity_tenda_005", "icity_pizzeria", "icity_tenda_006", "icity_vetro_016", "icity_barber_shop"]
GR_SHOP = ["gr_Commercial_6_6", "gr_Commercial_7_7", "gr_Commercial_11_10", "gr_Commercial_2_002_3"]
URBAN = ["urban_Building_%d" % i for i in (4, 2, 6, 3, 5, 7, 9, 8, 1)]
STOWER = ["simple_Skyscraper%d" % i for i in (1, 3, 5, 2, 4)]
TOWN = ["town_Building%s" % s for s in ("12_4", "3_15", "11_3", "20_13", "15_7", "13_5", "2_12", "18_10", "4_16",
                                         "10_2", "16_8", "5_17", "7_19", "21_14", "1_1", "8_20", "17_9")]
TOWN_TALL = ["town_Building%s" % s for s in ("1_1", "8_20", "7_19", "17_9", "2_12", "11_3")]

def mix(*pools):
    out = []
    for i in range(max(len(p) for p in pools)):
        for p in pools:
            if i < len(p): out.append(p[i])
    return out
POOL_APT = mix(MAPT, TOWN_TALL, C_APTS)
POOL_SHOP = mix(C_SHOPS + C_APTS, MSHOP, IC_CAFE, GR_SHOP)
POOL_BRICK = mix(URBAN, TOWN, C_APTS)
POOL_HOTEL = mix(C_HOTELS, TOWN_TALL, MAPT[10:])
POOL_OFFICE = mix(MTOWER, STOWER)
POOL_HOUSE = mix(DH, C_HOUSES, GR_HOUSE)

def perimeter(b, pool, maxd=16.0):
    """Квартал по периметру домами пула (фасады на 4 улицы). -> внутренний двор."""
    x0, z0, x1, z1 = b["x0"], b["z0"], b["x1"], b["z1"]
    st = R.randrange(len(pool))
    dn = MROW("N", z0, x0 + 0.5, x1 - 0.5, pool, st, maxd=maxd)
    ds = MROW("S", z1, x0 + 0.5, x1 - 0.5, pool, st + 5, maxd=maxd)
    de = MROW("E", x1, z0 + dn + 1, z1 - ds - 1, pool, st + 9, maxd=maxd)
    dw = MROW("W", x0, z0 + dn + 1, z1 - ds - 1, pool, st + 13, maxd=maxd)
    return (x0 + dw + 1.0, z0 + dn + 1.0, x1 - de - 1.0, z1 - ds - 1.0)

# палитры домов (умножаются на белёсые стены атласа)
PANEL_COLS = [(0.86, 0.92, 1.0), (1.0, 0.95, 0.82), (0.88, 1.0, 0.9), (1.0, 0.88, 0.84), (0.95, 0.95, 0.97), (0.9, 0.88, 1.0)]
KHRUSH_COLS = [(1.0, 0.94, 0.82), (1.0, 0.98, 0.94), (0.96, 0.9, 0.8), (0.95, 0.95, 0.92)]
PLASTER_COLS = [(1.0, 0.86, 0.58), (1.0, 0.78, 0.68), (0.82, 0.92, 0.78), (0.8, 0.88, 1.0), (1.0, 0.92, 0.72), (0.98, 0.8, 0.84)]
HOUSE_COLS = [(0.62, 0.8, 1.0), (1.0, 0.9, 0.55), (0.66, 0.88, 0.62), (1.0, 0.75, 0.6), (0.95, 0.95, 0.95), (0.86, 0.72, 0.95)]
ROOF_COLS = [(1, 1, 1), (0.5, 0.75, 0.55), (0.55, 0.62, 0.85), (0.8, 0.45, 0.4)]
GARAGE_COLS = [(0.5, 0.7, 0.5), (0.5, 0.6, 0.85), (0.8, 0.45, 0.35), (0.7, 0.7, 0.72), (0.65, 0.55, 0.45), (0.45, 0.55, 0.6)]
SHOPS = ["ПРОДУКТЫ", "АПТЕКА", "МАГАЗИН", "ОДЕЖДА", "ЦВЕТЫ", "САЛОН СВЯЗИ", "КАФЕ", "ПИЦЦА", "ШАУРМА", "ПОЧТА"]

def pick(lst):
    return [list(lst[R.randrange(len(lst))])][0]

# ---------------------------------------------------------------- кварталы
SIDE = 1.5   # отступ домов от края квартала (за краем — тротуар дорожной клетки)

def panel_block(b):
    r = perimeter(b, POOL_APT)
    if r[2] - r[0] > 20 and r[3] - r[1] > 16:
        yard(*r)

def khrush_block(b):
    # хрущёвок нет: такой же яркий жилой квартал, только пониже (дома по 3–5 этажей)
    r = perimeter(b, mix(TOWN, C_APTS, MAPT[:8]))
    if r[2] - r[0] > 20 and r[3] - r[1] > 16:
        yard(*r)

def yard(x0, z0, x1, z1, vertical=False):
    """Двор: детская площадка, лавочки, деревья, парковка вдоль домов."""
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    PAD(cx - 7, cz - 5, cx + 7, cz + 5)
    for dx in (-5.5, 5.5):
        BENCH(cx + dx, cz - 6.5, "N"); BENCH(cx + dx, cz + 6.5, "S")
    SP("ball", cx + 2, cz + 1)
    LAMP(cx - 8.5, cz, "E"); LAMP(cx + 8.5, cz, "W")
    for (tx, tz) in [(x0 + 3, z0 + 3), (x1 - 3, z0 + 3), (x0 + 3, z1 - 3), (x1 - 3, z1 - 3)]:
        TREE(tx, tz, 0.75)
    for (bx, bz) in [(cx - 9.5, cz - 4), (cx + 9.5, cz + 4)]:
        BUSH(bx, bz, R.random() < 0.4)
    # машины во дворе
    if not vertical and x1 - x0 > 30:
        PARK_ROW(x0 + 4, cx - 10, z0 + 2.6, "S", fill=0.6)
        PARK_ROW(cx + 10, x1 - 4, z1 - 2.6, "N", fill=0.6)
    elif vertical and z1 - z0 > 30:
        PARK_COL(z0 + 4, cz - 8, x0 + 2.6, "E", fill=0.6)
        PARK_COL(cz + 8, z1 - 4, x1 - 2.6, "W", fill=0.6)

_house_i = [0]
def private_block(b):
    x0, z0, x1, z1 = b["x0"], b["z0"], b["x1"], b["z1"]
    mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
    plots = [(x0, z0, mx, mz, "N"), (mx, z0, x1, mz, "N"), (x0, mz, mx, z1, "S"), (mx, mz, x1, z1, "S")]
    for (a, c, e, g, face) in plots:
        pw, pd = e - a, g - c
        if pd < 15:
            continue
        fits = [FULL(k) for k in POOL_HOUSE if msize(FULL(k))[0] <= pw - 6 and msize(FULL(k))[2] <= pd - 9]
        key = fits[_house_i[0] % len(fits)]; _house_i[0] += 1
        hx = (a + e) / 2 + R.uniform(-1.5, 1.5)
        hz_line = c + 4.0 if face == "N" else g - 4.0
        dd = MB(key, face, hx, hz_line)
        hz = hz_line + dd / 2 if face == "N" else hz_line - dd / 2
        kind = R.choice(["wood", "wood", "prof", "brick"])
        col = pick([(0.5, 0.75, 0.5), (0.5, 0.65, 0.9), (0.75, 0.6, 0.45), (0.9, 0.85, 0.6)]) if kind != "brick" else [1, 1, 1]
        m = 0.8
        # участок: забор по периметру, калитка с улицы
        if face == "N":
            FENCE([(a + m, c + m), (e - m, c + m)], kind, col, gate=(hx - a - m))
            FENCE([(e - m, c + m), (e - m, g - m), (a + m, g - m), (a + m, c + m)], kind, col)
        else:
            FENCE([(a + m, g - m), (e - m, g - m)], kind, col, gate=(hx - a - m))
            FENCE([(e - m, g - m), (e - m, c + m), (a + m, c + m), (a + m, g - m)], kind, col)
        # сад: яблони и кусты за домом, машина у дома
        back = g - 4 if face == "N" else c + 4
        for k in range(R.randint(1, 3)):
            TREE(a + 4 + k * (pw - 8) / 2.5, back, 0.55)
        BUSH(a + 2.5, (c + g) / 2, True, 0.8)
        if R.random() < 0.6:
            CAR(e - 4, hz, "N" if face == "N" else "S")

def garage_block(b):
    x0, z0, x1, z1 = b["x0"], b["z0"], b["x1"], b["z1"]
    cx = (x0 + x1) / 2
    # ряды гаражей лицом к проездам
    zz = [z0 + 4.5, z0 + 22.5, z0 + 28.5, z0 + 46.5]
    faces = ["S", "N", "S", "N"]
    for z, f in zip(zz, faces):
        if z + 3 > z1 - 1:
            continue
        for k, gx in enumerate((cx - 13, cx + 13)):
            BG("garages", gx, z, f, 24, 6, n=8, cols=GARAGE_COLS, seed=R.randrange(9999))
    # бетонный забор кооператива с воротами с юга
    m = 0.8
    FENCE([(x0 + m, z1 - m), (x0 + m, z0 + m), (x1 - m, z0 + m), (x1 - m, z1 - m)], "concrete", (0.62, 0.8, 1.0))
    FENCE([(x0 + m, z1 - m), (x1 - m, z1 - m)], "concrete", (0.62, 0.8, 1.0), gate=(cx - x0 - m))
    for z in (z0 + 13.5, z0 + 37.5):
        CAR(cx - 20, z, "E"); CAR(cx + 6, z, "W")

def industry_block(b):
    x0, z0, x1, z1 = b["x0"], b["z0"], b["x1"], b["z1"]
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    BG("warehouse", cx - 8, z0 + 13, "S", 30, 18, n=10, nd=6, col=pick([(0.45, 0.65, 1.0), (0.5, 0.9, 0.55), (1.0, 0.7, 0.35)]), gates=3)
    BG("store", x1 - 11, z1 - 12, "W", 18, 15, n=6, nd=5, floors=1, col=pick([(1.0, 0.5, 0.4), (0.4, 0.85, 0.85), (0.7, 0.55, 1.0)]), txt=R.choice(["СКЛАД", "СТО", "ШИНОМОНТАЖ"]), seed=R.randrange(9999))
    m = 0.8
    FENCE([(x0 + m, z0 + m), (x1 - m, z0 + m), (x1 - m, z1 - m)], "concrete", (1.0, 0.86, 0.5))
    FENCE([(x1 - m, z1 - m), (x0 + m, z1 - m), (x0 + m, z0 + m)], "concrete", (1.0, 0.86, 0.5), gate=(cx - x0 - m) * 0.6)
    for k in range(4):
        CAR(x0 + 6 + k * 3, z1 - 8, "N")
    SP("cone", cx, z1 - 3); SP("cone", cx + 2, z1 - 3)

def market_block(b):
    x0, z0, x1, z1 = b["x0"], b["z0"], b["x1"], b["z1"]
    cx = (x0 + x1) / 2
    BG("store", cx, z0 + SIDE + 12, "N", 36, 24, n=12, nd=8, floors=1, col=[1.0, 0.62, 0.25], txt="РЫНОК", seed=1)
    for k in range(5):
        SP("kiosk", x0 + 8 + k * 11, z1 - 6, 0)
        SP("umbrella", x0 + 8 + k * 11, z1 - 11, k * 40)
    PARK_ROW(x0 + 2, x1 - 2, z0 + SIDE + 29, "N", fill=0.7)

def gas_block(b):
    x0, z0, x1, z1 = b["x0"], b["z0"], b["x1"], b["z1"]
    # заправка (модель пака) у трассы: на юге квартала, к улице выезда
    w, h, d = size("carto_Cube_021", 1.35)
    gx, gz = (x0 + x1) / 2 - 6, z1 - 8 - d / 2
    add("Buildings", "carto_Cube_021", gx, gz, YAW["S"], 1.35, "building", fp=(gx - w / 2, gz - d / 2, gx + w / 2, gz + d / 2))
    BG("store", x1 - 9, z0 + 10, "S", 12, 12, n=4, nd=4, floors=1, col=[0.45, 0.85, 0.55], txt="МАГАЗИН", seed=5)
    BG("store", x0 + 9, z0 + 10, "S", 12, 12, n=4, nd=4, floors=1, col=[1.0, 0.55, 0.4], txt="ШИНОМОНТАЖ", seed=6)
    CAR(x0 + 4, z0 + 22, "E"); CAR(x1 - 6, z0 + 24, "W")

def autosalon_block(b, main):
    x0, z0, x1, z1 = b["x0"], b["z0"], b["x1"], b["z1"]
    cx = (x0 + x1) / 2
    if main:
        BG("autosalon", cx, z0 + SIDE + 9 + 6, "N", 30, 18, n=10, nd=6, col=[0.3, 0.5, 1.0])
        # машины в зале
        for k, x in enumerate((cx - 9, cx - 3, cx + 3, cx + 9)):
            CAR(x, z0 + SIDE + 13 + (k % 2) * 4, "N", keep=True)
        PAD(x0 + 2, z0 + 2, x1 - 2, z0 + SIDE + 5, "white", (0.85, 0.86, 0.9))
        for x in range(int(x0) + 5, int(x1) - 4, 4):
            CAR(x, z0 + SIDE + 2.5, "N", keep=True)
        FENCE([(x0 + 0.8, z1 - 0.8), (x1 - 0.8, z1 - 0.8)], "prof", (0.4, 0.5, 0.7))
        SP("billboard_3", x0 + 3, z0 + 3, 45)
    else:
        # площадка б/у машин + СТО
        BG("store", x1 - 10, z1 - 10, "N", 18, 15, n=6, nd=5, floors=1, col=[0.95, 0.4, 0.35], txt="СТО", seed=7)
        for row in range(3):
            z = z0 + 4 + row * 7
            for x in range(int(x0) + 4, int(x1) - 22, 3):
                if R.random() < 0.8:
                    CAR(x + 0.5, z, "N" if row % 2 == 0 else "S")
        FENCE([(x0 + 0.8, z1 - 0.8), (x1 - 22, z1 - 0.8)], "prof", (0.6, 0.6, 0.65))

def street_row(x0, x1, line, face, floors_rng, styles, shop_p=0.7, deep=12):
    """Ряд городских домов (кирпич/штукатурка) вдоль улицы: длины 5–9 модулей, магазины внизу."""
    x = x0
    while x1 - x > 14:
        n = min(R.choice([5, 6, 7, 8, 9]), int((x1 - x - 1) // 3))
        if n < 4:
            break
        st = R.choice(styles)
        floors = R.randint(*floors_rng)
        shops = {}
        for i in range(n):
            if i != n // 2 and R.random() < shop_p * 0.4:
                shops[i] = R.choice(SHOPS)
        col = [1, 1, 1] if st == "B" else pick(PLASTER_COLS)
        L = n * 3
        if face in ("S", "N"):
            cz = line + deep / 2 if face == "N" else line - deep / 2
            BG("townhouse", x + L / 2, cz, face, L, deep, n=n, floors=floors, style=st, col=col, shops={str(k): v for k, v in shops.items()}, seed=R.randrange(9999))
        else:
            cxw = line + deep / 2 if face == "W" else line - deep / 2
            BG("townhouse", cxw, x + L / 2, face, L, deep, n=n, floors=floors, style=st, col=col, shops={str(k): v for k, v in shops.items()}, seed=R.randrange(9999))
        x += L + R.choice([0.0, 0.0, 3.0, 6.0])

def town_block(b, pool):
    """Городской квартал: яркие дома с магазинами по периметру, внутри двор-парковка."""
    r = perimeter(b, pool)
    ix0, iz0, ix1, iz1 = r
    cx, cz = (ix0 + ix1) / 2, (iz0 + iz1) / 2
    if ix1 - ix0 > 24 and iz1 - iz0 > 16:
        PARK_ROW(ix0 + 2, ix1 - 2, cz - 3, "S", fill=0.55)
        PARK_ROW(ix0 + 2, ix1 - 2, cz + 3, "N", fill=0.55)
    elif ix1 - ix0 > 10 and iz1 - iz0 > 8:
        TREE(cx, cz, 0.6)

def office_block(b, hq=None):
    x0, z0, x1, z1 = b["x0"], b["z0"], b["x1"], b["z1"]
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    if hq:
        HQ(hq, b)
        return
    # башни делового центра по северной и восточной сторонам, у юго-запада — сквер с фонтаном
    st = R.randrange(len(POOL_OFFICE))
    dn = MROW("N", z0, x0 + 0.5, x1 - 0.5, POOL_OFFICE, st, gap=3.0, maxd=15)
    MROW("E", x1, z0 + dn + 1, z1 - 1, POOL_OFFICE, st + 7, gap=3.0, maxd=15)
    PAD(x0 + 4, z1 - 22, x0 + 26, z1 - 4, "concrete", (0.92, 0.9, 0.88))
    SP("fountain", x0 + 15, z1 - 13)
    for (bx, bz, f) in [(x0 + 8, z1 - 13, "E"), (x0 + 22, z1 - 13, "W")]:
        BENCH(bx, bz, f)
    TREE(x0 + 6, z1 - 6, 0.7); TREE(x0 + 24, z1 - 6, 0.7)

def HQ(key, b, s=0.93):
    """Госздание tools/hq на южной стороне квартала (фасад на юг), за ним двор с деревьями."""
    x0, z0, x1, z1 = b["x0"], b["z0"], b["x1"], b["z1"]
    mx0, mz0, mx1, mz1 = HQ_BOX
    cx = (x0 + x1) / 2 - (mx0 + mx1) / 2 * s
    cz = z1 - 0.5 - mz1 * s
    add("Buildings", key, cx, cz, 0.0, s, "building", fp=(cx + mx0 * s, cz + mz0 * s, cx + mx1 * s, cz + mz1 * s))
    back = cz + mz0 * s
    for k, x in enumerate((x0 + 6, x0 + 18, x1 - 18, x1 - 6)):
        if back - z0 > 8:
            TREE(x, (z0 + back) / 2, 0.7)
    if back - z0 > 16:
        PARK_ROW(x0 + 24, x1 - 24, z0 + 4, "S", fill=0.7)

def VILLA(key, b, face):
    x0, z0, x1, z1 = b["x0"], b["z0"], b["x1"], b["z1"]
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    add("Buildings", key, cx, cz, YAW[face], 1.0, "building", fp=(cx - 17.8, cz - 17.8, cx + 17.8, cz + 17.8))

def park_block(b, centre=None):
    x0, z0, x1, z1 = b["x0"], b["z0"], b["x1"], b["z1"]
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    if centre:
        SP(centre, cx, cz, 0, 1.0 if centre != "pond" else 1.3, "Landmarks", "building")
    for zz in (z0 + 1.2, z1 - 1.2):
        for xx in (x0 + 7, x0 + 16, x1 - 16, x1 - 7):
            HEDGE(xx, zz, 0)
    for k in range(int((x1 - x0) * (z1 - z0) / 140)):
        tx, tz = R.uniform(x0 + 4, x1 - 4), R.uniform(z0 + 4, z1 - 4)
        if abs(tx - cx) < 9 and abs(tz - cz) < 9: continue
        if abs(tx - cx) < 3.5 or abs(tz - cz) < 3.5: continue   # дорожки крестом
        TREE(tx, tz, R.uniform(0.7, 1.0))
    for (bx, bz, f) in [(cx, cz - 10, "S"), (cx, cz + 10, "N"), (cx - 10, cz, "E"), (cx + 10, cz, "W")]:
        BENCH(bx + 2.5, bz, f) if f in ("S", "N") else BENCH(bx, bz + 2.5, f)
    LAMP(cx - 4, cz - 12, "E"); LAMP(cx + 4, cz + 12, "W")

def school_block(b):
    x0, z0, x1, z1 = b["x0"], b["z0"], b["x1"], b["z1"]
    cx = (x0 + x1) / 2
    BG("civic", cx, z0 + SIDE + 7.5 + 1, "N", 36, 15, n=12, floors=3, col=[1.0, 0.72, 0.3], txt="ШКОЛА №1", portico=False, seed=11)
    PAD(cx - 14, z1 - 26, cx + 14, z1 - 6, "rubber")
    m = 0.8
    FENCE([(x0 + m, z0 + m + 18), (x0 + m, z1 - m), (x1 - m, z1 - m), (x1 - m, z0 + m + 18)], "prof", (0.35, 0.6, 0.4))
    for x in (x0 + 5, x1 - 5):
        TREE(x, z0 + 22, 0.8)
    SP("ball", cx, z1 - 16)

def sport_block(b):
    x0, z0, x1, z1 = b["x0"], b["z0"], b["x1"], b["z1"]
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    BG("store", cx, z0 + SIDE + 9, "N", 30, 18, n=10, nd=6, floors=2, col=[0.35, 0.55, 1.0], txt="СПОРТЗАЛ", seed=12)
    PAD(x0 + 6, z0 + 26, x1 - 6, z1 - 6, "rubber")
    FENCE([(x0 + 4, z0 + 24), (x1 - 4, z0 + 24), (x1 - 4, z1 - 4), (x0 + 4, z1 - 4), (x0 + 4, z0 + 24)], "prof", (0.4, 0.7, 0.45))
    SP("ball", cx, cz + 10)

def civic_block(b, txt, col, face="S"):
    x0, z0, x1, z1 = b["x0"], b["z0"], b["x1"], b["z1"]
    cx = (x0 + x1) / 2
    BG("civic", cx, z1 - SIDE - 7.5 - 5, face, 36, 15, n=12, floors=4, col=col, txt=txt, portico=True, seed=13)
    for x in (x0 + 6, x1 - 6):
        TREE(x, z1 - 5, 0.8)
    PARK_ROW(x0 + 3, x1 - 3, z0 + 4, "S", fill=0.6)

def spawn_block(b):
    """Главная площадь: памятник в центре, фонтаны, скамейки, клумбы. Спавн — перед памятником."""
    x0, z0, x1, z1 = b["x0"], b["z0"], b["x1"], b["z1"]
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    SP("monument", cx, cz - 8, 0, 1.0, "Landmarks", "building")
    SP("fountain", cx - 20, cz + 8, 0, 1.0, "Landmarks", "building")
    SP("fountain", cx + 20, cz + 8, 0, 1.0, "Landmarks", "building")
    for x in (x0 + 4, x1 - 4):
        for z in (z0 + 4, z1 - 4, cz):
            TREE(x, z, 0.75)
    for k in range(6):
        BENCH(x0 + 10 + k * 8, z1 - 3.5, "N")
    return cx, cz + 14

def beach_block(b):
    x0, z0, x1, z1 = b["x0"], b["z0"], b["x1"], b["z1"]
    for z in range(int(z0) + 6, int(z1) - 3, 16):
        if abs(z - PIER_Z) < 10 or abs(z - BRIDGE_Z) < 12: continue
        SP("umbrella", x0 + 20 + (z % 3) * 6, z, z * 7 % 360)
        PALM(x0 + 6, z + 5, 0.9)
        PALM(x1 - 6, z + 9, 0.85)
    if z0 < PIER_Z < z1:
        SP("kiosk", x0 + 30, PIER_Z - 14, -90); SP("kiosk", x0 + 30, PIER_Z + 14, -90)
    SP("beachball", x0 + 28, (z0 + z1) / 2 + 3)

# ---------------------------------------------------------------- районы
SPAWN = None
blocks = M["blocks"]
for b in blocks:
    k = b["kind"]
    if k == "panel9": panel_block(b)
    elif k == "khrush": khrush_block(b)
    elif k == "private":
        if b["bi"] == 7 and b["bj"] == 1: VILLA("villa_3", b, "N")
        else: private_block(b)
    elif k == "garage": garage_block(b)
    elif k == "industry": industry_block(b)
    elif k == "market": market_block(b)
    elif k == "gas": gas_block(b)
    elif k == "autosalon": autosalon_block(b, b["bj"] == 0)
    elif k == "shops": town_block(b, POOL_SHOP)
    elif k == "brick": town_block(b, POOL_BRICK)
    elif k == "office": office_block(b, "usb_hq" if b["bj"] == 4 else None)
    elif k == "bank": civic_block(b, "БАНК", [0.45, 0.65, 1.0])
    elif k == "admin": civic_block(b, "АДМИНИСТРАЦИЯ", [1.0, 0.85, 0.5])
    elif k == "police": HQ("police_station", b)
    elif k == "hospital": HQ("hospital", b)
    elif k == "villas": VILLA("villa_1" if b["bj"] == 5 else "villa_2", b, "N")
    elif k == "park": park_block(b, "tvtower" if b["bi"] == 7 else "gazebo")
    elif k == "square": park_block(b, "pond")
    elif k == "school": school_block(b)
    elif k == "sport": sport_block(b)
    elif k == "hotel":
        town_block(b, POOL_HOTEL)
    elif k == "cafe": town_block(b, mix(IC_CAFE, C_SHOPS, C_HOUSES))
    elif k == "beach": beach_block(b)
    elif k == "spawn": SPAWN = spawn_block(b)
    else: print("?? район", k)

# отели у моря: вывески
# ---------------------------------------------------------------- улицы: фонари, светофоры, остановки, деревья
COLS, ROWS = M["cols"], M["rows"]
def cx_of(c): return OX + c * CELL
def cz_of(r): return OZ + r * CELL
def is_road(x, z):
    c, r = int((x - OX) // CELL), int((z - OZ) // CELL)
    return 0 <= r < len(MAP) and 0 <= c < len(MAP[r]) and MAP[r][c] == "#"

for r in ROWS:
    z = cz_of(r)
    for c0, c1 in zip(COLS[:-1], COLS[1:]):
        xa, xb = cx_of(c0 + 1), cx_of(c1)
        n = max(1, int((xb - xa) // 24))
        for k in range(n):
            x = xa + (k + 0.5) * (xb - xa) / n
            LAMP(x, z + 1.0, "S") if k % 2 == 0 else LAMP(x, z + 11.0, "N")
        for k in range(int((xb - xa) // 9)):
            x = xa + 4.5 + k * 9
            if k % 2 == 1:
                TREE(x, z + (0.9 if k % 4 == 1 else 11.1), 0.55)
for c in COLS:
    x = cx_of(c)
    for r0, r1 in zip(ROWS[:-1], ROWS[1:]):
        za, zb = cz_of(r0 + 1), cz_of(r1)
        n = max(1, int((zb - za) // 24))
        for k in range(n):
            z = za + (k + 0.5) * (zb - za) / n
            LAMP(x + 1.0, z, "E") if k % 2 == 0 else LAMP(x + 11.0, z, "W")
for c in COLS:
    for r in ROWS:
        x, z = cx_of(c), cz_of(r)
        deg = sum(is_road(x + 6 + dx, z + 6 + dz) for dx, dz in [(12, 0), (-12, 0), (0, 12), (0, -12)])
        if deg >= 4 and (c + r) % 2 == 0:
            SP("traffic_light", x + 0.9, z + 0.9, 0)
            SP("traffic_light", x + 11.1, z + 11.1, 180)
# остановки и рекламные щиты на главных улицах (ряд трассы и улица к мосту)
for (x, z, yaw) in [(-100, HIGHWAY_Z - 5.0, 0), (60, HIGHWAY_Z + 5.0, 180), (180, HIGHWAY_Z - 5.0, 0), (-160, BRIDGE_Z - 5, 0), (120, BRIDGE_Z + 5, 180)]:
    O("carto_Cube_022", x, z, yaw)
SP("billboard_1", -270, HIGHWAY_Z - 14, 90)
SP("billboard_2", -220, HIGHWAY_Z + 14, 90)
SP("billboard_4", 20, -210, 0)
# набережная: пирс
SP("pier", SHORE - 8, PIER_Z, 0, 1.0, "Landmarks", "pier")
# машины у спавна (сразу сесть)
sx, sz = SPAWN
for k, x in enumerate((sx - 34, sx - 27.5)):
    CAR(x, cz_of(31) + 3.0, "E", keep=True)
for x in (sx + 22, sx + 28.5):
    CAR(x, cz_of(31) + 9.0, "W", keep=True)

# холмы за городом (не на трассе М-1: она идёт по x ≈ -385 и z ≈ -310)
for (x, z, r, h) in [(-620, -120, 170, 70), (-600, 300, 200, 80), (-220, -540, 200, 70), (180, -560, 190, 60),
                     (-260, 520, 190, 60), (120, 600, 210, 60), (300, 560, 170, 45), (-80, 740, 240, 85)]:
    add("Hills", "special:hill", x, z, 0.0, 1.0, "hill", 0.0, (r, h, r))

# ---------------------------------------------------------------- проверки
def fp(it):
    if "fp" in it: return it["fp"]
    w, h, d = size(it["key"], it["s"])
    if abs(math.sin(it["yaw"])) > 0.7: w, d = d, w
    return (it["x"] - w / 2, it["z"] - d / 2, it["x"] + w / 2, it["z"] + d / 2)

problems = 0
blds = [it for it in items if it["kind"] == "building"]
for i, a_ in enumerate(blds):
    a = fp(a_)
    for px in (a[0] + 0.3, (a[0] + a[2]) / 2, a[2] - 0.3):
        for pz in (a[1] + 0.3, (a[1] + a[3]) / 2, a[3] - 0.3):
            if is_road(px, pz):
                print("НА ДОРОГЕ:", a_["key"], [round(v, 1) for v in a]); problems += 1; break
    for b_ in blds[i + 1:]:
        b = fp(b_)
        if a[0] < b[2] - 0.05 and b[0] < a[2] - 0.05 and a[1] < b[3] - 0.05 and b[1] < a[3] - 0.05:
            print("ПЕРЕСЕЧЕНИЕ:", a_["key"], b_["key"], [round(v, 1) for v in a]); problems += 1
# предметы внутри зданий — убираем
before = len(items)
def inside(it):
    for b in blds:
        f = fp(b)
        if f[0] - 0.4 < it["x"] < f[2] + 0.4 and f[1] - 0.4 < it["z"] < f[3] + 0.4:
            return True
    return False
items[:] = [it for it in items if it["kind"] in ("building", "hill", "pier", "flat", "fence") or it["group"] == "Landmarks" or not inside(it)]
# предметы на проезжей части (кроме фонарей/светофоров у бордюра) — убираем
def on_road(it):
    if it["kind"] in ("lamp",) or it["key"] in ("special:traffic_light", "carto_Cube_022"): return False
    c, r = int((it["x"] - OX) // CELL), int((it["z"] - OZ) // CELL)
    if not (0 <= r < len(MAP) and 0 <= c < len(MAP[r]) and MAP[r][c] == "#"): return False
    lx, lz = (it["x"] - OX) % CELL, (it["z"] - OZ) % CELL
    return 2.0 < lx < 10.0 and 2.0 < lz < 10.0 or (2.0 < lx < 10.0 and is_road(it["x"], it["z"] - 12) and is_road(it["x"], it["z"] + 12)) \
        or (2.0 < lz < 10.0 and is_road(it["x"] - 12, it["z"]) and is_road(it["x"] + 12, it["z"]))
items[:] = [it for it in items if it["group"] in ("BGen", "Hills", "Landmarks") or not on_road(it)]
print("убрано предметов внутри домов/на дороге:", before - len(items))
cnt = Counter(it["group"] for it in items)
print("объектов:", len(items), dict(cnt), "домов генератора:", sum(1 for it in items if it["key"].startswith("bgen:") and it["kind"] == "building"),
      "проблем:", problems)

# ---------------------------------------------------------------- запись сцены
keys = sorted({it["key"] for it in items if not it["key"].startswith("bgen:")})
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
    nm = it["key"].replace("special:", "").replace("neon_", "").replace("carto_", "").replace("bgen:", "bg_")
    count[nm] = count.get(nm, 0) + 1
    s, yaw = it["s"], it["yaw"]
    sx, sy, sz = it["sv"] if it["sv"] else (s, s, s)
    c, sn = math.cos(yaw), math.sin(yaw)
    tf = f"transform = Transform3D({c * sx:.5f}, 0, {sn * sz:.5f}, 0, {sy:.5f}, 0, {-sn * sx:.5f}, 0, {c * sz:.5f}, {it['x']:.2f}, {it['y']:.2f}, {it['z']:.2f})"
    if it["key"].startswith("bgen:"):
        meta = json.dumps(it["bgen"], ensure_ascii=False).replace("\\", "\\\\").replace('"', '\\"')
        out += [f'[node name="{nm}_{count[nm]}" type="Node3D" parent="{it["group"]}"]', tf, f'metadata/bgen = "{meta}"', ""]
    else:
        out += [f'[node name="{nm}_{count[nm]}" parent="{it["group"]}" instance=ExtResource("{ext[it["key"]]}")]', tf, ""]
open("scenes/city/city.tscn", "w").write("\n".join(out))

# ---------------------------------------------------------------- контактные тени у стен (assets/textures/ground_ao.png)
# 0.75 м на пиксель, начало (-300, -228), 1024 px = 768 м (как в toon_light.gdshaderinc)
from PIL import Image as _Img, ImageDraw as _Draw, ImageFilter as _Flt
import numpy as _np
AO_X, AO_Z, AO_PX, AO_N = -300.0, -228.0, 0.75, 1024
_mask = _Img.new("L", (AO_N, AO_N), 0)
_md = _Draw.Draw(_mask)
for it in items:
    if it["kind"] != "building" or it["key"].startswith("villa_") or it["group"] == "Landmarks":
        continue
    f = fp(it)
    if (f[2] - f[0]) * (f[3] - f[1]) > 1400:
        continue
    _md.rectangle([(f[0] - AO_X) / AO_PX, (f[1] - AO_Z) / AO_PX, (f[2] - AO_X) / AO_PX - 1, (f[3] - AO_Z) / AO_PX - 1], fill=255)
near = _mask.filter(_Flt.GaussianBlur(1.5))
wide = _mask.filter(_Flt.GaussianBlur(4.7))
a = _np.maximum(_np.asarray(near, _np.float32) / 255.0 * 0.85, _np.asarray(wide, _np.float32) / 255.0 * 0.55)
_Img.fromarray((255 - _np.clip(a, 0, 1) * 255).astype(_np.uint8)).save("assets/textures/ground_ao.png")
print("ground_ao.png сохранена; спавн", SPAWN)

# список зданий для проверочных снимков (tools/city2/shots.gd)
json.dump([dict(key=it["key"], x=it["x"], z=it["z"], yaw=it["yaw"], fp=fp(it)) for it in items if it["kind"] == "building" and it["group"] in ("Buildings", "BGen")],
          open("tools/city2/buildings.json", "w"))
