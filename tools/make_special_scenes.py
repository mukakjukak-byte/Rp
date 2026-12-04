# Генератор простых сцен из примитивов: фонтан, пирс, пруд.
import math

class Scene:
    def __init__(self, name):
        self.name = name; self.subs = []; self.nodes = []; self.ext = []
    def ext_res(self, typ, path):
        i = len(self.ext) + 1
        self.ext.append(f'[ext_resource type="{typ}" path="{path}" id="{i}"]')
        return f'ExtResource("{i}")'
    def sub(self, typ, **props):
        i = f"{typ}_{len(self.subs)}"
        body = "\n".join(f"{k} = {v}" for k, v in props.items())
        self.subs.append(f'[sub_resource type="{typ}" id="{i}"]\n{body}\n')
        return f'SubResource("{i}")'
    def node(self, name, typ, parent=".", **props):
        head = f'[node name="{name}" type="{typ}" parent="{parent}"]'
        body = "\n".join(f"{k} = {v}" for k, v in props.items())
        self.nodes.append(head + ("\n" + body if body else "") + "\n")
    def save(self, path):
        n = len(self.subs) + len(self.ext) + 1
        out = [f"[gd_scene load_steps={n} format=3]\n"] + [e + "\n" for e in self.ext] + self.subs
        out.append(f'[node name="{self.name}" type="Node3D"]\n')
        out += self.nodes
        open(path, "w").write("\n".join(out))

def v3(x, y, z): return f"Vector3({x}, {y}, {z})"
def xf(x, y, z, yaw=0.0):
    c, s = math.cos(yaw), math.sin(yaw)
    return f"Transform3D({c:.6f}, 0, {s:.6f}, 0, 1, 0, {-s:.6f}, 0, {c:.6f}, {x}, {y}, {z})"
def col(r, g, b): return f"Color({r}, {g}, {b}, 1)"

def mat(sc, c, rough=0.9, tex=None, uv=None, emis=None):
    props = {"albedo_color": c, "roughness": rough}
    if tex: props["albedo_texture"] = tex
    if uv: props["uv1_scale"] = uv
    if emis: props["emission_enabled"] = "true"; props["emission"] = emis; props["emission_energy_multiplier"] = 0.4
    return sc.sub("StandardMaterial3D", **props)

def box(sc, name, size, pos, m, parent=".", shadow=True):
    mesh = sc.sub("BoxMesh", size=v3(*size), material=m)
    extra = {} if shadow else {"cast_shadow": 0}
    sc.node(name, "MeshInstance3D", parent, mesh=mesh, transform=xf(*pos), **extra)

def cyl(sc, name, r, h, pos, m, parent=".", segs=24):
    mesh = sc.sub("CylinderMesh", top_radius=r, bottom_radius=r, height=h, radial_segments=segs, material=m)
    sc.node(name, "MeshInstance3D", parent, mesh=mesh, transform=xf(*pos))

def collider_box(sc, name, size, pos, parent="Body"):
    sh = sc.sub("BoxShape3D", size=v3(*size))
    sc.node(name, "CollisionShape3D", parent, shape=sh, transform=xf(*pos))

def collider_cyl(sc, name, r, h, pos, parent="Body"):
    sh = sc.sub("CylinderShape3D", radius=r, height=h)
    sc.node(name, "CollisionShape3D", parent, shape=sh, transform=xf(*pos))

# ---------------- фонтан 9x9 м
sc = Scene("Fountain")
stone = mat(sc, col(0.86, 0.83, 0.78))
stone2 = mat(sc, col(0.74, 0.70, 0.66))
water = mat(sc, col(0.36, 0.76, 0.95), 0.08, emis=col(0.1, 0.3, 0.45))
for i, (sx, sz, px, pz) in enumerate([(9, 0.7, 0, -4.15), (9, 0.7, 0, 4.15), (0.7, 7.6, -4.15, 0), (0.7, 7.6, 4.15, 0)]):
    box(sc, f"Rim{i}", (sx, 0.75, sz), (px, 0.375, pz), stone)
box(sc, "Floor", (7.7, 0.1, 7.7), (0, 0.05, 0), stone2, shadow=False)
box(sc, "Water", (7.7, 0.08, 7.7), (0, 0.55, 0), water, shadow=False)
cyl(sc, "Pillar", 0.7, 1.9, (0, 0.95, 0), stone)
cyl(sc, "Bowl", 1.8, 0.35, (0, 1.95, 0), stone)
cyl(sc, "BowlWater", 1.6, 0.1, (0, 2.1, 0), water)
cyl(sc, "Top", 0.3, 0.9, (0, 2.5, 0), stone)
cyl(sc, "Spout", 0.18, 0.8, (0, 3.2, 0), water)
sc.node("Body", "StaticBody3D")
collider_box(sc, "Shape", (9, 0.8, 9), (0, 0.4, 0))
collider_cyl(sc, "Pillar", 1.8, 3.2, (0, 1.6, 0))
sc.save("scenes/city/special/fountain.tscn")

# ---------------- пирс: от берега на восток 56 м, ширина 8 м, площадка на конце
sc = Scene("Pier")
wood_tex = sc.ext_res("Texture2D", "res://assets/textures/wood.png")
deck = mat(sc, col(1, 1, 1), 0.95, wood_tex, v3(14, 2, 1))
deck2 = mat(sc, col(1, 1, 1), 0.95, wood_tex, v3(4, 4, 1))
post = mat(sc, col(0.45, 0.32, 0.22))
rail = mat(sc, col(0.95, 0.95, 0.92))
box(sc, "Deck", (56, 0.35, 8), (28, -0.07, 0), deck)
box(sc, "EndDeck", (16, 0.35, 16), (64, -0.07, 0), deck2)
x = 2.0
k = 0
while x <= 70:
    for zz in ([-3.8, 3.8] if x < 56 else [-7.8, 7.8]):
        cyl(sc, f"Post{k}", 0.22, 3.2, (x, -1.6, zz), post, segs=10); k += 1
    x += 4.0
for zz in (-3.85, 3.85):
    box(sc, f"Rail{zz}", (56, 0.12, 0.14), (28, 1.0, zz), rail)
    box(sc, f"RailLow{zz}", (56, 0.1, 0.1), (28, 0.55, zz), rail)
for i, (sx, sz, px, pz) in enumerate([(16, 0.14, 64, -7.85), (16, 0.14, 64, 7.85), (0.14, 15.8, 71.95, 0), (0.14, 4.0, 56.05, -5.9), (0.14, 4.0, 56.05, 5.9)]):
    box(sc, f"EndRail{i}", (sx, 0.12, sz), (px, 1.0, pz), rail)
xx = 4.0; k = 0
while xx <= 56:
    for zz in (-3.85, 3.85):
        cyl(sc, f"RailPost{k}", 0.07, 1.0, (xx, 0.5, zz), rail, segs=8); k += 1
    xx += 4.0
sc.node("Body", "StaticBody3D")
collider_box(sc, "Deck", (56, 1.0, 8), (28, -0.5, 0))
collider_box(sc, "End", (16, 1.0, 16), (64, -0.5, 0))
collider_box(sc, "RailN", (56, 1.4, 0.3), (28, 0.7, -3.95))
collider_box(sc, "RailS", (56, 1.4, 0.3), (28, 0.7, 3.95))
collider_box(sc, "EndN", (16, 1.4, 0.3), (64, 0.7, -7.95))
collider_box(sc, "EndS", (16, 1.4, 0.3), (64, 0.7, 7.95))
collider_box(sc, "EndE", (0.3, 1.4, 16), (72.0, 0.7, 0))
collider_box(sc, "EndW1", (0.3, 1.4, 4), (56.0, 0.7, -5.9))
collider_box(sc, "EndW2", (0.3, 1.4, 4), (56.0, 0.7, 5.9))
sc.save("scenes/city/special/pier.tscn")

# ---------------- пруд
sc = Scene("Pond")
stone = mat(sc, col(0.78, 0.75, 0.70))
water = mat(sc, col(0.30, 0.66, 0.88), 0.08, emis=col(0.05, 0.2, 0.3))
cyl(sc, "Rim", 7.0, 0.35, (0, 0.17, 0), stone, segs=40)
cyl(sc, "Water", 6.4, 0.38, (0, 0.2, 0), water, segs=40)
sc.node("Body", "StaticBody3D")
collider_cyl(sc, "Shape", 7.0, 0.8, (0, 0.4, 0))
sc.save("scenes/city/special/pond.tscn")
print("ok")

# ======================= городские мелочи =======================
def simple(name, build, path):
    sc = Scene(name); build(sc); sc.save(path)

# ---------------- светофор (на углу, смотрит в +Z)
def traffic(sc):
    pole = mat(sc, col(0.22, 0.24, 0.28), 0.6)
    box_m = mat(sc, col(0.15, 0.16, 0.18), 0.6)
    red = mat(sc, col(0.9, 0.1, 0.1), 0.4, emis=col(1.0, 0.15, 0.1))
    amber = mat(sc, col(0.35, 0.28, 0.08), 0.4)
    green = mat(sc, col(0.08, 0.35, 0.15), 0.4)
    cyl(sc, "Pole", 0.12, 5.2, (0, 2.6, 0), pole, segs=10)
    box(sc, "Arm", (0.14, 0.14, 4.2), (0, 5.0, 2.0), pole)
    box(sc, "Head", (0.55, 1.6, 0.45), (0, 4.4, 3.9), box_m)
    for i, (m_, y) in enumerate([(red, 4.9), (amber, 4.4), (green, 3.9)]):
        cyl(sc, f"L{i}", 0.17, 0.08, (0, y, 4.14), m_, segs=12)
    box(sc, "SmallHead", (0.45, 1.3, 0.4), (0, 2.6, 0.3), box_m)
    sc.nodes[-1] = sc.nodes[-1]
    sc.node("Body", "StaticBody3D")
    collider_cyl(sc, "Shape", 0.15, 5.2, (0, 2.6, 0))
simple("TrafficLight", traffic, "scenes/city/special/traffic_light.tscn")

# ---------------- гидрант
def hydrant(sc):
    r = mat(sc, col(0.85, 0.12, 0.1), 0.5)
    cyl(sc, "Body", 0.17, 0.75, (0, 0.375, 0), r, segs=12)
    cyl(sc, "Cap", 0.21, 0.12, (0, 0.8, 0), r, segs=12)
    box(sc, "Side", (0.55, 0.12, 0.12), (0, 0.5, 0), r)
    sc.node("Body", "StaticBody3D")
    collider_cyl(sc, "Shape", 0.22, 0.9, (0, 0.45, 0))
simple("Hydrant", hydrant, "scenes/city/special/hydrant.tscn")

# ---------------- клумба-кустарник 4x1.4 м, высота 0.9 м
def planter(sc):
    stone = mat(sc, col(0.72, 0.70, 0.68))
    hedge = mat(sc, col(0.30, 0.62, 0.28), 1.0)
    flowers = mat(sc, col(0.95, 0.45, 0.6), 1.0)
    box(sc, "Box", (4.0, 0.45, 1.4), (0, 0.225, 0), stone)
    box(sc, "Hedge", (3.7, 0.45, 1.1), (0, 0.675, 0), hedge)
    for i, x in enumerate([-1.2, 0, 1.2]):
        box(sc, f"F{i}", (0.5, 0.18, 0.5), (x, 0.96, 0), flowers, shadow=False)
    sc.node("Body", "StaticBody3D")
    collider_box(sc, "Shape", (4.0, 0.9, 1.4), (0, 0.45, 0))
simple("Planter", planter, "scenes/city/special/planter.tscn")

# ---------------- живая изгородь 6 м
def hedge(sc):
    h = mat(sc, col(0.28, 0.58, 0.26), 1.0)
    box(sc, "Hedge", (6.0, 0.85, 1.0), (0, 0.425, 0), h)   # по пояс игроку, не выше
    sc.node("Body", "StaticBody3D")
    collider_box(sc, "Shape", (6.0, 0.85, 1.0), (0, 0.425, 0))
simple("Hedge", hedge, "scenes/city/special/hedge.tscn")

# ---------------- рекламные щиты (5 вариантов), смотрят в +Z
for i in range(5):
    def billboard(sc, i=i):
        tex = sc.ext_res("Texture2D", f"res://assets/textures/ad_{i}.png")
        pole = mat(sc, col(0.3, 0.32, 0.36), 0.6)
        frame = mat(sc, col(0.95, 0.95, 0.95), 0.6)
        ad = sc.sub("StandardMaterial3D", albedo_texture=tex, roughness=0.7, emission_enabled="true", emission_texture=tex, emission_energy_multiplier=0.25)
        cyl(sc, "Pole", 0.3, 7.0, (0, 3.5, 0), pole, segs=12)
        box(sc, "Frame", (10.4, 5.4, 0.4), (0, 9.2, 0), frame)
        quad = sc.sub("QuadMesh", size="Vector2(10, 5)", material=ad)
        sc.node("Ad", "MeshInstance3D", ".", mesh=quad, transform=xf(0, 9.2, 0.21))
        sc.node("Body", "StaticBody3D")
        collider_cyl(sc, "Shape", 0.35, 7.0, (0, 3.5, 0))
    simple("Billboard", billboard, f"scenes/city/special/billboard_{i}.tscn")

# ---------------- киоск с навесом 3x2.5
def kiosk(sc):
    wall = mat(sc, col(0.95, 0.85, 0.55))
    roof = mat(sc, col(0.85, 0.25, 0.25))
    glass = mat(sc, col(0.55, 0.8, 0.95), 0.1)
    box(sc, "Body", (3.2, 2.6, 2.4), (0, 1.3, 0), wall)
    box(sc, "Window", (2.6, 1.1, 0.05), (0, 1.6, 1.22), glass)
    box(sc, "Roof", (3.8, 0.3, 3.2), (0, 2.75, 0.3), roof)
    box(sc, "Counter", (3.0, 0.12, 0.5), (0, 1.0, 1.4), roof)
    sc.node("Body", "StaticBody3D")
    collider_box(sc, "Shape", (3.2, 2.8, 2.4), (0, 1.4, 0))
simple("Kiosk", kiosk, "scenes/city/special/kiosk.tscn")

# ---------------- скамейка (вместо тяжёлой модели на 6000 треугольников): сидящий смотрит в -X
def bench(sc):
    wood = mat(sc, col(0.80, 0.45, 0.22))
    metal = mat(sc, col(0.22, 0.22, 0.25), 0.5)
    box(sc, "Seat", (0.5, 0.07, 1.8), (0, 0.45, 0), wood)
    box(sc, "Back", (0.06, 0.38, 1.8), (0.26, 0.78, 0), wood)
    for i, z in enumerate((-0.75, 0.75)):
        box(sc, f"Leg{i}", (0.5, 0.42, 0.07), (0, 0.21, z), metal, shadow=False)
        box(sc, f"Arm{i}", (0.07, 0.6, 0.07), (0.26, 0.6, z), metal, shadow=False)
    sc.node("Body", "StaticBody3D")
    collider_box(sc, "Shape", (0.6, 0.8, 1.8), (0.05, 0.4, 0))
simple("Bench", bench, "scenes/city/special/bench.tscn")

# ---------------- зонтик на пляже
def umbrella(sc):
    pole = mat(sc, col(0.9, 0.9, 0.9))
    cloth = mat(sc, col(0.95, 0.35, 0.3))
    cyl(sc, "Pole", 0.05, 2.5, (0, 1.25, 0), pole, segs=8)
    mesh = sc.sub("CylinderMesh", top_radius=0.05, bottom_radius=1.6, height=0.6, radial_segments=10, material=cloth)
    sc.node("Top", "MeshInstance3D", ".", mesh=mesh, transform=xf(0, 2.5, 0))
    box(sc, "Towel", (0.9, 0.02, 1.8), (1.2, 0.02, 0.4), mat(sc, col(0.3, 0.6, 0.95)), shadow=False)
umbrella_path = "scenes/city/special/umbrella.tscn"
simple("Umbrella", umbrella, umbrella_path)

# ---------------- гора на горизонте
def hill(sc):
    g = mat(sc, col(0.40, 0.62, 0.36), 1.0)
    mesh = sc.sub("SphereMesh", radius=1.0, height=1.0, radial_segments=16, rings=8, is_hemisphere="true", material=g)
    sc.node("Hill", "MeshInstance3D", ".", mesh=mesh, cast_shadow=0)
simple("Hill", hill, "scenes/city/special/hill.tscn")

def cone(sc, name, r, h, pos, m, parent=".", segs=16):
    mesh = sc.sub("CylinderMesh", top_radius=0.0, bottom_radius=r, height=h, radial_segments=segs, rings=1, material=m)
    sc.node(name, "MeshInstance3D", parent, mesh=mesh, transform=xf(*pos))

def ball(sc, name, r, pos, m, parent="."):
    mesh = sc.sub("SphereMesh", radius=r, height=r * 2, radial_segments=16, rings=8, material=m)
    sc.node(name, "MeshInstance3D", parent, mesh=mesh, transform=xf(*pos))

# ---------------- монумент на площади: ступени, колонна, золотой шар со звездой (~22 м)
def monument(sc):
    st = mat(sc, col(0.93, 0.88, 0.80)); st2 = mat(sc, col(0.80, 0.74, 0.66))
    gold = mat(sc, col(1.0, 0.78, 0.22), 0.5)
    box(sc, "Step1", (9, 0.5, 9), (0, 0.25, 0), st2)
    box(sc, "Step2", (7, 0.5, 7), (0, 0.75, 0), st)
    box(sc, "Pedestal", (4.2, 3.2, 4.2), (0, 2.6, 0), st2)
    box(sc, "Cornice", (4.8, 0.4, 4.8), (0, 4.4, 0), st)
    cyl(sc, "Column", 1.0, 14.0, (0, 11.6, 0), st, segs=16)
    cyl(sc, "Ring1", 1.25, 0.5, (0, 7.0, 0), gold, segs=16)
    cyl(sc, "Ring2", 1.25, 0.5, (0, 18.4, 0), gold, segs=16)
    cyl(sc, "Capital", 1.6, 0.6, (0, 18.9, 0), st2, segs=16)
    ball(sc, "Globe", 1.5, (0, 20.8, 0), gold)
    for i, (dx, dz) in enumerate([(1, 0), (-1, 0), (0, 1), (0, -1)]):
        box(sc, "Plaque%d" % i, (1.6 if dz else 0.12, 1.0, 0.12 if dz else 1.6), (dx * 2.12, 2.8, dz * 2.12), gold)
    sc.node("Body", "StaticBody3D")
    collider_box(sc, "C1", (7, 1, 7), (0, 0.5, 0))
    collider_box(sc, "C2", (4.2, 4.4, 4.2), (0, 2.2, 0))
    collider_cyl(sc, "C3", 1.0, 16, (0, 12, 0))
simple("Monument", monument, "scenes/city/special/monument.tscn")

# ---------------- ротонда в парке: 8 колонн, купол-конус (диаметр 10 м)
def gazebo(sc):
    wh = mat(sc, col(0.97, 0.95, 0.90)); base = mat(sc, col(0.78, 0.72, 0.64))
    roof = mat(sc, col(0.36, 0.62, 0.66)); gold = mat(sc, col(1.0, 0.78, 0.22), 0.5)
    cyl(sc, "Base", 5.2, 0.6, (0, 0.3, 0), base, segs=8)
    cyl(sc, "Floor", 4.8, 0.2, (0, 0.7, 0), wh, segs=8)
    for i in range(8):
        a = i * math.pi / 4 + math.pi / 8
        cyl(sc, "Col%d" % i, 0.25, 3.6, (math.cos(a) * 4.2, 2.6, math.sin(a) * 4.2), wh, segs=8)
    cyl(sc, "Beam", 5.0, 0.6, (0, 4.7, 0), wh, segs=8)
    cone(sc, "Roof", 5.8, 3.0, (0, 6.5, 0), roof, segs=8)
    ball(sc, "Top", 0.4, (0, 8.1, 0), gold)
    sc.node("Body", "StaticBody3D")
    collider_cyl(sc, "C1", 5.2, 0.8, (0, 0.4, 0))
    for i in range(8):
        a = i * math.pi / 4 + math.pi / 8
        collider_cyl(sc, "CC%d" % i, 0.25, 4.0, (math.cos(a) * 4.2, 2.6, math.sin(a) * 4.2))
simple("Gazebo", gazebo, "scenes/city/special/gazebo.tscn")

# ---------------- телебашня: бело-красная, с «тарелкой» (~70 м)
def tvtower(sc):
    wh = mat(sc, col(0.96, 0.95, 0.93)); red = mat(sc, col(0.90, 0.24, 0.20))
    gl = mat(sc, col(0.45, 0.72, 0.90), 0.4); base = mat(sc, col(0.72, 0.68, 0.64))
    cyl(sc, "Base", 6.0, 3.0, (0, 1.5, 0), base, segs=12)
    mesh = sc.sub("CylinderMesh", top_radius=1.4, bottom_radius=3.2, height=46, radial_segments=12, material=wh)
    sc.node("Shaft", "MeshInstance3D", ".", mesh=mesh, transform=xf(0, 26, 0))
    for i, y in enumerate((12, 24, 36)):
        cyl(sc, "Band%d" % i, 3.3 - y * 0.04, 2.0, (0, y, 0), red, segs=12)
    cyl(sc, "PodLow", 6.0, 1.0, (0, 49.5, 0), wh, segs=16)
    cyl(sc, "PodGlass", 6.4, 2.6, (0, 51.3, 0), gl, segs=16)
    cyl(sc, "PodTop", 6.8, 0.8, (0, 53.0, 0), red, segs=16)
    cone(sc, "PodRoof", 6.0, 2.0, (0, 54.4, 0), wh)
    cyl(sc, "Mast", 0.5, 14.0, (0, 62, 0), red, segs=8)
    cyl(sc, "MastW", 0.55, 2.0, (0, 60, 0), wh, segs=8)
    cyl(sc, "MastW2", 0.55, 2.0, (0, 65, 0), wh, segs=8)
    sc.node("Body", "StaticBody3D")
    collider_cyl(sc, "C1", 6.0, 3.0, (0, 1.5, 0))
    collider_cyl(sc, "C2", 2.6, 48, (0, 24, 0))
simple("TVTower", tvtower, "scenes/city/special/tvtower.tscn")
print("extras ok")

# ======================= физические предметы (их можно толкать) =======================
# ---------------- дорожный конус 0.45x0.75 м
def traffic_cone(sc):
    org = mat(sc, col(1.0, 0.45, 0.08), 0.6); wh = mat(sc, col(0.97, 0.97, 0.95), 0.5)
    box(sc, "Base", (0.46, 0.05, 0.46), (0, 0.025, 0), org)
    cone(sc, "Cone", 0.19, 0.72, (0, 0.41, 0), org)
    cyl(sc, "Stripe", 0.12, 0.1, (0, 0.45, 0), wh, segs=16)
    sc.node("Body", "StaticBody3D")
    collider_cyl(sc, "Shape", 0.2, 0.75, (0, 0.375, 0))
simple("TrafficCone", traffic_cone, "scenes/city/special/cone.tscn")

# ---------------- футбольный мяч
def soccer(sc):
    wh = mat(sc, col(0.97, 0.97, 0.97), 0.5)
    ball(sc, "Ball", 0.22, (0, 0.22, 0), wh)
    blk = mat(sc, col(0.12, 0.12, 0.14), 0.5)
    for i in range(4):
        a = i * math.pi / 2
        ball(sc, "Spot%d" % i, 0.07, (math.cos(a) * 0.165, 0.22 + 0.05 * (i % 2), math.sin(a) * 0.165), blk)
    ball(sc, "SpotTop", 0.07, (0, 0.39, 0), blk)
    sc.node("Body", "StaticBody3D")
    sh = sc.sub("SphereShape3D", radius=0.22)
    sc.node("Shape", "CollisionShape3D", "Body", shape=sh, transform=xf(0, 0.22, 0))
simple("SoccerBall", soccer, "scenes/city/special/ball.tscn")

# ---------------- пляжный мяч (полосатый, большой и лёгкий)
def beachball(sc):
    cols = [col(0.95, 0.2, 0.2), col(0.98, 0.85, 0.15), col(0.2, 0.55, 0.95), col(0.97, 0.97, 0.97)]
    ms = [mat(sc, c, 0.4) for c in cols]
    ball(sc, "Ball", 0.4, (0, 0.4, 0), ms[3])
    for i in range(3):
        a = i * math.pi * 2 / 3
        ball(sc, "Seg%d" % i, 0.16, (math.cos(a) * 0.27, 0.4, math.sin(a) * 0.27), ms[i])
    sc.node("Body", "StaticBody3D")
    sh = sc.sub("SphereShape3D", radius=0.4)
    sc.node("Shape", "CollisionShape3D", "Body", shape=sh, transform=xf(0, 0.4, 0))
simple("BeachBall", beachball, "scenes/city/special/beachball.tscn")
print("physics props ok")

# ---------------- цоколь здания и лестница ко входу (масштабируются в city_layout через sv)
PLINTH_H = 0.32
def plinth(sc):
    m = mat(sc, col(0.62, 0.55, 0.52))
    box(sc, "Slab", (1, 1, 1), (0, 0.5, 0), m)
    sc.node("Body", "StaticBody3D")
    collider_box(sc, "Shape", (1, 1, 1), (0, 0.5, 0))
simple("Plinth", plinth, "scenes/city/special/plinth.tscn")

def steps(sc):
    # ширина 1 м по X (растягивается), спуск вперёд по +Z от края цоколя (z = 0)
    lo = mat(sc, col(0.66, 0.58, 0.53))
    hi = mat(sc, col(0.76, 0.68, 0.61))
    box(sc, "Step1", (1, 0.16, 0.7), (0, 0.08, 0.35), lo)
    box(sc, "Step2", (1, 0.16, 0.35), (0, 0.24, 0.175), hi)
    sc.node("Body", "StaticBody3D")
    # невидимый пандус: игрок поднимается плавно, а не упирается в ступень
    a = math.atan2(PLINTH_H, 0.7)
    L = math.hypot(PLINTH_H, 0.7)
    c, s = math.cos(a), math.sin(a)
    sh = sc.sub("BoxShape3D", size=v3(1, 0.06, L))
    # поворот вокруг X: вниз к +Z
    sc.node("Ramp", "CollisionShape3D", "Body", shape=sh,
            transform=f"Transform3D(1, 0, 0, 0, {c:.6f}, {-s:.6f}, 0, {s:.6f}, {c:.6f}, 0, {PLINTH_H / 2 - 0.03:.4f}, 0.35)")
simple("Steps", steps, "scenes/city/special/steps.tscn")
print("plinth/steps ok")
