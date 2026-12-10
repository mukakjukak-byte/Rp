#!/usr/bin/env python3
"""Атлас интерьеров: assets/textures/interior_atlas.png (2048x2048, сетка 8x8 ячеек по 256 px).

Тот же мультяшный стиль, что у города и деревни (tools/make_village_atlas.py): плоские цвета,
лёгкий градиент, тёмная обводка INK. Ячейки «под покраску» светлые — цвет даёт вершина.
Картинки (окна, двери, картины, экраны) — UV 0..1, остальное тайлится (interior.gdshader).
Номер ячейки = row * 8 + col; список — CELLS внизу (он же в scripts/world/gang_hq.gd).
Запуск: python3 tools/make_interior_atlas.py
"""
import math, random, sys, os
sys.path.insert(0, os.path.dirname(__file__))
from PIL import Image, ImageDraw, ImageFont
from make_village_atlas import (S, SS, INK, FONT, N, CELL, PAD, IN, canvas, shade, mix, grain, lw,
                                planks_h, brick, concrete, metal, sign)

rnd = random.Random(11)
GOLD = (236, 190, 70)
GOLD_D = (176, 128, 40)
FONT_R = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"


def font(k, bold=True):
    return ImageFont.truetype(FONT if bold else FONT_R, int(S * k))


def text_c(d, x, y, t, f, fill, stroke=0, sf=INK):
    w = d.textlength(t, font=f)
    d.text((x - w / 2, y), t, font=f, fill=fill, stroke_width=stroke, stroke_fill=sf)


def gradient(d, box, c0, c1):
    x0, y0, x1, y1 = [int(v) for v in box]
    for y in range(y0, y1):
        d.line([x0, y, x1, y], fill=mix(c0, c1, (y - y0) / max(1, y1 - y0)))


def frame(d, box, col=GOLD, w=26):
    """золочёная рама картины"""
    x0, y0, x1, y1 = box
    d.rectangle([x0, y0, x1, y1], fill=col, outline=INK, width=lw(4))
    d.rectangle([x0 + w * 0.35, y0 + w * 0.35, x1 - w * 0.35, y1 - w * 0.35], outline=shade(col, 1.18), width=lw(3))
    d.rectangle([x0 + w, y0 + w, x1 - w, y1 - w], outline=INK, width=lw(4))
    return (x0 + w, y0 + w, x1 - w, y1 - w)


def white():
    return Image.new("RGB", (S, S), (255, 255, 255))


# ------------------------------------------------------------------ полы, стены, потолок
def parquet():
    """паркет «ёлочкой», тёплый дуб"""
    im = canvas((196, 132, 78))
    d = ImageDraw.Draw(im)
    tones = [(214, 150, 92), (200, 136, 80), (188, 124, 70), (222, 160, 100)]
    n = 8
    u = S / n
    for r in range(n):
        for c in range(n):
            x0, y0 = c * u, r * u
            col = tones[(r * 5 + c * 3) % 4]
            if (r + c) % 2 == 0:   # горизонтальные планки
                for k in range(3):
                    cc = shade(col, 0.94 + 0.05 * k)
                    d.rectangle([x0, y0 + k * u / 3, x0 + u, y0 + (k + 1) * u / 3], fill=cc, outline=shade(col, 0.6), width=lw(1.5))
            else:                  # вертикальные
                for k in range(3):
                    cc = shade(col, 0.96 + 0.04 * k)
                    d.rectangle([x0 + k * u / 3, y0, x0 + (k + 1) * u / 3, y0 + u], fill=cc, outline=shade(col, 0.6), width=lw(1.5))
            # прожилки
            for _ in range(2):
                xx, yy = x0 + rnd.uniform(4, u - 20), y0 + rnd.uniform(4, u - 4)
                d.line([xx, yy, xx + rnd.uniform(8, 18), yy + rnd.uniform(-2, 2)], fill=shade(col, 0.82), width=lw(1))
    return grain(im, 4, 21)


def checker(a=(246, 236, 214), b=(150, 52, 52)):
    """кухонная плитка шашечкой"""
    im = canvas(a)
    d = ImageDraw.Draw(im)
    n = 4
    u = S / n
    for r in range(n):
        for c in range(n):
            col = a if (r + c) % 2 == 0 else b
            d.rectangle([c * u, r * u, (c + 1) * u, (r + 1) * u], fill=col, outline=shade(a, 0.72), width=lw(2))
            d.line([c * u + 10, r * u + 10, c * u + u * 0.4, r * u + 10], fill=shade(col, 1.12), width=lw(3))
    return grain(im, 3, 22)


def damask(base=(236, 236, 230)):
    """обои с вензелями (светлые, цвет — вершиной)"""
    im = canvas(base)
    d = ImageDraw.Draw(im)
    pat = shade(base, 0.84)
    # вертикальные полосы
    for k in range(4):
        x = k * S / 4
        d.rectangle([x, 0, x + S * 0.02, S], fill=shade(base, 0.9))
    for r in range(2):
        for c in range(2):
            cx = (c + 0.5 + (0.5 if r else 0)) * S / 2 % S
            cy = (r + 0.5) * S / 2
            for ox in (-S, 0, S):
                x = cx + ox
                # ромб-вензель: лепестки
                d.ellipse([x - 28, cy - 70, x + 28, cy - 8], fill=pat)
                d.ellipse([x - 28, cy + 8, x + 28, cy + 70], fill=pat)
                d.ellipse([x - 70, cy - 22, x - 10, cy + 22], fill=pat)
                d.ellipse([x + 10, cy - 22, x + 70, cy + 22], fill=pat)
                d.ellipse([x - 16, cy - 16, x + 16, cy + 16], fill=shade(base, 0.76))
                d.arc([x - 96, cy - 96, x + 96, cy + 96], 200, 340, fill=pat, width=lw(4))
                d.arc([x - 96, cy - 96, x + 96, cy + 96], 20, 160, fill=pat, width=lw(4))
    return grain(im, 3, 23)


def wood_panel(base=(150, 92, 56)):
    """деревянные стеновые панели (филёнки), тёмный орех"""
    im = canvas(base)
    d = ImageDraw.Draw(im)
    for c in range(2):
        x0 = c * S / 2
        d.rectangle([x0, 0, x0 + S / 2, S], fill=base, outline=INK, width=lw(2))
        bx0, by0, bx1, by1 = x0 + S * 0.07, S * 0.08, x0 + S / 2 - S * 0.07, S * 0.92
        d.rectangle([bx0, by0, bx1, by1], fill=shade(base, 0.86), outline=INK, width=lw(2.5))
        d.line([bx0 + 6, by0 + 6, bx1 - 6, by0 + 6], fill=shade(base, 0.62), width=lw(3))
        d.line([bx0 + 6, by0 + 6, bx0 + 6, by1 - 6], fill=shade(base, 0.62), width=lw(3))
        d.line([bx0 + 6, by1 - 6, bx1 - 6, by1 - 6], fill=shade(base, 1.18), width=lw(3))
        d.line([bx1 - 6, by0 + 6, bx1 - 6, by1 - 6], fill=shade(base, 1.18), width=lw(3))
        for _ in range(6):
            xx = rnd.uniform(bx0 + 20, bx1 - 20)
            yy = rnd.uniform(by0 + 30, by1 - 120)
            d.line([xx, yy, xx + rnd.uniform(-6, 6), yy + rnd.uniform(60, 130)], fill=shade(base, 0.78), width=lw(1.5))
    return grain(im, 4, 24)


def leather(base=(238, 236, 232)):
    """стёганая кожа «честерфилд» (светлая — цвет вершиной)"""
    im = canvas(base)
    d = ImageDraw.Draw(im)
    n = 4
    u = S / n
    for r in range(n + 1):
        for c in range(n + 1):
            cx = c * u + (u / 2 if r % 2 else 0)
            cy = r * u
            for ox in (-S, 0, S):
                x = cx + ox
                # подушечка-ромб
                d.polygon([(x, cy - u * 0.5), (x + u * 0.5, cy), (x, cy + u * 0.5), (x - u * 0.5, cy)], fill=base, outline=shade(base, 0.7))
                d.ellipse([x - u * 0.28, cy - u * 0.32, x + u * 0.08, cy - u * 0.02], fill=shade(base, 1.08))
    for r in range(n + 1):
        for c in range(n + 1):
            cx = c * u + (u / 2 if r % 2 else 0)
            cy = r * u
            for ox in (-S, 0, S):
                x = cx + ox
                d.ellipse([x - 9, cy - u * 0.5 - 9, x + 9, cy - u * 0.5 + 9], fill=shade(base, 0.55))
    return grain(im, 3, 25)


def fabric(base=(236, 234, 230)):
    """ткань / велюр (светлая)"""
    im = canvas(base)
    d = ImageDraw.Draw(im)
    for y in range(0, S, 6):
        d.line([0, y, S, y], fill=shade(base, 0.96 if (y // 6) % 2 else 1.0), width=3)
    for x in range(0, S, 6):
        d.line([x, 0, x, S], fill=shade(base, 0.97), width=1)
    return grain(im, 5, 26)


def wood_grain(base=(236, 232, 226)):
    """древесина мебели (светлая — цвет вершиной)"""
    im = canvas(base)
    d = ImageDraw.Draw(im)
    for k in range(22):
        y = rnd.uniform(0, S)
        amp = rnd.uniform(4, 14)
        ph = rnd.uniform(0, 6)
        pts = [(x, y + amp * math.sin(x / S * TAU_ * 2 + ph)) for x in range(0, S + 8, 8)]
        d.line(pts, fill=shade(base, rnd.uniform(0.8, 0.9)), width=lw(rnd.uniform(1, 2.5)))
        d.line([(p[0], p[1] - S) for p in pts], fill=shade(base, 0.86), width=lw(1))
    for _ in range(2):
        cx, cy = rnd.uniform(60, S - 60), rnd.uniform(60, S - 60)
        d.ellipse([cx - 22, cy - 9, cx + 22, cy + 9], outline=shade(base, 0.7), width=lw(2))
    return grain(im, 3, 27)


TAU_ = math.tau


def ceiling():
    """потолок: плиты «армстронг» с крапом"""
    base = (246, 244, 238)
    im = canvas(base)
    d = ImageDraw.Draw(im)
    n = 2
    u = S / n
    for r in range(n):
        for c in range(n):
            d.rectangle([c * u, r * u, (c + 1) * u, (r + 1) * u], fill=base, outline=(200, 198, 196), width=lw(5))
            for _ in range(140):
                x, y = c * u + rnd.uniform(14, u - 14), r * u + rnd.uniform(14, u - 14)
                d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=(214, 212, 208))
    return im


def stucco():
    """гладкая побелка потолка с лёгкой фактурой"""
    base = (248, 246, 240)
    im = canvas(base)
    d = ImageDraw.Draw(im)
    for _ in range(300):
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        d.ellipse([x - 3, y - 3, x + 3, y + 3], fill=shade(base, rnd.uniform(0.95, 0.99)))
    return im


# ------------------------------------------------------------------ ковры
def rug(main=(168, 40, 48), border=(34, 46, 92), acc=GOLD):
    """восточный ковёр (на пол): медальон, кайма, бахрома"""
    im = canvas(main)
    d = ImageDraw.Draw(im)
    # бахрома
    for x in range(0, S, 10):
        d.line([x, 0, x, S * 0.04], fill=(244, 236, 214), width=lw(2))
        d.line([x, S * 0.96, x, S], fill=(244, 236, 214), width=lw(2))
    y0, y1 = S * 0.04, S * 0.96
    d.rectangle([0, y0, S, y1], fill=border, outline=INK, width=lw(3))
    # кайма с зигзагом
    b = S * 0.09
    pts = []
    for k in range(25):
        x = k * S / 24
        pts.append((x, y0 + b * (0.35 if k % 2 else 0.7)))
    d.line(pts, fill=acc, width=lw(4))
    d.line([(p[0], y1 - (p[1] - y0)) for p in pts], fill=acc, width=lw(4))
    for k in range(13):
        y = y0 + b + k * (y1 - y0 - 2 * b) / 12
        d.line([(b * 0.35, y), (b * 0.7, y + 20)], fill=acc, width=lw(4))
        d.line([(S - b * 0.35, y), (S - b * 0.7, y + 20)], fill=acc, width=lw(4))
    d.rectangle([b, y0 + b, S - b, y1 - b], fill=main, outline=acc, width=lw(5))
    # поле: мелкий узор
    for r in range(8):
        for c in range(8):
            x = b + (c + 0.5) * (S - 2 * b) / 8
            y = y0 + b + (r + 0.5) * (y1 - y0 - 2 * b) / 8
            d.polygon([(x, y - 10), (x + 10, y), (x, y + 10), (x - 10, y)], fill=shade(main, 1.25))
    # медальон
    cx, cy = S / 2, S / 2
    for rr, col in ((S * 0.3, border), (S * 0.24, acc), (S * 0.18, main), (S * 0.11, border), (S * 0.05, acc)):
        d.polygon([(cx, cy - rr), (cx + rr * 1.2, cy), (cx, cy + rr), (cx - rr * 1.2, cy)], fill=col, outline=INK)
    for a in range(8):
        ang = a * math.pi / 4
        x, y = cx + math.cos(ang) * S * 0.36, cy + math.sin(ang) * S * 0.33
        d.ellipse([x - 14, y - 14, x + 14, y + 14], fill=acc, outline=INK, width=lw(2))
    # углы
    for sx in (0, 1):
        for sy in (0, 1):
            x = b + 10 if sx == 0 else S - b - 10
            y = y0 + b + 10 if sy == 0 else y1 - b - 10
            dx = 1 if sx == 0 else -1
            dy = 1 if sy == 0 else -1
            d.polygon([(x, y), (x + dx * S * 0.14, y), (x, y + dy * S * 0.14)], fill=border, outline=acc)
    return grain(im, 4, 31)


def wall_carpet():
    """ковёр на стену — главный символ; бордовый с белыми и чёрными узорами"""
    main = (176, 36, 40)
    im = canvas(main)
    d = ImageDraw.Draw(im)
    bord = (40, 30, 40)
    d.rectangle([0, 0, S, S], fill=bord)
    b = S * 0.1
    d.rectangle([b * 0.3, b * 0.3, S - b * 0.3, S - b * 0.3], outline=(244, 236, 214), width=lw(4))
    for k in range(20):   # кайма «бараний рог»
        x = b * 0.6 + k * (S - b * 1.2) / 19
        d.arc([x - 14, b * 0.35, x + 14, b * 0.85], 0, 300, fill=GOLD, width=lw(3))
        d.arc([x - 14, S - b * 0.85, x + 14, S - b * 0.35], 0, 300, fill=GOLD, width=lw(3))
        y = b * 0.6 + k * (S - b * 1.2) / 19
        d.arc([b * 0.35, y - 14, b * 0.85, y + 14], 0, 300, fill=GOLD, width=lw(3))
        d.arc([S - b * 0.85, y - 14, S - b * 0.35, y + 14], 0, 300, fill=GOLD, width=lw(3))
    d.rectangle([b, b, S - b, S - b], fill=main, outline=(244, 236, 214), width=lw(5))
    # поле — восьмиугольники «гёль» в два ряда
    for r in range(3):
        for c in range(2):
            cx = b + (c + 0.5) * (S - 2 * b) / 2
            cy = b + (r + 0.5) * (S - 2 * b) / 3
            rr = S * 0.13
            oct_ = [(cx + rr * math.cos(a * math.pi / 4 + math.pi / 8), cy + rr * 0.8 * math.sin(a * math.pi / 4 + math.pi / 8)) for a in range(8)]
            d.polygon(oct_, fill=(244, 236, 214), outline=INK)
            rr2 = rr * 0.72
            oct2 = [(cx + rr2 * math.cos(a * math.pi / 4 + math.pi / 8), cy + rr2 * 0.8 * math.sin(a * math.pi / 4 + math.pi / 8)) for a in range(8)]
            d.polygon(oct2, fill=(34, 74, 130))
            d.polygon([(cx, cy - rr * 0.5), (cx + rr * 0.55, cy), (cx, cy + rr * 0.5), (cx - rr * 0.55, cy)], fill=main, outline=GOLD)
            d.ellipse([cx - 9, cy - 9, cx + 9, cy + 9], fill=GOLD)
            for dx in (-1, 1):   # «крючки» по бокам
                d.line([cx + dx * rr * 1.1, cy - rr * 0.4, cx + dx * rr * 1.25, cy, cx + dx * rr * 1.1, cy + rr * 0.4], fill=(244, 236, 214), width=lw(4))
    for _ in range(30):
        x, y = rnd.uniform(b + 20, S - b - 20), rnd.uniform(b + 20, S - b - 20)
        d.rectangle([x - 4, y - 4, x + 4, y + 4], fill=shade(main, 0.75))
    return grain(im, 4, 32)


# ------------------------------------------------------------------ окна и двери (картинки)
def window_blinds():
    """окно в интерьере: рама, вид на город днём, жалюзи сверху, шторы по бокам"""
    im = canvas((250, 248, 240))
    d = ImageDraw.Draw(im)
    x0, y0, x1, y1 = S * 0.04, S * 0.04, S * 0.96, S * 0.96
    d.rectangle([x0, y0, x1, y1], fill=(250, 248, 240), outline=INK, width=lw(4))
    gx0, gy0, gx1, gy1 = x0 + S * 0.05, y0 + S * 0.05, x1 - S * 0.05, y1 - S * 0.05
    gradient(d, (gx0, gy0, gx1, gy1), (120, 196, 250), (196, 230, 252))
    # облако
    d.ellipse([gx0 + 40, gy0 + 50, gx0 + 140, gy0 + 100], fill=(255, 255, 255))
    d.ellipse([gx0 + 90, gy0 + 30, gx0 + 190, gy0 + 100], fill=(255, 255, 255))
    # силуэты домов города
    hy = gy1 - (gy1 - gy0) * 0.42
    cols = [(250, 200, 80), (240, 120, 100), (130, 200, 150), (180, 160, 230), (250, 250, 250), (100, 170, 230)]
    x = gx0
    k = 0
    while x < gx1:
        w = rnd.uniform(46, 84)
        h = rnd.uniform(60, 190)
        c = cols[k % len(cols)]
        d.rectangle([x, hy - h + 80, min(x + w, gx1), gy1], fill=c, outline=INK, width=lw(2))
        for wy in range(int(hy - h + 96), int(gy1 - 10), 26):
            for wx in range(int(x + 8), int(min(x + w, gx1) - 12), 18):
                d.rectangle([wx, wy, wx + 9, wy + 12], fill=(90, 140, 200))
        x += w
        k += 1
    # жалюзи — верхняя треть опущена
    for k in range(9):
        y = gy0 + k * 14
        d.rectangle([gx0, y, gx1, y + 11], fill=(236, 232, 220), outline=shade((236, 232, 220), 0.75))
    # блик
    d.polygon([(gx0 + 30, gy1 - 10), (gx0 + 80, gy1 - 10), (gx1 - 40, gy0 + 150), (gx1 - 90, gy0 + 150)], fill=(220, 240, 252))
    # переплёт
    mx = (gx0 + gx1) / 2
    d.rectangle([mx - lw(5), gy0, mx + lw(5), gy1], fill=(250, 248, 240), outline=INK, width=lw(2))
    d.rectangle([gx0, gy0, gx1, gy1], outline=INK, width=lw(3))
    # подоконник
    d.rectangle([x0 - 4, y1 - S * 0.045, x1 + 4, y1], fill=(250, 248, 240), outline=INK, width=lw(3))
    return im


def door_wood(base=(122, 70, 40)):
    """межкомнатная дверь: тёмное дерево, 4 филёнки, латунная ручка"""
    im = canvas((246, 242, 230))
    d = ImageDraw.Draw(im)
    x0, y0, x1, y1 = S * 0.04, S * 0.02, S * 0.96, S
    d.rectangle([x0, y0, x1, y1], fill=(246, 242, 230), outline=INK, width=lw(4))   # наличник
    x0, y0, x1 = x0 + S * 0.07, y0 + S * 0.05, x1 - S * 0.07
    d.rectangle([x0, y0, x1, y1], fill=base, outline=INK, width=lw(4))
    for (a, b, c, e) in ((0.12, 0.08, 0.46, 0.46), (0.54, 0.08, 0.88, 0.46), (0.12, 0.54, 0.46, 0.94), (0.54, 0.54, 0.88, 0.94)):
        bx0 = x0 + (x1 - x0) * a; bx1 = x0 + (x1 - x0) * c
        by0 = y0 + (y1 - y0) * b; by1 = y0 + (y1 - y0) * e
        d.rectangle([bx0, by0, bx1, by1], fill=shade(base, 0.86), outline=INK, width=lw(2.5))
        d.line([bx0 + 6, by1 - 6, bx1 - 6, by1 - 6], fill=shade(base, 1.25), width=lw(3))
        d.line([bx1 - 6, by0 + 6, bx1 - 6, by1 - 6], fill=shade(base, 1.25), width=lw(3))
    hx, hy = x1 - (x1 - x0) * 0.1, y0 + (y1 - y0) * 0.52
    d.rectangle([hx - 10, hy - 40, hx + 10, hy + 40], fill=GOLD_D, outline=INK, width=lw(2))
    d.rounded_rectangle([hx - 60, hy - 12, hx + 8, hy + 8], radius=8, fill=GOLD, outline=INK, width=lw(2))
    return im


def door_steel():
    """железная входная дверь: серо-зелёная, клёпки, глазок, два замка"""
    base = (86, 104, 96)
    im = canvas((70, 70, 78))
    d = ImageDraw.Draw(im)
    x0, y0, x1, y1 = S * 0.06, S * 0.03, S * 0.94, S
    d.rectangle([x0 - S * 0.04, y0 - S * 0.03, x1 + S * 0.04, y1], fill=(70, 70, 78), outline=INK, width=lw(4))
    d.rectangle([x0, y0, x1, y1], fill=base, outline=INK, width=lw(4))
    d.rectangle([x0 + 30, y0 + 30, x1 - 30, y1 - 30], outline=shade(base, 0.7), width=lw(4))
    d.rectangle([x0 + 40, y0 + 40, x1 - 40, y1 - 40], outline=shade(base, 1.25), width=lw(2))
    for x in (x0 + 16, x1 - 16):
        for k in range(9):
            y = y0 + 20 + k * (y1 - y0 - 40) / 8
            d.ellipse([x - 7, y - 7, x + 7, y + 7], fill=shade(base, 1.3), outline=INK, width=lw(1))
    # глазок
    cx = (x0 + x1) / 2
    d.ellipse([cx - 16, y0 + 70, cx + 16, y0 + 102], fill=(40, 40, 46), outline=GOLD, width=lw(4))
    # замки и ручка
    hx = x1 - 70
    for y in (S * 0.44, S * 0.62):
        d.rounded_rectangle([hx - 18, y - 30, hx + 18, y + 30], radius=8, fill=(200, 200, 206), outline=INK, width=lw(2))
        d.rectangle([hx - 4, y - 12, hx + 4, y + 12], fill=(40, 40, 46))
    d.rounded_rectangle([hx - 90, S * 0.52 - 12, hx + 10, S * 0.52 + 12], radius=10, fill=(214, 214, 220), outline=INK, width=lw(2))
    return grain(im, 3, 41)


# ------------------------------------------------------------------ картины, плакаты
def painting_landscape():
    """пейзаж в золотой раме: берёзы, река, закат"""
    im = canvas(GOLD)
    d = ImageDraw.Draw(im)
    x0, y0, x1, y1 = frame(d, (0, 0, S - 1, S - 1), w=46)
    gradient(d, (x0, y0, x1, (y0 + y1) / 2 + 10), (250, 170, 110), (252, 226, 160))
    d.ellipse([x0 + 220, y0 + 120, x0 + 290, y0 + 190], fill=(255, 246, 200))
    my = (y0 + y1) / 2
    d.polygon([(x0, my + 10), (x0 + 120, my - 40), (x0 + 240, my + 10)], fill=(110, 120, 160))
    d.polygon([(x0 + 150, my + 10), (x0 + 280, my - 60), (x1, my + 10)], fill=(130, 136, 176))
    gradient(d, (x0, my + 10, x1, y1), (110, 170, 90), (70, 130, 70))
    d.polygon([(x0 + 140, y1), (x0 + 200, my + 10), (x0 + 240, my + 10), (x1 - 40, y1)], fill=(120, 180, 230))
    for k in range(4):
        x = x0 + 30 + k * 26
        d.rectangle([x, my - 70 + k * 10, x + 8, y1 - 30], fill=(246, 244, 236))
        for j in range(4):
            d.line([x, my - 40 + j * 30, x + 8, my - 40 + j * 30], fill=(40, 40, 40), width=lw(2))
        d.ellipse([x - 26, my - 120 + k * 10, x + 34, my - 40 + k * 10], fill=(120, 190, 90), outline=INK, width=lw(1.5))
    return im


def painting_portrait():
    """портрет «основателя»: мультяшный мужик в кожанке и с золотой цепью"""
    im = canvas(GOLD)
    d = ImageDraw.Draw(im)
    x0, y0, x1, y1 = frame(d, (0, 0, S - 1, S - 1), w=46)
    gradient(d, (x0, y0, x1, y1), (90, 50, 50), (40, 26, 30))
    cx = (x0 + x1) / 2
    # плечи — кожанка
    d.polygon([(x0 + 10, y1), (x0 + 40, y1 - 150), (cx, y1 - 190), (x1 - 40, y1 - 150), (x1 - 10, y1)], fill=(40, 36, 40), outline=INK)
    d.polygon([(cx - 60, y1 - 180), (cx, y1 - 60), (cx + 60, y1 - 180)], fill=(236, 236, 236), outline=INK)   # рубашка
    d.line([cx - 50, y1 - 150, cx, y1 - 96, cx + 50, y1 - 150], fill=GOLD, width=lw(6))                      # цепь
    # шея и голова
    d.rectangle([cx - 34, y1 - 230, cx + 34, y1 - 170], fill=(236, 186, 150), outline=INK, width=lw(2))
    d.ellipse([cx - 82, y0 + 50, cx + 82, y1 - 190], fill=(240, 192, 156), outline=INK, width=lw(3))
    d.chord([cx - 82, y0 + 46, cx + 82, y0 + 170], 180, 360, fill=(70, 50, 40))                              # стрижка «ёжик»
    for k in range(-60, 61, 12):
        d.line([cx + k, y0 + 52, cx + k * 1.05, y0 + 70], fill=(50, 34, 28), width=lw(2))
    ey = y0 + 150
    for s in (-1, 1):
        d.line([cx + s * 50, ey - 22, cx + s * 18, ey - 16], fill=(50, 34, 28), width=lw(5))                # брови
        d.ellipse([cx + s * 34 - 10, ey - 8, cx + s * 34 + 10, ey + 8], fill=(40, 36, 40))
    d.line([cx, ey, cx - 6, ey + 46, cx + 8, ey + 46], fill=shade((240, 192, 156), 0.7), width=lw(3))
    d.arc([cx - 34, ey + 50, cx + 34, ey + 90], 20, 160, fill=INK, width=lw(3))
    # табличка
    d.rectangle([cx - 70, y1 - 34, cx + 70, y1 - 6], fill=GOLD, outline=INK, width=lw(2))
    return im


def poster_car():
    """постер с машиной: красный седан на фоне заката"""
    im = canvas((250, 248, 240))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, S - 1, S - 1], fill=(250, 248, 240), outline=INK, width=lw(4))
    x0, y0, x1, y1 = 24, 24, S - 24, S - 120
    gradient(d, (x0, y0, x1, y1), (60, 40, 110), (250, 120, 90))
    d.ellipse([S / 2 - 90, y1 - 160, S / 2 + 90, y1 + 20], fill=(255, 210, 110))
    for k in range(6):
        y = y1 - 90 + k * 14
        d.line([x0, y, x1, y], fill=(60, 40, 110), width=lw(3))
    gy = y1 - 30
    d.rectangle([x0, gy, x1, y1], fill=(50, 40, 70))
    # машина
    cx, cy = S / 2, gy - 6
    body = [(cx - 190, cy), (cx - 190, cy - 60), (cx - 110, cy - 72), (cx - 60, cy - 128), (cx + 70, cy - 128), (cx + 120, cy - 72), (cx + 190, cy - 62), (cx + 190, cy)]
    d.polygon(body, fill=(220, 40, 48), outline=INK)
    d.line(body + [body[0]], fill=INK, width=lw(4))
    d.polygon([(cx - 92, cy - 76), (cx - 52, cy - 118), (cx + 2, cy - 118), (cx + 2, cy - 76)], fill=(150, 200, 240), outline=INK)
    d.polygon([(cx + 14, cy - 76), (cx + 14, cy - 118), (cx + 64, cy - 118), (cx + 100, cy - 76)], fill=(150, 200, 240), outline=INK)
    for wx in (cx - 115, cx + 115):
        d.ellipse([wx - 40, cy - 40, wx + 40, cy + 40], fill=(30, 30, 34), outline=INK, width=lw(3))
        d.ellipse([wx - 18, cy - 18, wx + 18, cy + 18], fill=(200, 200, 210))
    f = font(0.13)
    text_c(d, S / 2, S - 112, "ТУРБО", f, (220, 40, 48), lw(2))
    return im


def tv_screen():
    """экран ТВ: футбол (светится)"""
    im = canvas((30, 30, 34))
    d = ImageDraw.Draw(im)
    x0, y0, x1, y1 = 10, 10, S - 10, S - 10
    gradient(d, (x0, y0, x1, y1), (80, 176, 80), (50, 140, 60))
    for k in range(8):
        y = y0 + k * (y1 - y0) / 8
        if k % 2:
            d.rectangle([x0, y, x1, y + (y1 - y0) / 8], fill=(70, 160, 72))
    d.line([S / 2, y0, S / 2, y1], fill=(240, 250, 240), width=lw(4))
    d.ellipse([S / 2 - 70, S / 2 - 70, S / 2 + 70, S / 2 + 70], outline=(240, 250, 240), width=lw(4))
    for (px, py, c) in ((0.3, 0.4, (230, 50, 50)), (0.62, 0.55, (60, 100, 220)), (0.45, 0.7, (230, 50, 50)), (0.7, 0.3, (60, 100, 220))):
        x, y = x0 + (x1 - x0) * px, y0 + (y1 - y0) * py
        d.ellipse([x - 12, y - 30, x + 12, y - 8], fill=(240, 200, 160))
        d.rectangle([x - 14, y - 10, x + 14, y + 22], fill=c, outline=INK, width=lw(1))
    d.ellipse([S * 0.52 - 8, S * 0.5 - 8, S * 0.52 + 8, S * 0.5 + 8], fill=(255, 255, 255), outline=INK)
    # табло
    d.rectangle([x0 + 14, y0 + 14, x0 + 170, y0 + 54], fill=(20, 20, 30))
    d.text((x0 + 24, y0 + 18), "2 : 1", font=font(0.07), fill=(255, 255, 255))
    # строки развёртки
    for y in range(int(y0), int(y1), 6):
        d.line([x0, y, x1, y], fill=(0, 0, 0), width=1)
    return im


def cctv():
    """монитор видеонаблюдения: 4 камеры (светится)"""
    im = canvas((20, 24, 28))
    d = ImageDraw.Draw(im)
    h = S / 2
    for r in range(2):
        for c in range(2):
            x0, y0 = c * h + 8, r * h + 8
            x1, y1 = x0 + h - 16, y0 + h - 16
            g = (120, 150, 140)
            gradient(d, (x0, y0, x1, y1), shade(g, 0.8), shade(g, 0.55))
            if (r, c) == (0, 0):   # улица с машиной
                d.polygon([(x0, y1), (x0 + 60, y0 + 60), (x1 - 60, y0 + 60), (x1, y1)], fill=shade(g, 0.45))
                d.rectangle([x0 + 70, y1 - 70, x0 + 150, y1 - 36], fill=shade(g, 1.1), outline=(20, 30, 26))
            elif (r, c) == (0, 1):   # дверь
                d.rectangle([x0 + 80, y0 + 40, x0 + 150, y1 - 10], fill=shade(g, 0.4))
            elif (r, c) == (1, 0):   # ворота
                for k in range(8):
                    d.line([x0 + 20 + k * 24, y0 + 30, x0 + 20 + k * 24, y1 - 20], fill=shade(g, 0.35), width=lw(3))
            else:                    # коридор
                d.polygon([(x0 + 40, y1), (x0 + 90, y0 + 50), (x1 - 90, y0 + 50), (x1 - 40, y1)], fill=shade(g, 0.7))
            d.text((x0 + 10, y0 + 8), "CAM%d" % (r * 2 + c + 1), font=font(0.045), fill=(220, 255, 230))
            d.ellipse([x1 - 26, y0 + 12, x1 - 12, y0 + 26], fill=(240, 60, 60))
            for y in range(int(y0), int(y1), 5):
                d.line([x0, y, x1, y], fill=(0, 0, 0), width=1)
    return im


def bookshelf():
    """корешки книг на полке (тайл по горизонтали)"""
    im = canvas((120, 76, 48))
    d = ImageDraw.Draw(im)
    for row in range(2):
        yb = (row + 1) * S / 2 - 18
        d.rectangle([0, yb, S, yb + 18], fill=(150, 96, 60), outline=INK, width=lw(2))
        d.rectangle([0, row * S / 2, S, yb], fill=(80, 50, 32))
        x = 4
        while x < S - 10:
            w = rnd.uniform(18, 34)
            h = rnd.uniform(S * 0.3, S * 0.44)
            c = rnd.choice([(170, 50, 50), (50, 90, 150), (60, 120, 80), (200, 170, 90), (110, 60, 120), (230, 220, 200), (40, 40, 50)])
            tilt = 0 if rnd.random() > 0.12 else 1
            if tilt:
                d.polygon([(x, yb), (x + w, yb), (x + w + 30, yb - h * 0.9), (x + 30, yb - h * 0.9)], fill=c, outline=INK)
                x += w + 34
                continue
            d.rectangle([x, yb - h, x + w, yb], fill=c, outline=INK, width=lw(1.5))
            for yy in (yb - h + 16, yb - 22):
                d.line([x + 3, yy, x + w - 3, yy], fill=GOLD, width=lw(2))
            x += w + 1
    return im


def bottles():
    """бутылки на зеркальной полке бара (тайл по горизонтали)"""
    im = canvas((60, 44, 40))
    d = ImageDraw.Draw(im)
    for row in range(2):
        yb = (row + 1) * S / 2 - 16
        gradient(d, (0, row * S / 2, S, yb), (110, 120, 130), (70, 76, 84))   # зеркало
        d.polygon([(40, yb), (90, yb), (190, row * S / 2), (140, row * S / 2)], fill=(140, 150, 160))
        d.rectangle([0, yb, S, yb + 16], fill=(200, 200, 210), outline=INK, width=lw(2))
        x = 10
        k = 0
        while x < S - 40:
            kind = (k * 7 + row * 3) % 5
            c = [(60, 130, 70), (200, 140, 60), (230, 236, 240), (130, 40, 50), (90, 60, 40)][kind]
            w = 36 if kind != 2 else 30
            h = S * (0.34 if kind != 4 else 0.28)
            bx = x
            d.rounded_rectangle([bx, yb - h, bx + w, yb], radius=8, fill=c, outline=INK, width=lw(2))
            d.rectangle([bx + w * 0.32, yb - h - 34, bx + w * 0.68, yb - h + 4], fill=c, outline=INK, width=lw(2))
            d.rectangle([bx + w * 0.3, yb - h - 44, bx + w * 0.7, yb - h - 32], fill=GOLD if kind != 2 else (220, 40, 40), outline=INK, width=lw(1))
            d.rectangle([bx + 4, yb - h * 0.6, bx + w - 4, yb - h * 0.25], fill=(246, 240, 220), outline=INK, width=lw(1))
            d.line([bx + 8, yb - h + 10, bx + 8, yb - h * 0.65], fill=shade(c, 1.4), width=lw(3))
            x += w + 10
            k += 1
    return im


def banknote():
    """верх пачки купюр: условная «тысяча» (не настоящая валюта)"""
    base = (226, 196, 150)
    im = canvas(base)
    d = ImageDraw.Draw(im)
    gradient(d, (0, 0, S, S), (236, 206, 160), (214, 180, 132))
    d.rectangle([12, 12, S - 12, S - 12], outline=(150, 100, 60), width=lw(4))
    d.rectangle([28, 28, S - 28, S - 28], outline=(180, 130, 80), width=lw(2))
    d.ellipse([S * 0.55, S * 0.2, S * 0.9, S * 0.8], fill=(240, 216, 176), outline=(150, 100, 60), width=lw(3))
    d.ellipse([S * 0.63, S * 0.3, S * 0.82, S * 0.56], fill=(190, 140, 90))
    text_c(d, S * 0.3, S * 0.14, "1000", font(0.16), (150, 80, 40))
    text_c(d, S * 0.3, S * 0.68, "1000", font(0.12), (150, 80, 40))
    for k in range(8):
        d.line([S * 0.1, S * 0.4 + k * 12, S * 0.5, S * 0.4 + k * 12], fill=(200, 160, 110), width=lw(1.5))
    return im


def money_side():
    """бок пачки: тонкие края купюр + банковская бандероль посередине"""
    im = canvas((226, 196, 150))
    d = ImageDraw.Draw(im)
    for y in range(0, S, 6):
        d.line([0, y, S, y], fill=(214, 182, 136) if (y // 6) % 2 else (236, 210, 166), width=3)
    d.rectangle([S * 0.4, 0, S * 0.6, S], fill=(246, 244, 236), outline=INK, width=lw(2))
    d.rectangle([S * 0.4, S * 0.4, S * 0.6, S * 0.6], fill=(70, 130, 200))
    return im


def felt(base=(46, 150, 86)):
    im = canvas(base)
    d = ImageDraw.Draw(im)
    for _ in range(500):
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=shade(base, rnd.uniform(0.92, 1.08)))
    return im


def card_table():
    """сукно карточного стола с картами, фишками и пепельницей (картинка)"""
    im = felt((40, 120, 80))
    d = ImageDraw.Draw(im)
    d.ellipse([S * 0.1, S * 0.1, S * 0.9, S * 0.9], outline=(230, 200, 100), width=lw(3))

    def card(cx, cy, a, red, t):
        w, h = 54, 78
        pts = []
        for (px, py) in ((-w, -h), (w, -h), (w, h), (-w, h)):
            pts.append((cx + px * math.cos(a) - py * math.sin(a), cy + px * math.sin(a) + py * math.cos(a)))
        d.polygon(pts, fill=(250, 250, 246), outline=INK)
        d.line(pts + [pts[0]], fill=INK, width=lw(2))
        col = (210, 40, 40) if red else (30, 30, 40)
        text_c(d, cx, cy - 34, t, font(0.08), col)

    for k, (t, red) in enumerate((("Т", True), ("К", False), ("Д", True), ("В", False), ("10", True))):
        card(S * 0.3 + k * 46, S * 0.32 + k * 6, -0.4 + k * 0.2, red, t)
    # рубашкой вверх
    for k in range(4):
        cx, cy = S * 0.66 + k * 4, S * 0.66 + k * 3
        d.rectangle([cx - 54, cy - 78, cx + 54, cy + 78], fill=(60, 80, 170), outline=INK, width=lw(2))
        d.rectangle([cx - 40, cy - 64, cx + 40, cy + 64], outline=(240, 240, 250), width=lw(2))
    # фишки
    for (cx, cy, c) in ((0.25, 0.7, (220, 50, 50)), (0.3, 0.76, (40, 40, 40)), (0.2, 0.62, (60, 120, 220))):
        for k in range(3):
            d.ellipse([S * cx - 26, S * cy - 18 - k * 8, S * cx + 26, S * cy + 18 - k * 8], fill=c, outline=INK, width=lw(2))
    return im


def city_map():
    """карта города с булавками и пометками фломастером"""
    im = canvas((246, 240, 220))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, S - 1, S - 1], fill=(246, 240, 220), outline=INK, width=lw(4))
    d.polygon([(S * 0.7, 0), (S, 0), (S, S), (S * 0.8, S), (S * 0.75, S * 0.5)], fill=(150, 200, 236))   # море
    for k in range(7):
        x = 20 + k * S / 7
        d.line([x, 0, x, S], fill=(206, 200, 186), width=lw(5))
        d.line([0, x, S * 0.74, x], fill=(206, 200, 186), width=lw(5))
    d.line([0, S * 0.45, S * 0.76, S * 0.48], fill=(250, 200, 80), width=lw(10))
    d.line([S * 0.38, 0, S * 0.42, S], fill=(250, 200, 80), width=lw(10))
    d.rectangle([S * 0.08, S * 0.08, S * 0.3, S * 0.3], fill=(170, 214, 140))   # парк
    for _ in range(18):
        x, y = rnd.uniform(20, S * 0.68), rnd.uniform(20, S - 20)
        d.rectangle([x, y, x + rnd.uniform(16, 40), y + rnd.uniform(16, 40)], fill=(220, 210, 196))
    # пометки
    d.ellipse([S * 0.44, S * 0.52, S * 0.64, S * 0.7], outline=(220, 40, 40), width=lw(5))
    d.line([S * 0.2, S * 0.8, S * 0.44, S * 0.62], fill=(220, 40, 40), width=lw(4))
    d.polygon([(S * 0.44, S * 0.62), (S * 0.39, S * 0.62), (S * 0.42, S * 0.67)], fill=(220, 40, 40))
    d.line([S * 0.12, S * 0.4, S * 0.24, S * 0.52], fill=(30, 30, 40), width=lw(5))
    d.line([S * 0.24, S * 0.4, S * 0.12, S * 0.52], fill=(30, 30, 40), width=lw(5))
    for (px, py, c) in ((0.54, 0.6, (220, 40, 40)), (0.2, 0.2, (40, 90, 220)), (0.6, 0.2, (40, 160, 70)), (0.3, 0.86, (250, 190, 40))):
        x, y = S * px, S * py
        d.line([x, y, x + 10, y + 26], fill=(80, 80, 90), width=lw(3))
        d.ellipse([x - 14, y - 14, x + 14, y + 14], fill=c, outline=INK, width=lw(2))
    return im


def emblem():
    """герб группировки: волк в золотом круге на тёмно-бордовом фоне + надпись"""
    bg = (60, 20, 26)
    im = canvas(bg)
    d = ImageDraw.Draw(im)
    cx, cy, r = S / 2, S * 0.44, S * 0.36
    d.ellipse([cx - r - 14, cy - r - 14, cx + r + 14, cy + r + 14], fill=GOLD, outline=INK, width=lw(4))
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(30, 24, 30), outline=INK, width=lw(3))
    # голова волка (анфас)
    g = (170, 176, 190)
    gd = (110, 116, 132)
    head = [(cx - 120, cy - 120), (cx - 60, cy - 60), (cx + 60, cy - 60), (cx + 120, cy - 120), (cx + 110, cy - 10),
            (cx + 140, cy + 40), (cx + 60, cy + 70), (cx + 30, cy + 140), (cx - 30, cy + 140), (cx - 60, cy + 70), (cx - 140, cy + 40), (cx - 110, cy - 10)]
    d.polygon(head, fill=g, outline=INK)
    d.line(head + [head[0]], fill=INK, width=lw(4))
    for s in (-1, 1):
        d.polygon([(cx + s * 110, cy - 105), (cx + s * 70, cy - 66), (cx + s * 100, cy - 30)], fill=gd)   # уши
        d.polygon([(cx + s * 70, cy - 6), (cx + s * 26, cy - 14), (cx + s * 36, cy + 10)], fill=(250, 210, 70), outline=INK)   # глаза
        d.line([cx + s * 80, cy - 26, cx + s * 18, cy - 36], fill=INK, width=lw(5))                        # брови
        d.polygon([(cx + s * 130, cy + 38), (cx + s * 70, cy + 30), (cx + s * 60, cy + 66)], fill=(240, 240, 246))   # щёки
    d.polygon([(cx - 30, cy + 70), (cx + 30, cy + 70), (cx + 22, cy + 138), (cx - 22, cy + 138)], fill=(236, 236, 242))   # морда
    d.polygon([(cx - 22, cy + 66), (cx + 22, cy + 66), (cx, cy + 92)], fill=(30, 26, 32))   # нос
    d.line([cx, cy - 56, cx, cy + 60], fill=gd, width=lw(4))
    # лента с надписью
    y = S * 0.82
    d.polygon([(S * 0.05, y), (S * 0.95, y), (S * 0.9, y + S * 0.075), (S * 0.95, y + S * 0.15), (S * 0.05, y + S * 0.15), (S * 0.1, y + S * 0.075)], fill=(176, 30, 40), outline=INK)
    text_c(d, S / 2, y + S * 0.022, "СЕВЕРНЫЕ", font(0.09), (255, 236, 170), lw(2))
    return im


def radiator():
    """чугунная батарея (тайл по горизонтали), светлая"""
    base = (236, 236, 232)
    im = canvas((70, 70, 76))
    d = ImageDraw.Draw(im)
    n = 6
    u = S / n
    for k in range(n):
        x0 = k * u + 6
        d.rounded_rectangle([x0, 10, x0 + u - 12, S - 10], radius=30, fill=base, outline=INK, width=lw(3))
        d.rounded_rectangle([x0 + u * 0.3, 40, x0 + u * 0.6, S - 40], radius=16, fill=shade(base, 0.85))
    d.rectangle([0, S * 0.12, S, S * 0.2], fill=shade(base, 0.92), outline=INK, width=lw(2))
    d.rectangle([0, S * 0.8, S, S * 0.88], fill=shade(base, 0.92), outline=INK, width=lw(2))
    return im


def wall_tiles():
    """белая кафельная плитка «кабанчик» (фартук кухни, бар)"""
    base = (246, 246, 242)
    im = canvas((190, 196, 200))
    d = ImageDraw.Draw(im)
    rows = 8
    h = S / rows
    for r in range(rows):
        w = S / 4
        for c in range(-1, 5):
            x0 = c * w + (r % 2) * w / 2
            d.rounded_rectangle([x0 + 3, r * h + 3, x0 + w - 3, (r + 1) * h - 3], radius=6, fill=base)
            d.line([x0 + 10, r * h + 8, x0 + w * 0.5, r * h + 8], fill=(255, 255, 255), width=lw(2))
    return im


def marble(base=(240, 238, 234)):
    im = canvas(base)
    d = ImageDraw.Draw(im)
    for _ in range(9):
        x, y = rnd.uniform(-50, S), rnd.uniform(0, S)
        pts = [(x, y)]
        for k in range(12):
            x += rnd.uniform(20, 50)
            y += rnd.uniform(-30, 30)
            pts.append((x, y))
        c = shade(base, rnd.uniform(0.72, 0.86))
        d.line(pts, fill=c, width=lw(rnd.uniform(1, 2.5)))
        d.line([(p[0] - S, p[1]) for p in pts], fill=c, width=lw(1.5))
    return grain(im, 3, 52)


def aquarium():
    """аквариум (картинка, светится): рыбки, водоросли, пузыри"""
    im = canvas((40, 120, 170))
    d = ImageDraw.Draw(im)
    gradient(d, (0, 0, S, S), (110, 200, 236), (30, 100, 160))
    d.rectangle([0, S * 0.86, S, S], fill=(230, 200, 140))
    for _ in range(30):
        x = rnd.uniform(0, S)
        yy = S * 0.86 + rnd.uniform(0, 30)
        d.ellipse([x - 8, yy - 6, x + 8, yy + 6], fill=rnd.choice([(250, 240, 220), (200, 160, 110), (170, 170, 180)]))
    for k in range(6):
        x = S * (0.1 + k * 0.16)
        pts = [(x + 14 * math.sin(t * 0.9 + k), S * 0.9 - t * 30) for t in range(10)]
        d.line(pts, fill=(60, 170, 80), width=lw(8))
    for (x, y, c, s) in ((0.3, 0.35, (250, 140, 40), 1), (0.65, 0.5, (250, 220, 60), -1), (0.45, 0.66, (240, 80, 80), 1), (0.75, 0.25, (120, 200, 250), -1)):
        x, y = S * x, S * y
        d.ellipse([x - 34, y - 20, x + 34, y + 20], fill=c, outline=INK, width=lw(2))
        d.polygon([(x - s * 30, y), (x - s * 62, y - 22), (x - s * 62, y + 22)], fill=c, outline=INK)
        d.ellipse([x + s * 16 - 5, y - 8, x + s * 16 + 5, y + 2], fill=(20, 20, 30))
    for _ in range(16):
        x, y = rnd.uniform(S * 0.7, S * 0.9), rnd.uniform(20, S * 0.8)
        r = rnd.uniform(4, 10)
        d.ellipse([x - r, y - r, x + r, y + r], outline=(230, 250, 255), width=lw(1.5))
    d.polygon([(30, S * 0.8), (80, S * 0.8), (220, 20), (170, 20)], fill=(150, 220, 246))
    return im


def wall_clock():
    im = canvas((250, 248, 240))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, S, S], fill=(110, 70, 44))
    cx = cy = S / 2
    r = S * 0.46
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(120, 76, 46), outline=INK, width=lw(4))
    r2 = r * 0.84
    d.ellipse([cx - r2, cy - r2, cx + r2, cy + r2], fill=(250, 246, 232), outline=INK, width=lw(3))
    for k in range(12):
        a = k * math.pi / 6
        x0, y0 = cx + math.cos(a) * r2 * 0.82, cy + math.sin(a) * r2 * 0.82
        x1, y1 = cx + math.cos(a) * r2 * 0.95, cy + math.sin(a) * r2 * 0.95
        d.line([x0, y0, x1, y1], fill=INK, width=lw(5 if k % 3 == 0 else 2))
    d.line([cx, cy, cx + r2 * 0.5 * math.cos(-2.2), cy + r2 * 0.5 * math.sin(-2.2)], fill=INK, width=lw(7))
    d.line([cx, cy, cx + r2 * 0.75 * math.cos(-0.5), cy + r2 * 0.75 * math.sin(-0.5)], fill=INK, width=lw(4))
    d.ellipse([cx - 10, cy - 10, cx + 10, cy + 10], fill=(220, 40, 40))
    return im


def calendar():
    im = canvas((250, 250, 246))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, S - 1, S - 1], fill=(250, 250, 246), outline=INK, width=lw(3))
    gradient(d, (16, 40, S - 16, S * 0.5), (120, 196, 250), (250, 220, 160))
    d.polygon([(16, S * 0.5), (S * 0.4, S * 0.26), (S * 0.7, S * 0.5)], fill=(110, 150, 110))
    d.polygon([(S * 0.4, S * 0.5), (S * 0.7, S * 0.2), (S - 16, S * 0.5)], fill=(90, 130, 100))
    for k in range(10):
        d.ellipse([30 + k * 44, 8, 50 + k * 44, 28], fill=(200, 200, 206), outline=INK)
    text_c(d, S / 2, S * 0.53, "ОКТЯБРЬ", font(0.07), (200, 40, 40))
    for r in range(5):
        for c in range(7):
            x, y = 36 + c * 62, S * 0.64 + r * 30
            red = c >= 5
            d.text((x, y), str(r * 7 + c + 1), font=font(0.045, False), fill=(200, 40, 40) if red else (40, 40, 50))
    d.ellipse([36 + 3 * 62 - 10, S * 0.64 + 2 * 30 - 6, 36 + 3 * 62 + 36, S * 0.64 + 2 * 30 + 30], outline=(220, 40, 40), width=lw(3))
    return im


def gym_mat():
    base = (54, 56, 62)
    im = canvas(base)
    d = ImageDraw.Draw(im)
    for _ in range(600):
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=rnd.choice([(80, 82, 90), (40, 42, 48), (90, 70, 70)]))
    d.rectangle([0, 0, S - 1, S - 1], outline=(30, 30, 34), width=lw(3))
    return im


def cardboard():
    """картонная коробка: скотч, стрелки «верх», надпись"""
    base = (210, 160, 104)
    im = canvas(base)
    d = ImageDraw.Draw(im)
    for x in range(0, S, 14):
        d.line([x, 0, x, S], fill=shade(base, 0.95), width=2)
    d.rectangle([0, 0, S - 1, S - 1], outline=shade(base, 0.6), width=lw(4))
    d.rectangle([0, 0, S, S * 0.1], fill=(226, 190, 140))   # скотч сверху
    for k in range(2):
        x = S * (0.2 + k * 0.14)
        d.polygon([(x, S * 0.3), (x + 24, S * 0.38), (x + 8, S * 0.38), (x + 8, S * 0.5), (x - 8, S * 0.5), (x - 8, S * 0.38), (x - 24, S * 0.38)], fill=(40, 40, 50))
    d.rectangle([S * 0.12, S * 0.62, S * 0.88, S * 0.8], outline=(40, 40, 50), width=lw(3))
    text_c(d, S / 2, S * 0.64, "ХРУПКОЕ", font(0.09), (40, 40, 50))
    return grain(im, 4, 61)


def crate():
    """деревянный ящик: доски + раскос"""
    base = (200, 150, 90)
    im = canvas(base)
    d = ImageDraw.Draw(im)
    for k in range(5):
        y = k * S / 5
        d.rectangle([0, y, S, y + S / 5], fill=shade(base, 0.94 + 0.03 * (k % 2)), outline=INK, width=lw(2))
    b = S * 0.1
    for rect in ((0, 0, S, b), (0, S - b, S, S), (0, 0, b, S), (S - b, 0, S, S)):
        d.rectangle(rect, fill=shade(base, 0.8), outline=INK, width=lw(3))
    d.line([b, S - b, S - b, b], fill=shade(base, 0.8), width=int(b))
    d.line([b, S - b, S - b, b], fill=INK, width=lw(2))
    for (x, y) in ((b / 2, b / 2), (S - b / 2, b / 2), (b / 2, S - b / 2), (S - b / 2, S - b / 2)):
        d.ellipse([x - 7, y - 7, x + 7, y + 7], fill=(80, 80, 90))
    d.text((S * 0.4, S * 0.42), "№7", font=font(0.08), fill=(60, 40, 30))
    return grain(im, 4, 62)


def newspaper():
    im = canvas((238, 234, 222))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, S - 1, S - 1], outline=(150, 146, 136), width=lw(2))
    text_c(d, S / 2, 14, "ВЕСТИ ГОРОДА", font(0.075), (30, 30, 36))
    d.line([20, S * 0.14, S - 20, S * 0.14], fill=(30, 30, 36), width=lw(3))
    d.rectangle([20, S * 0.18, S * 0.55, S * 0.5], fill=(150, 150, 156), outline=INK)
    d.ellipse([S * 0.2, S * 0.24, S * 0.36, S * 0.42], fill=(200, 200, 204))
    for k in range(14):
        y = S * 0.18 + k * 14
        d.line([S * 0.6, y, S - 20, y], fill=(120, 120, 126), width=lw(2))
    for c in range(3):
        for k in range(18):
            y = S * 0.56 + k * 12
            d.line([20 + c * S * 0.32, y, c * S * 0.32 + S * 0.3, y], fill=(130, 130, 136), width=lw(1.5))
    return im


def lamp_glow():
    """абажур / плафон (светится): тёплый, со складками"""
    base = (255, 236, 190)
    im = canvas(base)
    d = ImageDraw.Draw(im)
    for k in range(10):
        x = k * S / 10
        d.line([x, 0, x, S], fill=shade(base, 0.92), width=lw(3))
    return im


def safe_door():
    base = (70, 80, 90)
    im = canvas(base)
    d = ImageDraw.Draw(im)
    gradient(d, (0, 0, S, S), (96, 106, 118), (60, 66, 76))
    d.rectangle([14, 14, S - 14, S - 14], outline=INK, width=lw(4))
    d.rectangle([34, 34, S - 34, S - 34], outline=(130, 140, 150), width=lw(3))
    cx, cy = S * 0.42, S * 0.46
    r = S * 0.18
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(200, 200, 206), outline=INK, width=lw(4))
    d.ellipse([cx - r * 0.7, cy - r * 0.7, cx + r * 0.7, cy + r * 0.7], fill=(150, 150, 160), outline=INK, width=lw(2))
    for k in range(24):
        a = k * math.pi / 12
        d.line([cx + math.cos(a) * r * 0.78, cy + math.sin(a) * r * 0.78, cx + math.cos(a) * r * 0.95, cy + math.sin(a) * r * 0.95], fill=INK, width=lw(2))
    hx = S * 0.76
    d.ellipse([hx - 30, cy - 30, hx + 30, cy + 30], fill=(200, 200, 206), outline=INK, width=lw(3))
    for a in (0, 2.1, 4.2):
        d.line([hx, cy, hx + math.cos(a) * 70, cy + math.sin(a) * 70], fill=(200, 200, 206), width=lw(9))
        d.ellipse([hx + math.cos(a) * 70 - 12, cy + math.sin(a) * 70 - 12, hx + math.cos(a) * 70 + 12, cy + math.sin(a) * 70 + 12], fill=(220, 200, 90), outline=INK)
    for y in (S * 0.12, S * 0.88):
        d.rectangle([S * 0.02, y - 26, S * 0.08, y + 26], fill=(40, 44, 50))
    return im


def dartboard():
    im = canvas((120, 76, 48))
    d = ImageDraw.Draw(im)
    cx = cy = S / 2
    for i, r in enumerate((0.48, 0.44, 0.36, 0.3, 0.22, 0.17, 0.08, 0.04)):
        rr = S * r
        cols = [(30, 30, 30), (220, 40, 40), (246, 236, 210), (40, 150, 70), (246, 236, 210), (220, 40, 40), (40, 150, 70), (220, 40, 40)]
        d.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], fill=cols[i], outline=INK, width=lw(2))
    for k in range(20):
        a = k * math.pi / 10
        d.line([cx, cy, cx + math.cos(a) * S * 0.44, cy + math.sin(a) * S * 0.44], fill=INK, width=lw(1.5))
    for (a, r) in ((0.3, 0.12), (2.4, 0.26), (4.0, 0.06)):
        x, y = cx + math.cos(a) * S * r, cy + math.sin(a) * S * r
        d.line([x, y, x + 24, y - 30], fill=(60, 60, 70), width=lw(4))
        d.polygon([(x + 24, y - 30), (x + 40, y - 60), (x + 50, y - 30)], fill=(250, 200, 40), outline=INK)
    return im


def plant_leaves():
    base = (236, 240, 232)
    im = canvas(shade(base, 0.82))
    d = ImageDraw.Draw(im)
    for _ in range(40):
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        a = rnd.uniform(0, math.tau)
        L = rnd.uniform(60, 110)
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                px, py = x + ox, y + oy
                tip = (px + math.cos(a) * L, py + math.sin(a) * L)
                side = (math.cos(a + 1.57) * L * 0.35, math.sin(a + 1.57) * L * 0.35)
                mid = (px + math.cos(a) * L * 0.5, py + math.sin(a) * L * 0.5)
                d.polygon([(px, py), (mid[0] + side[0], mid[1] + side[1]), tip, (mid[0] - side[0], mid[1] - side[1])], fill=shade(base, rnd.uniform(0.9, 1.05)), outline=shade(base, 0.62))
                d.line([(px, py), tip], fill=shade(base, 0.7), width=lw(1.5))
    return im


def cork_board():
    """доска с фотографиями и красными нитками"""
    base = (200, 150, 100)
    im = canvas(base)
    d = ImageDraw.Draw(im)
    for _ in range(500):
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        d.ellipse([x - 3, y - 3, x + 3, y + 3], fill=shade(base, rnd.uniform(0.8, 1.1)))
    d.rectangle([0, 0, S - 1, S - 1], outline=(110, 70, 40), width=lw(10))
    d.rectangle([0, 0, S - 1, S - 1], outline=INK, width=lw(3))
    spots = [(0.24, 0.24), (0.7, 0.2), (0.5, 0.55), (0.2, 0.74), (0.78, 0.72)]
    pts = [(S * x, S * y) for (x, y) in spots]
    for a, b in ((0, 2), (1, 2), (2, 3), (2, 4), (0, 1)):
        d.line([pts[a], pts[b]], fill=(220, 30, 40), width=lw(3))
    for k, (x, y) in enumerate(pts):
        w, h = 70, 86
        d.rectangle([x - w, y - h, x + w, y + h], fill=(250, 250, 246), outline=INK, width=lw(2))
        d.rectangle([x - w + 10, y - h + 10, x + w - 10, y + h - 34], fill=(150, 156, 170))
        d.ellipse([x - 26, y - h + 24, x + 26, y - 10], fill=(220, 200, 180), outline=INK, width=lw(1))
        d.chord([x - 50, y - 16, x + 50, y + h - 30], 180, 360, fill=(60, 60, 70))
        if k == 2:
            d.line([x - w + 10, y - h + 10, x + w - 10, y + h - 34], fill=(220, 30, 40), width=lw(4))
            d.line([x + w - 10, y - h + 10, x - w + 10, y + h - 34], fill=(220, 30, 40), width=lw(4))
        d.ellipse([x - 10, y - h - 10, x + 10, y - h + 10], fill=(220, 30, 40), outline=INK, width=lw(1.5))
    d.rectangle([S * 0.58, S * 0.4, S * 0.92, S * 0.5], fill=(250, 240, 120), outline=INK, width=lw(1.5))
    d.text((S * 0.6, S * 0.41), "ПЛАН", font=font(0.06), fill=(40, 40, 50))
    return im


def vent():
    base = (220, 220, 224)
    im = canvas(base)
    d = ImageDraw.Draw(im)
    d.rectangle([10, 10, S - 10, S - 10], fill=base, outline=INK, width=lw(3))
    for k in range(10):
        y = 30 + k * (S - 60) / 10
        d.rectangle([30, y, S - 30, y + 18], fill=(60, 60, 70))
    return im


def exit_sign():
    im = canvas((40, 170, 80))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, S - 1, S - 1], fill=(40, 170, 80), outline=(250, 250, 250), width=lw(10))
    text_c(d, S / 2, S * 0.3, "ВЫХОД", font(0.2), (250, 250, 250))
    return im


def punch_bag():
    base = (190, 40, 40)
    im = canvas(base)
    d = ImageDraw.Draw(im)
    for x in range(0, S, 40):
        d.line([x, 0, x, S], fill=shade(base, 0.86), width=lw(2))
    d.rectangle([0, S * 0.4, S, S * 0.6], fill=(30, 30, 34))
    text_c(d, S / 2, S * 0.44, "BOX", font(0.09), (250, 250, 250))
    return im


def backgammon():
    """нарды: доска с треугольниками и фишками"""
    im = canvas((150, 96, 56))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, S - 1, S - 1], fill=(120, 74, 40), outline=INK, width=lw(4))
    x0, y0, x1, y1 = 24, 24, S - 24, S - 24
    d.rectangle([x0, y0, x1, y1], fill=(236, 214, 170))
    mx = S / 2
    d.rectangle([mx - 12, y0, mx + 12, y1], fill=(120, 74, 40))
    w = (mx - 12 - x0) / 6
    for half in (0, 1):
        bx = x0 if half == 0 else mx + 12
        for k in range(6):
            c = (170, 50, 40) if k % 2 == 0 else (40, 40, 46)
            xa = bx + k * w
            d.polygon([(xa, y0), (xa + w, y0), (xa + w / 2, y0 + (y1 - y0) * 0.42)], fill=c)
            c2 = (40, 40, 46) if k % 2 == 0 else (170, 50, 40)
            d.polygon([(xa, y1), (xa + w, y1), (xa + w / 2, y1 - (y1 - y0) * 0.42)], fill=c2)
    for (k, n, white, top) in ((0, 5, True, True), (4, 3, False, True), (7, 4, False, False), (11, 2, True, False), (9, 3, True, True)):
        bx = x0 + k * w + (24 if k >= 6 else 0)
        for j in range(n):
            cy = y0 + w * 0.5 + j * w * 0.9 if top else y1 - w * 0.5 - j * w * 0.9
            d.ellipse([bx + 2, cy - w / 2 + 2, bx + w - 2, cy + w / 2 - 2], fill=(246, 244, 236) if white else (50, 30, 26), outline=INK, width=lw(1.5))
    for (x, y, n) in ((0.62, 0.5, 5), (0.7, 0.46, 3)):
        d.rounded_rectangle([S * x - 18, S * y - 18, S * x + 18, S * y + 18], radius=6, fill=(250, 250, 250), outline=INK, width=lw(2))
        d.ellipse([S * x - 4, S * y - 4, S * x + 4, S * y + 4], fill=(30, 30, 30))
    return im


def kitchen_shelf():
    """полка с банками, кастрюлями (тайл по горизонтали)"""
    im = canvas((246, 246, 240))
    d = ImageDraw.Draw(im)
    for row in range(2):
        yb = (row + 1) * S / 2 - 16
        d.rectangle([0, yb, S, yb + 16], fill=(200, 150, 100), outline=INK, width=lw(2))
        x = 10
        k = 0
        while x < S - 60:
            kind = (k + row) % 3
            if kind == 0:   # банка с соленьями
                d.rounded_rectangle([x, yb - 110, x + 70, yb], radius=12, fill=(200, 230, 240), outline=INK, width=lw(2))
                for j in range(4):
                    d.ellipse([x + 8 + j * 12, yb - 90 + j * 18, x + 34 + j * 12, yb - 64 + j * 18], fill=(90, 160, 70) if row else (230, 80, 50))
                d.rectangle([x - 2, yb - 124, x + 72, yb - 108], fill=(220, 50, 50), outline=INK, width=lw(1.5))
                x += 84
            elif kind == 1:  # кастрюля
                d.rectangle([x, yb - 80, x + 100, yb], fill=(236, 236, 240), outline=INK, width=lw(2))
                d.rectangle([x - 12, yb - 70, x, yb - 60], fill=(60, 60, 70))
                d.rectangle([x + 100, yb - 70, x + 112, yb - 60], fill=(60, 60, 70))
                for j in range(3):
                    d.ellipse([x + 16 + j * 26, yb - 50, x + 34 + j * 26, yb - 32], fill=(220, 60, 60))
                x += 124
            else:            # чайник
                d.ellipse([x, yb - 80, x + 84, yb], fill=(240, 200, 60), outline=INK, width=lw(2))
                d.line([x + 80, yb - 40, x + 108, yb - 70], fill=(240, 200, 60), width=lw(8))
                d.rectangle([x + 34, yb - 94, x + 50, yb - 78], fill=(40, 40, 46))
                x += 120
            k += 1
    return im


def bar_sign():
    """вывеска бара (неон, светится)"""
    im = canvas((30, 24, 34))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([10, 10, S - 10, S - 10], radius=40, outline=(255, 90, 160), width=lw(8))
    text_c(d, S / 2, S * 0.26, "БАР", font(0.3), (255, 210, 90), lw(3), (255, 120, 60))
    d.line([S * 0.2, S * 0.76, S * 0.8, S * 0.76], fill=(120, 220, 255), width=lw(6))
    return im


def chalkboard():
    """доска-меню / «правила» мелом"""
    im = canvas((50, 70, 60))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, S - 1, S - 1], fill=(50, 70, 60), outline=(150, 100, 60), width=lw(12))
    text_c(d, S / 2, 30, "ПРАВИЛА", font(0.08), (246, 246, 240))
    for k, t in enumerate(("1. Своих не бросаем", "2. Слово держим", "3. Общак — святое", "4. Без шума")):
        d.text((40, 110 + k * 70), t, font=font(0.055, False), fill=(240, 240, 230))
    return im


def shield_sign():
    """табличка на двери кабинета"""
    im = canvas(GOLD)
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, S - 1, S - 1], fill=GOLD, outline=INK, width=lw(6))
    d.rectangle([20, 20, S - 21, S - 21], outline=GOLD_D, width=lw(3))
    text_c(d, S / 2, S * 0.3, "ПАХАН", font(0.2), (60, 30, 20))
    return im


CELLS = [
    # 0..7
    white(), parquet(), checker(), damask(), wood_panel(), brick(), concrete(), rug(),
    # 8..15
    wall_carpet(), leather(), fabric(), wood_grain(), metal(), ceiling(), window_blinds(), door_wood(),
    # 16..23
    door_steel(), painting_landscape(), painting_portrait(), poster_car(), tv_screen(), cctv(), bookshelf(), bottles(),
    # 24..31
    banknote(), money_side(), felt(), card_table(), city_map(), emblem(), radiator(), wall_tiles(),
    # 32..39
    marble(), aquarium(), wall_clock(), calendar(), gym_mat(), cardboard(), crate(), newspaper(),
    # 40..47
    lamp_glow(), safe_door(), dartboard(), plant_leaves(), cork_board(), vent(), exit_sign(), punch_bag(),
    # 48..55
    backgammon(), kitchen_shelf(), bar_sign(), chalkboard(), shield_sign(), stucco(), rug((40, 70, 130), (150, 36, 44), (246, 236, 210)), damask((246, 236, 214)),
]


def main():
    atlas = Image.new("RGB", (N * CELL, N * CELL), (255, 0, 255))
    for i, im in enumerate(CELLS):
        im = im.resize((IN, IN), Image.LANCZOS)
        cx, cy = (i % N) * CELL, (i // N) * CELL
        padded = Image.new("RGB", (CELL, CELL))
        padded.paste(im.resize((CELL, CELL), Image.NEAREST), (0, 0))
        padded.paste(im, (PAD, PAD))
        top = im.crop((0, IN - PAD, IN, IN)); bot = im.crop((0, 0, IN, PAD))
        lef = im.crop((IN - PAD, 0, IN, IN)); rig = im.crop((0, 0, PAD, IN))
        padded.paste(top, (PAD, 0)); padded.paste(bot, (PAD, PAD + IN))
        padded.paste(lef, (0, PAD)); padded.paste(rig, (PAD + IN, PAD))
        atlas.paste(padded, (cx, cy))
    atlas.save("assets/textures/interior_atlas.png")
    print("ячеек:", len(CELLS))


if __name__ == "__main__":
    main()
