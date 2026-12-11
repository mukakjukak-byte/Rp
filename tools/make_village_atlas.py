#!/usr/bin/env python3
"""Атлас деревни на острове: assets/textures/village_atlas.png (2048x2048, сетка 8x8 ячеек по 256 px).

Мультяшный стиль города: плоские цвета, лёгкий градиент, тёмная обводка (INK).
Ячейки «под покраску» (доски, крыши, листва) светлые: цвет даёт вершина (scripts/world/village.gd).
Окна, двери, ворота, вывески — целые картинки (UV 0..1), остальное тайлится в шейдере (village.gdshader).
Номер ячейки = row * 8 + col; список — CELLS внизу (он же в village.gd).
Запуск: python3 tools/make_village_atlas.py
"""
import math, random
from PIL import Image, ImageDraw, ImageFilter, ImageFont

N = 8
CELL = 256
PAD = 8
IN = CELL - 2 * PAD      # 240 — содержимое ячейки
SS = 2                   # рисуем вдвое крупнее и уменьшаем — гладкие края
S = IN * SS
INK = (52, 40, 72)
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
rnd = random.Random(7)


def canvas(col):
    return Image.new("RGB", (S, S), col)


def shade(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in c)


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def grain(im, amt=6, seed=0):
    r = random.Random(seed)
    px = im.load()
    for y in range(0, S, 2):
        for x in range(0, S, 2):
            n = r.randint(-amt, amt)
            c = px[x, y]
            v = tuple(max(0, min(255, c[i] + n)) for i in range(3))
            for dy in (0, 1):
                for dx in (0, 1):
                    px[x + dx, y + dy] = v
    return im


def lw(w):
    return int(w * SS)


# ------------------------------------------------------------------ тайлы стен и крыш
def planks_h(base=(236, 236, 232), n=6):
    """горизонтальная обшивка (вагонка): светлая, цвет — вершиной"""
    im = canvas(base)
    d = ImageDraw.Draw(im)
    h = S / n
    for i in range(n):
        y0 = i * h
        d.rectangle([0, y0, S, y0 + h * 0.18], fill=shade(base, 0.86))      # тень под доской сверху
        d.rectangle([0, y0 + h * 0.8, S, y0 + h], fill=shade(base, 1.03))
        d.line([0, y0, S, y0], fill=INK, width=lw(3))
        # стыки досок вразбежку
        x = (i * 0.37 % 1.0) * S
        d.line([x, y0, x, y0 + h], fill=shade(base, 0.7), width=lw(2))
        for gx in (x - 9, x + 9):
            for gy in (y0 + h * 0.35, y0 + h * 0.7):
                d.ellipse([gx - 3, gy - 3, gx + 3, gy + 3], fill=shade(base, 0.55))
        for _ in range(4):
            xx = rnd.uniform(-40, S)
            yy = y0 + h * rnd.uniform(0.3, 0.75)
            d.line([xx, yy, xx + rnd.uniform(60, 160), yy], fill=shade(base, 0.93), width=lw(1.2))
    return grain(im, 4, 1)


def planks_v(base=(236, 236, 232), n=6):
    im = planks_h(base, n).transpose(Image.ROTATE_90)
    return im


def logs(base=(196, 140, 86)):
    """сруб: круглые брёвна (4 на ячейку), торцы не нужны — тайл по горизонтали"""
    im = canvas(base)
    d = ImageDraw.Draw(im)
    n = 4
    h = S / n
    for i in range(n):
        y0 = i * h
        for k in range(int(h)):
            t = k / h
            c = mix(shade(base, 1.12), shade(base, 0.72), (t - 0.3) ** 2 * 2.2 if t > 0.3 else (0.3 - t) * 1.2)
            d.line([0, y0 + k, S, y0 + k], fill=c)
        d.line([0, y0, S, y0], fill=INK, width=lw(4))
        # годичные трещинки
        for _ in range(5):
            x = rnd.uniform(0, S)
            y = y0 + h * rnd.uniform(0.35, 0.6)
            d.line([x, y, x + rnd.uniform(30, 90), y + rnd.uniform(-3, 3)], fill=shade(base, 0.62), width=lw(2))
        # волокна вдоль бревна и блик сверху
        for _ in range(7):
            x = rnd.uniform(-60, S)
            y = y0 + h * rnd.uniform(0.2, 0.8)
            d.line([x, y, x + rnd.uniform(80, 200), y + rnd.uniform(-2, 2)], fill=shade(base, rnd.choice([0.84, 1.08])), width=lw(1.5))
        d.line([0, y0 + h * 0.24, S, y0 + h * 0.24], fill=shade(base, 1.2), width=lw(3))
        # сучки
        for _ in range(2):
            x = rnd.uniform(30, S - 30)
            y = y0 + h * rnd.uniform(0.4, 0.65)
            r = rnd.uniform(7, 12)
            d.ellipse([x - r * 1.4, y - r, x + r * 1.4, y + r], fill=shade(base, 0.7), outline=shade(base, 0.55), width=lw(2))
            d.ellipse([x - r * 0.5, y - r * 0.35, x + r * 0.5, y + r * 0.35], fill=shade(base, 0.5))
        # пакля между брёвнами
        d.line([0, y0 + lw(4), S, y0 + lw(4)], fill=(222, 196, 140), width=lw(3))
        for k in range(0, S, 9):
            d.line([k, y0 + lw(3), k + 5, y0 + lw(6)], fill=(196, 166, 110), width=lw(1))
    return grain(im, 5, 2)


def roof_metal(base=(232, 232, 232)):
    """профнастил: светлый, красится вершиной"""
    im = canvas(base)
    d = ImageDraw.Draw(im)
    n = 5
    w = S / n
    for i in range(n):
        x0 = i * w
        for k in range(int(w)):
            t = k / w
            v = 0.82 + 0.25 * math.sin(t * math.pi)
            d.line([x0 + k, 0, x0 + k, S], fill=shade(base, v))
        d.line([x0, 0, x0, S], fill=shade(INK, 1.4), width=lw(2))
    # поперечный стык листов
    d.line([0, S * 0.5, S, S * 0.5], fill=shade(base, 0.7), width=lw(3))
    return grain(im, 3, 3)


def shingles(base=(232, 232, 232)):
    """гибкая черепица / дранка: ряды со сдвигом"""
    im = canvas(base)
    d = ImageDraw.Draw(im)
    rows = 6
    h = S / rows
    for r in range(rows):
        y0 = r * h
        cols = 5
        w = S / cols
        off = (r % 2) * w / 2
        for c in range(-1, cols + 1):
            x0 = c * w + off
            k = 0.9 + rnd.uniform(-0.06, 0.08)
            d.rounded_rectangle([x0 + 2, y0, x0 + w - 2, y0 + h * 1.02], radius=int(w * 0.22), fill=shade(base, k), outline=INK, width=lw(2.5))
            d.rectangle([x0 + 4, y0, x0 + w - 4, y0 + h * 0.25], fill=shade(base, k * 0.85))
    return grain(im, 3, 4)


def tiles_clay():
    base = (214, 92, 62)
    im = canvas(base)
    d = ImageDraw.Draw(im)
    rows, cols = 5, 4
    h, w = S / rows, S / cols
    for r in range(rows):
        for c in range(cols + 1):
            x0 = c * w + (r % 2) * w / 2 - w / 2
            y0 = r * h
            d.ellipse([x0, y0 - h * 0.2, x0 + w, y0 + h * 1.1], fill=shade(base, 1.05), outline=INK, width=lw(2.5))
            d.ellipse([x0 + w * 0.2, y0, x0 + w * 0.55, y0 + h * 0.5], fill=shade(base, 1.2))
    return grain(im, 4, 5)


def brick():
    base = (186, 84, 64)
    im = canvas((214, 206, 192))
    d = ImageDraw.Draw(im)
    rows = 8
    h = S / rows
    for r in range(rows):
        w = S / 4
        for c in range(-1, 5):
            x0 = c * w + (r % 2) * w / 2
            k = rnd.uniform(0.88, 1.1)
            d.rectangle([x0 + lw(2), r * h + lw(2), x0 + w - lw(2), (r + 1) * h - lw(2)], fill=shade(base, k))
            d.line([x0 + lw(4), r * h + lw(5), x0 + w - lw(6), r * h + lw(5)], fill=shade(base, k * 1.15), width=lw(2))
    return grain(im, 4, 6)


def stone():
    im = canvas((150, 146, 150))
    d = ImageDraw.Draw(im)
    for _ in range(26):
        cx, cy = rnd.uniform(0, S), rnd.uniform(0, S)
        r = rnd.uniform(40, 80)
        k = rnd.uniform(0.85, 1.2)
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                d.ellipse([cx - r + ox, cy - r * 0.7 + oy, cx + r + ox, cy + r * 0.7 + oy], fill=shade((176, 170, 172), k), outline=INK, width=lw(3))
    return grain(im, 5, 7)


# ------------------------------------------------------------------ окна, двери (картинки)
def window(frame=(250, 248, 240), nal=(60, 130, 210), curtain=(236, 92, 92), lit=False, flowers=False):
    """окно с резным наличником (кокошник сверху, полочка снизу), рама-крест, занавески"""
    bg = (0, 0, 0)
    im = Image.new("RGB", (S, S), frame)
    d = ImageDraw.Draw(im)
    # наличник: фон ячейки — цвет наличника
    d.rectangle([0, 0, S, S], fill=nal)
    # кокошник
    d.polygon([(S * 0.02, S * 0.2), (S * 0.5, S * 0.02), (S * 0.98, S * 0.2)], fill=shade(nal, 1.15), outline=INK)
    d.line([(S * 0.02, S * 0.2), (S * 0.5, S * 0.02), (S * 0.98, S * 0.2)], fill=INK, width=lw(4))
    for k in range(5):  # резьба: кружки
        x = S * (0.2 + k * 0.15)
        d.ellipse([x - 14, S * 0.13 - 14, x + 14, S * 0.13 + 14], fill=frame, outline=INK, width=lw(2))
    # нижняя полочка с зубчиками
    d.rectangle([S * 0.02, S * 0.86, S * 0.98, S * 0.93], fill=shade(nal, 1.15), outline=INK, width=lw(3))
    for k in range(9):
        x = S * (0.06 + k * 0.11)
        d.polygon([(x, S * 0.93), (x + S * 0.05, S * 0.93), (x + S * 0.025, S * 0.99)], fill=shade(nal, 1.15), outline=INK)
    # рама
    x0, y0, x1, y1 = S * 0.12, S * 0.24, S * 0.88, S * 0.84
    d.rectangle([x0, y0, x1, y1], fill=frame, outline=INK, width=lw(4))
    gx0, gy0, gx1, gy1 = x0 + S * 0.05, y0 + S * 0.05, x1 - S * 0.05, y1 - S * 0.05
    # стекло: сверху голубое небо, снизу темнее; или тёплый свет
    for y in range(int(gy0), int(gy1)):
        t = (y - gy0) / (gy1 - gy0)
        c = mix((255, 214, 120), (250, 170, 80), t) if lit else mix((150, 205, 245), (60, 110, 180), t)
        d.line([gx0, y, gx1, y], fill=c)
    # занавески
    cw = (gx1 - gx0) * 0.3
    for side in (0, 1):
        xa = gx0 if side == 0 else gx1 - cw
        pts = [(xa, gy0), (xa + cw, gy0)]
        if side == 0:
            pts += [(xa + cw * 0.55, gy0 + (gy1 - gy0) * 0.5), (xa + cw * 0.8, gy1), (xa, gy1)]
        else:
            pts += [(xa + cw, gy1), (xa + cw * 0.2, gy1), (xa + cw * 0.45, gy0 + (gy1 - gy0) * 0.5)]
        d.polygon(pts, fill=curtain, outline=INK)
        for k in range(1, 3):
            xx = xa + cw * k / 3
            d.line([xx, gy0, xx, gy0 + (gy1 - gy0) * 0.45], fill=shade(curtain, 0.78), width=lw(2))
    # блик
    if not lit:
        d.polygon([(gx0 + 30, gy1 - 20), (gx0 + 90, gy1 - 20), (gx1 - 40, gy0 + 20), (gx1 - 90, gy0 + 20)], fill=(205, 232, 252))
    # крестовина
    mx = (gx0 + gx1) / 2
    d.rectangle([mx - lw(5), gy0, mx + lw(5), gy1], fill=frame, outline=INK, width=lw(2))
    my = gy0 + (gy1 - gy0) * 0.36
    d.rectangle([gx0, my - lw(5), gx1, my + lw(5)], fill=frame, outline=INK, width=lw(2))
    d.rectangle([gx0, gy0, gx1, gy1], outline=INK, width=lw(3))
    if flowers:   # горшки с геранью на подоконнике
        for k in range(3):
            x = gx0 + (gx1 - gx0) * (0.2 + k * 0.3)
            d.polygon([(x - 26, gy1 - 46), (x + 26, gy1 - 46), (x + 18, gy1), (x - 18, gy1)], fill=(206, 104, 60), outline=INK)
            for j in range(5):
                a = j * 1.25
                d.ellipse([x + math.cos(a) * 18 - 13, gy1 - 70 + math.sin(a) * 12 - 13, x + math.cos(a) * 18 + 13, gy1 - 70 + math.sin(a) * 12 + 13], fill=(236, 60, 90), outline=INK)
    d.rectangle([0, 0, S - 1, S - 1], outline=INK, width=lw(3))
    return im


def attic_window():
    """круглое чердачное окошко на фронтоне (фон прозрачный не нужен: ячейка = доски фронтона)"""
    im = planks_v((236, 236, 232), 5)
    d = ImageDraw.Draw(im)
    c, r = S / 2, S * 0.36
    d.ellipse([c - r - 18, c - r - 18, c + r + 18, c + r + 18], fill=(250, 248, 240), outline=INK, width=lw(4))
    for y in range(int(c - r), int(c + r)):
        t = (y - (c - r)) / (2 * r)
        dx = math.sqrt(max(0, r * r - (y - c) ** 2))
        d.line([c - dx, y, c + dx, y], fill=mix((150, 205, 245), (60, 110, 180), t))
    d.ellipse([c - r, c - r, c + r, c + r], outline=INK, width=lw(3))
    d.rectangle([c - 8, c - r, c + 8, c + r], fill=(250, 248, 240))
    d.rectangle([c - r, c - 8, c + r, c + 8], fill=(250, 248, 240))
    return im


def door(base=(150, 92, 52), glass=False):
    im = canvas((250, 248, 240))
    d = ImageDraw.Draw(im)
    x0, y0, x1, y1 = S * 0.08, S * 0.04, S * 0.92, S
    d.rectangle([x0, y0, x1, y1], fill=base, outline=INK, width=lw(4))
    n = 5
    for k in range(1, n):
        x = x0 + (x1 - x0) * k / n
        d.line([x, y0, x, y1], fill=shade(base, 0.7), width=lw(2))
    if glass:
        d.rectangle([S * 0.25, S * 0.12, S * 0.75, S * 0.4], fill=(120, 180, 230), outline=INK, width=lw(3))
        d.line([S * 0.5, S * 0.12, S * 0.5, S * 0.4], fill=INK, width=lw(3))
    else:
        # Z-образная обвязка
        for y in (S * 0.18, S * 0.82):
            d.rectangle([x0, y - 16, x1, y + 16], fill=shade(base, 0.85), outline=INK, width=lw(2))
        d.line([x0 + 20, S * 0.8, x1 - 20, S * 0.2], fill=shade(base, 0.85), width=lw(14))
        d.line([x0 + 20, S * 0.8, x1 - 20, S * 0.2], fill=INK, width=lw(2))
    # ручка и петли
    d.ellipse([S * 0.74, S * 0.52, S * 0.84, S * 0.6], fill=(240, 200, 80), outline=INK, width=lw(2))
    for y in (S * 0.2, S * 0.78):
        d.rectangle([x0, y - 8, x0 + 60, y + 8], fill=(60, 60, 70))
    return im


def barn_door(base=(196, 54, 48)):
    """большие ворота амбара: красные доски, белая рама и крест"""
    im = planks_v(base, 7)
    d = ImageDraw.Draw(im)
    W = (250, 248, 240)
    t = S * 0.06
    d.rectangle([0, 0, S, t], fill=W, outline=INK, width=lw(3))
    d.rectangle([0, S - t, S, S], fill=W, outline=INK, width=lw(3))
    d.rectangle([0, 0, t, S], fill=W, outline=INK, width=lw(3))
    d.rectangle([S - t, 0, S, S], fill=W, outline=INK, width=lw(3))
    d.rectangle([S / 2 - t / 2, 0, S / 2 + t / 2, S], fill=W, outline=INK, width=lw(3))
    for x0 in (t, S / 2 + t / 2):
        x1 = x0 + S / 2 - t * 1.5
        d.line([x0, t, x1, S - t], fill=W, width=int(t))
        d.line([x0, S - t, x1, t], fill=W, width=int(t))
    d.rectangle([0, 0, S - 1, S - 1], outline=INK, width=lw(4))
    return im


def hayloft():
    im = barn_door()
    d = ImageDraw.Draw(im)
    # сено торчит снизу
    for k in range(40):
        x = rnd.uniform(S * 0.05, S * 0.95)
        d.line([x, S, x + rnd.uniform(-30, 30), S * rnd.uniform(0.7, 0.85)], fill=(240, 206, 96), width=lw(4))
    return im


def shed_door():
    im = planks_v((170, 120, 80), 6)
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, S - 1, S - 1], outline=INK, width=lw(5))
    d.rectangle([S * 0.46, S * 0.45, S * 0.54, S * 0.55], fill=(80, 80, 90))
    return im


def shop_window():
    im = canvas((250, 248, 240))
    d = ImageDraw.Draw(im)
    d.rectangle([S * 0.04, S * 0.06, S * 0.96, S * 0.94], fill=(250, 248, 240), outline=INK, width=lw(4))
    gx0, gy0, gx1, gy1 = S * 0.1, S * 0.12, S * 0.9, S * 0.88
    for y in range(int(gy0), int(gy1)):
        t = (y - gy0) / (gy1 - gy0)
        d.line([gx0, y, gx1, y], fill=mix((170, 215, 245), (80, 130, 190), t))
    # полки с товаром
    for k in range(3):
        y = gy0 + (gy1 - gy0) * (0.35 + k * 0.25)
        d.rectangle([gx0, y, gx1, y + 10], fill=(150, 110, 80))
        for j in range(8):
            x = gx0 + 20 + j * (gx1 - gx0 - 40) / 8
            c = [(236, 80, 80), (250, 200, 70), (90, 180, 100), (90, 140, 230)][(j + k) % 4]
            d.rectangle([x, y - 50, x + 34, y], fill=c, outline=INK, width=lw(1.5))
    d.polygon([(gx0 + 40, gy1 - 10), (gx0 + 110, gy1 - 10), (gx1 - 60, gy0 + 10), (gx1 - 130, gy0 + 10)], fill=(210, 236, 252))
    d.rectangle([gx0, gy0, gx1, gy1], outline=INK, width=lw(3))
    return im


def sign(text, bg, fg=(255, 255, 255), size=0.36, sub=None):
    im = canvas(bg)
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([lw(6), lw(6), S - lw(6), S - lw(6)], radius=lw(18), fill=bg, outline=fg, width=lw(7))
    d.rounded_rectangle([0, 0, S - 1, S - 1], radius=lw(22), outline=INK, width=lw(4))
    lines = text.split("\n")
    while True:   # подбираем размер, чтобы строка влезла
        f = ImageFont.truetype(FONT, int(S * size))
        if max(d.textlength(ln, font=f) for ln in lines) <= S * 0.84 or size < 0.06:
            break
        size *= 0.92
    total = len(lines) * S * size * 1.15
    y = S / 2 - total / 2 - (S * 0.08 if sub else 0)
    for ln in lines:
        wdt = d.textlength(ln, font=f)
        d.text((S / 2 - wdt / 2, y), ln, font=f, fill=fg, stroke_width=lw(2), stroke_fill=INK)
        y += S * size * 1.15
    if sub:
        f2 = ImageFont.truetype(FONT, int(S * 0.14))
        wdt = d.textlength(sub, font=f2)
        d.text((S / 2 - wdt / 2, y + S * 0.02), sub, font=f2, fill=fg)
    return im


def wide_sign(text, bg, fg=(255, 255, 255)):
    """вывеска 4:1 — растягивается на длинную доску; буквы рисуем сжатыми"""
    big = Image.new("RGB", (S * 4, S), bg)
    d = ImageDraw.Draw(big)
    d.rectangle([lw(8), lw(8), S * 4 - lw(8), S - lw(8)], outline=fg, width=lw(10))
    d.rectangle([0, 0, S * 4 - 1, S - 1], outline=INK, width=lw(6))
    f = ImageFont.truetype(FONT, int(S * 0.62))
    wdt = d.textlength(text, font=f)
    d.text((S * 2 - wdt / 2, S * 0.14), text, font=f, fill=fg, stroke_width=lw(4), stroke_fill=INK)
    return big.resize((S, S), Image.LANCZOS)


# ------------------------------------------------------------------ земля и природа
def grass():
    im = canvas((112, 186, 78))
    d = ImageDraw.Draw(im)
    for _ in range(60):
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        r = rnd.uniform(30, 90)
        d.ellipse([x - r, y - r * 0.6, x + r, y + r * 0.6], fill=shade((112, 186, 78), rnd.uniform(0.92, 1.08)))
    for _ in range(220):
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        d.line([x, y, x + rnd.uniform(-6, 6), y - rnd.uniform(10, 22)], fill=shade((112, 186, 78), rnd.choice([0.8, 1.15])), width=lw(2))
    g = (112, 186, 78)
    for _ in range(40):   # пучки травы веером
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        for j in range(5):
            a = -math.pi / 2 + (j - 2) * 0.32
            L = rnd.uniform(14, 24)
            d.line([x, y, x + math.cos(a) * L, y + math.sin(a) * L], fill=shade(g, 0.74), width=lw(2.2))
        for j in range(3):
            a = -math.pi / 2 + (j - 1) * 0.4
            d.line([x + 2, y, x + 2 + math.cos(a) * 12, y + math.sin(a) * 12], fill=shade(g, 1.22), width=lw(1.6))
    for _ in range(10):   # клевер
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        for j in range(3):
            a = j * 2.09
            d.ellipse([x + math.cos(a) * 6 - 6, y + math.sin(a) * 6 - 6, x + math.cos(a) * 6 + 6, y + math.sin(a) * 6 + 6], fill=shade(g, 0.86))
    for _ in range(18):   # цветочки
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        c = rnd.choice([(255, 255, 255), (250, 220, 70), (240, 120, 170), (150, 170, 250)])
        for j in range(5):
            a = j * 1.256
            d.ellipse([x + math.cos(a) * 5 - 4, y + math.sin(a) * 5 - 4, x + math.cos(a) * 5 + 4, y + math.sin(a) * 5 + 4], fill=c)
        d.ellipse([x - 3, y - 3, x + 3, y + 3], fill=(250, 200, 60))
    return _tileable(im)


def _tileable(im):
    """сглаживаем шов: смешиваем со сдвигом на полячейки по краям"""
    sh = im.transform(im.size, Image.AFFINE, (1, 0, S // 2, 0, 1, S // 2), resample=Image.NEAREST)
    sh = Image.fromarray(__import__("numpy").roll(__import__("numpy").asarray(im), (S // 2, S // 2), (0, 1)))
    mask = Image.new("L", im.size, 0)
    md = ImageDraw.Draw(mask)
    for i in range(S // 2):
        v = int(255 * max(0.0, 1.0 - i / (S * 0.18)))
        md.rectangle([i, i, S - 1 - i, S - 1 - i], outline=v)
    return Image.composite(sh, im, mask)


def dirt(base=(196, 156, 108)):
    im = canvas(base)
    d = ImageDraw.Draw(im)
    for _ in range(90):
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        r = rnd.uniform(4, 14)
        d.ellipse([x - r, y - r * 0.7, x + r, y + r * 0.7], fill=shade(base, rnd.choice([0.8, 0.88, 1.12])))
    for _ in range(22):
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        r = rnd.uniform(5, 10)
        d.ellipse([x - r, y - r * 0.75, x + r, y + r * 0.75], fill=rnd.choice([(190, 184, 172), (168, 160, 150), (210, 200, 186)]), outline=shade(base, 0.62), width=lw(1.5))
        d.ellipse([x - r * 0.5, y - r * 0.6, x, y - r * 0.1], fill=(232, 226, 214))
    for _ in range(6):
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        pts = [(x, y)]
        for k in range(4):
            x += rnd.uniform(-22, 22); y += rnd.uniform(-22, 22); pts.append((x, y))
        d.line(pts, fill=shade(base, 0.74), width=lw(1.5))
    return _tileable(grain(im, 6, 11))


def gravel():
    im = canvas((176, 170, 160))
    d = ImageDraw.Draw(im)
    for _ in range(500):
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        r = rnd.uniform(4, 10)
        d.ellipse([x - r, y - r, x + r, y + r], fill=shade((176, 170, 160), rnd.uniform(0.75, 1.2)))
    return _tileable(im)


def soil_rows(plant=None):
    """пашня: борозды поперёк ячейки; plant — ряды капусты/зелени"""
    base = (128, 88, 60)
    im = canvas(base)
    d = ImageDraw.Draw(im)
    n = 6
    h = S / n
    for i in range(n):
        y0 = i * h
        d.rectangle([0, y0, S, y0 + h * 0.45], fill=shade(base, 1.18))
        d.line([0, y0 + h * 0.45, S, y0 + h * 0.45], fill=shade(base, 0.7), width=lw(2))
        if plant:
            for k in range(6):
                x = (k + 0.5 + (i % 2) * 0.5) * S / 6
                cx, cy = x, y0 + h * 0.3
                r = h * 0.36
                d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=plant, outline=INK, width=lw(2))
                d.ellipse([cx - r * 0.5, cy - r * 0.6, cx + r * 0.3, cy], fill=shade(plant, 1.2))
    return grain(im, 4, 12)


def wheat():
    base = (232, 190, 84)
    im = canvas(shade(base, 0.86))
    d = ImageDraw.Draw(im)
    for _ in range(420):
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        L = rnd.uniform(20, 40)
        c = shade(base, rnd.uniform(0.9, 1.15))
        d.line([x, y, x + rnd.uniform(-4, 4), y - L], fill=c, width=lw(2))
        d.ellipse([x - 5, y - L - 10, x + 5, y - L + 6], fill=shade(c, 1.08))
    return _tileable(im)


def flowers():
    im = canvas((96, 150, 64))
    d = ImageDraw.Draw(im)
    for _ in range(70):
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        c = rnd.choice([(240, 70, 90), (250, 210, 60), (250, 250, 250), (170, 100, 220), (250, 140, 60)])
        for j in range(5):
            a = j * 1.256
            d.ellipse([x + math.cos(a) * 9 - 8, y + math.sin(a) * 9 - 8, x + math.cos(a) * 9 + 8, y + math.sin(a) * 9 + 8], fill=c)
        d.ellipse([x - 5, y - 5, x + 5, y + 5], fill=(250, 220, 80))
    return _tileable(im)


def sand(base=(240, 218, 160), shells=True):
    im = canvas(base)
    d = ImageDraw.Draw(im)
    for _ in range(26):   # рябь от ветра
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        w = rnd.uniform(50, 110)
        d.arc([x - w, y - 14, x + w, y + 14], 200, 330, fill=shade(base, 0.86), width=lw(2))
    for _ in range(260):
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        r = rnd.uniform(1.5, 3.5)
        d.ellipse([x - r, y - r, x + r, y + r], fill=shade(base, rnd.choice([0.8, 0.9, 1.08])))
    if shells:
        for _ in range(5):
            x, y = rnd.uniform(20, S - 20), rnd.uniform(20, S - 20)
            d.pieslice([x - 9, y - 9, x + 9, y + 9], 180, 360, fill=(252, 236, 224), outline=(214, 170, 150), width=lw(1.5))
    return _tileable(grain(im, 5, 13))


def straw():
    base = (238, 202, 100)
    im = canvas(base)
    d = ImageDraw.Draw(im)
    for _ in range(600):
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        a = rnd.uniform(-0.5, 0.5)
        L = rnd.uniform(20, 50)
        d.line([x, y, x + math.cos(a) * L, y + math.sin(a) * L], fill=shade(base, rnd.uniform(0.78, 1.15)), width=lw(1.6))
    return _tileable(im)


def bale_end():
    base = (238, 202, 100)
    im = canvas(base)
    d = ImageDraw.Draw(im)
    c = S / 2
    for k in range(60):
        r = S * 0.48 * (1 - k / 60)
        d.ellipse([c - r, c - r, c + r, c + r], outline=shade(base, 0.8 if k % 2 else 1.08), width=lw(3))
    d.ellipse([c - S * 0.48, c - S * 0.48, c + S * 0.48, c + S * 0.48], outline=INK, width=lw(4))
    return im


def cow_hide():
    im = canvas((250, 248, 244))
    d = ImageDraw.Draw(im)
    for _ in range(7):
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        pts = []
        for j in range(10):
            a = j * math.tau / 10
            r = rnd.uniform(40, 90)
            pts.append((x + math.cos(a) * r, y + math.sin(a) * r * 0.8))
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                d.polygon([(p[0] + ox, p[1] + oy) for p in pts], fill=(44, 36, 40))
    return im


def wool():
    base = (248, 244, 232)
    im = canvas(shade(base, 0.9))
    d = ImageDraw.Draw(im)
    for _ in range(160):
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        r = rnd.uniform(16, 30)
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                d.ellipse([x - r + ox, y - r + oy, x + r + ox, y + r + oy], fill=shade(base, rnd.uniform(0.95, 1.03)), outline=shade(base, 0.78), width=lw(2))
    return im


def water():
    im = canvas((70, 160, 220))
    d = ImageDraw.Draw(im)
    for _ in range(40):
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        d.arc([x - 40, y - 12, x + 40, y + 12], 200, 340, fill=(200, 236, 255), width=lw(3))
    return _tileable(im)


def corrugated():
    return roof_metal((226, 230, 236)).transpose(Image.ROTATE_90)


def wood_dark():
    return planks_h((150, 104, 66), 4)


def asphalt():
    base = (86, 95, 118)   # как городской асфальт: дорога из города через мост в деревню одного цвета
    im = canvas(base)
    d = ImageDraw.Draw(im)
    for _ in range(3):   # заплатки
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        w, h = rnd.uniform(60, 130), rnd.uniform(40, 90)
        d.rectangle([x, y, x + w, y + h], fill=shade(base, 0.9))
    for _ in range(700):  # щебёнка
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        r = rnd.uniform(1.2, 3.2)
        d.ellipse([x - r, y - r, x + r, y + r], fill=shade(base, rnd.choice([0.78, 0.86, 1.15, 1.25])))
    for _ in range(3):   # трещинки
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        pts = [(x, y)]
        for k in range(5):
            x += rnd.uniform(-26, 26); y += rnd.uniform(-26, 26); pts.append((x, y))
        d.line(pts, fill=shade(base, 0.7), width=lw(1.3))
    return _tileable(grain(im, 5, 17))


def concrete():
    """бетон моста: панели со швами, отверстия от стяжек, лёгкие подтёки"""
    base = (226, 224, 218)
    im = canvas(base)
    d = ImageDraw.Draw(im)
    lr = random.Random(433)   # своя случайность: остальные ячейки атласа не меняются
    # мягкие пятна заливки (крупные, едва заметные — без «пузырей»)
    blot = Image.new("L", (S, S), 0)
    bd = ImageDraw.Draw(blot)
    for _ in range(40):
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        r = rnd.uniform(20, 60)
        k = rnd.uniform(0.95, 1.03)
        bd.ellipse([x - r * 1.6, y - r, x + r * 1.6, y + r], fill=int(lr.uniform(10, 40)))
    blot = blot.filter(ImageFilter.GaussianBlur(S * 0.04))
    im = Image.composite(Image.new("RGB", (S, S), shade(base, 0.94)), im, blot)
    d = ImageDraw.Draw(im)
    # поры и мелкие раковины
    for _ in range(int(S * S / 900)):
        x, y = lr.uniform(0, S), lr.uniform(0, S)
        r = lr.uniform(0.8, 2.2) * S / 512
        d.ellipse([x - r, y - r, x + r, y + r], fill=shade(base, lr.uniform(0.78, 0.9)))
    # подтёки: от верхнего шва вниз, к концу бледнеют
    for _ in range(5):
        x = rnd.uniform(0, S)
        w = rnd.uniform(6, 14)
        L = rnd.uniform(40, 120)
        for t in range(int(L)):
            k = 0.93 + 0.07 * (t / L)
            ww = w * (1.0 - 0.6 * t / L)
            d.line([x + (w - ww) / 2, t, x + (w + ww) / 2, t], fill=shade(base, k))
    d.line([0, 0, S, 0], fill=shade(base, 0.72), width=lw(3))
    d.line([0, 0, 0, S], fill=shade(base, 0.72), width=lw(3))
    d.line([S / 2, 0, S / 2, S], fill=shade(base, 0.82), width=lw(2))
    for x in (S * 0.25, S * 0.75):
        for y in (S * 0.25, S * 0.75):
            d.ellipse([x - 6, y - 6, x + 6, y + 6], fill=shade(base, 0.7))
    return grain(im, 5, 21)


def paving():
    """тротуарная плитка «кирпичик» вразбежку, тёплая"""
    base = (222, 206, 184)
    im = canvas(shade(base, 0.7))
    d = ImageDraw.Draw(im)
    rows, cols = 8, 4
    h, w = S / rows, S / cols
    for r in range(rows):
        off = (r % 2) * w / 2
        for c in range(-1, cols + 1):
            x0 = c * w + off
            k = rnd.uniform(0.92, 1.06)
            if rnd.random() < 0.12:
                k *= 0.88
            d.rounded_rectangle([x0 + 3, r * h + 3, x0 + w - 3, r * h + h - 3], radius=6, fill=shade(base, k))
            d.line([x0 + 6, r * h + 6, x0 + w - 8, r * h + 6], fill=shade(base, k * 1.08), width=lw(2))
    return grain(im, 4, 22)


def metal():
    """крашеный металл (ограждение, перила): мягкий блик полосой"""
    base = (236, 238, 242)
    im = canvas(base)
    d = ImageDraw.Draw(im)
    for k in range(S):
        t = k / S
        v = 0.86 + 0.22 * math.exp(-((t - 0.3) ** 2) / 0.01)
        d.line([0, k, S, k], fill=shade(base, v))
    for x in range(0, S, S // 4):
        d.ellipse([x + 10, S * 0.5 - 6, x + 22, S * 0.5 + 6], fill=shade(base, 0.62))
    return im


def fascia():
    """облицовка края моста: синие панели с заклёпками"""
    base = (236, 240, 246)
    im = canvas(base)
    d = ImageDraw.Draw(im)
    w = S / 2
    for i in range(2):
        x0 = i * w
        d.rectangle([x0, 0, x0 + w, S], fill=shade(base, 0.96 + 0.04 * i))
        d.line([x0, 0, x0, S], fill=INK, width=lw(3))
        for y in (S * 0.12, S * 0.88):
            for x in (x0 + 18, x0 + w - 18):
                d.ellipse([x - 6, y - 6, x + 6, y + 6], fill=shade(base, 0.7))
    d.rectangle([0, S * 0.42, S, S * 0.5], fill=shade(base, 1.06))
    return grain(im, 3, 23)


def meadow():
    """луг: трава гуще, с ромашками и колокольчиками"""
    im = grass()
    d = ImageDraw.Draw(im)
    for _ in range(45):
        x, y = rnd.uniform(14, S - 14), rnd.uniform(14, S - 14)
        c = rnd.choice([(255, 255, 255), (255, 255, 255), (150, 150, 250), (250, 220, 70)])
        for j in range(6):
            a = j * 1.047
            d.ellipse([x + math.cos(a) * 6 - 5, y + math.sin(a) * 6 - 5, x + math.cos(a) * 6 + 5, y + math.sin(a) * 6 + 5], fill=c)
        d.ellipse([x - 4, y - 4, x + 4, y + 4], fill=(250, 196, 50))
    return im


def dirt_road():
    """грунтовка с колеями вдоль (по V) и травой посередине"""
    im = dirt((206, 168, 118))
    d = ImageDraw.Draw(im)
    for cx in (S * 0.22, S * 0.78):
        d.rectangle([cx - S * 0.09, 0, cx + S * 0.09, S], fill=(184, 146, 100))
        for y in range(0, S, 14):
            d.line([cx - S * 0.07, y, cx + S * 0.07, y + 4], fill=(168, 132, 90), width=lw(1.5))
    for _ in range(70):
        x = S * 0.5 + rnd.uniform(-S * 0.08, S * 0.08)
        y = rnd.uniform(0, S)
        d.line([x, y, x + rnd.uniform(-5, 5), y - rnd.uniform(8, 18)], fill=rnd.choice([(108, 170, 70), (130, 192, 86)]), width=lw(2))
    return im


def pebbles():
    """мокрый песок с галькой у воды"""
    im = sand((214, 194, 150), shells=False)
    d = ImageDraw.Draw(im)
    for _ in range(80):
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        r = rnd.uniform(5, 12)
        c = rnd.choice([(170, 170, 176), (196, 190, 180), (150, 140, 132), (210, 206, 198)])
        d.ellipse([x - r, y - r * 0.7, x + r, y + r * 0.7], fill=c, outline=shade(c, 0.7), width=lw(1.5))
        d.ellipse([x - r * 0.5, y - r * 0.5, x, y - r * 0.1], fill=shade(c, 1.15))
    return im


def bark():
    base = (120, 82, 56)
    im = canvas(base)
    d = ImageDraw.Draw(im)
    for _ in range(40):
        x = rnd.uniform(0, S)
        d.line([x, 0, x + rnd.uniform(-20, 20), S], fill=shade(base, rnd.choice([0.7, 1.2])), width=lw(3))
    return im


def birch():
    im = canvas((246, 244, 238))
    d = ImageDraw.Draw(im)
    for _ in range(16):
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        w = rnd.uniform(30, 90)
        d.rounded_rectangle([x, y, x + w, y + rnd.uniform(8, 18)], radius=6, fill=(46, 40, 44))
        d.rounded_rectangle([x - S, y, x + w - S, y + 14], radius=6, fill=(46, 40, 44))
    return im


def leaves(apples=False):
    base = (236, 240, 232)   # красится вершиной
    im = canvas(shade(base, 0.86))
    d = ImageDraw.Draw(im)
    for _ in range(120):
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        r = rnd.uniform(26, 46)
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                d.ellipse([x - r + ox, y - r * 0.8 + oy, x + r + ox, y + r * 0.8 + oy], fill=shade(base, rnd.uniform(0.86, 1.04)), outline=shade(base, 0.7), width=lw(2))
    if apples:
        for _ in range(26):
            x, y = rnd.uniform(20, S - 20), rnd.uniform(20, S - 20)
            d.ellipse([x - 16, y - 16, x + 16, y + 16], fill=(230, 50, 50), outline=INK, width=lw(2))
            d.ellipse([x - 9, y - 10, x - 2, y - 3], fill=(255, 170, 160))
    return im


def white():
    return Image.new("RGB", (S, S), (255, 255, 255))


def tractor_side():
    """логотип/полосы трактора не нужны — ячейка «металл с бликом»"""
    im = canvas((240, 240, 240))
    d = ImageDraw.Draw(im)
    d.rectangle([0, S * 0.1, S, S * 0.2], fill=(255, 255, 255))
    return im


CELLS = [
    # 0..7
    white(), logs(), planks_h(), planks_v(), roof_metal(), shingles(), tiles_clay(), brick(),
    # 8..15
    stone(), window(), window(nal=(250, 248, 240), frame=(250, 248, 240), curtain=(250, 190, 70), lit=True, flowers=True),
    attic_window(), door(), door((70, 120, 170), glass=True), barn_door(), hayloft(),
    # 16..23
    grass(), dirt(), gravel(), soil_rows(), soil_rows((98, 180, 80)), wheat(), flowers(), sand(),
    # 24..31
    straw(), bale_end(), cow_hide(), wool(), water(), corrugated(), shed_door(), wide_sign("МАГАЗИН", (60, 120, 200)),
    # 32..39
    wide_sign("ФЕРМА", (176, 60, 48)), sign("Солнечная", (40, 110, 200), size=0.3, sub="деревня  →"), wood_dark(), asphalt(), bark(), birch(), leaves(), leaves(True),
    # 40..42
    shop_window(), window(nal=(70, 150, 90), curtain=(250, 250, 250)), sign("А\nОСТАНОВКА", (250, 250, 250), (40, 110, 200), size=0.3),
    # 43..49
    concrete(), paving(), metal(), fascia(), meadow(), dirt_road(), pebbles(),
]


def opg_window(bars=False):
    """окно базы снаружи: белая рама, стекло с отражением неба, жалюзи до половины, по желанию решётка"""
    im = canvas((246, 244, 238))
    d = ImageDraw.Draw(im)
    x0, y0, x1, y1 = S * 0.05, S * 0.04, S * 0.95, S * 0.9
    d.rectangle([x0, y0, x1, y1], fill=(246, 244, 238), outline=INK, width=lw(4))
    gx0, gy0, gx1, gy1 = x0 + S * 0.05, y0 + S * 0.05, x1 - S * 0.05, y1 - S * 0.04
    for y in range(int(gy0), int(gy1)):
        t = (y - gy0) / (gy1 - gy0)
        d.line([gx0, y, gx1, y], fill=mix((150, 205, 245), (52, 88, 140), t))
    for k in range(12):   # жалюзи
        y = gy0 + k * 15
        d.rectangle([gx0, y, gx1, y + 12], fill=(232, 228, 214), outline=(180, 176, 166))
    d.polygon([(gx0 + 30, gy1 - 10), (gx0 + 90, gy1 - 10), (gx1 - 50, gy0 + 190), (gx1 - 110, gy0 + 190)], fill=(196, 226, 250))
    mx = (gx0 + gx1) / 2
    d.rectangle([mx - lw(5), gy0, mx + lw(5), gy1], fill=(246, 244, 238), outline=INK, width=lw(2))
    d.rectangle([gx0, gy0, gx1, gy1], outline=INK, width=lw(3))
    d.rectangle([x0 - 6, y1, x1 + 6, S * 0.97], fill=(220, 220, 224), outline=INK, width=lw(3))   # отлив
    if bars:
        for k in range(1, 6):
            x = x0 + (x1 - x0) * k / 6
            d.rectangle([x - 7, y0, x + 7, y1], fill=(60, 60, 70), outline=INK)
        for y in (S * 0.3, S * 0.62):
            d.rectangle([x0, y - 7, x1, y + 7], fill=(60, 60, 70), outline=INK)
    return im


def opg_sign():
    """вывеска 4:1 «СЕВЕРНЫЕ»: бордовая, золотые буквы, подобранный размер"""
    W, H = S * 4, S
    big = Image.new("RGB", (W, H), (70, 22, 30))
    d = ImageDraw.Draw(big)
    d.rectangle([lw(10), lw(10), W - lw(10), H - lw(10)], outline=(236, 190, 70), width=lw(10))
    d.rectangle([0, 0, W - 1, H - 1], outline=INK, width=lw(6))
    size = 0.7
    while True:
        f = ImageFont.truetype(FONT, int(H * size))
        if d.textlength("СЕВЕРНЫЕ", font=f) < W * 0.76:
            break
        size *= 0.94
    w = d.textlength("СЕВЕРНЫЕ", font=f)
    d.text((W / 2 - w / 2, H / 2 - H * size * 0.62), "СЕВЕРНЫЕ", font=f, fill=(255, 226, 130), stroke_width=lw(4), stroke_fill=INK)
    for x in (W * 0.035, W * 0.965):
        d.regular_polygon((x, H / 2, H * 0.16), 5, fill=(236, 190, 70), outline=INK)
    return big.resize((S, S), Image.LANCZOS)


def opg_cells():
    """50..54 — база ОПГ «Северные»: окно, окно с решёткой, железная дверь, герб, вывеска.
    Дверь и герб — общие с атласом интерьеров (tools/make_interior_atlas.py): снаружи и внутри одно и то же."""
    import make_interior_atlas as mi
    return [opg_window(), opg_window(True), mi.door_steel(), mi.emblem(), opg_sign()]


# ------------------------------------------------------------------ трасса М-1 (scripts/world/highway.gd)
HW_GREEN = (28, 128, 74)
HW_BLUE = (36, 96, 196)


def _fit(d, text, wmax, size, ref):
    while True:
        f = ImageFont.truetype(FONT, int(ref * size))
        if d.textlength(text, font=f) <= wmax or size < 0.05:
            return f
        size *= 0.94


def _arrow_up(d, cx, top, h, w, col):
    """стрелка вверх: древко + наконечник"""
    d.rectangle([cx - w * 0.16, top + h * 0.42, cx + w * 0.16, top + h], fill=col)
    d.polygon([(cx, top), (cx + w * 0.5, top + h * 0.48), (cx - w * 0.5, top + h * 0.48)], fill=col)


def hw_direction(title, sub):
    """указатель 2:1: зелёный щит, белая кайма, щиток «М-1», стрелка вверх, название и подпись"""
    W, H = S * 2, S
    im = Image.new("RGB", (W, H), HW_GREEN)
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([lw(10), lw(10), W - lw(10), H - lw(10)], radius=lw(26), outline=(250, 250, 250), width=lw(9))
    d.rectangle([0, 0, W - 1, H - 1], outline=INK, width=lw(6))
    # щиток трассы
    bx, by, bw, bh = lw(44), lw(40), H * 0.42, H * 0.24
    d.rounded_rectangle([bx, by, bx + bw, by + bh], radius=lw(10), fill=(220, 50, 50), outline=(250, 250, 250), width=lw(4))
    f = _fit(d, "М-1", bw * 0.8, 0.2, H)
    tw = d.textlength("М-1", font=f)
    d.text((bx + bw / 2 - tw / 2, by + bh * 0.12), "М-1", font=f, fill=(255, 255, 255))
    # стрелка
    _arrow_up(d, W * 0.86, H * 0.18, H * 0.64, H * 0.34, (250, 250, 250))
    f = _fit(d, title, W * 0.66, 0.26, H)
    tw = d.textlength(title, font=f)
    d.text((W * 0.43 - tw / 2, H * 0.36), title, font=f, fill=(255, 255, 255), stroke_width=lw(2), stroke_fill=INK)
    f2 = _fit(d, sub, W * 0.62, 0.13, H)
    tw = d.textlength(sub, font=f2)
    d.text((W * 0.43 - tw / 2, H * 0.68), sub, font=f2, fill=(230, 245, 232))
    return im.resize((S, S), Image.LANCZOS)


def hw_chevron():
    """знак «поворот»: жёлто-чёрные стрелки вправо"""
    im = canvas((250, 208, 40))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, S - 1, S - 1], outline=INK, width=lw(10))
    for k in range(2):
        x0 = S * (0.18 + k * 0.32)
        d.polygon([(x0, S * 0.12), (x0 + S * 0.22, S * 0.12), (x0 + S * 0.48, S * 0.5),
                   (x0 + S * 0.22, S * 0.88), (x0, S * 0.88), (x0 + S * 0.26, S * 0.5)], fill=(30, 26, 36))
    return im


def hw_route():
    """синий знак трассы «М-1»"""
    im = canvas(HW_BLUE)
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([lw(10), lw(10), S - lw(10), S - lw(10)], radius=lw(30), outline=(250, 250, 250), width=lw(10))
    d.rectangle([0, 0, S - 1, S - 1], outline=INK, width=lw(6))
    f = _fit(d, "М-1", S * 0.8, 0.42, S)
    tw = d.textlength("М-1", font=f)
    d.text((S / 2 - tw / 2, S * 0.16), "М-1", font=f, fill=(255, 255, 255), stroke_width=lw(3), stroke_fill=INK)
    f2 = _fit(d, "ТРАССА", S * 0.7, 0.16, S)
    tw = d.textlength("ТРАССА", font=f2)
    d.text((S / 2 - tw / 2, S * 0.66), "ТРАССА", font=f2, fill=(235, 240, 255))
    return im


def hw_dps():
    """вывеска поста ДПС: белая с синей полосой"""
    W, H = S * 2, S
    im = Image.new("RGB", (W, H), (250, 250, 250))
    d = ImageDraw.Draw(im)
    d.rectangle([0, H * 0.62, W, H * 0.8], fill=HW_BLUE)
    d.rectangle([0, 0, W - 1, H - 1], outline=INK, width=lw(8))
    f = _fit(d, "ДПС", W * 0.6, 0.5, H)
    tw = d.textlength("ДПС", font=f)
    d.text((W / 2 - tw / 2, H * 0.05), "ДПС", font=f, fill=HW_BLUE, stroke_width=lw(3), stroke_fill=INK)
    return im.resize((S, S), Image.LANCZOS)


def hw_cells():
    """55..59 — трасса: указатели «Остров» и «Мульти Сити», шеврон, знак М-1, вывеска ДПС"""
    return [hw_direction("ОСТРОВ", "д. Солнечная · база ОПГ"), hw_direction("МУЛЬТИ СИТИ", "центр · порт · пляж"),
            hw_chevron(), hw_route(), hw_dps()]


def main():
    atlas = Image.new("RGB", (N * CELL, N * CELL), (255, 0, 255))
    for i, im in enumerate(CELLS + opg_cells() + hw_cells()):
        im = im.resize((IN, IN), Image.LANCZOS)
        cx, cy = (i % N) * CELL, (i // N) * CELL
        # поля: растягиваем края, чтобы мипмапы не тянули соседей
        padded = Image.new("RGB", (CELL, CELL))
        padded.paste(im.resize((CELL, CELL), Image.NEAREST), (0, 0))
        padded.paste(im, (PAD, PAD))
        # края — повтор крайних пикселей (для тайлов — с противоположной стороны)
        top = im.crop((0, IN - PAD, IN, IN)); bot = im.crop((0, 0, IN, PAD))
        lef = im.crop((IN - PAD, 0, IN, IN)); rig = im.crop((0, 0, PAD, IN))
        padded.paste(top, (PAD, 0)); padded.paste(bot, (PAD, PAD + IN))
        padded.paste(lef, (0, PAD)); padded.paste(rig, (PAD + IN, PAD))
        atlas.paste(padded, (cx, cy))
    atlas.save("assets/textures/village_atlas.png")
    print("ячеек:", len(CELLS) + 10)


if __name__ == "__main__":
    main()
