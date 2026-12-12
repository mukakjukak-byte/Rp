# Атлас фасадов нового города -> assets/textures/bgen_atlas.png (+ tools/city2/cells.json)
# 8x8 ячеек по 512 px; ячейка = модуль 3x3 м (один этаж, один шаг окна): 160 px на метр.
# Масштаб — под рост игрока 1.73 м: дверь подъезда 2.2 м, окно 1.5x1.5 м с подоконником на 0.9 м,
# перила балкона 1.05 м, бетонный забор 2.5 м.
# Альфа = маска покраски: 255 — стена (шейдер умножает на цвет дома), 0 — окна, двери, металл, кирпич.
# Ячейки тайлятся (шейдер берёт fract(UV)), поля 16 px — копия противоположного края.
# Рисуем вдвое крупнее и уменьшаем: мягкие края без «лесенки».
import json, math, random
from PIL import Image, ImageDraw, ImageFilter, ImageFont

CELL = 512
PAD = 16
IN = CELL - 2 * PAD          # 480 px на 3 м
SS = 2                       # суперсэмплинг
PX = IN * SS / 3.0           # px на метр при рисовании
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
INK = (40, 32, 60)
OUT = "assets/textures/bgen_atlas.png"

atlas = Image.new("RGBA", (CELL * 8, CELL * 8), (0, 0, 0, 0))
cells = {}
rng = random.Random(7)


def m(v):
    return int(round(v * PX))


class C:
    """Холст ячейки: цвет + маска покраски. Координаты в метрах, y — от низа модуля вверх."""
    def __init__(self, base=(235, 232, 225), tint=True, w=3.0, h=3.0):
        self.W, self.H = m(w), m(h)
        self.im = Image.new("RGB", (self.W, self.H), base)
        self.mk = Image.new("L", (self.W, self.H), 255 if tint else 0)
        self.d = ImageDraw.Draw(self.im)
        self.dm = ImageDraw.Draw(self.mk)
        self.h = h

    def box(self, x0, y0, x1, y1):
        return [m(x0), self.H - m(y1), m(x1), self.H - m(y0)]

    def rect(self, x0, y0, x1, y1, fill, mask=0, ink=0.0, r=0.0):
        b = self.box(x0, y0, x1, y1)
        w = m(ink) if ink > 0 else 0
        if r > 0:
            self.d.rounded_rectangle(b, m(r), fill=fill, outline=INK if w else None, width=w)
            self.dm.rounded_rectangle(b, m(r), fill=mask)
        else:
            self.d.rectangle(b, fill=fill, outline=INK if w else None, width=w)
            self.dm.rectangle(b, fill=mask)

    def line(self, x0, y0, x1, y1, col=INK, w=0.03, mask=None):
        p = [m(x0), self.H - m(y0), m(x1), self.H - m(y1)]
        self.d.line(p, fill=col, width=max(1, m(w)))
        if mask is not None:
            self.dm.line(p, fill=mask, width=max(1, m(w)))

    def poly(self, pts, fill, mask=0, ink=0.0):
        q = [(m(x), self.H - m(y)) for x, y in pts]
        self.d.polygon(q, fill=fill, outline=INK if ink else None, width=m(ink) if ink else 1)
        self.dm.polygon(q, fill=mask)

    def ellipse(self, x0, y0, x1, y1, fill, mask=0, ink=0.0):
        b = self.box(x0, y0, x1, y1)
        self.d.ellipse(b, fill=fill, outline=INK if ink else None, width=m(ink) if ink else 0)
        self.dm.ellipse(b, fill=mask)

    def noise(self, amp=6, scale=0.25, seed=0):
        """Мультяшный стиль: стены плоские, без пятен."""
        return
        r = random.Random(seed)
        n = Image.new("L", (max(2, int(3 / scale)), max(2, int(self.h / scale))), 128)
        nd = n.load()
        for y in range(n.size[1]):
            for x in range(n.size[0]):
                nd[x, y] = 128 + r.randint(-amp, amp)
        n = n.resize((self.W, self.H), Image.BICUBIC).filter(ImageFilter.GaussianBlur(m(0.08)))
        px = self.im.load(); npx = n.load()
        for y in range(0, self.H):
            for x in range(0, self.W):
                k = npx[x, y] - 128
                r_, g_, b_ = px[x, y]
                px[x, y] = (max(0, min(255, r_ + k)), max(0, min(255, g_ + k)), max(0, min(255, b_ + k)))

    def text(self, s, x, y, size, col, anchor="mm", font=FONT):
        f = ImageFont.truetype(font, m(size))
        self.d.text((m(x), self.H - m(y)), s, font=f, fill=col, anchor=anchor)

    def text_fit(self, s, cx, cy, maxw, size, col, stroke=0.0, stroke_col=INK):
        sz = size
        while True:
            f = ImageFont.truetype(FONT, m(sz))
            bb = self.d.textbbox((0, 0), s, font=f)
            if bb[2] - bb[0] <= m(maxw) or sz < 0.1:
                break
            sz *= 0.94
        self.d.text((m(cx), self.H - m(cy)), s, font=f, fill=col, anchor="mm",
                    stroke_width=m(stroke) if stroke else 0, stroke_fill=stroke_col)

    def done(self):
        rgb = self.im.resize((IN if self.W == m(3) else self.W // SS, self.H // SS), Image.LANCZOS)
        mk = self.mk.resize(rgb.size, Image.LANCZOS)
        rgb.putalpha(mk)
        return rgb


def put(name, idx, img):
    """В ячейку idx с полями-обёрткой (тайлинг без швов на мип-мапах)."""
    cx, cy = idx % 8, idx // 8
    w, h = img.size
    if (w, h) != (IN, IN):
        img = img.resize((IN, IN), Image.LANCZOS)
    big = Image.new("RGBA", (IN * 3, IN * 3))
    for i in range(3):
        for j in range(3):
            big.paste(img, (i * IN, j * IN))
    tile = big.crop((IN - PAD, IN - PAD, 2 * IN + PAD, 2 * IN + PAD))
    atlas.paste(tile, (cx * CELL, cy * CELL))
    cells[name] = idx


# ------------------------------------------------------------------ элементы
GLASS_TOP = (168, 232, 255)     # яркое мультяшное стекло (как у домов прежнего города)
GLASS_BOT = (64, 170, 232)
FRAME = (246, 246, 242)


def glass(c, x0, y0, x1, y1, curtain=None, lit=False, dark=False):
    """Стекло: вертикальный градиент неба, диагональный блик, иногда шторы."""
    b = c.box(x0, y0, x1, y1)
    top, bot = (GLASS_TOP, GLASS_BOT) if not dark else ((70, 96, 130), (36, 48, 72))
    if lit:
        top, bot = (255, 226, 150), (238, 176, 96)
    for i in range(b[1], b[3] + 1):
        t = (i - b[1]) / max(1, b[3] - b[1])
        col = tuple(int(top[k] * (1 - t) + bot[k] * t) for k in range(3))
        c.d.line([b[0], i, b[2], i], fill=col)
    c.dm.rectangle(b, fill=0)
    if curtain:
        cw = (x1 - x0) * 0.28
        c.poly([(x0, y1), (x0 + cw, y1), (x0 + cw * 0.55, y0 + (y1 - y0) * 0.35), (x0, y0)], curtain)
        c.poly([(x1, y1), (x1 - cw * 0.8, y1), (x1 - cw * 0.4, y0 + (y1 - y0) * 0.5), (x1, y0)], curtain)
    if not lit:
        # блик неба: две диагональные полосы
        w = x1 - x0; h = y1 - y0
        hl = (246, 252, 255) if not dark else (120, 146, 180)
        c.poly([(x0 + w * 0.15, y1), (x0 + w * 0.38, y1), (x0, y1 - h * 0.55), (x0, y1 - h * 0.25)], hl)
        c.poly([(x0 + w * 0.5, y1), (x0 + w * 0.58, y1), (x0 + w * 0.05, y0 + h * 0.1), (x0, y0 + h * 0.1)], hl)


def window(c, x0, y0, x1, y1, frame=FRAME, mull="t", sill=True, curtain=None, lit=False, lintel=None):
    """Окно с рамой, импостом и подоконником; толстый контур тушью."""
    f = 0.07
    if lintel:
        c.rect(x0 - 0.12, y1, x1 + 0.12, y1 + 0.16, lintel, 0, 0.025)
    c.rect(x0, y0, x1, y1, frame, 0, 0.05, 0.12)
    glass(c, x0 + f, y0 + f, x1 - f, y1 - f, curtain, lit)
    if mull == "t":       # Т-образный импост: форточка сверху
        xm = (x0 + x1) / 2
        c.rect(xm - 0.035, y0 + f, xm + 0.035, y1 - f, frame)
        c.rect(x0 + f, y1 - (y1 - y0) * 0.3 - 0.03, x1 - f, y1 - (y1 - y0) * 0.3 + 0.03, frame)
    elif mull == "v":
        xm = (x0 + x1) / 2
        c.rect(xm - 0.035, y0 + f, xm + 0.035, y1 - f, frame)
    c.d.rounded_rectangle(c.box(x0, y0, x1, y1), m(0.12), outline=INK, width=m(0.05))
    if sill:
        c.rect(x0 - 0.1, y0 - 0.09, x1 + 0.1, y0 + 0.02, (226, 226, 230), 0, 0.025)


def door(c, x0, y0, x1, y1, col=(120, 84, 60), glassy=False, double=False, handle=True):
    c.rect(x0 - 0.08, y0, x1 + 0.08, y1 + 0.08, (88, 84, 96), 0, 0.03)          # коробка
    c.rect(x0, y0, x1, y1, col, 0, 0.03)
    halves = [(x0, (x0 + x1) / 2), ((x0 + x1) / 2, x1)] if double else [(x0, x1)]
    for a, b in halves:
        c.d.rectangle(c.box(a, y0, b, y1), outline=INK, width=m(0.03))
        if glassy:
            glass(c, a + 0.12, y0 + 1.0, b - 0.12, y1 - 0.15)
            c.d.rectangle(c.box(a + 0.12, y0 + 1.0, b - 0.12, y1 - 0.15), outline=INK, width=m(0.025))
        else:
            # филёнки
            sh = tuple(max(0, v - 22) for v in col)
            c.rect(a + 0.12, y0 + 1.15, b - 0.12, y1 - 0.15, sh, 0, 0.02)
            c.rect(a + 0.12, y0 + 0.15, b - 0.12, y0 + 1.0, sh, 0, 0.02)
    if handle:
        hx = (x0 + x1) / 2 - 0.1 if double else x1 - 0.14
        c.rect(hx, y0 + 0.98, hx + 0.05, y0 + 1.2, (220, 210, 150), 0, 0.012)
        if double:
            c.rect(hx + 0.15, y0 + 0.98, hx + 0.2, y0 + 1.2, (220, 210, 150), 0, 0.012)


def plinth(c, h=0.3, col=(150, 146, 152)):
    """Цоколь у земли (не красится): все дома стоят на одинаковой серой полосе."""
    c.rect(0, 0, 3, h, col, 0)
    c.line(0, h, 3, h, INK, 0.03)


def seams(c, col=(200, 196, 190), w=0.025, slab=True):
    """Швы панелей: вертикальные по краям модуля, горизонтальный — у перекрытия."""
    c.line(0.0, 0, 0.0, 3, col, w, 255)
    c.line(3.0, 0, 3.0, 3, col, w, 255)
    if slab:
        c.rect(0, 2.78, 3, 3.0, tuple(v - 10 for v in c.im.getpixel((5, 5))), 255)
        c.line(0, 2.78, 3, 2.78, col, w, 255)


def bricks(c, col=(178, 82, 62), mortar=(214, 196, 184), x0=0, y0=0, x1=3, y1=3, bh=0.075, bw=0.25, mask=0, var=10, seed=1):
    r = random.Random(seed)
    c.rect(x0, y0, x1, y1, mortar, mask)
    y = y0; row = 0
    while y < y1 - 0.001:
        off = (row % 2) * bw / 2
        x = x0 - off
        while x < x1:
            v = r.randint(-var, var)
            cc = tuple(max(0, min(255, k + v)) for k in col)
            a, b = max(x0, x + 0.012), min(x1, x + bw - 0.012)
            if b > a:
                c.rect(a, y + 0.012, b, min(y1, y + bh - 0.012), cc, mask)
            x += bw
        y += bh; row += 1


# ================================================================== ячейки
WALL = (236, 233, 226)   # белёсая стена: красится цветом дома


def panel_base(seed):
    c = C(WALL)
    c.noise(5, 0.4, seed)
    seams(c)
    return c


# --- панелька 9 этажей (П-44 по мотивам): светлые панели, широкие окна
def P_win(cur, seed, lit=False):
    c = panel_base(seed)
    window(c, 0.6, 0.85, 2.4, 2.4, curtain=cur, lit=lit)
    return c.done()

put("P_win", 0, P_win(None, 1))
put("P_win2", 1, P_win((236, 196, 120), 2))
put("P_blank", 2, panel_base(3).done())


def P_entrance():
    c = panel_base(4)
    plinth(c)
    door(c, 0.7, 0.3, 2.3, 2.55, (96, 120, 150), glassy=True, double=True)
    # табличка с номерами квартир и лампа
    c.rect(1.15, 2.62, 1.85, 2.76, (60, 110, 180), 0, 0.02)
    c.text("1–36", 1.5, 2.69, 0.11, (255, 255, 255))
    c.rect(2.45, 2.2, 2.75, 2.38, (255, 236, 170), 0, 0.02)
    c.rect(0.25, 1.5, 0.6, 1.95, (230, 230, 230), 0, 0.02)          # домофон/объявления
    c.line(0.3, 1.85, 0.55, 1.85, (120, 120, 120), 0.02); c.line(0.3, 1.75, 0.55, 1.75, (120, 120, 120), 0.02)
    return c.done()

put("P_entrance", 3, P_entrance())


def P_stair():
    c = panel_base(5)
    window(c, 1.1, 0.4, 1.9, 2.5, mull="v", sill=False)
    return c.done()

put("P_stair", 4, P_stair())


def P_ground():
    c = panel_base(6)
    plinth(c)
    window(c, 0.6, 0.95, 2.4, 2.4)
    for i in range(6):   # решётка первого этажа
        x = 0.72 + i * 0.3
        c.line(x, 0.95, x, 2.4, (70, 70, 84), 0.035)
    c.line(0.6, 1.7, 2.4, 1.7, (70, 70, 84), 0.035)
    return c.done()

put("P_ground", 5, P_ground())


def balcony_front():
    """Фронт балкона: верх — перила с поручнем (1.05 м), низ — цветные панели с ребрами. Красится."""
    c = C(WALL)
    c.noise(4, 0.4, 9)
    for i in range(7):
        x = 0.2 + i * 0.43
        c.rect(x, 0.12, x + 0.3, 1.0, tuple(v - 12 for v in WALL), 255)
        c.line(x, 0.12, x, 1.0, (190, 186, 180), 0.02, 255)
    c.rect(0, 1.0, 3, 1.12, (150, 150, 160), 0, 0.02)      # поручень
    c.rect(0, 0, 3, 0.12, (170, 168, 172), 0, 0.02)
    # верх ячейки — остекление лоджии (для застеклённых балконов: v 1.2..3)
    window(c, 0.05, 1.25, 2.95, 2.9, mull="v", sill=False)
    c.line(1.0, 1.32, 1.0, 2.83, FRAME, 0.07); c.line(2.0, 1.32, 2.0, 2.83, FRAME, 0.07)
    return c.done()

put("P_balcony", 6, balcony_front())


def roof_edge():
    """Парапет/козырёк: бетон с жестяным отливом; низ — тёмная тень под карнизом."""
    c = C((214, 210, 204))
    c.noise(5, 0.3, 10)
    c.rect(0, 2.6, 3, 3, (150, 156, 166), 0, 0.025)
    c.rect(0, 0, 3, 0.25, (120, 118, 128), 0, 0.0)
    c.line(0, 0.25, 3, 0.25, INK, 0.03)
    return c.done()

put("roof_edge", 7, roof_edge())

# --- хрущёвка: силикатный кирпич (светлый, красится), узкие окна с деревянной рамой
KWALL = (238, 232, 218)


def k_base(seed):
    c = C(KWALL)
    bricks(c, (236, 230, 214), (218, 212, 198), bh=0.075, bw=0.25, mask=255, var=6, seed=seed)
    return c


def K_win(cur, seed):
    c = k_base(seed)
    window(c, 0.8, 0.9, 2.2, 2.35, frame=(250, 250, 246), curtain=cur, lintel=(214, 208, 196))
    return c.done()

put("K_win", 8, K_win(None, 11))
put("K_win2", 9, K_win((214, 120, 110), 12))
put("K_blank", 10, k_base(13).done())


def K_entrance():
    c = k_base(14)
    plinth(c)
    door(c, 1.0, 0.3, 2.0, 2.5, (128, 92, 68))
    c.rect(1.25, 2.62, 1.75, 2.78, (40, 90, 160), 0, 0.02)
    c.text("2", 1.5, 2.7, 0.12, (255, 255, 255))
    return c.done()

put("K_entrance", 11, K_entrance())


def K_stair():
    c = k_base(15)
    window(c, 1.15, 1.2, 1.85, 2.3, mull="v", sill=False)
    return c.done()

put("K_stair", 12, K_stair())

# --- красный кирпич (дореволюционный/старый центр): не красится
RED = (214, 82, 60)


def b_base(seed):
    c = C(RED, tint=False)
    bricks(c, RED, (204, 176, 160), seed=seed)
    return c


def B_win(cur, seed):
    c = b_base(seed)
    # арочное окно с замковым камнем
    c.ellipse(0.85, 1.95, 2.15, 2.75, (238, 226, 206), 0, 0.03)
    c.rect(0.85, 0.85, 2.15, 2.35, (238, 226, 206), 0, 0.0)
    c.d.rectangle(c.box(0.85, 0.85, 2.15, 2.35), outline=INK, width=m(0.03))
    c.ellipse(0.95, 2.05, 2.05, 2.65, FRAME, 0, 0.03)
    window(c, 0.95, 0.95, 2.05, 2.3, sill=True, curtain=cur)
    glass(c, 1.03, 2.31, 1.97, 2.55)
    c.rect(1.4, 2.62, 1.6, 2.8, (238, 226, 206), 0, 0.02)
    return c.done()

put("B_win", 13, B_win(None, 21))
put("B_win2", 14, B_win((120, 160, 110), 22))
put("B_blank", 15, b_base(23).done())


def awning(c, y0, cols):
    """Полосатая маркиза над витриной."""
    n = 8
    for i in range(n):
        x = i * 3 / n
        c.poly([(x, y0 + 0.55), (x + 3 / n, y0 + 0.55), (x + 3 / n, y0), (x, y0)], cols[i % 2])
    for i in range(n):
        x = i * 3 / n
        c.ellipse(x, y0 - 0.12, x + 3 / n, y0 + 0.12, cols[i % 2])
    c.line(0, y0 + 0.55, 3, y0 + 0.55, INK, 0.03)


def shop_window(c, x0, x1, y0=0.45, y1=2.35, goods=True, seed=0):
    r = random.Random(seed)
    c.rect(x0, y0, x1, y1, (80, 80, 92), 0, 0.035)
    glass(c, x0 + 0.08, y0 + 0.08, x1 - 0.08, y1 - 0.08, dark=False)
    if goods:  # полки с товаром за стеклом
        for sy in (0.85, 1.45):
            c.rect(x0 + 0.15, y0 + sy - 0.05, x1 - 0.15, y0 + sy, (150, 120, 96))
            x = x0 + 0.2
            while x < x1 - 0.35:
                w = r.uniform(0.12, 0.22); h = r.uniform(0.18, 0.4)
                c.rect(x, y0 + sy, x + w, y0 + sy + h, r.choice([(230, 90, 80), (250, 200, 70), (90, 160, 220), (120, 190, 110), (240, 240, 240)]), 0, 0.012)
                x += w + 0.05
    c.line((x0 + x1) / 2, y0, (x0 + x1) / 2, y1, (80, 80, 92), 0.05)


def B_shop():
    c = b_base(24)
    plinth(c, 0.45)
    shop_window(c, 0.25, 2.75, seed=3)
    awning(c, 2.3, [(214, 60, 60), (250, 246, 236)])
    return c.done()

put("B_shop", 16, B_shop())


def B_door():
    c = b_base(25)
    plinth(c, 0.3)
    door(c, 0.95, 0.3, 2.05, 2.45, (70, 110, 90), glassy=True)
    c.ellipse(0.85, 2.2, 2.15, 2.85, (238, 226, 206), 0, 0.03)
    glass(c, 1.05, 2.48, 1.95, 2.72)
    c.rect(2.3, 1.6, 2.75, 1.95, (40, 90, 160), 0, 0.02)
    c.text("12", 2.52, 1.77, 0.15, (255, 255, 255))
    return c.done()

put("B_door", 17, B_door())


def band():
    """Карниз и межэтажный пояс (светлый камень, красится): профили и сухарики."""
    c = C((236, 228, 210))
    c.noise(4, 0.3, 30)
    for y, h in ((0.0, 0.35), (0.35, 0.15), (2.4, 0.2), (2.6, 0.4)):
        c.rect(0, y, 3, y + h, tuple(v - (8 if h < 0.3 else 0) for v in (236, 228, 210)), 255)
        c.line(0, y, 3, y, (150, 140, 130), 0.025, 255)
    for i in range(12):
        x = 0.05 + i * 0.25
        c.rect(x, 2.4, x + 0.14, 2.6, (210, 200, 184), 255, 0.015)
    c.rect(0, 0.5, 3, 2.4, (236, 228, 210), 255)
    return c.done()

put("band", 18, band())

# --- штукатурка «сталинки»: светлая, красится; окна с наличником и сандриком
SWALL = (240, 236, 228)


def s_base(seed):
    c = C(SWALL)
    c.noise(6, 0.35, seed)
    c.line(0, 0.02, 3, 0.02, (200, 196, 188), 0.03, 255)
    return c


def S_win(cur, seed):
    c = s_base(seed)
    c.rect(0.72, 0.75, 2.28, 2.5, (252, 250, 246), 0, 0.03)           # наличник (белый)
    c.poly([(0.6, 2.55), (2.4, 2.55), (2.25, 2.72), (0.75, 2.72)], (252, 250, 246), 0, 0.03)   # сандрик
    window(c, 0.85, 0.9, 2.15, 2.38, curtain=cur, sill=True)
    return c.done()

put("S_win", 19, S_win(None, 31))
put("S_win2", 20, S_win((240, 210, 140), 32))
put("S_blank", 21, s_base(33).done())


def S_shop():
    c = s_base(34)
    plinth(c, 0.45, (130, 120, 120))
    shop_window(c, 0.2, 2.8, seed=5)
    awning(c, 2.3, [(40, 120, 90), (246, 240, 220)])
    return c.done()

put("S_shop", 22, S_shop())


def S_door():
    c = s_base(35)
    plinth(c, 0.3, (130, 120, 120))
    c.rect(0.7, 0.3, 2.3, 2.75, (252, 250, 246), 0, 0.03)
    door(c, 0.9, 0.3, 2.1, 2.5, (110, 70, 50), glassy=False, double=True)
    return c.done()

put("S_door", 23, S_door())

# --- современное: офисное стекло, витрины, автосалон, композит, профлист
def glass_curtain():
    c = C((70, 90, 120), tint=False)
    glass(c, 0, 0, 3, 3)
    for x in (0.0, 1.5, 3.0):
        c.rect(x - 0.05, 0, x + 0.05, 3, (190, 200, 212), 0, 0.0)
    c.rect(0, 2.8, 3, 3.0, (60, 70, 90), 0)                 # межэтажная плита
    c.line(0, 2.8, 3, 2.8, INK, 0.03); c.line(0, 0.02, 3, 0.02, INK, 0.03)
    for x in (0.0, 1.5, 3.0):
        c.line(x, 0, x, 3, INK, 0.025)
    return c.done()

put("glass_curtain", 24, glass_curtain())


def glass_band():
    """Ленточное остекление: стекло 0.9–2.7 м, ниже — цветная панель (красится)."""
    c = C((220, 226, 232))
    c.rect(0, 0, 3, 0.9, (226, 230, 236), 255)
    c.line(0, 0.45, 3, 0.45, (190, 196, 204), 0.02, 255)
    glass(c, 0, 0.9, 3, 2.75)
    c.rect(0, 2.75, 3, 3, (226, 230, 236), 255)
    for x in (0.0, 1.5, 3.0):
        c.rect(x - 0.045, 0.9, x + 0.045, 2.75, (196, 204, 214), 0, 0.0)
        c.line(x, 0.9, x, 2.75, INK, 0.02)
    c.line(0, 0.9, 3, 0.9, INK, 0.03); c.line(0, 2.75, 3, 2.75, INK, 0.03)
    return c.done()

put("glass_band", 25, glass_band())


def glass_lobby():
    c = C((220, 226, 232))
    glass(c, 0, 0.0, 3, 3)
    c.rect(0, 2.6, 3, 3.0, (60, 70, 90), 0, 0.02)
    door(c, 0.7, 0.0, 2.3, 2.4, (150, 160, 170), glassy=True, double=True)
    return c.done()

put("glass_lobby", 26, glass_lobby())


def shopfront():
    c = C((220, 226, 232), tint=False)
    shop_window(c, 0.0, 3.0, 0.2, 2.8, seed=9)
    return c.done()

put("shopfront", 27, shopfront())


def shop_door():
    c = C((220, 226, 232), tint=False)
    c.rect(0, 0, 3, 3, (80, 80, 92), 0)
    glass(c, 0.08, 0.0, 2.92, 2.9)
    door(c, 0.75, 0.0, 2.25, 2.3, (190, 196, 206), glassy=True, double=True, handle=True)
    c.rect(0.95, 2.45, 2.05, 2.75, (60, 170, 90), 0, 0.02)
    c.text("ОТКРЫТО", 1.5, 2.6, 0.14, (255, 255, 255))
    return c.done()

put("shop_door", 28, shop_door())


def showroom():
    """Витрина автосалона: высокое стекло без бликов-полос — внутри видны машины (стоят в зале)."""
    c = C((220, 226, 232), tint=False)
    b = c.box(0, 0, 3, 3)
    for i in range(b[1], b[3] + 1):
        t = (i - b[1]) / max(1, b[3] - b[1])
        col = tuple(int(a * (1 - t) + bb * t) for a, bb in zip((170, 205, 232), (120, 160, 200)))
        c.d.line([b[0], i, b[2], i], fill=col)
    c.poly([(0.4, 3), (0.9, 3), (0, 1.6), (0, 0.9)], (226, 240, 252))
    c.rect(-0.04, 0, 0.04, 3, (200, 206, 214), 0); c.rect(2.96, 0, 3.04, 3, (200, 206, 214), 0)
    c.line(0, 0, 0, 3, INK, 0.03); c.line(3, 0, 3, 3, INK, 0.03)
    return c.done()

put("showroom", 29, showroom())


def composite():
    """Композитные кассеты (ТЦ, автосалон): швы-рустовка, красится."""
    c = C((236, 238, 242))
    for y in (0.0, 1.0, 2.0, 3.0):
        c.line(0, y, 3, y, (176, 182, 192), 0.03, 255)
    for x in (0.0, 1.5, 3.0):
        c.line(x, 0, x, 3, (176, 182, 192), 0.03, 255)
    for x in (0.0, 1.5):
        for y in (0.0, 1.0, 2.0):
            c.poly([(x + 0.05, y + 0.95), (x + 0.6, y + 0.95), (x + 0.05, y + 0.4)], (246, 248, 252), 255)
    return c.done()

put("composite", 30, composite())


def ribs():
    """Профлист (склады, гаражи, ангары): вертикальные трапеции, красится."""
    c = C((232, 234, 238))
    n = 12
    for i in range(n):
        x = i * 3 / n
        c.rect(x, 0, x + 0.07, 3, (206, 208, 214), 255)
        c.rect(x + 0.07, 0, x + 0.11, 3, (250, 250, 252), 255)
        c.line(x, 0, x, 3, (180, 182, 190), 0.015, 255)
    return c.done()

put("ribs", 31, ribs())


def roller_gate():
    c = C((232, 234, 238))
    c.rect(0, 0, 3, 3, (232, 234, 238), 255)
    c.rect(0.25, 0.0, 2.75, 2.7, (196, 200, 206), 0, 0.035)
    for i in range(26):
        y = 0.05 + i * 0.1
        c.line(0.28, y, 2.72, y, (160, 164, 172), 0.02)
    c.rect(0.15, 2.7, 2.85, 2.95, (110, 116, 128), 0, 0.025)
    c.rect(1.3, 0.1, 1.7, 0.22, (90, 90, 100), 0, 0.015)
    # жёлто-чёрная разметка на откосах
    for i in range(10):
        y = i * 0.27
        c.poly([(0.05, y), (0.2, y), (0.2, y + 0.13), (0.05, y + 0.13)], (250, 200, 40) if i % 2 == 0 else (40, 40, 40))
        c.poly([(2.8, y), (2.95, y), (2.95, y + 0.13), (2.8, y + 0.13)], (250, 200, 40) if i % 2 == 0 else (40, 40, 40))
    return c.done()

put("roller_gate", 32, roller_gate())


def garage_door():
    """Распашные ворота гаража 2.6x2.3 м: металл, красится в цвет конкретного гаража."""
    c = C((236, 236, 236))
    c.rect(0, 0, 3, 3, (206, 202, 196), 0)
    c.noise(5, 0.4, 40)
    c.rect(0.2, 0.0, 2.8, 2.35, (238, 238, 238), 255, 0.035)
    c.line(1.5, 0.0, 1.5, 2.35, INK, 0.03)
    for x0, x1 in ((0.32, 1.38), (1.62, 2.68)):
        c.rect(x0, 0.15, x1, 2.2, (226, 226, 226), 255, 0.015)
        c.line(x0, 1.18, x1, 1.18, (190, 190, 190), 0.02, 255)
    c.rect(1.0, 0.55, 2.0, 0.95, (232, 230, 230), 255, 0.015)       # калитка
    c.rect(1.38, 1.0, 1.44, 1.3, (60, 60, 60), 0); c.rect(1.56, 1.0, 1.62, 1.3, (60, 60, 60), 0)
    c.rect(1.32, 0.98, 1.68, 1.04, (60, 60, 60), 0)
    # ржавые подтёки
    for x in (0.45, 2.3):
        c.poly([(x, 2.2), (x + 0.08, 2.2), (x + 0.05, 1.6)], (190, 120, 80), 120)
    c.rect(0, 2.35, 3, 3, (206, 202, 196), 0)
    c.line(0, 2.35, 3, 2.35, INK, 0.03)
    c.rect(1.25, 2.5, 1.75, 2.75, (250, 250, 250), 0, 0.02)
    c.text("17", 1.5, 2.62, 0.16, (40, 40, 40))
    return c.done()

put("garage_door", 33, garage_door())


def garage_wall():
    c = C((244, 214, 150), tint=False)      # тёплая жёлтая штукатурка (а не серый бетон)
    for x in (0.0, 1.5, 3.0):
        c.line(x, 0, x, 3, (214, 180, 120), 0.03)
    c.rect(0, 0, 3, 0.3, (200, 120, 90), 0)
    c.line(0, 0.3, 3, 0.3, INK, 0.03)
    return c.done()

put("garage_wall", 34, garage_wall())


# --- частный сектор: вагонка, ставни, черепица
def siding(c, col=(240, 236, 226)):
    c.rect(0, 0, 3, 3, col, 255)
    y = 0.0
    while y < 3:
        c.rect(0, y, 3, y + 0.03, (200, 196, 186), 255)
        c.rect(0, y + 0.03, 3, y + 0.06, (250, 248, 242), 255)
        y += 0.2


def H_win(seed):
    c = C(); siding(c)
    window(c, 0.9, 0.9, 2.1, 2.2, frame=(250, 250, 250), mull="t", curtain=(250, 240, 220) if seed % 2 else None)
    for x0 in (0.45, 2.15):  # резные ставни
        c.rect(x0, 0.9, x0 + 0.4, 2.2, (70, 130, 90), 0, 0.03)
        for k in range(5):
            y = 1.0 + k * 0.24
            c.line(x0 + 0.06, y, x0 + 0.34, y, (40, 90, 60), 0.025)
    c.poly([(0.8, 2.25), (2.2, 2.25), (1.5, 2.6)], (250, 250, 250), 0, 0.03)     # резной наличник
    c.ellipse(1.42, 2.3, 1.58, 2.46, (70, 130, 90), 0, 0.015)
    return c.done()

put("H_win", 35, H_win(1))


def H_blank():
    c = C(); siding(c)
    return c.done()

put("H_blank", 36, H_blank())


def H_door():
    c = C(); siding(c)
    door(c, 1.0, 0.0, 2.0, 2.2, (150, 96, 60), glassy=True)
    c.rect(1.15, 2.3, 1.85, 2.5, (40, 90, 160), 0, 0.02)
    c.text("5", 1.5, 2.4, 0.13, (255, 255, 255))
    return c.done()

put("H_door", 37, H_door())


def roof_tiles():
    """Черепица (не красится): ряды полукруглых плиток, тень под каждым рядом."""
    c = C((196, 86, 62), tint=False)
    y = 3.0; row = 0
    while y > -0.3:
        off = (row % 2) * 0.15
        c.rect(0, y - 0.3, 3, y, (196, 86, 62))
        x = -off
        while x < 3.1:
            c.ellipse(x, y - 0.38, x + 0.3, y - 0.12, (212, 100, 72))
            c.d.arc(c.box(x, y - 0.38, x + 0.3, y - 0.12), 0, 180, fill=(140, 56, 44), width=m(0.03))
            x += 0.3
        c.line(0, y - 0.02, 3, y - 0.02, (150, 60, 46), 0.035)
        y -= 0.3; row += 1
    return c.done()

put("roof_tiles", 38, roof_tiles())


def roof_metal():
    """Кровля из профлиста (дачи, гаражи, склады): красится."""
    c = C((230, 232, 236))
    for i in range(10):
        x = i * 0.3
        c.rect(x, 0, x + 0.06, 3, (250, 250, 252), 255)
        c.rect(x + 0.06, 0, x + 0.09, 3, (190, 194, 202), 255)
    return c.done()

put("roof_metal", 39, roof_metal())


def roof_flat():
    """Плоская кровля: рубероид с заплатками и разводы."""
    c = C((124, 132, 158), tint=False)
    r = random.Random(51)
    for _ in range(6):
        x, y = r.uniform(0, 2.4), r.uniform(0, 2.4)
        c.rect(x, y, x + r.uniform(0.4, 0.9), y + r.uniform(0.3, 0.6), (98, 96, 104), 0, 0.0)
    for y in (0.0, 1.0, 2.0):
        c.line(0, y, 3, y, (90, 88, 96), 0.02)
    return c.done()

put("roof_flat", 40, roof_flat())


def concrete():
    c = C((216, 214, 210))
    c.noise(7, 0.35, 60)
    for i in range(14):
        rr = random.Random(i)
        x, y = rr.uniform(0, 3), rr.uniform(0, 3)
        c.ellipse(x, y, x + 0.04, y + 0.04, (190, 188, 184), 255)
    return c.done()

put("concrete", 41, concrete())


def fence_concrete():
    """Бетонный забор ПО-2 (панель 3x2.5 м): ромбы-«шашки», сверху низкий бортик. Низ ячейки — земля."""
    c = C((214, 212, 206))
    c.noise(6, 0.35, 70)
    c.rect(0, 2.5, 3, 3, (150, 160, 120), 0)            # выше забора (не видно — геометрия 2.5 м)
    c.rect(0, 2.35, 3, 2.5, (200, 198, 192), 255, 0.02)
    for i in range(6):
        for j in range(4):
            cx = 0.25 + i * 0.5; cy = 0.35 + j * 0.5
            c.poly([(cx, cy + 0.2), (cx + 0.2, cy), (cx, cy - 0.2), (cx - 0.2, cy)], (196, 194, 188), 255)
            c.line(cx - 0.2, cy, cx, cy + 0.2, (240, 238, 234), 0.02, 255)
            c.line(cx, cy + 0.2, cx + 0.2, cy, (240, 238, 234), 0.02, 255)
    c.line(0, 0, 0, 2.5, (150, 148, 144), 0.04, 255); c.line(3, 0, 3, 2.5, (150, 148, 144), 0.04, 255)
    # низ забора — тёмная полоса, по верху — светлый бортик (мультяшно, двумя тонами)
    c.rect(0, 0, 3, 0.3, (170, 168, 160), 255)
    c.line(0, 0.3, 3, 0.3, INK, 0.025)
    c.text_fit("ЧИБИ", 1.8, 1.2, 1.2, 0.38, (235, 70, 95), 0.03, (255, 255, 255))
    return c.done()

put("fence_concrete", 42, fence_concrete())


def fence_wood():
    """Деревянный штакетник/доски: красится (зелёный, голубой, коричневый)."""
    c = C((236, 230, 220))
    for i in range(10):
        x = 0.03 + i * 0.3
        c.poly([(x, 0), (x + 0.24, 0), (x + 0.24, 2.85), (x + 0.12, 3.0), (x, 2.85)], (240, 236, 228), 255, 0.02)
        c.line(x + 0.06, 0.3, x + 0.06, 2.6, (214, 208, 196), 0.015, 255)
    c.rect(0, 0.5, 3, 0.62, (200, 194, 184), 255, 0.015)
    c.rect(0, 2.3, 3, 2.42, (200, 194, 184), 255, 0.015)
    return c.done()

put("fence_wood", 43, fence_wood())


def fence_prof():
    c = C((234, 236, 240))
    for i in range(12):
        x = i * 0.25
        c.rect(x, 0, x + 0.08, 3, (208, 210, 216), 255)
        c.rect(x + 0.08, 0, x + 0.11, 3, (250, 250, 252), 255)
    c.rect(0, 2.85, 3, 3, (150, 150, 160), 0)
    return c.done()

put("fence_prof", 44, fence_prof())


def brick_plain():
    c = C(RED, tint=False)
    bricks(c, RED, (204, 176, 160), seed=80)
    return c.done()

put("brick", 45, brick_plain())


def metal():
    c = C((92, 96, 108), tint=False)
    c.noise(5, 0.4, 90)
    return c.done()

put("metal", 46, metal())


def white():
    c = C((244, 244, 244))
    return c.done()

put("white", 47, white())

# --- вывески: в ячейке три полосы 3x1 м (текст белый на цветном или цветной на белом)
SIGNS = [
    ("ПРОДУКТЫ", (40, 140, 70), (255, 255, 255)), ("АПТЕКА", (255, 255, 255), (40, 160, 90)), ("АВТОСАЛОН", (30, 60, 130), (255, 255, 255)),
    ("СУПЕРМАРКЕТ", (220, 50, 50), (255, 255, 255)), ("КАФЕ", (120, 70, 40), (255, 230, 170)), ("БАНК", (20, 90, 150), (255, 220, 90)),
    ("ГОСТИНИЦА", (110, 40, 90), (255, 255, 255)), ("ШКОЛА №1", (40, 90, 190), (255, 255, 255)), ("ГАРАЖИ", (60, 140, 210), (255, 255, 255)),
    ("ШИНОМОНТАЖ", (40, 40, 50), (255, 210, 50)), ("РЫНОК", (230, 120, 30), (255, 255, 255)), ("СТО", (40, 40, 50), (250, 200, 40)),
    ("МАГАЗИН", (60, 120, 190), (255, 255, 255)), ("ОДЕЖДА", (240, 120, 160), (255, 255, 255)), ("ПИЦЦА", (230, 70, 40), (255, 240, 200)),
    ("ШАУРМА", (250, 210, 60), (160, 40, 30)), ("ЦВЕТЫ", (255, 255, 255), (220, 60, 130)), ("САЛОН СВЯЗИ", (250, 200, 30), (40, 40, 40)),
    ("ПОЧТА", (30, 80, 170), (255, 255, 255)), ("АДМИНИСТРАЦИЯ", (30, 60, 150), (255, 226, 110)), ("ТЦ «ЧИБИ»", (120, 60, 200), (255, 255, 255)),
    ("СКЛАД", (240, 140, 40), (255, 255, 255)), ("СПОРТЗАЛ", (30, 30, 30), (90, 220, 120)), ("ОТЕЛЬ «МОРЕ»", (20, 120, 160), (255, 255, 255)),
]
sign_index = {}
_fnt = ImageFont.truetype(FONT, m(0.58))
for ci in range(8):
    c = C((255, 255, 255), tint=False)
    for k in range(3):
        si = ci * 3 + k
        txt, bg, fg = SIGNS[si]
        # Полоса рисуется в настоящих пропорциях (ширина по тексту, высота 1 м), потом сжимается в 3 м:
        # щит на фасаде берёт ту же пропорцию (bgen.signboard) — буквы крупные и не растянутые.
        tw = (c.d.textbbox((0, 0), txt, font=_fnt)[2]) / PX
        ws = max(2.6, tw + 0.7)
        sc = C(bg, tint=False, w=ws, h=1.0)
        sc.rect(0, 0, ws, 1.0, INK, 0)
        sc.rect(0.05, 0.05, ws - 0.05, 0.95, bg, 0, 0.0, 0.1)
        hi = tuple(min(255, int(v * 1.12 + 12)) for v in bg)
        sc.rect(0.09, 0.09, ws - 0.09, 0.91, bg, 0, 0.03, 0.08)
        sc.line(0.16, 0.84, ws - 0.16, 0.84, hi, 0.03)
        light = sum(fg) > 600
        sc.d.text((m(ws / 2), sc.H - m(0.5)), txt, font=_fnt, fill=fg, anchor="mm",
                  stroke_width=m(0.035), stroke_fill=INK if light else (255, 255, 255))
        strip = sc.im.resize((m(3), m(1)), Image.LANCZOS)
        c.im.paste(strip, (0, c.H - m(3.0 - k * 1.0)))
        sign_index[txt] = [48 + ci, k, round(ws, 3)]
    put("signs%d" % ci, 48 + ci, c.done())


# --- разное
def railing():
    """Металлические перила/ограждение (балконы-«клетки», заборчики палисадников): прутья на фоне стены."""
    c = C(WALL)
    c.noise(4, 0.4, 95)
    c.rect(0, 0.95, 3, 1.05, (70, 74, 86), 0, 0.015)
    c.rect(0, 0.05, 3, 0.12, (70, 74, 86), 0, 0.01)
    for i in range(16):
        x = 0.05 + i * 0.19
        c.rect(x, 0.12, x + 0.035, 0.95, (70, 74, 86), 0)
    return c.done()

put("railing", 56, railing())


def lit_window():
    c = panel_base(96)
    window(c, 0.6, 0.85, 2.4, 2.4, lit=True, curtain=(250, 220, 170))
    return c.done()

put("P_win_lit", 57, lit_window())


def admin_win(seed):
    """Высокие окна админздания/школы с белыми наличниками."""
    c = s_base(seed)
    c.rect(0.75, 0.6, 2.25, 2.6, (252, 250, 246), 0, 0.03)
    window(c, 0.88, 0.72, 2.12, 2.48, curtain=None)
    return c.done()

put("A_win", 58, admin_win(97))


def column():
    """Колонна/пилястра (админздание): каннелюры, красится светлым."""
    c = C((244, 240, 232))
    for i in range(7):
        x = 0.75 + i * 0.25
        c.rect(x, 0.3, x + 0.18, 2.6, (230, 226, 218), 255)
        c.line(x, 0.3, x, 2.6, (200, 196, 188), 0.02, 255)
    c.rect(0.55, 2.6, 2.45, 3.0, (236, 232, 224), 255, 0.03)
    c.rect(0.55, 0.0, 2.45, 0.3, (236, 232, 224), 255, 0.03)
    return c.done()

put("column", 59, column())


def service_door():
    c = C((214, 210, 204), tint=False)
    c.noise(6, 0.4, 98)
    door(c, 1.0, 0.0, 2.0, 2.2, (120, 126, 136))
    c.rect(1.15, 2.35, 1.85, 2.6, (250, 200, 40), 0, 0.02)
    c.text("!", 1.5, 2.47, 0.18, (30, 30, 30))
    return c.done()

put("service_door", 60, service_door())


def ac_unit():
    """Кондиционер/вентрешётка: маленькие детали фасадов (накладываются квадом 0.9x0.6 м)."""
    c = C((236, 236, 236), tint=False)
    c.rect(0.1, 0.1, 2.9, 2.9, (240, 240, 242), 0, 0.06)
    c.ellipse(0.4, 0.4, 2.0, 2.6, (200, 202, 208), 0, 0.05)
    for i in range(6):
        a = i * math.pi / 3
        c.line(1.2, 1.5, 1.2 + math.cos(a) * 0.7, 1.5 + math.sin(a) * 0.9, (150, 152, 160), 0.06)
    for k in range(6):
        c.line(2.2, 0.5 + k * 0.35, 2.7, 0.5 + k * 0.35, (160, 162, 170), 0.05)
    return c.done()

put("ac_unit", 61, ac_unit())


def playground():
    """Резиновое покрытие детской площадки (кладётся на землю)."""
    c = C((90, 170, 110), tint=False)
    r = random.Random(99)
    for _ in range(30):
        x, y = r.uniform(0, 3), r.uniform(0, 3)
        c.ellipse(x, y, x + 0.05, y + 0.05, (70, 140, 90))
    return c.done()

put("rubber", 62, playground())


def ink():
    c = C(INK, tint=False)
    return c.done()

put("ink", 63, ink())

atlas.save(OUT)
json.dump(dict(cells=cells, signs=sign_index, pad=PAD, cell=CELL), open("tools/city2/cells.json", "w"), ensure_ascii=False, indent=1)
print("ячеек:", len(cells), "вывесок:", len(sign_index), "->", OUT)
