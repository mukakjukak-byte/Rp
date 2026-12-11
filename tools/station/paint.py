"""Текстуры мультяшного вокзала: кирпичный зал с огромным полукруглым витражом, башня с часами,
крылья, платформа с навесом, поезд. python3 tools/station/paint.py -> assets/models/city/station.png + tools/station/uv.json"""
import math, random, sys
sys.path.insert(0, "tools/kit")
import paint_kit as K
from paint_kit import P, INK, WHITE, GOLD, S

random.seed(4)
K.init(2048)
BRICK = (214, 96, 72)
CREAM = (252, 236, 200)
TEAL = (46, 164, 150)
TEAL_D = (28, 116, 108)
NAVY = (34, 46, 90)

def d():
    return K.d

def arch_window(cx, bottom, w, h, rays=True, frame=CREAM):
    """Высокое арочное окно с белым переплётом."""
    D = K.d
    r = P(w / 2)
    x0, x1 = cx - r, cx + r
    y1 = bottom
    y0 = y1 - P(h)
    fr = P(0.25)
    D.pieslice([x0 - fr, y0 - fr, x1 + fr, y0 + 2 * r + fr], 180, 360, fill=frame, outline=INK, width=3 * S)
    D.rectangle([x0 - fr, y0 + r, x1 + fr, y1 + fr // 2], fill=frame, outline=INK, width=3 * S)
    D.line([(x0 - fr + 3 * S, y0 + r), (x1 + fr - 3 * S, y0 + r)], fill=frame, width=6 * S)
    g = (x0, y0, x1, y1)
    def dr(b):
        K.glass(b)
    def mk(md, b):
        md.pieslice([b[0], b[1], b[2], b[1] + (b[2] - b[0])], 180, 360, fill=255)
        md.rectangle([b[0], b[1] + (b[2] - b[0]) / 2, b[2], b[3]], fill=255)
    K.mask_paste(g, dr, mk)
    D = K.d
    D.arc([x0, y0, x1, y0 + 2 * r], 180, 360, fill=INK, width=2 * S)
    D.line([(x0, y0 + r), (x0, y1)], fill=INK, width=2 * S)
    D.line([(x1, y0 + r), (x1, y1)], fill=INK, width=2 * S)
    if rays:
        for a in range(200, 341, 28):
            ra = math.radians(a)
            D.line([(cx, y0 + r), (cx + math.cos(ra) * r, y0 + r + math.sin(ra) * r)], fill=WHITE, width=4 * S)
    D.line([(x0, y0 + r), (x1, y0 + r)], fill=WHITE, width=5 * S)
    n = max(2, round(w / 0.9))
    for i in range(1, n):
        x = x0 + (x1 - x0) * i / n
        D.line([(x, y0 + r), (x, y1)], fill=WHITE, width=4 * S)
    for k in range(1, max(2, round((h - w / 2) / 1.1))):
        y = y0 + r + (y1 - y0 - r) * k / max(2, round((h - w / 2) / 1.1))
        D.line([(x0, y), (x1, y)], fill=WHITE, width=3 * S)
    # замковый камень
    D.polygon([(cx - P(0.3), y0 - fr - P(0.05)), (cx + P(0.3), y0 - fr - P(0.05)), (cx + P(0.2), y0 + P(0.35)), (cx - P(0.2), y0 + P(0.35))], fill=GOLD, outline=INK, width=2 * S)

def plinth(ox, oy, w, h, ht):
    y = oy + h - P(ht)
    K.vgrad((ox, y, ox + w, oy + h), (200, 196, 190), (170, 166, 162))
    bw = P(0.8)
    x = ox
    while x < ox + w:
        K.d.rectangle([x, y, min(ox + w, x + bw), oy + h], outline=INK, width=int(1.6 * S))
        x += bw
    K.d.line([(ox, y), (ox + w, y)], fill=INK, width=3 * S)

def pilasters(ox, oy, w, h, pw=0.35):
    for sx in (ox, ox + w - P(pw)):
        K.d.rectangle([sx, oy, sx + P(pw), oy + h], fill=CREAM, outline=INK, width=2 * S)
        for yy in range(oy + P(0.5), oy + h, P(0.5)):
            K.d.line([(sx, yy), (sx + P(pw), yy)], fill=(220, 200, 160), width=S)

# ============ зал: секция 8 x 9 м (55 px/м): огромное арочное окно; центр — с дверями
def hall_bay(name, x, y, door):
    ox, oy, w, h = K.region(name, x, y, 440, 495, 55)
    K.bricks((ox, oy, ox + w, oy + h), BRICK, 0.28, 0.62)
    plinth(ox, oy, w, h, 0.5)
    # карниз сверху
    K.d.rectangle([ox, oy, ox + w, oy + P(0.35)], fill=CREAM, outline=INK, width=2 * S)
    for i in range(int(w / P(0.5)) + 1):
        K.d.rectangle([ox + i * P(0.5), oy + P(0.35), ox + i * P(0.5) + P(0.25), oy + P(0.55)], fill=CREAM, outline=INK, width=S)
    pilasters(ox, oy, w, h - P(0.5))
    if door:
        arch_window(ox + w // 2, oy + h - P(3.6), 5.2, 4.6)
        # двери
        dx0, dx1 = ox + w // 2 - P(2.4), ox + w // 2 + P(2.4)
        dy0, dy1 = oy + h - P(3.4), oy + h - P(0.5)
        K.d.rectangle([dx0 - P(0.2), dy0 - P(0.2), dx1 + P(0.2), dy1], fill=CREAM, outline=INK, width=3 * S)
        for k in range(3):
            a = dx0 + (dx1 - dx0) * k / 3
            b = dx0 + (dx1 - dx0) * (k + 1) / 3
            g = (a + P(0.1), dy0 + P(0.1), b - P(0.1), dy1)
            K.vgrad((a, dy0, b, dy1), (60, 90, 140), NAVY)
            K.glass((g[0] + P(0.12), g[1] + P(0.12), g[2] - P(0.12), g[1] + (g[3] - g[1]) * 0.55))
            K.d.rectangle([a, dy0, b, dy1], outline=INK, width=2 * S)
            K.d.rectangle([g[0] + P(0.12), g[1] + P(0.12), g[2] - P(0.12), g[1] + (g[3] - g[1]) * 0.55], outline=INK, width=2 * S)
    else:
        arch_window(ox + w // 2, oy + h - P(1.3), 5.2, 6.6)
hall_bay("hall_bay", 0, 0, False)
hall_bay("hall_door", 450, 0, True)

# ============ фронтон зала: полуокружность 24 x 6 м (32 px/м), веерный витраж
ox, oy, w, h = K.region("gable", 900, 0, 768, 192, 32)
K.bricks((ox, oy, ox + w, oy + h), BRICK, 0.28, 0.62)
cx, by = ox + w / 2, oy + h
rr = P(5.0)
def _dr(b):
    K.glass(b)
def _mk(md, b):
    md.pieslice([b[0], b[1], b[2], b[1] + 2 * (b[3] - b[1])], 180, 360, fill=255)
K.d.pieslice([cx - rr - P(0.5), by - rr - P(0.5), cx + rr + P(0.5), by + rr + P(0.5)], 180, 360, fill=CREAM, outline=INK, width=3 * S)
K.mask_paste((cx - rr, by - rr, cx + rr, by), _dr, _mk)
K.d.arc([cx - rr, by - rr, cx + rr, by + rr], 180, 360, fill=INK, width=2 * S)
for a in range(180, 361, 15):
    ra = math.radians(a)
    K.d.line([(cx, by), (cx + math.cos(ra) * rr, by + math.sin(ra) * rr)], fill=WHITE, width=3 * S)
for f in (0.35, 0.68):
    K.d.arc([cx - rr * f, by - rr * f, cx + rr * f, by + rr * f], 180, 360, fill=WHITE, width=3 * S)
K.d.ellipse([cx - P(0.9), by - P(0.9), cx + P(0.9), by + P(0.9)], fill=GOLD, outline=INK, width=3 * S)

# ============ крыло: секция 2.5 x 3.5 м (110 px/м)
for i, lit in enumerate((False, True)):
    ox, oy, w, h = K.region("wing_%d" % i, 1680 + i * 0, 0 + i * 395, 275, 385, 110)
    K.bricks((ox, oy, ox + w, oy + h), BRICK, 0.25, 0.55)
    K.d.rectangle([ox, oy, ox + w, oy + P(0.2)], fill=CREAM, outline=INK, width=S * 2)
    arch_window(ox + w // 2, oy + h - P(0.8), 1.3, 2.2, rays=False)
    if lit:
        K.vgrad((ox + w // 2 - P(0.6), oy + h - P(1.9), ox + w // 2 + P(0.6), oy + h - P(0.85)), (255, 236, 160), (250, 190, 90))
    K.d.rectangle([ox + w // 2 - P(0.85), oy + h - P(0.8), ox + w // 2 + P(0.85), oy + h - P(0.65)], fill=CREAM, outline=INK, width=2 * S)

# ============ башня: секция 4.2 x 3.5 м (100 px/м) с узким окном; циферблат 2.8 м
ox, oy, w, h = K.region("tower", 0, 505, 420, 350, 100)
K.bricks((ox, oy, ox + w, oy + h), BRICK, 0.25, 0.55)
pilasters(ox, oy, w, h, 0.4)
arch_window(ox + w // 2, oy + h - P(0.6), 1.0, 2.3, rays=False)
ox, oy, w, h = K.region("clock", 430, 505, 280, 280, 100)
K.d.rectangle([ox, oy, ox + w, oy + h], fill=BRICK)
cx, cy, r = ox + w / 2, oy + h / 2, w / 2 - 4 * S
K.d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=GOLD, outline=INK, width=4 * S)
K.d.ellipse([cx - r * 0.86, cy - r * 0.86, cx + r * 0.86, cy + r * 0.86], fill=WHITE, outline=INK, width=3 * S)
for k in range(12):
    a = math.radians(k * 30 - 90)
    r0, r1 = r * (0.66 if k % 3 == 0 else 0.72), r * 0.8
    K.d.line([(cx + math.cos(a) * r0, cy + math.sin(a) * r0), (cx + math.cos(a) * r1, cy + math.sin(a) * r1)], fill=INK, width=(5 if k % 3 == 0 else 3) * S)
for ang, ln, wd in ((-90 + 300, 0.42, 8), (-90 + 60, 0.62, 5)):   # 10:10
    a = math.radians(ang)
    K.d.line([(cx, cy), (cx + math.cos(a) * r * ln, cy + math.sin(a) * r * ln)], fill=INK, width=wd * S)
K.d.ellipse([cx - 8 * S, cy - 8 * S, cx + 8 * S, cy + 8 * S], fill=GOLD, outline=INK, width=2 * S)
# ============ вывеска 10 x 1.3 м
ox, oy, w, h = K.region("sign", 720, 505, 800, 104, 80)
K.vgrad((ox, oy, ox + w, oy + h), (64, 190, 176), TEAL_D)
K.d.rounded_rectangle([ox + P(0.08), oy + P(0.08), ox + w - P(0.08), oy + h - P(0.08)], radius=P(0.15), outline=WHITE, width=3 * S)
K.text((ox + P(1.4), oy, ox + w - P(1.4), oy + h), "CENTRAL STATION", 0.8 * 80, WHITE, INK, 4)
for sx in (0.7, 9.3):     # паровозики по краям
    x, y = ox + P(sx), oy + h / 2
    K.d.rounded_rectangle([x - P(0.45), y - P(0.2), x + P(0.35), y + P(0.25)], radius=4 * S, fill=GOLD, outline=INK, width=2 * S)
    K.d.rectangle([x - P(0.45), y - P(0.45), x - P(0.1), y - P(0.15)], fill=GOLD, outline=INK, width=2 * S)
    for wx in (-0.3, 0.15):
        K.d.ellipse([x + P(wx) - P(0.12), y + P(0.15), x + P(wx) + P(0.12), y + P(0.39)], fill=INK)
# ============ поверхности
ox, oy, w, h = K.region("roof", 0, 870, 256, 256, 100)           # фальцевая кровля (полосы вдоль ската)
K.vgrad((ox, oy, ox + w, oy + h), (70, 186, 170), TEAL)
for i in range(8):
    x = ox + i * w // 8
    K.d.rectangle([x, oy, x + 5 * S, oy + h], fill=TEAL_D)
    K.d.line([(x + 6 * S, oy), (x + 6 * S, oy + h)], fill=(130, 220, 206), width=2 * S)
ox, oy, w, h = K.region("brick", 266, 870, 256, 256, 100)
K.bricks((ox, oy, ox + w, oy + h), BRICK, 0.25, 0.55)
ox, oy, w, h = K.region("stone", 532, 870, 150, 150, 150)
K.vgrad((ox, oy, ox + w, oy + h), (214, 210, 204), (186, 182, 176))
for k in range(3):
    K.d.line([(ox, oy + k * h // 3), (ox + w, oy + k * h // 3)], fill=INK, width=S * 2)
    off = (w // 4) if k % 2 else 0
    for x in range(ox + off, ox + w, w // 2):
        K.d.line([(x, oy + k * h // 3), (x, oy + (k + 1) * h // 3)], fill=INK, width=S * 2)
ox, oy, w, h = K.region("platform", 692, 870, 256, 256, 100)      # плитка платформы
K.d.rectangle([ox, oy, ox + w, oy + h], fill=(200, 200, 206))
for i in range(0, w, P(0.5)):
    K.d.line([(ox + i, oy), (ox + i, oy + h)], fill=(176, 176, 186), width=S)
    K.d.line([(ox, oy + i), (ox + w, oy + i)], fill=(176, 176, 186), width=S)
ox, oy, w, h = K.region("edge", 958, 870, 256, 64, 100)            # край платформы: жёлтая полоса
K.d.rectangle([ox, oy, ox + w, oy + h], fill=(200, 200, 206))
K.d.rectangle([ox, oy, ox + w, oy + P(0.3)], fill=(252, 206, 40))
for i in range(0, w, P(0.08)):
    K.d.ellipse([ox + i, oy + P(0.08), ox + i + P(0.04), oy + P(0.12)], fill=(230, 180, 20))
K.d.line([(ox, oy + P(0.3)), (ox + w, oy + P(0.3))], fill=INK, width=2 * S)
ox, oy, w, h = K.region("track", 1224, 870, 256, 256, 100)         # путь: щебень и шпалы (сверху)
K.d.rectangle([ox, oy, ox + w, oy + h], fill=(150, 140, 132))
for _ in range(300):
    x, y = ox + random.randint(0, w - 6), oy + random.randint(0, h - 6)
    K.d.ellipse([x, y, x + 4 * S, y + 3 * S], fill=random.choice([(130, 122, 116), (170, 160, 150)]))
for i in range(4):
    y = oy + i * h // 4 + P(0.15)
    K.d.rectangle([ox + P(0.3), y, ox + w - P(0.3), y + P(0.25)], fill=(120, 80, 52), outline=INK, width=S)
# ============ поезд: вагон 12 x 3 м (50 px/м), локомотив бок 10 x 3.2 м, морда 3 x 3.2 м (80 px/м)
def wagon(name, x, y, color, dark):
    ox, oy, w, h = K.region(name, x, y, 600, 150, 50)
    K.vgrad((ox, oy, ox + w, oy + h), color, dark)
    K.d.rectangle([ox, oy + h - P(0.7), ox + w, oy + h - P(0.5)], fill=WHITE)
    K.d.rectangle([ox, oy, ox + w, oy + h], outline=INK, width=3 * S)
    for k in range(8):
        gx = ox + P(0.8) + k * P(1.3)
        g = (gx, oy + P(0.6), gx + P(0.95), oy + P(1.7))
        K.d.rounded_rectangle([g[0] - 2 * S, g[1] - 2 * S, g[2] + 2 * S, g[3] + 2 * S], radius=5 * S, fill=WHITE, outline=INK, width=2 * S)
        K.glass(g, lit=(k % 3 == 1))
    for dx in (0.15, 11.25):
        K.d.rectangle([ox + P(dx), oy + P(0.4), ox + P(dx + 0.6), oy + h - P(0.35)], fill=dark, outline=INK, width=2 * S)
wagon("wagon_r", 0, 1140, (232, 70, 66), (180, 40, 44))
wagon("wagon_b", 610, 1140, (60, 120, 220), (36, 76, 160))
ox, oy, w, h = K.region("loco", 1220, 1140, 500, 160, 50)
K.vgrad((ox, oy, ox + w, oy + h), (252, 206, 60), (230, 160, 30))
K.d.rectangle([ox, oy + h - P(0.7), ox + w, oy + h - P(0.5)], fill=INK)
K.d.rectangle([ox, oy, ox + w, oy + h], outline=INK, width=3 * S)
g = (ox + w - P(2.6), oy + P(0.5), ox + w - P(0.7), oy + P(1.6))
K.d.rounded_rectangle([g[0] - 3 * S, g[1] - 3 * S, g[2] + 3 * S, g[3] + 3 * S], radius=6 * S, fill=WHITE, outline=INK, width=2 * S)
K.glass(g)
K.text((ox + P(1.0), oy + P(0.8), ox + P(6.5), oy + P(2.1)), "CHIBI EXPRESS", 0.9 * 50, (220, 60, 50), INK, 2)
ox, oy, w, h = K.region("loco_front", 1730, 1140, 240, 256, 80)
K.vgrad((ox, oy, ox + w, oy + h), (252, 206, 60), (230, 160, 30))
g = (ox + P(0.3), oy + P(0.3), ox + w - P(0.3), oy + P(1.4))
K.d.rounded_rectangle(g, radius=8 * S, fill=WHITE, outline=INK, width=3 * S)
K.glass((g[0] + P(0.1), g[1] + P(0.1), g[2] - P(0.1), g[3] - P(0.1)))
for sx in (0.55, 2.45):
    K.d.ellipse([ox + P(sx) - P(0.28), oy + P(2.0), ox + P(sx) + P(0.28), oy + P(2.56)], fill=(255, 250, 200), outline=INK, width=3 * S)
K.d.rounded_rectangle([ox + P(1.0), oy + P(2.35), ox + P(2.0), oy + P(2.55)], radius=6 * S, fill=INK)          # улыбка-решётка
K.d.rectangle([ox, oy + h - P(0.25), ox + w, oy + h], fill=(220, 60, 50), outline=INK, width=2 * S)
K.d.rectangle([ox, oy, ox + w, oy + h], outline=INK, width=3 * S)
ox, oy, w, h = K.region("lamp", 1980, 1140, 48, 80, 100)
K.vgrad((ox, oy, ox + w, oy + h), (255, 244, 190), (255, 196, 90))
K.d.rectangle([ox + 3 * S, oy + 3 * S, ox + w - 3 * S, oy + h - 3 * S], outline=INK, width=3 * S)
ox, oy, w, h = K.region("bufstop", 1980, 1230, 64, 64, 100)       # упор в конце пути
for i in range(4):
    K.d.rectangle([ox + i * w // 4, oy, ox + (i + 1) * w // 4, oy + h], fill=(226, 50, 50) if i % 2 == 0 else WHITE)
K.d.rectangle([ox, oy, ox + w, oy + h], outline=INK, width=2 * S)
K.swatches({"white": WHITE, "cream": CREAM, "brick": BRICK, "teal": TEAL, "teal_d": TEAL_D, "gold": GOLD, "iron": (34, 36, 44),
            "grey": (150, 150, 160), "metal": (196, 200, 212), "rail": (170, 174, 186), "dark": (40, 42, 52), "navy": NAVY,
            "green": (80, 170, 70), "wheel": (60, 60, 70), "red": (226, 60, 56), "glass": (110, 180, 230)}, 0, 1420)
K.save("assets/models/city/station.png", "tools/station/uv.json")
