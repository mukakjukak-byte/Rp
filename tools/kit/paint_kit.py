"""Общие кисти для атласов зданий (рисуется в 2x и уменьшается, обводка чёрная).
import: sys.path.insert(0, "tools/kit"); import paint_kit as K; K.init(2048); ... K.save(png, json)"""
import json, math
from PIL import Image, ImageDraw, ImageFont

S = 2
INK = (14, 14, 18)
WHITE = (255, 255, 250)
GOLD = (252, 200, 56)
FONT = "/usr/share/fonts/opentype/inter/Inter-Black.otf"
img = d = None
A = 2048
UV = {}
PX = 100

def init(size=2048, bg=(236, 226, 206)):
    global img, d, A
    A = size
    img = Image.new("RGB", (A * S, A * S), bg)
    d = ImageDraw.Draw(img)

def region(name, x, y, w, h, px):
    """Область атласа (в px итоговой картинки); px — пикселей на метр для P()."""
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
    if gw < 2 or gh < 2:
        return
    lay = Image.new("RGBA", (gw, gh), (0, 0, 0, 0))
    ld = ImageDraw.Draw(lay)
    for off, wd in ((0.16, 0.17), (0.42, 0.07)):
        p0 = int(gw * off)
        ld.polygon([(p0, gh), (p0 + int(gw * wd), gh), (p0 + int(gw * wd) + int(gh * k), 0), (p0 + int(gh * k), 0)], fill=(255, 255, 255, alpha))
    sub = img.crop((gx0, gy0, gx1, gy1)).convert("RGBA")
    img.paste(Image.alpha_composite(sub, lay).convert("RGB"), (gx0, gy0))

def glass(box, lit=False, top=(160, 222, 250), bot=(74, 140, 214)):
    if lit:
        vgrad(box, (255, 236, 160), (250, 180, 80))
    else:
        vgrad(box, top, bot)
        x0, y0, x1, y1 = box
        cx, cy, r = x0 + (x1 - x0) * 0.66, y0 + (y1 - y0) * 0.2, (x1 - x0) * 0.14
        for dx, rr in ((-0.9, 0.8), (0, 1.0), (0.9, 0.75)):
            d.ellipse([cx + dx * r - rr * r, cy - rr * r * 0.6, cx + dx * r + rr * r, cy + rr * r * 0.6], fill=(200, 234, 252))
    glints(box)

def mask_paste(box, draw_fn, mask_fn):
    """Рисует draw_fn(box) на временной картинке и вклеивает по маске mask_fn(draw, box) — для арок и кругов."""
    global d, img
    x0, y0, x1, y1 = [int(v) for v in box]
    keep_d, keep_img = d, img
    t = keep_img.crop((x0, y0, x1, y1))
    img, d = t, ImageDraw.Draw(t)
    draw_fn((0, 0, x1 - x0, y1 - y0))
    m = Image.new("L", t.size, 0)
    mask_fn(ImageDraw.Draw(m), (0, 0, x1 - x0, y1 - y0))
    img, d = keep_img, keep_d
    img.paste(t, (x0, y0), m)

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

def bricks(box, base, row=0.25, bw=0.55, jitter=10, line=None):
    """Кирпичная кладка с тёмными швами."""
    x0, y0, x1, y1 = [int(v) for v in box]
    line = line or tuple(int(v * 0.7) for v in base)
    d.rectangle([x0, y0, x1, y1], fill=base)
    rh, w = max(2, P(row)), max(4, P(bw))
    r = 0
    y = y0
    import random
    while y < y1:
        x = x0 - (w // 2 if r % 2 else 0)
        while x < x1:
            k = random.randint(-jitter, jitter)
            d.rectangle([max(x0, x), y, min(x1, x + w), min(y1, y + rh)], fill=tuple(max(0, min(255, v + k)) for v in base), outline=line, width=S)
            x += w
        y += rh
        r += 1

def swatches(colors, x, y):
    for i, (k, c) in enumerate(colors.items()):
        ox, oy, w, h = region("sw_" + k, x + (i % 12) * 40, y + (i // 12) * 40, 32, 32, 100)
        d.rectangle([ox, oy, ox + w, oy + h], fill=c)

def save(png, uv_json):
    img.resize((A, A), Image.LANCZOS).save(png)
    json.dump(UV, open(uv_json, "w"), indent=1)
    print("ok", len(UV))
