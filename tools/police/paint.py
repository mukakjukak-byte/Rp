"""Текстуры мультяшного полицейского участка (образец). Рисуется в 2x и уменьшается (сглаживание).
python3 tools/police/paint.py -> assets/models/city/police_station.png + tools/police/uv.json"""
import json, random
from PIL import Image, ImageDraw, ImageFont, ImageFilter

S = 2                      # суперсэмплинг
A = 2048                   # размер атласа
PX = 110                   # пикселей на метр (в итоговом атласе)
INK = (38, 30, 58)
CREAM = (246, 234, 208)
CREAM_D = (230, 200, 156)
BLUE = (46, 96, 196)
BLUE_D = (30, 62, 140)
NAVY = (36, 42, 88)
WHITE = (250, 250, 246)
GLASS_T = (150, 214, 245)
GLASS_B = (78, 146, 214)
GOLD = (250, 196, 54)
GOLD_D = (206, 140, 30)
RED = (226, 64, 58)
FONT = "/usr/share/fonts/opentype/inter/Inter-Black.otf"
random.seed(4)

img = Image.new("RGB", (A * S, A * S), (236, 222, 196))
d = ImageDraw.Draw(img)
UV = {}

def P(v):           # метры -> пиксели (с суперсэмплингом)
    return int(round(v * PX * S))

def region(name, x, y, w, h):
    UV[name] = [x / A, y / A, (x + w) / A, (y + h) / A]
    return x * S, y * S, w * S, h * S

def ink_rect(box, fill, width=2.4, radius=0):
    w = int(width * S)
    if radius:
        d.rounded_rectangle(box, radius=radius * S, fill=fill, outline=INK, width=w)
    else:
        d.rectangle(box, fill=fill, outline=INK, width=w)

def vgrad(box, top, bot):
    x0, y0, x1, y1 = [int(v) for v in box]
    for y in range(y0, y1):
        t = (y - y0) / max(1, y1 - y0 - 1)
        d.line([(x0, y), (x1 - 1, y)], fill=tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3)))

def wall(ox, oy, w, h, base_h=0.45, band=None, bricks=7):
    """Стена: тёплый крем, светлее кверху, синий цоколь, клетчатая полицейская лента, пятна кирпича."""
    vgrad((ox, oy, ox + w, oy + h), (250, 232, 194), (238, 212, 168))
    # кирпичные проплешины — по-мультяшному, группами
    for _ in range(bricks):
        bx, by = ox + random.randint(P(0.4), w - P(1.2)), oy + random.randint(P(0.8), h - P(1.4))
        for r in range(random.randint(2, 3)):
            for c in range(random.randint(1, 3)):
                x = bx + c * P(0.36) + (P(0.18) if r % 2 else 0)
                y = by + r * P(0.17)
                d.rounded_rectangle([x, y, x + P(0.32), y + P(0.13)], radius=2 * S, fill=CREAM_D, outline=(196, 172, 140), width=S)
    if band is not None:          # клетчатая лента (две строки квадратов)
        y0 = oy + h - P(band)
        q = P(0.2)
        d.rectangle([ox, y0, ox + w, y0 + 2 * q], fill=WHITE)
        for i in range(0, w // q + 1):
            for r in range(2):
                if (i + r) % 2 == 0:
                    d.rectangle([ox + i * q, y0 + r * q, ox + (i + 1) * q, y0 + (r + 1) * q], fill=BLUE)
        d.line([(ox, y0), (ox + w, y0)], fill=INK, width=2 * S)
        d.line([(ox, y0 + 2 * q), (ox + w, y0 + 2 * q)], fill=INK, width=2 * S)
    # цоколь
    by0 = oy + h - P(base_h)
    vgrad((ox, by0, ox + w, oy + h), (70, 80, 140), NAVY)
    d.line([(ox, by0), (ox + w, by0)], fill=INK, width=3 * S)
    # мягкая тень у земли поверх стены (над цоколем)
    for k in range(P(0.35)):
        a = int(40 * (1 - k / P(0.35)))
        y = by0 - k
        d.line([(ox, y), (ox + w, y)], fill=tuple(max(0, c - a // 2) for c in (240, 226, 198)) if False else None) if False else None

def window(cx, top, w, h, ox, oy, lit=False, blinds=0.0, frame=WHITE):
    """Окно: белая рама с обводкой, стекло-градиент, два блика, переплёт, подоконник."""
    x0, y0 = ox + cx - P(w / 2), oy + top
    x1, y1 = x0 + P(w), y0 + P(h)
    f = P(0.12)
    ink_rect([x0, y0, x1, y1], frame, 2.6, 6)
    gx0, gy0, gx1, gy1 = x0 + f, y0 + f, x1 - f, y1 - f
    if lit:
        vgrad((gx0, gy0, gx1, gy1), (255, 236, 150), (250, 196, 90))
    else:
        vgrad((gx0, gy0, gx1, gy1), GLASS_T, GLASS_B)
    if blinds > 0:                                          # жалюзи
        by = gy0 + int((gy1 - gy0) * blinds)
        d.rectangle([gx0, gy0, gx1, by], fill=(236, 232, 214))
        for y in range(gy0 + P(0.08), by, P(0.09)):
            d.line([(gx0, y), (gx1, y)], fill=(200, 194, 172), width=S)
        d.line([(gx0, by), (gx1, by)], fill=INK, width=2 * S)
    # блики — две косые полосы
    gw, gh = gx1 - gx0, gy1 - gy0
    for off, wd in ((0.18, 0.16), (0.42, 0.07)):
        p0 = gx0 + int(gw * off)
        poly = [(p0, gy1), (p0 + int(gw * wd), gy1), (p0 + int(gw * wd) + int(gh * 0.55), gy0), (p0 + int(gh * 0.55), gy0)]
        layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
        ImageDraw.Draw(layer).polygon(poly, fill=(255, 255, 255, 120))
        mask = Image.new("L", img.size, 0)
        ImageDraw.Draw(mask).rectangle([gx0, gy0, gx1, gy1], fill=255)
        img.paste(Image.alpha_composite(img.convert("RGBA").crop((0, 0, 1, 1)).resize(img.size), layer).convert("RGB") if False else Image.new("RGB", img.size, WHITE), (0, 0), Image.composite(layer.split()[3], Image.new("L", img.size, 0), mask)) if False else None
        sub = img.crop((gx0, gy0, gx1, gy1)).convert("RGBA")
        lay = layer.crop((gx0, gy0, gx1, gy1))
        img.paste(Image.alpha_composite(sub, lay).convert("RGB"), (gx0, gy0))
    # переплёт
    mx = (x0 + x1) // 2
    d.rectangle([mx - P(0.05), gy0, mx + P(0.05), gy1], fill=frame, outline=INK, width=S)
    my = gy0 + int(gh * 0.38)
    d.rectangle([gx0, my - P(0.04), gx1, my + P(0.04)], fill=frame, outline=INK, width=S)
    d.rectangle([gx0, gy0, gx1, gy1], outline=INK, width=2 * S)
    # подоконник (его объём — отдельной коробкой, здесь — тень под ним)
    d.rectangle([x0 - P(0.05), y1, x1 + P(0.05), y1 + P(0.08)], fill=(200, 186, 158))

def door(ox, oy, cx, w, h):
    x0, y1 = ox + cx - P(w / 2), oy
    y0 = y1 - P(h)
    x1 = x0 + P(w)
    ink_rect([x0 - P(0.18), y0 - P(0.18), x1 + P(0.18), y1], BLUE, 3, 8)          # наличник
    ink_rect([x0, y0, x1, y1], BLUE_D, 2.4)
    mid = (x0 + x1) // 2
    for a, b in ((x0, mid), (mid, x1)):
        gx0, gy0, gx1, gy1 = a + P(0.1), y0 + P(0.45), b - P(0.1), y1 - P(0.15)
        vgrad((gx0, gy0, gx1, gy1), GLASS_T, GLASS_B)
        d.rectangle([gx0, gy0, gx1, gy1], outline=INK, width=2 * S)
        d.polygon([(gx0 + P(0.1), gy1), (gx0 + P(0.3), gy1), (gx0 + P(0.6), gy0), (gx0 + P(0.4), gy0)], fill=(190, 232, 250))
    # фрамуга со звездой
    vgrad((x0 + P(0.1), y0 + P(0.08), x1 - P(0.1), y0 + P(0.36)), GLASS_T, GLASS_B)
    d.rectangle([x0 + P(0.1), y0 + P(0.08), x1 - P(0.1), y0 + P(0.36)], outline=INK, width=2 * S)
    star((x0 + x1) / 2, y0 + P(0.22), P(0.11), GOLD)
    # ручки
    for hx in (mid - P(0.16), mid + P(0.1)):
        d.rounded_rectangle([hx, y0 + P(1.2), hx + P(0.06), y0 + P(1.75)], radius=S * 3, fill=(220, 220, 228), outline=INK, width=S)

def star(cx, cy, r, fill, ri=0.45, outline=True):
    import math
    pts = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        rr = r if i % 2 == 0 else r * ri
        pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
    d.polygon(pts, fill=fill, outline=INK if outline else None, width=int(2.2 * S) if outline else 0)

def text(box, s, size, fill, stroke=INK, sw=5):
    font = ImageFont.truetype(FONT, int(size * S))
    x0, y0, x1, y1 = box
    bb = d.textbbox((0, 0), s, font=font, stroke_width=sw * S)
    tw, th = bb[2] - bb[0], bb[3] - bb[1]
    d.text(((x0 + x1 - tw) / 2 - bb[0], (y0 + y1 - th) / 2 - bb[1]), s, font=font, fill=fill, stroke_width=sw * S, stroke_fill=stroke)

# ---------------- фасад главного корпуса: 11 x 7.1 м
H = 7.1
ox, oy, w, h = region("front", 0, 0, int(11 * PX), int(H * PX))
wall(ox, oy, w, h, band=3.85, bricks=8)
# окна 1 этажа (по сторонам от портика) и 2 этажа
for cx in (-3.95, 3.95):
    window(P(5.5 + cx), P(H - 2.6), 1.5, 1.75, ox, oy, blinds=0.25)
for cx in (-4.0, -1.35, 1.35, 4.0):
    window(P(5.5 + cx), P(H - 5.85), 1.3, 1.6, ox, oy, lit=(cx == -1.35), blinds=0.0 if cx != 4.0 else 0.45)
door(ox, oy + h - P(0.32), P(5.5), 2.2, 2.6)
# синие полицейские фонари у двери — рисуем подложку (сам фонарь объёмный)
# ---------------- бок главного корпуса: 8 x 7.1 м
ox, oy, w, h = region("side", 1230, 0, int(8 * PX), int(H * PX))
wall(ox, oy, w, h, band=3.85, bricks=6)
for cx in (-2.6, 0.0, 2.6):
    window(P(4 + cx), P(H - 2.6), 1.4, 1.75, ox, oy, blinds=0.3 if cx == 0 else 0.0)
    window(P(4 + cx), P(H - 5.85), 1.3, 1.6, ox, oy, lit=(cx == 2.6))
# ---------------- зад: 11 x 7.1 м
ox, oy, w, h = region("back", 0, 800, int(11 * PX), int(H * PX))
wall(ox, oy, w, h, band=3.85, bricks=8)
for cx in (-4.0, -1.35, 1.35, 4.0):
    window(P(5.5 + cx), P(H - 5.85), 1.3, 1.6, ox, oy, blinds=0.5 if cx == 1.35 else 0.0)
for cx in (-4.0, 1.35, 4.0):
    window(P(5.5 + cx), P(H - 2.6), 1.3, 1.6, ox, oy)
# служебная дверь сзади
x0 = ox + P(5.5 - 1.35 - 0.55); y1 = oy + h - P(0.32)
ink_rect([x0, y1 - P(2.3), x0 + P(1.1), y1], BLUE_D, 2.6, 6)
d.rounded_rectangle([x0 + P(0.8), y1 - P(1.2), x0 + P(0.92), y1 - P(1.05)], radius=S * 3, fill=(220, 220, 228), outline=INK, width=S)
# ---------------- гараж: фасад 4 x 4.1 и бок 7 x 4.1
HW = 4.1
ox, oy, w, h = region("wing_front", 1230, 800, int(4 * PX), int(HW * PX))
wall(ox, oy, w, h, bricks=2)
gx0, gx1 = ox + P(0.45), ox + w - P(0.45)
gy0, gy1 = oy + h - P(0.45) - P(3.0), oy + h - P(0.45)
ink_rect([gx0 - P(0.12), gy0 - P(0.12), gx1 + P(0.12), gy1], BLUE, 3, 6)
vgrad((gx0, gy0, gx1, gy1), (214, 222, 236), (168, 180, 204))
for y in range(gy0 + P(0.22), gy1, P(0.22)):
    d.line([(gx0, y), (gx1, y)], fill=(130, 140, 172), width=2 * S)
    d.line([(gx0, y + S * 2), (gx1, y + S * 2)], fill=(236, 240, 248), width=S)
d.rectangle([gx0, gy0, gx1, gy1], outline=INK, width=2 * S)
d.rounded_rectangle([(gx0 + gx1) / 2 - P(0.35), gy1 - P(0.35), (gx0 + gx1) / 2 + P(0.35), gy1 - P(0.22)], radius=S * 3, fill=(90, 96, 120), outline=INK, width=S)
ox, oy, w, h = region("wing_side", 1230, 1270, int(7 * PX), int(HW * PX))
wall(ox, oy, w, h, bricks=3)
for cx in (-1.8, 1.8):
    window(P(3.5 + cx), P(HW - 2.7), 1.2, 1.2, ox, oy)
# ---------------- вывеска POLICE 5 x 0.9 м
ox, oy, w, h = region("sign", 0, 1600, int(5 * PX), int(0.9 * PX))
vgrad((ox, oy, ox + w, oy + h), (70, 124, 226), BLUE_D)
d.rounded_rectangle([ox + P(0.06), oy + P(0.06), ox + w - P(0.06), oy + h - P(0.06)], radius=P(0.1), outline=WHITE, width=3 * S)
text((ox + P(0.5), oy, ox + w - P(0.5), oy + h), "POLICE", 0.62 * PX, WHITE, INK, 4)
star(ox + P(0.32), oy + h / 2, P(0.2), GOLD)
star(ox + w - P(0.32), oy + h / 2, P(0.2), GOLD)
# ---------------- фронтон со значком 4.8 x 1.5 м
ox, oy, w, h = region("badge", 0, 1720, int(4.8 * PX), int(1.5 * PX))
vgrad((ox, oy, ox + w, oy + h), (250, 241, 218), (238, 224, 196))
cx, cy = ox + w / 2, oy + h / 2 + P(0.05)
d.ellipse([cx - P(0.62), cy - P(0.62), cx + P(0.62), cy + P(0.62)], fill=BLUE, outline=INK, width=3 * S)
star(cx, cy, P(0.55), GOLD, 0.48)
star(cx, cy, P(0.2), (255, 232, 140), 0.48, outline=False)
for sx in (-1, 1):                                            # лавровые «крылья»
    for k in range(4):
        ex = cx + sx * P(0.85 + k * 0.32); ey = cy + P(0.15 - k * 0.07)
        d.ellipse([ex - P(0.17), ey - P(0.09), ex + P(0.17), ey + P(0.09)], fill=GOLD, outline=INK, width=2 * S)
# ---------------- флаг 1.2 x 0.7, полоски навеса, фонарь
ox, oy, w, h = region("flag", 570, 1600, int(1.2 * PX), int(0.7 * PX))
d.rectangle([ox, oy, ox + w, oy + h], fill=BLUE)
star(ox + w / 2, oy + h / 2, P(0.22), GOLD)
ox, oy, w, h = region("awning", 720, 1600, 256, 80)
for i in range(8):
    d.rectangle([ox + i * 32 * S, oy, ox + (i + 1) * 32 * S, oy + h], fill=BLUE if i % 2 == 0 else WHITE)
d.rectangle([ox, oy + h - 10 * S, ox + w, oy + h], fill=BLUE_D)
ox, oy, w, h = region("lamp", 990, 1600, 64, 96)
vgrad((ox, oy, ox + w, oy + h), (150, 210, 255), (60, 130, 240))
d.rectangle([ox + 6 * S, oy + 6 * S, ox + 18 * S, oy + h - 6 * S], fill=(220, 244, 255))
# ---------------- плашки цвета (коробки: карниз, колонны, кондиционеры...)
SW = {"navy": NAVY, "blue": BLUE, "white": WHITE, "cream": (240, 226, 198), "roof": (150, 156, 176), "metal": (196, 200, 212),
      "gold": GOLD, "red": RED, "grey": (120, 126, 146), "stone": (196, 186, 170)}
for i, (k, c) in enumerate(SW.items()):
    ox, oy, w, h = region("sw_" + k, 1520 + (i % 5) * 40, 1760 + (i // 5) * 40, 32, 32)
    d.rectangle([ox, oy, ox + w, oy + h], fill=c)
# крыша: битум с пятнами
ox, oy, w, h = region("roof", 1240, 1760, 256, 256)
d.rectangle([ox, oy, ox + w, oy + h], fill=(150, 156, 176))
for _ in range(40):
    x, y = ox + random.randint(0, w - 40 * S), oy + random.randint(0, h - 40 * S)
    r = random.randint(8, 22) * S
    d.ellipse([x, y, x + r, y + r * 0.7], fill=(140, 146, 166))

out = img.resize((A, A), Image.LANCZOS)
out.save("assets/models/city/police_station.png")
json.dump(UV, open("tools/police/uv.json", "w"), indent=1)
print("ok", len(UV))
