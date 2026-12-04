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
