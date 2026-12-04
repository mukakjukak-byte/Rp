"""Текстуры мультяшной виллы (особняк ОПГ): стены с окнами и ставнями, парадная дверь, гараж, фронтон с короной,
черепица, газон, плитка, вода бассейна, живая изгородь, пальма. Рисуется в 2x и уменьшается. Обводка чёрная.
python3 tools/villa/paint.py villa_1|villa_2|villa_3 -> assets/models/city/<имя>.png + tools/villa/uv.json"""
import json, math, random, sys
from PIL import Image, ImageDraw, ImageFont

S = 2
A = 2048
INK = (14, 14, 18)
# цвета ОПГ: у каждой виллы своя крыша, ставни и стены
THEMES = {
    "villa_1": dict(wall=((255, 248, 232), (246, 230, 202), (236, 214, 178)), shut=((46, 128, 112), (30, 92, 82)),
                    roof=((222, 106, 62), (238, 128, 80), (184, 76, 44))),          # терракота и зелёные ставни
    "villa_2": dict(wall=((252, 252, 250), (232, 234, 240), (214, 218, 228)), shut=((150, 34, 54), (104, 20, 36)),
                    roof=((70, 78, 100), (96, 104, 128), (50, 56, 76))),            # графит и бордовые ставни
    "villa_3": dict(wall=((255, 240, 232), (248, 218, 206), (236, 196, 182)), shut=((36, 66, 150), (22, 42, 104)),
                    roof=((56, 118, 200), (84, 146, 226), (36, 86, 160))),          # синяя крыша, розовые стены
}
NAME = sys.argv[1] if len(sys.argv) > 1 else "villa_1"
TH = THEMES[NAME]
WALL_T, WALL_B, WALL_D = TH["wall"]
TRIM = (255, 255, 250)
SHUT, SHUT_D = TH["shut"]
ROOF, ROOF_L, ROOF_D = TH["roof"]
ROOF_LN = tuple(int(v * 0.78) for v in ROOF_D)
WALL_LN = tuple(int(v * 0.9) for v in WALL_D)
STONE = (232, 206, 164)
GOLD = (252, 200, 56)
GOLD_D = (208, 146, 30)
WOOD = (150, 84, 48)
WOOD_D = (112, 58, 32)
GLASS_T, GLASS_B = (160, 222, 250), (74, 140, 214)
FONT = "/usr/share/fonts/opentype/inter/Inter-Black.otf"
random.seed(5)

img = Image.new("RGB", (A * S, A * S), (240, 230, 210))
d = ImageDraw.Draw(img)
UV = {}
PX = 140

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

def mask_paste(box, draw_fn, mask_fn):
    """Рисует draw_fn на временной картинке и вклеивает по маске (арки и т.п.)."""
    global d, img
    x0, y0, x1, y1 = [int(v) for v in box]
    tmp = img.crop((x0, y0, x1, y1))
    keep, keep_img = d, img
    t_img = tmp.copy()
    img = t_img
    d = ImageDraw.Draw(t_img)
    draw_fn((0, 0, x1 - x0, y1 - y0))
    m = Image.new("L", t_img.size, 0)
    mask_fn(ImageDraw.Draw(m), (0, 0, x1 - x0, y1 - y0))
    d, img = keep, keep_img
    img.paste(t_img, (x0, y0), m)

def stucco(box, spots=6):
    x0, y0, x1, y1 = box
    vgrad(box, WALL_T, WALL_B)
    for _ in range(spots):
        x, y = random.randint(x0, x1 - P(0.6)), random.randint(y0, y1 - P(0.3))
        r = random.randint(P(0.15), P(0.4))
        d.ellipse([x, y, x + r, y + r * 0.6], fill=tuple(min(255, (a + b) // 2 + 4) for a, b in zip(WALL_T, WALL_B)))

def glass(box, lit=False):
    if lit:
        vgrad(box, (255, 236, 160), (250, 180, 80))
    else:
        vgrad(box, GLASS_T, GLASS_B)
        x0, y0, x1, y1 = box
        cx, cy, r = x0 + (x1 - x0) * 0.66, y0 + (y1 - y0) * 0.2, (x1 - x0) * 0.14
        for dx, rr in ((-0.9, 0.8), (0, 1.0), (0.9, 0.75)):
            d.ellipse([cx + dx * r - rr * r, cy - rr * r * 0.6, cx + dx * r + rr * r, cy + rr * r * 0.6], fill=(200, 234, 252))
    glints(box)

def shutter(box):
    x0, y0, x1, y1 = box
    d.rectangle(box, fill=SHUT, outline=INK, width=2 * S)
    for y in range(int(y0) + P(0.1), int(y1) - P(0.05), P(0.1)):
        d.line([(x0 + P(0.06), y), (x1 - P(0.06), y)], fill=SHUT_D, width=2 * S)
    d.rectangle([x0 + P(0.05), (y0 + y1) / 2 - P(0.04), x1 - P(0.05), (y0 + y1) / 2 + P(0.04)], fill=SHUT, outline=INK, width=S)

def window(cx, bottom, w, h, arch=False, lit=False, curtains=False):
    """Окно с белым наличником, ставнями, переплётом; arch — полукруглый верх."""
    x0, x1 = int(cx - P(w / 2)), int(cx + P(w / 2))
    y1 = int(bottom)
    y0 = y1 - P(h)
    sw = P(w * 0.42)
    shutter([x0 - P(0.12) - sw, y0 + (P(w / 2) if arch else 0), x0 - P(0.12), y1])
    shutter([x1 + P(0.12), y0 + (P(w / 2) if arch else 0), x1 + P(0.12) + sw, y1])
    fr = P(0.16)
    if arch:
        r = (x1 - x0) / 2 + fr
        d.pieslice([cx - r, y0 - fr, cx + r, y0 - fr + 2 * r], 180, 360, fill=TRIM, outline=INK, width=int(2.4 * S))
        d.rectangle([x0 - fr, y0 + r - fr, x1 + fr, y1 + fr], fill=TRIM, outline=INK, width=int(2.4 * S))
        d.line([(x0 - fr + 2 * S, y0 + r - fr), (x1 + fr - 2 * S, y0 + r - fr)], fill=TRIM, width=4 * S)
        gi = P(0.1)
        g = (x0 + gi, y0 + gi, x1 - gi, y1 - gi)
        def dr(b):
            glass((b[0], b[1], b[2], b[3]), lit)
        def mk(md, b):
            rr = (b[2] - b[0]) / 2
            md.pieslice([b[0], b[1], b[2], b[1] + 2 * rr], 180, 360, fill=255)
            md.rectangle([b[0], b[1] + rr, b[2], b[3]], fill=255)
        mask_paste(g, dr, mk)
        rr = (g[2] - g[0]) / 2
        d.arc([g[0], g[1], g[2], g[1] + 2 * rr], 180, 360, fill=INK, width=2 * S)
        d.line([(g[0], g[1] + rr), (g[0], g[3])], fill=INK, width=2 * S)
        d.line([(g[2], g[1] + rr), (g[2], g[3])], fill=INK, width=2 * S)
        d.line([(g[0], g[3]), (g[2], g[3])], fill=INK, width=2 * S)
        # переплёт: веер в арке и крест
        mx = (g[0] + g[2]) / 2
        for a in (200, 240, 270, 300, 340):
            ra = math.radians(a)
            d.line([(mx, g[1] + rr), (mx + math.cos(ra) * rr, g[1] + rr + math.sin(ra) * rr)], fill=TRIM, width=3 * S)
        d.line([(g[0], g[1] + rr), (g[2], g[1] + rr)], fill=TRIM, width=4 * S)
        d.line([(mx, g[1] + rr), (mx, g[3])], fill=TRIM, width=4 * S)
        d.line([(g[0], g[1] + rr + (g[3] - g[1] - rr) * 0.5), (g[2], g[1] + rr + (g[3] - g[1] - rr) * 0.5)], fill=TRIM, width=3 * S)
        # замковый камень
        d.polygon([(cx - P(0.16), y0 - fr - P(0.02)), (cx + P(0.16), y0 - fr - P(0.02)), (cx + P(0.11), y0 + P(0.2)), (cx - P(0.11), y0 + P(0.2))], fill=GOLD, outline=INK, width=2 * S)
    else:
        d.rectangle([x0 - fr, y0 - fr, x1 + fr, y1 + fr], fill=TRIM, outline=INK, width=int(2.4 * S))
        gi = P(0.1)
        g = (x0 + gi, y0 + gi, x1 - gi, y1 - gi)
        glass(g, lit)
        if curtains:
            cw = (g[2] - g[0]) * 0.22
            for sx in (0, 1):
                xa = g[0] if sx == 0 else g[2] - cw
                d.polygon([(xa, g[1]), (xa + cw, g[1]), (xa + cw * (0.55 if sx == 0 else 1.0), g[3]), (xa + (0 if sx == 0 else cw * 0.45), g[3])], fill=(190, 40, 60), outline=INK, width=S)
        d.rectangle(g, outline=INK, width=2 * S)
        mx = (g[0] + g[2]) / 2
        d.line([(mx, g[1]), (mx, g[3])], fill=TRIM, width=4 * S)
        d.line([(g[0], g[1] + (g[3] - g[1]) * 0.38), (g[2], g[1] + (g[3] - g[1]) * 0.38)], fill=TRIM, width=4 * S)
        # сандрик сверху
        d.rectangle([x0 - fr - P(0.12), y0 - fr - P(0.2), x1 + fr + P(0.12), y0 - fr], fill=TRIM, outline=INK, width=2 * S)
    # подоконник с цветочным ящиком
    d.rectangle([x0 - fr - P(0.08), y1 + fr - P(0.02), x1 + fr + P(0.08), y1 + fr + P(0.08)], fill=TRIM, outline=INK, width=2 * S)
    bx0, bx1 = x0 - P(0.02), x1 + P(0.02)
    by = y1 + fr + P(0.08)
    for i in range(9):
        fx = bx0 + (bx1 - bx0) * (i + 0.5) / 9
        c = [(232, 60, 90), (255, 160, 40), (250, 90, 140)][i % 3]
        d.ellipse([fx - P(0.09), by - P(0.16), fx + P(0.09), by + P(0.02)], fill=(70, 170, 70), outline=INK, width=S)
        d.ellipse([fx - P(0.05), by - P(0.14), fx + P(0.05), by - P(0.04)], fill=c)
    d.rectangle([bx0, by, bx1, by + P(0.22)], fill=WOOD, outline=INK, width=2 * S)

def text(box, s, size, fill, stroke=INK, sw=4):
    x0, y0, x1, y1 = box
    size = size * S
    while True:
        f = ImageFont.truetype(FONT, int(size))
        bb = d.textbbox((0, 0), s, font=f, stroke_width=sw * S)
        if bb[2] - bb[0] <= (x1 - x0) and bb[3] - bb[1] <= (y1 - y0) * 1.15 or size < 8:
            break
        size *= 0.95
    d.text(((x0 + x1 - (bb[2] - bb[0])) / 2 - bb[0], (y0 + y1 - (bb[3] - bb[1])) / 2 - bb[1]), s, font=f, fill=fill, stroke_width=sw * S, stroke_fill=stroke)

def crown(cx, cy, r):
    """Золотая корона (символ хозяина виллы)."""
    pts = [(cx - r, cy + r * 0.55), (cx - r * 1.05, cy - r * 0.45), (cx - r * 0.5, cy + r * 0.05), (cx, cy - r * 0.75),
           (cx + r * 0.5, cy + r * 0.05), (cx + r * 1.05, cy - r * 0.45), (cx + r, cy + r * 0.55)]
    d.polygon(pts, fill=GOLD, outline=INK, width=int(2.6 * S))
    d.rectangle([cx - r, cy + r * 0.5, cx + r, cy + r * 0.8], fill=GOLD_D, outline=INK, width=int(2.4 * S))
    for x, y in ((cx - r * 1.05, cy - r * 0.45), (cx, cy - r * 0.75), (cx + r * 1.05, cy - r * 0.45)):
        d.ellipse([x - r * 0.14, y - r * 0.14, x + r * 0.14, y + r * 0.14], fill=GOLD, outline=INK, width=2 * S)
    for k, x in enumerate((cx - r * 0.5, cx, cx + r * 0.5)):
        c = [(220, 40, 60), (60, 120, 230), (220, 40, 60)][k]
        d.ellipse([x - r * 0.12, cy + r * 0.25, x + r * 0.12, cy + r * 0.45], fill=c, outline=INK, width=S)

def plinth(ox, oy, w, h, ht=0.5):
    """Каменный цоколь снизу секции."""
    y = oy + h - P(ht)
    d.rectangle([ox, y, ox + w, oy + h], fill=STONE)
    bw = P(0.6)
    x = ox
    while x < ox + w:
        d.rectangle([x, y, min(ox + w, x + bw), oy + h], outline=INK, width=int(1.6 * S))
        x += bw
    d.line([(ox, y), (ox + w, y)], fill=INK, width=3 * S)

# ===================== секции фасада 3.6 x 3.6 м (140 px/м)
BW = 3.6
def bay(name, x, y, ground, lit):
    ox, oy, w, h = region(name, x, y, int(BW * 140), int(BW * 140), 140)
    stucco((ox, oy, ox + w, oy + h))
    if ground:
        plinth(ox, oy, w, h, 0.5)
        window(ox + w / 2, oy + h - P(0.5) - P(0.35), 1.3, 2.45, arch=True, lit=lit)
    else:
        window(ox + w / 2, oy + h - P(0.95), 1.25, 1.75, lit=lit, curtains=lit)
    # пилястры-руст по краям секции
    for sx in (ox, ox + w - P(0.18)):
        d.rectangle([sx, oy, sx + P(0.18), oy + h - (P(0.5) if ground else 0)], fill=WALL_D)
        for yy in range(oy, oy + h - (P(0.5) if ground else 0), P(0.36)):
            d.line([(sx, yy), (sx + P(0.18), yy)], fill=WALL_LN, width=S)

bay("bay_g0", 0, 0, True, False)
bay("bay_g1", 514, 0, True, True)
bay("bay_u0", 1028, 0, False, False)
bay("bay_u1", 1542, 0, False, True)

# ===================== парадный вход 9 x 3.6 м (110 px/м): двустворчатая дверь, фрамуга, боковые окна
ox, oy, w, h = region("door", 0, 514, 990, 396, 110)
stucco((ox, oy, ox + w, oy + h))
plinth(ox, oy, w, h, 0.5)
cx = ox + w / 2
dw, dh = 2.2, 2.6
dx0, dx1 = cx - P(dw / 2), cx + P(dw / 2)
dy1 = oy + h - P(0.5)
dy0 = dy1 - P(dh)
r = P(dw / 2) + P(0.25)
d.pieslice([cx - r, dy0 - r - P(0.1), cx + r, dy0 + r - P(0.1)], 180, 360, fill=TRIM, outline=INK, width=int(2.6 * S))
d.rectangle([dx0 - P(0.25), dy0 - P(0.1), dx1 + P(0.25), dy1], fill=TRIM, outline=INK, width=int(2.6 * S))
d.line([(dx0 - P(0.25) + 2 * S, dy0 - P(0.1)), (dx1 + P(0.25) - 2 * S, dy0 - P(0.1))], fill=TRIM, width=5 * S)
rg = P(dw / 2)
def _dr(b): glass(b)
def _mk(md, b):
    md.pieslice([b[0], b[1], b[2], b[1] + 2 * (b[2] - b[0]) / 2], 180, 360, fill=255)
mask_paste((cx - rg, dy0 - rg, cx + rg, dy0), _dr, _mk)
d.arc([cx - rg, dy0 - rg, cx + rg, dy0 + rg], 180, 360, fill=INK, width=2 * S)
for a in (210, 240, 270, 300, 330):
    ra = math.radians(a)
    d.line([(cx, dy0), (cx + math.cos(ra) * rg, dy0 + math.sin(ra) * rg)], fill=TRIM, width=3 * S)
for k in range(2):                                    # створки
    a0 = dx0 + (dx1 - dx0) * k / 2
    a1 = dx0 + (dx1 - dx0) * (k + 1) / 2
    vgrad((a0, dy0, a1, dy1), (170, 98, 58), WOOD)
    d.rectangle([a0, dy0, a1, dy1], outline=INK, width=2 * S)
    for (t0, t1) in ((0.08, 0.45), (0.55, 0.92)):
        d.rectangle([a0 + P(0.14), dy0 + (dy1 - dy0) * t0, a1 - P(0.14), dy0 + (dy1 - dy0) * t1], fill=(168, 96, 56), outline=WOOD_D, width=2 * S)
    hx = a1 - P(0.16) if k == 0 else a0 + P(0.1)
    d.ellipse([hx, dy0 + (dy1 - dy0) * 0.5 - P(0.06), hx + P(0.08), dy0 + (dy1 - dy0) * 0.5 + P(0.06)], fill=GOLD, outline=INK, width=S)
d.line([(cx, dy0), (cx, dy1)], fill=INK, width=2 * S)
for sx in (-1, 1):                                    # боковые окна у двери
    window(cx + sx * P(3.0), oy + h - P(0.5) - P(0.35), 1.2, 2.45, arch=True)
# ===================== гаражные ворота 4.6 x 2.9 м (100 px/м)
ox, oy, w, h = region("garage", 1000, 514, 460, 290, 100)
d.rectangle([ox, oy, ox + w, oy + h], fill=TRIM, outline=INK, width=3 * S)
for i in range(5):
    y0 = oy + P(0.15) + i * (h - P(0.15)) / 5
    vgrad((ox + P(0.12), y0, ox + w - P(0.12), y0 + (h - P(0.15)) / 5 - S * 2), (250, 248, 240), (222, 220, 212))
    d.rectangle([ox + P(0.12), y0, ox + w - P(0.12), y0 + (h - P(0.15)) / 5 - S * 2], outline=INK, width=S * 2)
    if i == 1:
        for k in range(4):
            gx = ox + P(0.4) + k * P(1.0)
            g = (gx, y0 + P(0.12), gx + P(0.7), y0 + (h - P(0.15)) / 5 - P(0.14))
            glass(g)
            d.rectangle(g, outline=INK, width=S * 2)
# ===================== фронтон 9.8 x 2.2 м (80 px/м), треугольник с короной
ox, oy, w, h = region("pediment", 1000, 820, 784, 176, 80)
d.rectangle([ox, oy, ox + w, oy + h], fill=WALL_T)
tri = [(ox + P(0.35), oy + h - P(0.12)), (ox + w - P(0.35), oy + h - P(0.12)), (ox + w / 2, oy + P(0.28))]
d.polygon(tri, fill=WALL_B, outline=INK, width=3 * S)
inner = [(ox + P(1.1), oy + h - P(0.32)), (ox + w - P(1.1), oy + h - P(0.32)), (ox + w / 2, oy + P(0.68))]
d.polygon(inner, fill=WALL_T, outline=WALL_LN, width=2 * S)
crown(ox + w / 2, oy + h - P(0.82), P(0.5))
for sx in (-1, 1):                                    # золотые листья по бокам
    for k in range(3):
        ex = ox + w / 2 + sx * P(0.95 + k * 0.42)
        ey = oy + h - P(0.55 + k * 0.08)
        d.ellipse([ex - P(0.2), ey - P(0.09), ex + P(0.2), ey + P(0.09)], fill=GOLD, outline=INK, width=2 * S)
# ===================== поверхности (повторяются плитками)
ox, oy, w, h = region("roof", 0, 1030, 256, 256, 100)                  # черепица 2.56 м, ряды по 0.32 м
d.rectangle([ox, oy, ox + w, oy + h], fill=ROOF)
rh = h // 8
for r in range(8):
    y = oy + r * rh
    vgrad((ox, y, ox + w, y + rh), ROOF_L, ROOF_D)
    off = (rh // 2) if r % 2 else 0
    for x in range(ox - off, ox + w - rh // 2, rh):     # края черепиц (полукруги)
        d.arc([x, y + rh * 0.35, x + rh, y + rh * 1.35], 180, 360, fill=ROOF_LN, width=2 * S)
    d.line([(ox, y + rh - S), (ox + w, y + rh - S)], fill=ROOF_LN, width=2 * S)
ox, oy, w, h = region("stone", 266, 1030, 150, 150, 150)               # песчаник 1 м
y = oy
for r in range(3):
    bw = P(0.5)
    x = ox - (bw // 2 if r % 2 else 0)
    while x < ox + w:
        k = random.randint(-10, 8)
        d.rectangle([max(ox, x), y, min(ox + w, x + bw), y + h // 3], fill=tuple(v + k for v in STONE), outline=INK, width=int(1.6 * S))
        d.line([(max(ox, x) + 2 * S, y + 3 * S), (min(ox + w, x + bw) - 3 * S, y + 3 * S)], fill=(248, 228, 196), width=2 * S)
        x += bw
    y += h // 3
ox, oy, w, h = region("paving", 426, 1030, 256, 256, 100)              # плитка «ёлочкой» 2.56 м
d.rectangle([ox, oy, ox + w, oy + h], fill=(214, 204, 188))
q = P(0.32)
for i in range(-10, 20):
    for j in range(-2, 20):
        x = ox + i * q + j * q // 2
        y = oy + j * q // 2 - i * q // 2 + (i % 2) * 0
        c = (226, 214, 196) if (i + j) % 3 else (204, 192, 176)
        if (i + j) % 2 == 0:
            box = [x, y, x + q, y + q // 2]
        else:
            box = [x, y, x + q // 2, y + q]
        if box[2] > ox and box[0] < ox + w and box[3] > oy and box[1] < oy + h:
            d.rectangle([max(ox, box[0]), max(oy, box[1]), min(ox + w, box[2]), min(oy + h, box[3])], fill=c, outline=(170, 160, 146), width=S)
ox, oy, w, h = region("grass", 692, 1030, 256, 256, 100)               # газон с полосами
for k in range(4):
    c = (120, 200, 84) if k % 2 == 0 else (104, 186, 72)
    d.rectangle([ox, oy + k * h // 4, ox + w, oy + (k + 1) * h // 4], fill=c)
for _ in range(220):
    x, y = ox + random.randint(0, w - 6 * S), oy + random.randint(0, h - 8 * S)
    d.line([(x, y + 6 * S), (x + 2 * S, y)], fill=(86, 164, 60), width=S)
for _ in range(10):
    x, y = ox + random.randint(8, w - 16), oy + random.randint(8, h - 16)
    d.ellipse([x, y, x + 5 * S, y + 5 * S], fill=(255, 250, 240))
ox, oy, w, h = region("water", 958, 1030, 256, 256, 100)               # вода бассейна
vgrad((ox, oy, ox + w, oy + h), (110, 214, 240), (60, 170, 226))
for _ in range(26):                                    # блики-сетка
    x, y = ox + random.randint(0, w - 40 * S), oy + random.randint(0, h - 20 * S)
    pts = [(x + k * 8 * S, y + (6 * S if k % 2 else 0)) for k in range(6)]
    d.line(pts, fill=(200, 246, 255), width=2 * S)
ox, oy, w, h = region("stucco", 1224, 1030, 256, 256, 100)
stucco((ox, oy, ox + w, oy + h), 10)
ox, oy, w, h = region("hedge", 1490, 1030, 256, 256, 100)              # живая изгородь
d.rectangle([ox, oy, ox + w, oy + h], fill=(70, 150, 60))
for _ in range(260):
    x, y = ox + random.randint(-10, w), oy + random.randint(-10, h)
    r = random.randint(8, 18) * S
    c = random.choice([(84, 170, 70), (96, 184, 76), (62, 136, 54), (110, 196, 84)])
    d.ellipse([x, y, x + r, y + r * 0.8], fill=c)
ox, oy, w, h = region("trunk", 1756, 1030, 64, 256, 100)               # ствол пальмы
d.rectangle([ox, oy, ox + w, oy + h], fill=(176, 126, 80))
for y in range(oy, oy + h, 16 * S):
    d.polygon([(ox, y), (ox + w, y + 4 * S), (ox + w, y + 9 * S), (ox, y + 6 * S)], fill=(140, 96, 58))
    d.line([(ox, y + 6 * S), (ox + w, y + 9 * S)], fill=INK, width=S)
ox, oy, w, h = region("leaf", 1830, 1030, 200, 64, 100)                # лист пальмы (вдоль x)
d.rectangle([ox, oy, ox + w, oy + h], fill=(70, 170, 70))
for i in range(14):
    x = ox + i * w / 14
    d.polygon([(x, oy + h / 2), (x + w / 14 + 6 * S, oy), (x + w / 14, oy + h / 2)], fill=(96, 196, 84), outline=(40, 120, 50))
    d.polygon([(x, oy + h / 2), (x + w / 14 + 6 * S, oy + h), (x + w / 14, oy + h / 2)], fill=(60, 150, 60), outline=(40, 120, 50))
d.line([(ox, oy + h / 2), (ox + w, oy + h / 2)], fill=(200, 220, 120), width=3 * S)
ox, oy, w, h = region("lamp", 1830, 1104, 64, 96, 100)
vgrad((ox, oy, ox + w, oy + h), (255, 244, 190), (255, 196, 90))
d.rectangle([ox + 4 * S, oy + 4 * S, ox + w - 4 * S, oy + h - 4 * S], outline=INK, width=3 * S)
d.line([(ox + w / 2, oy), (ox + w / 2, oy + h)], fill=INK, width=2 * S)
ox, oy, w, h = region("crest", 1900, 1104, 128, 128, 100)              # корона на воротах
d.rectangle([ox, oy, ox + w, oy + h], fill=(30, 30, 36))
d.ellipse([ox + 6 * S, oy + 6 * S, ox + w - 6 * S, oy + h - 6 * S], fill=(40, 40, 48), outline=GOLD, width=4 * S)
crown(ox + w / 2, oy + h / 2, w * 0.26 * S / S)
ox, oy, w, h = region("pool_edge", 1830, 1240, 192, 48, 100)           # мозаика бортика
for i in range(16):
    for j in range(4):
        c = [(40, 120, 200), (255, 255, 255), (80, 180, 230)][(i + j) % 3]
        d.rectangle([ox + i * 12 * S, oy + j * 12 * S, ox + (i + 1) * 12 * S, oy + (j + 1) * 12 * S], fill=c, outline=(30, 80, 140), width=S)
ox, oy, w, h = region("stripes", 1830, 1300, 192, 64, 100)             # зонтик/шезлонг: полосы
for i in range(6):
    d.rectangle([ox + i * 32 * S, oy, ox + (i + 1) * 32 * S, oy + h], fill=(232, 56, 60) if i % 2 == 0 else (255, 255, 250))
SW = {"white": TRIM, "cream": WALL_B, "iron": (32, 32, 38), "gold": GOLD, "stone": STONE, "wood": WOOD, "roof": ROOF,
      "shutter": SHUT, "green": (70, 160, 64), "water": (80, 190, 232), "chrome": (210, 214, 224), "dark": (40, 42, 52),
      "coco": (110, 70, 40), "red": (220, 50, 56), "grey": (150, 150, 160)}
for i, (k, c) in enumerate(SW.items()):
    ox, oy, w, h = region("sw_" + k, i * 40, 1400, 32, 32, 100)
    d.rectangle([ox, oy, ox + w, oy + h], fill=c)

img.resize((A, A), Image.LANCZOS).save("assets/models/city/%s.png" % NAME)
json.dump(UV, open("tools/villa/uv.json", "w"), indent=1)
print("ok", len(UV))
