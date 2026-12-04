"""Текстуры мультяшных госзданий (полиция, больница): большое здание с башней и подземной парковкой.
Фасад собирается из секций (окно на этаж, 3.5 x 3.4 м), поэтому на метр приходится много деталей.
Рисуется в 2x и уменьшается (сглаживание). Обводка — чёрная, как у остального города.
python3 tools/hq/paint.py police|hospital|usb -> assets/models/city/<имя>.png + tools/hq/uv_<имя>.json"""
import json, math, random, sys
from PIL import Image, ImageDraw, ImageFont

S = 2
A = 2048
INK = (14, 14, 18)
WHITE = (250, 250, 246)
GOLD = (250, 196, 54)
RED = (226, 52, 52)
YELLOW = (252, 206, 40)
FONT = "/usr/share/fonts/opentype/inter/Inter-Black.otf"
THEMES = {
    "police": dict(out="police_station", title="POLICE DEPARTMENT", sign_text="POLICE", symbol="star",
        wall=((251, 233, 196), (240, 214, 172), (230, 200, 156), (200, 172, 132)), band=((236, 206, 160), (200, 168, 124)),
        brow=(240, 222, 190), sill=(214, 190, 150), stone=(126, 148, 196), stone_hi=(176, 194, 232), key=(170, 186, 222),
        acc=(46, 96, 196), acc_l=(84, 140, 228), acc_d=(30, 62, 140), navy=(36, 42, 88), base=(70, 80, 140),
        sign=((78, 132, 230), (30, 62, 140)), curtain=(232, 96, 96), lamp=((150, 210, 255), (60, 130, 240), (220, 244, 255)),
        pad=YELLOW, emb=GOLD),
    "hospital": dict(out="hospital", title="CITY HOSPITAL", sign_text="HOSPITAL", symbol="cross",
        wall=((253, 253, 251), (232, 240, 242), (220, 232, 236), (186, 204, 210)), band=((222, 236, 238), (176, 198, 204)),
        brow=(238, 246, 248), sill=(196, 212, 218), stone=(120, 204, 196), stone_hi=(190, 240, 232), key=(186, 236, 228),
        acc=(28, 160, 150), acc_l=(84, 208, 194), acc_d=(16, 106, 104), navy=(22, 70, 78), base=(46, 120, 124),
        sign=((240, 84, 80), (176, 30, 40)), curtain=(250, 196, 86), lamp=((255, 170, 170), (230, 50, 60), (255, 232, 232)),
        pad=RED, emb=RED),
    "usb_hq": dict(out="usb_hq", title="SECURITY SERVICE", sign_text="U.S.B.", symbol="shield",
        wall=((250, 218, 140), (238, 196, 112), (224, 178, 96), (190, 146, 70)), band=((232, 196, 120), (186, 146, 76)),
        brow=(252, 230, 170), sill=(200, 160, 96), stone=(118, 92, 100), stone_hi=(166, 136, 144), key=(198, 172, 176),
        acc=(40, 62, 104), acc_l=(70, 98, 150), acc_d=(24, 38, 70), navy=(22, 28, 48), base=(50, 40, 52),
        sign=((54, 76, 124), (20, 30, 58)), sign_fg=(252, 206, 70), curtain=(40, 110, 80),
        lamp=((236, 244, 255), (150, 170, 210), (255, 255, 255)), pad=YELLOW, emb=GOLD,
        glass=((96, 138, 178), (36, 62, 104)), panel=((110, 150, 196), (40, 70, 120))),
}
TH = THEMES[sys.argv[1] if len(sys.argv) > 1 else "police"]
CREAM_T, CREAM_B, CREAM_D, CREAM_L = TH["wall"]
BLUE, BLUE_L, BLUE_D, NAVY = TH["acc"], TH["acc_l"], TH["acc_d"], TH["navy"]
GLASS_T, GLASS_B = TH.get("glass", ((156, 218, 248), (76, 142, 212)))
random.seed(11)

img = Image.new("RGB", (A * S, A * S), (236, 222, 196))
d = ImageDraw.Draw(img)
UV = {}
PX = 150

def region(name, x, y, w, h, px):
    global PX
    PX = px
    UV[name] = [x / A, y / A, (x + w) / A, (y + h) / A]
    return x * S, y * S, w * S, h * S

def P(v):
    return int(round(v * PX * S))

def vgrad(box, top, bot):
    x0, y0, x1, y1 = [int(v) for v in box]
    for y in range(y0, y1):
        t = (y - y0) / max(1, y1 - y0 - 1)
        d.line([(x0, y), (x1 - 1, y)], fill=tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3)))

def ink_rect(box, fill, width=2.4, radius=0):
    if radius:
        d.rounded_rectangle(box, radius=int(radius * S), fill=fill, outline=INK, width=int(width * S))
    else:
        d.rectangle(box, fill=fill, outline=INK, width=int(width * S))

def glints(box, alpha=110, k=0.55):
    gx0, gy0, gx1, gy1 = [int(v) for v in box]
    gw, gh = gx1 - gx0, gy1 - gy0
    lay = Image.new("RGBA", (gw, gh), (0, 0, 0, 0))
    ld = ImageDraw.Draw(lay)
    for off, wd in ((0.16, 0.17), (0.42, 0.07)):
        p0 = int(gw * off)
        ld.polygon([(p0, gh), (p0 + int(gw * wd), gh), (p0 + int(gw * wd) + int(gh * k), 0), (p0 + int(gh * k), 0)], fill=(255, 255, 255, alpha))
    sub = img.crop((gx0, gy0, gx1, gy1)).convert("RGBA")
    img.paste(Image.alpha_composite(sub, lay).convert("RGB"), (gx0, gy0))

def glass(box, lit=False):
    if lit:
        vgrad(box, (255, 238, 160), (250, 190, 86))
    else:
        vgrad(box, GLASS_T, GLASS_B)
        # отражение облака
        x0, y0, x1, y1 = box
        cx, cy, r = x0 + (x1 - x0) * 0.68, y0 + (y1 - y0) * 0.22, (x1 - x0) * 0.13
        for dx, rr in ((-0.9, 0.8), (0, 1.0), (0.9, 0.75)):
            d.ellipse([cx + dx * r - rr * r, cy - rr * r * 0.6, cx + dx * r + rr * r, cy + rr * r * 0.6], fill=(196, 232, 252))
    glints(box)

def window(cx, top, w, h, lit=False, blinds=0.0, curtains=False, frame=WHITE, mull=True):
    x0, y0 = int(cx - P(w / 2)), int(top)
    x1, y1 = x0 + P(w), y0 + P(h)
    f = P(0.13)
    ink_rect([x0 - P(0.08), y0 - P(0.08), x1 + P(0.08), y1 + P(0.02)], frame, 2.8, 5)       # наличник
    ink_rect([x0, y0, x1, y1], frame, 2.2, 3)
    g = (x0 + f, y0 + f, x1 - f, y1 - f)
    glass(g, lit)
    if curtains:
        cw = (g[2] - g[0]) * 0.22
        for sx in (0, 1):
            xa = g[0] if sx == 0 else g[2] - cw
            d.polygon([(xa, g[1]), (xa + cw, g[1]), (xa + cw * (0.55 if sx == 0 else 1.0), g[3]), (xa + (0 if sx == 0 else cw * 0.45), g[3])], fill=TH["curtain"], outline=INK, width=S)
    if blinds > 0:
        by = g[1] + int((g[3] - g[1]) * blinds)
        d.rectangle([g[0], g[1], g[2], by], fill=(238, 234, 218))
        for y in range(g[1] + P(0.08), by, P(0.09)):
            d.line([(g[0], y), (g[2], y)], fill=(204, 198, 178), width=S)
        d.line([(g[0], by), (g[2], by)], fill=INK, width=2 * S)
    if mull:
        mx = (x0 + x1) // 2
        d.rectangle([mx - P(0.05), g[1], mx + P(0.05), g[3]], fill=frame, outline=INK, width=S)
        my = g[1] + int((g[3] - g[1]) * 0.36)
        d.rectangle([g[0], my - P(0.04), g[2], my + P(0.04)], fill=frame, outline=INK, width=S)
    d.rectangle(g, outline=INK, width=2 * S)
    # тень под подоконником (сам подоконник — объёмный)
    d.rectangle([x0 - P(0.1), y1 + P(0.02), x1 + P(0.1), y1 + P(0.1)], fill=TH["sill"])

def cream(box, bricks=3):
    x0, y0, x1, y1 = box
    vgrad(box, CREAM_T, CREAM_B)
    for _ in range(bricks):
        bx, by = random.randint(x0 + P(0.2), x1 - P(1.2)), random.randint(y0 + P(0.3), y1 - P(0.8))
        for r in range(random.randint(2, 3)):
            for c in range(random.randint(1, 3)):
                x = bx + c * P(0.36) + (P(0.18) if r % 2 else 0)
                y = by + r * P(0.17)
                d.rounded_rectangle([x, y, x + P(0.32), y + P(0.13)], radius=2 * S, fill=CREAM_D, outline=CREAM_L, width=S)

def stone(box, row=0.45):
    """Руст: синевато-серые блоки с обводкой и светлой фаской."""
    x0, y0, x1, y1 = box
    rh = P(row)
    r = 0
    y = y1
    while y > y0:
        ya = max(y0, y - rh)
        bw = P(0.9)
        off = (bw // 2) if r % 2 else 0
        x = x0 - off
        while x < x1:
            k = random.randint(-8, 8)
            c = tuple(max(0, min(255, v + k)) for v in TH["stone"])
            xa, xb = max(x0, x), min(x1, x + bw)
            d.rectangle([xa, ya, xb, y], fill=c, outline=INK, width=int(1.6 * S))
            d.line([(xa + S * 2, ya + S * 3), (xb - S * 3, ya + S * 3)], fill=TH["stone_hi"], width=2 * S)
            x += bw
        y -= rh
        r += 1

def checker(x0, y0, x1, q, rows=2):
    d.rectangle([x0, y0, x1, y0 + rows * q], fill=WHITE)
    for i in range((x1 - x0) // q + 1):
        for r in range(rows):
            if (i + r) % 2 == 0:
                d.rectangle([x0 + i * q, y0 + r * q, min(x1, x0 + (i + 1) * q), y0 + (r + 1) * q], fill=BLUE)
    d.line([(x0, y0), (x1, y0)], fill=INK, width=2 * S)
    d.line([(x0, y0 + rows * q), (x1, y0 + rows * q)], fill=INK, width=2 * S)

def star(cx, cy, r, fill, ri=0.45, outline=True):
    pts = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        rr = r if i % 2 == 0 else r * ri
        pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
    d.polygon(pts, fill=fill, outline=INK if outline else None, width=int(2.2 * S) if outline else 0)

def cross(cx, cy, r, fill=None):
    a, b = r, r * 0.36
    pts = [(cx - b, cy - a), (cx + b, cy - a), (cx + b, cy - b), (cx + a, cy - b), (cx + a, cy + b), (cx + b, cy + b),
           (cx + b, cy + a), (cx - b, cy + a), (cx - b, cy + b), (cx - a, cy + b), (cx - a, cy - b), (cx - b, cy - b)]
    d.polygon(pts, fill=fill or RED, outline=INK, width=int(2.2 * S))

def shield(cx, cy, r):
    """Щит со звездой и мечом (эмблема УСБ)."""
    pts = [(cx - r * 0.8, cy - r * 0.85), (cx + r * 0.8, cy - r * 0.85), (cx + r * 0.8, cy + r * 0.05),
           (cx, cy + r * 0.95), (cx - r * 0.8, cy + r * 0.05)]
    d.polygon(pts, fill=GOLD, outline=INK, width=int(2.4 * S))
    k = 0.8
    inner = [(cx + (x - cx) * k, cy - r * 0.05 + (y - cy) * k) for x, y in pts]
    d.polygon(inner, fill=BLUE_D, outline=INK, width=int(1.6 * S))
    d.rectangle([cx - r * 0.06, cy - r * 0.55, cx + r * 0.06, cy + r * 0.55], fill=(226, 230, 240), outline=INK, width=S)   # меч
    d.rectangle([cx - r * 0.3, cy + r * 0.28, cx + r * 0.3, cy + r * 0.38], fill=GOLD, outline=INK, width=S)
    star(cx, cy - r * 0.15, r * 0.36, GOLD, 0.45)

def emblem(cx, cy, r, on_sign=False):
    if TH["symbol"] == "shield":
        shield(cx, cy, r * 1.05)
    elif TH["symbol"] == "star":
        star(cx, cy, r, GOLD, 0.48)
        if not on_sign:
            star(cx, cy, r * 0.36, (255, 232, 140), 0.48, outline=False)
    else:
        cross(cx, cy, r * 0.9, WHITE if on_sign else RED)

def text(box, s, size, fill, stroke=INK, sw=4, font=FONT):
    x0, y0, x1, y1 = box
    size = size * S
    while True:                                   # уменьшаем, пока не влезет
        f = ImageFont.truetype(font, int(size))
        bb = d.textbbox((0, 0), s, font=f, stroke_width=sw * S)
        if bb[2] - bb[0] <= (x1 - x0) and bb[3] - bb[1] <= (y1 - y0) * 1.15 or size < 8:
            break
        size *= 0.95
    d.text(((x0 + x1 - (bb[2] - bb[0])) / 2 - bb[0], (y0 + y1 - (bb[3] - bb[1])) / 2 - bb[1]), s, font=f, fill=fill,
           stroke_width=sw * S, stroke_fill=stroke)

# ===================== секции фасада 3.5 x 3.4 м (150 px/м)
BW, FH = 3.5, 3.4
def bay_ground(name, x, y, variant):
    ox, oy, w, h = region(name, x, y, int(BW * 150), int(FH * 150), 150)
    stone((ox, oy, ox + w, oy + h))
    checker(ox, oy, ox + w, P(0.2))                                   # лента сверху секции (под 2 этажом)
    # цоколь
    vgrad((ox, oy + h - P(0.28), ox + w, oy + h), TH["base"], NAVY)
    d.line([(ox, oy + h - P(0.28)), (ox + w, oy + h - P(0.28))], fill=INK, width=3 * S)
    top = oy + h - P(0.7) - P(2.0)
    window(ox + w // 2, top, 2.3, 2.0, lit=(variant == 2), blinds=0.3 if variant == 1 else 0.0)
    # замковый камень над окном
    cx = ox + w // 2
    d.polygon([(cx - P(0.2), top - P(0.1)), (cx + P(0.2), top - P(0.1)), (cx + P(0.14), top - P(0.42)), (cx - P(0.14), top - P(0.42))],
              fill=TH["key"], outline=INK, width=2 * S)

def bay_up(name, x, y, variant):
    ox, oy, w, h = region(name, x, y, int(BW * 150), int(FH * 150), 150)
    cream((ox, oy, ox + w, oy + h), bricks=2)
    # тонкий поясок-тяга сверху секции (линия перекрытия)
    d.rectangle([ox, oy, ox + w, oy + P(0.12)], fill=TH["band"][0])
    d.line([(ox, oy + P(0.12)), (ox + w, oy + P(0.12))], fill=TH["band"][1], width=S * 2)
    top = oy + h - P(0.9) - P(1.85)
    window(ox + w // 2, top, 1.7, 1.85, lit=(variant == 2), blinds=0.45 if variant == 1 else 0.0, curtains=(variant == 2))
    # карниз-бровка над окном
    cx = ox + w // 2
    ink_rect([cx - P(1.05), top - P(0.32), cx + P(1.05), top - P(0.14)], TH["brow"], 2, 3)

bay_ground("bay_g0", 0, 0, 0)
bay_ground("bay_g1", 530, 0, 1)
bay_up("bay_u0", 1060, 0, 0)
bay_up("bay_u1", 0, 515, 1)
bay_up("bay_u2", 530, 515, 2)

# ===================== центральная башня: низ (вход) 9 x 3.4 м, 110 px/м
ox, oy, w, h = region("tower_ground", 1058, 515, 990, 374, 110)
stone((ox, oy, ox + w, oy + h))
vgrad((ox, oy + h - P(0.28), ox + w, oy + h), TH["base"], NAVY)
# большой стеклянный вход: витраж + двери
gx0, gx1 = ox + P(1.2), ox + w - P(1.2)
gy0, gy1 = oy + P(0.45), oy + h - P(0.28)
ink_rect([gx0 - P(0.15), gy0 - P(0.15), gx1 + P(0.15), gy1], BLUE, 3, 6)
n = 5
for i in range(n):
    a = gx0 + (gx1 - gx0) * i // n
    b = gx0 + (gx1 - gx0) * (i + 1) // n
    g = (a + P(0.07), gy0 + P(0.07), b - P(0.07), gy1 - P(0.05))
    glass(g)
    d.rectangle(g, outline=INK, width=2 * S)
    if i in (1, 3):           # двери: ручки
        hx = b - P(0.18) if i == 1 else a + P(0.12)
        d.rounded_rectangle([hx, gy0 + P(1.1), hx + P(0.06), gy0 + P(1.75)], radius=S * 3, fill=(226, 226, 232), outline=INK, width=S)
d.line([(gx0, gy0 + P(0.65)), (gx1, gy0 + P(0.65))], fill=BLUE, width=P(0.08))
# ===================== стеклянная панель (стена-витраж башни) 1.5 x 1.7 м, 150 px/м
ox, oy, w, h = region("glass_panel", 1000, 1030, 225, 255, 150)
d.rectangle([ox, oy, ox + w, oy + h], fill=BLUE_D)
g = (ox + P(0.09), oy + P(0.09), ox + w - P(0.09), oy + h - P(0.09))
vgrad(g, *TH.get("panel", ((140, 206, 244), (66, 128, 204))))
glints(g, 90, 0.5)
d.rectangle(g, outline=INK, width=2 * S)
d.line([(ox, oy + h - P(0.25)), (ox + w, oy + h - P(0.25))], fill=BLUE_D, width=P(0.06))
# ===================== верх башни 9 x 2.3 м: надпись
ox, oy, w, h = region("tower_top", 0, 1030, 990, 253, 110)
vgrad((ox, oy, ox + w, oy + h), CREAM_T, CREAM_B)
checker(ox, oy + h - P(0.4), ox + w, P(0.2))
text((ox + P(0.3), oy + P(0.15), ox + w - P(0.3), oy + h - P(0.5)), TH["title"], 0.95 * 110, BLUE, INK, 4)
# ===================== вывеска над входом 8 x 1.1 м
ox, oy, w, h = region("sign", 1235, 1030, 800, 110, 100)
vgrad((ox, oy, ox + w, oy + h), *TH["sign"])
d.rounded_rectangle([ox + P(0.07), oy + P(0.07), ox + w - P(0.07), oy + h - P(0.07)], radius=P(0.12), outline=WHITE, width=3 * S)
text((ox + P(1.0), oy, ox + w - P(1.0), oy + h), TH["sign_text"], 0.78 * 100, TH.get("sign_fg", WHITE), INK, 4)
for sx in (0.55, 7.45):
    emblem(ox + P(sx), oy + h / 2, P(0.3), True)
# ===================== значок на башне 4.8 x 1.8 м
ox, oy, w, h = region("badge", 1235, 1150, 480, 180, 100)
vgrad((ox, oy, ox + w, oy + h), CREAM_T, CREAM_B)
cx, cy = ox + w / 2, oy + h / 2 + P(0.05)
d.ellipse([cx - P(0.75), cy - P(0.75), cx + P(0.75), cy + P(0.75)], fill=WHITE if TH["symbol"] == "cross" else BLUE, outline=INK, width=3 * S)
emblem(cx, cy, P(0.66))
for sx in (-1, 1):
    for k in range(4):
        ex = cx + sx * P(1.0 + k * 0.33); ey = cy + P(0.18 - k * 0.08)
        d.ellipse([ex - P(0.18), ey - P(0.1), ex + P(0.18), ey + P(0.1)], fill=BLUE_L if TH["symbol"] == "cross" else GOLD, outline=INK, width=2 * S)
ox, oy, w, h = region("flag", 1725, 1150, 132, 77, 110)
d.rectangle([ox, oy, ox + w, oy + h], fill=WHITE if TH["symbol"] == "cross" else BLUE)
emblem(ox + w / 2, oy + h / 2, P(0.22))
# ===================== парковка: глубина за воротами 5 x 2.6 м, шапка 5 x 1 м, знак P
ox, oy, w, h = region("park_inside", 0, 1300, 500, 260, 100)
d.rectangle([ox, oy, ox + w, oy + h], fill=(52, 56, 74))
vx, vy = ox + w / 2, oy + h * 0.45                    # точка схода
d.polygon([(ox, oy + h), (ox + w, oy + h), (vx + P(0.6), vy + P(0.2)), (vx - P(0.6), vy + P(0.2))], fill=(84, 88, 104))     # пол
d.polygon([(ox, oy), (ox + w, oy), (vx + P(0.6), vy - P(0.3)), (vx - P(0.6), vy - P(0.3))], fill=(70, 74, 92))             # потолок
d.rectangle([vx - P(0.6), vy - P(0.3), vx + P(0.6), vy + P(0.2)], fill=(36, 38, 52))                                       # даль
for t in (0.15, 0.4, 0.62):                            # лампы на потолке
    yy = oy + (vy - P(0.3) - oy) * t
    half = (w / 2) * (1 - t) + P(0.6) * t
    d.rectangle([vx - half * 0.25, yy, vx + half * 0.25, yy + P(0.05) * (1 - t) + S * 2], fill=(250, 250, 220))
for t in (0.2, 0.5):                                   # разметка мест на полу
    yy = oy + h - (oy + h - vy - P(0.2)) * t
    half = (w / 2) * (1 - t) + P(0.6) * t
    for sx in (-1, 1):
        d.line([(vx + sx * half * 0.5, yy), (vx + sx * half * 0.2, yy)], fill=(238, 220, 120), width=2 * S)
d.line([(vx, oy + h), (vx, vy + P(0.2))], fill=(238, 220, 120), width=2 * S)
ox, oy, w, h = region("park_head", 510, 1300, 500, 100, 100)
vgrad((ox, oy, ox + w, oy + h), (196, 198, 208), (170, 172, 186))
hz = Image.new("RGB", (w, P(0.22)), YELLOW)                 # жёлто-чёрные полосы снизу (обрезаны по рамке)
hd = ImageDraw.Draw(hz)
for i in range(-2, 22):
    x = i * P(0.3)
    hd.polygon([(x, P(0.22)), (x + P(0.15), P(0.22)), (x + P(0.3), 0), (x + P(0.15), 0)], fill=INK)
img.paste(hz, (ox, oy + h - P(0.22)))
d.rectangle([ox, oy + h - P(0.22), ox + w, oy + h], outline=INK, width=S * 2)
ink_rect([ox + P(1.1), oy + P(0.08), ox + w - P(1.1), oy + h - P(0.3)], BLUE, 2.4, 6)
text((ox + P(1.2), oy + P(0.08), ox + w - P(1.2), oy + h - P(0.3)), "PARKING", 0.46 * 100, WHITE, INK, 3)
ox, oy, w, h = region("sign_p", 1020, 1300, 160, 160, 100)
ink_rect([ox + S * 4, oy + S * 4, ox + w - S * 4, oy + h - S * 4], BLUE, 3, 14)
d.rounded_rectangle([ox + P(0.12), oy + P(0.12), ox + w - P(0.12), oy + h - P(0.12)], radius=10 * S, outline=WHITE, width=3 * S)
text((ox, oy, ox + w, oy + h), "P", 1.1 * 100, WHITE, INK, 3)
ox, oy, w, h = region("hazard", 1190, 1300, 256, 64, 100)
hz = Image.new("RGB", (w, h), YELLOW)
hd = ImageDraw.Draw(hz)
for i in range(-2, 10):
    x = i * 32 * S
    hd.polygon([(x, h), (x + 16 * S, h), (x + 48 * S, 0), (x + 32 * S, 0)], fill=INK)
img.paste(hz, (ox, oy))
ox, oy, w, h = region("barrier", 1190, 1370, 256, 32, 100)
for i in range(8):
    d.rectangle([ox + i * 32 * S, oy, ox + (i + 1) * 32 * S, oy + h], fill=RED if i % 2 == 0 else WHITE)
d.rectangle([ox, oy, ox + w, oy + h], outline=INK, width=2 * S)
# пандус: асфальт, жёлтые края, белые стрелки вниз (5 x 5 м, 80 px/м)
ox, oy, w, h = region("ramp", 1460, 1300, 400, 400, 80)
d.rectangle([ox, oy, ox + w, oy + h], fill=(80, 86, 108))
for _ in range(60):
    x, y = ox + random.randint(0, w), oy + random.randint(0, h)
    r = random.randint(6, 18) * S
    d.ellipse([x, y, x + r, y + r * 0.6], fill=(88, 94, 116))
for sx in (P(0.25), w - P(0.4)):
    d.rectangle([ox + sx, oy, ox + sx + P(0.15), oy + h], fill=YELLOW)
cx, cy = ox + w / 2, oy + h / 2
d.rectangle([cx - P(0.12), cy - P(1.3), cx + P(0.12), cy + P(0.4)], fill=WHITE)
d.polygon([(cx - P(0.55), cy + P(0.3)), (cx + P(0.55), cy + P(0.3)), (cx, cy + P(1.2))], fill=WHITE)
# ===================== бетон, камень, крыша, вертолётная площадка
ox, oy, w, h = region("concrete", 0, 1600, 256, 256, 100)
vgrad((ox, oy, ox + w, oy + h), (200, 200, 208), (176, 176, 188))
for k in (0.33, 0.66):
    d.line([(ox + w * k, oy), (ox + w * k, oy + h)], fill=(150, 150, 164), width=2 * S)
for _ in range(10):
    x, y = ox + random.randint(10, w - 10) * 1, oy + random.randint(10, h - 10)
    d.ellipse([x, y, x + 5 * S, y + 5 * S], fill=(160, 160, 172))
ox, oy, w, h = region("stone", 266, 1600, 150, 150, 150)
stone((ox, oy, ox + w, oy + h), row=0.5)
ox, oy, w, h = region("roof", 426, 1600, 256, 256, 100)
d.rectangle([ox, oy, ox + w, oy + h], fill=(150, 156, 176))
for _ in range(40):
    x, y = ox + random.randint(0, w - 40 * S), oy + random.randint(0, h - 40 * S)
    r = random.randint(8, 22) * S
    d.ellipse([x, y, x + r, y + r * 0.7], fill=(140, 146, 166))
ox, oy, w, h = region("helipad", 692, 1600, 384, 384, 50)
d.rectangle([ox, oy, ox + w, oy + h], fill=(86, 92, 112))
cx, cy = ox + w / 2, oy + h / 2
d.ellipse([cx - w * 0.44, cy - h * 0.44, cx + w * 0.44, cy + h * 0.44], outline=TH["pad"], width=10 * S)
for a in range(0, 360, 30):                       # огоньки по кругу
    x, y = cx + math.cos(math.radians(a)) * w * 0.47, cy + math.sin(math.radians(a)) * h * 0.47
    d.ellipse([x - 6 * S, y - 6 * S, x + 6 * S, y + 6 * S], fill=(120, 230, 140), outline=INK, width=S)
if TH["symbol"] == "cross":
    cross(cx, cy, w * 0.34, RED)
text((cx - w * 0.3, cy - h * 0.3, cx + w * 0.3, cy + h * 0.3), "H", 300 * 0.62, WHITE, INK, 0)
d.rectangle([ox, oy, ox + w, oy + h], outline=TH["pad"], width=6 * S)
ox, oy, w, h = region("lamp", 1300, 1600, 64, 96, 100)
vgrad((ox, oy, ox + w, oy + h), TH["lamp"][0], TH["lamp"][1])
d.rectangle([ox + 6 * S, oy + 6 * S, ox + 18 * S, oy + h - 6 * S], fill=TH["lamp"][2])
SW = {"navy": NAVY, "blue": BLUE, "blue_l": BLUE_L, "white": WHITE, "cream": CREAM_B, "roof": (150, 156, 176),
      "metal": (196, 200, 212), "gold": GOLD, "red": RED, "grey": (120, 126, 146), "stone": (196, 186, 170),
      "dark": (40, 42, 56), "yellow": YELLOW, "green": (110, 200, 90), "asph": (80, 86, 108)}
for i, (k, c) in enumerate(SW.items()):
    ox, oy, w, h = region("sw_" + k, 1100 + (i % 6) * 40, 1760 + (i // 6) * 40, 32, 32, 100)
    d.rectangle([ox, oy, ox + w, oy + h], fill=c)

img.resize((A, A), Image.LANCZOS).save("assets/models/city/%s.png" % TH["out"])
json.dump(UV, open("tools/hq/uv_%s.json" % TH["out"], "w"), indent=1)
print("ok", len(UV))
