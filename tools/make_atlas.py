# Генерирует атлас тайлов земли: assets/textures/ground_atlas.png
# Тайл = 12x12 м. Индексы описаны в scripts/world/ground_builder.gd
import random
from PIL import Image, ImageDraw, ImageFilter, ImageFont
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
T = 640          # пикселей на тайл (содержимое); 53 px на метр
K = T // 320     # масштаб «пиксельных» размеров (линии, пятна, травинки)
PAD = 16         # поля против протекания мип-мапов
C = T + PAD * 2
COLS = 6
ROWS = 6
PX = T / 12.0    # пикселей на метр
random.seed(7)
import numpy as np
_rng = np.random.default_rng(7)

# Палитра земли — в одной гамме с городом (мультяшные, чуть приглушённые цвета)
ASPH = (72, 80, 104)      # асфальт: нейтрально-графитовый, чуть холодный
WALK = (196, 190, 182)
WALK_JOINT = (160, 154, 148)
CURB = (226, 222, 214)
PAINT = (248, 246, 236)
YELLOW = (250, 205, 70)
GRASS = (106, 188, 78)
SAND = (238, 214, 160)
DIRT = (204, 166, 118)
PAVE = (214, 178, 150)

def noise(img, amt, scale=1):
    a = np.asarray(img.convert("RGB")).astype(np.int16)
    n = np.asarray(_rng.integers(-amt, amt + 1, a.shape[:2]), np.int16)[..., None]
    return Image.fromarray(np.clip(a + n, 0, 255).astype(np.uint8))

def m(v):
    return int(round(v * PX))

def base(color, amt=3):
    return noise(Image.new("RGB", (T, T), color), amt)

def wrap(d, fn, x, y):
    """Рисует фигуру 9 раз со сдвигом на размер тайла — тайл бесшовный."""
    for dx in (-T, 0, T):
        for dy in (-T, 0, T):
            fn(d, x + dx, y + dy)

def blotches(img, n, rmin, rmax, colors, blur=10):
    rmin, rmax, blur = rmin * K, rmax * K, blur * K
    """Мягкие крупные пятна (бесшовно) — разнообразие без шума."""
    layer = Image.new("RGBA", (T, T), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for _ in range(n):
        x, y, r = random.randint(0, T), random.randint(0, T), random.randint(rmin, rmax)
        c = random.choice(colors)
        wrap(d, lambda d, x, y: d.ellipse([x - r, y - r * 0.8, x + r, y + r * 0.8], fill=c), x, y)
    big = Image.new("RGBA", (T * 3, T * 3))
    for i in range(3):
        for j in range(3):
            big.paste(layer, (i * T, j * T))
    big = big.filter(ImageFilter.GaussianBlur(blur)).crop((T, T, T * 2, T * 2))
    img.paste(big, (0, 0), big)
    return img

# --- тайлы с рисунка пользователя (tools/ref/textures_sheet.jpg): каменная плитка и кирпич
import numpy as np
SHEET = Image.open("tools/ref/textures_sheet.jpg").convert("RGB")

def seamless(img):
    """Бесшовный повтор: края берутся из сдвинутой на полпериода копии, плавно смешиваются."""
    a = np.asarray(img).astype(np.float32)
    h, w = a.shape[:2]
    r = np.roll(a, (h // 2, w // 2), (0, 1))
    yy = np.minimum(np.arange(h), h - 1 - np.arange(h)) / (h / 2)
    xx = np.minimum(np.arange(w), w - 1 - np.arange(w)) / (w / 2)
    k = np.clip(np.minimum.outer(yy, xx) * 3.0, 0, 1)[..., None]
    return Image.fromarray((a * k + r * (1 - k)).astype(np.uint8))

def sheet_tile(box, period, target, sat=1.0, con=1.15):
    """Вырезать тайл из листа, сделать бесшовным, подогнать среднюю яркость к палитре города."""
    t = SHEET.crop(box).resize((period * 4, period * 4), Image.LANCZOS)
    t = seamless(t).resize((period, period), Image.LANCZOS)
    a = np.asarray(t).astype(np.float32)
    mean = a.reshape(-1, 3).mean(0)
    a = (a - mean) * con + np.array(target, np.float32)
    g = a.mean(2, keepdims=True)
    a = g + (a - g) * sat
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))

STONE = sheet_tile((1221, 617, 1332, 717), 160, (232, 204, 172), 1.25)     # 3 м на повтор
BRICK = sheet_tile((1341, 495, 1453, 600), 128, (200, 136, 110), 0.85, 0.9)       # 2.4 м на повтор

def pattern(img, tile, box):
    """Залить прямоугольник повтором tile, выровненным по сетке тайла (стыкуется с соседними)."""
    x0, y0, x1, y1 = box
    p = tile.size[0]
    for gx in range(x0 - x0 % p, x1, p):
        for gy in range(y0 - y0 % p, y1, p):
            cx0, cy0 = max(gx, x0), max(gy, y0)
            cx1, cy1 = min(gx + p, x1), min(gy + p, y1)
            img.paste(tile.crop((cx0 - gx, cy0 - gy, cx1 - gx, cy1 - gy)), (cx0, cy0))

def sidewalk_strip(d, box):
    """Тротуар — каменная плитка с рисунка пользователя."""
    pattern(d._image, STONE, box)

def _old_sidewalk_strip(d, box):
    x0, y0, x1, y1 = box
    step = m(1.0)
    for gx in range(x0, x1, step):
        for gy in range(y0, y1, step):
            k = random.randint(-7, 7)
            c = (WALK[0] + k, WALK[1] + k, WALK[2] + k)
            xe, ye = min(gx + step, x1), min(gy + step, y1)
            d.rectangle([gx, gy, xe, ye], fill=c)
            d.line([(gx + 1, gy + 1), (xe - 2, gy + 1)], fill=(222, 218, 210), width=2)
            d.line([(gx + 1, gy + 1), (gx + 1, ye - 2)], fill=(222, 218, 210), width=2)
            d.line([(gx, ye - 1), (xe, ye - 1)], fill=WALK_JOINT, width=2)
            d.line([(xe - 1, gy), (xe - 1, ye)], fill=WALK_JOINT, width=2)

def aggregate(img, dens=0.012):
    """Зерно асфальта: светлые и тёмные крапинки щебня (бесшовно — случайные точки по всему тайлу)."""
    a = np.asarray(img).astype(np.int16)
    h, w = a.shape[:2]
    r = _rng.random((h, w))
    a[r < dens] += 22
    a[(r > dens) & (r < dens * 2.2)] -= 16
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))

def wheel_wear(d, mask):
    """Накатанные колеи: чуть темнее и глаже по следам колёс в каждой полосе."""
    W = m(2.0)
    paths = [m(3.4), m(5.0), m(7.0), m(8.6)]   # от края тайла: две колеи в каждой полосе
    if mask & 5 == 5 or mask in (1, 4):
        for x in paths:
            d.rectangle([x - m(0.35), 0, x + m(0.35), T], fill=(30, 32, 44, 22))
    if mask & 10 == 10 or mask in (2, 8):
        for y in paths:
            d.rectangle([0, y - m(0.35), T, y + m(0.35)], fill=(30, 32, 44, 22))

def manhole(d, x, y):
    r = m(0.42)
    d.ellipse([x - r - K * 2, y - r - K * 2, x + r + K * 2, y + r + K * 2], fill=(46, 50, 64, 255))
    d.ellipse([x - r, y - r, x + r, y + r], fill=(96, 98, 108, 255))
    for k in range(-3, 4):
        yy = y + k * r * 0.26
        hw = (max(r * r - (k * r * 0.26) ** 2, 0)) ** 0.5 * 0.82
        d.line([(x - hw, yy), (x + hw, yy)], fill=(72, 74, 86, 255), width=K * 2)
    d.ellipse([x - r * 0.2, y - r * 0.2, x + r * 0.2, y + r * 0.2], fill=(110, 112, 122, 255))

def drain(d, x, y, horiz):
    w, h = (m(0.9), m(0.4)) if horiz else (m(0.4), m(0.9))
    d.rectangle([x - w // 2 - K * 2, y - h // 2 - K * 2, x + w // 2 + K * 2, y + h // 2 + K * 2], fill=(46, 50, 64, 255))
    d.rectangle([x - w // 2, y - h // 2, x + w // 2, y + h // 2], fill=(84, 86, 96, 255))
    n = 6
    for i in range(1, n):
        if horiz:
            xx = x - w // 2 + w * i // n
            d.line([(xx, y - h // 2 + K), (xx, y + h // 2 - K)], fill=(36, 38, 48, 255), width=K * 2)
        else:
            yy = y - h // 2 + h * i // n
            d.line([(x - w // 2 + K, yy), (x + w // 2 - K, yy)], fill=(36, 38, 48, 255), width=K * 2)

def asphalt():
    """Асфальт: мелкое зерно щебня в два тона + очень мягкие крупные пятна (без полос и «квадратов»)."""
    img = base(ASPH, 2)
    a = np.asarray(img).astype(np.int16)
    r = _rng.random(a.shape[:2])
    a[r < 0.018] += 11                       # светлые камешки
    a[(r >= 0.018) & (r < 0.030)] -= 9       # тёмные
    img = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    blotches(img, 8, 40, 90, [(0, 0, 0, 14), (255, 255, 255, 9)], 30)
    return img

def patch(img, d):
    """Заплатка: свежий асфальт темнее, по краю — шов битума и светлая кромка (мультяшно, как нарисовано)."""
    w, h = random.randint(m(1.2), m(2.6)), random.randint(m(0.9), m(1.8))
    x, y = random.randint(m(2.6), T - m(2.6) - w), random.randint(m(2.6), T - m(2.6) - h)
    r = m(0.25)
    d.rounded_rectangle([x - K * 2, y - K * 2, x + w + K * 2, y + h + K * 2], r + K * 2, fill=(40, 42, 54, 150))
    fresh = asphalt().crop((x, y, x + w, y + h))
    fresh = Image.blend(fresh, Image.new("RGB", fresh.size, (58, 62, 77)), 0.45)
    mk = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mk).rounded_rectangle([0, 0, w - 1, h - 1], r, fill=255)
    img.paste(fresh, (x, y), mk)
    d.rounded_rectangle([x, y, x + w, y + h], r, outline=(92, 98, 116, 110), width=K)

def crack(d):
    """Трещина, залитая битумом: тёмная блестящая линия с тонким светлым бликом."""
    x, y = random.randint(m(3), T - m(3)), random.randint(m(3), T - m(5))
    pts = [(x, y)]
    for _ in range(random.randint(3, 5)):
        x += random.randint(-12, 12) * K; y += random.randint(8, 18) * K
        pts.append((x, y))
    d.line(pts, fill=(34, 36, 46, 235), width=3 * K, joint="curve")
    d.line([(px + K, py - K) for px, py in pts], fill=(120, 126, 146, 90), width=K)

def worn_paint(img, box, color):
    """Разметка: чистая краска, местами мягко стёрта (крупные плавные пятна, без пиксельного шума)."""
    x0, y0, x1, y1 = [int(v) for v in box]
    if x1 <= x0 or y1 <= y0:
        return
    w, h = x1 - x0, y1 - y0
    layer = Image.new("RGBA", (w, h), color + (255,))
    sw, sh = max(2, w // (12 * K)), max(2, h // (12 * K))
    lo = Image.fromarray((_rng.random((sh, sw)) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
    a = np.asarray(lo).astype(np.float32) / 255.0
    al = np.clip(255 - np.clip((a - 0.62) / 0.25, 0, 1) * 130, 0, 255).astype(np.uint8)
    layer.putalpha(Image.fromarray(al))
    img.paste(layer, (x0, y0), layer)

def road_tile(mask, cross=0):
    # mask: N=1 (верх, -Z), E=2, S=4, W=8. cross: стороны с зеброй
    img = asphalt()
    d = ImageDraw.Draw(img, "RGBA")
    # масляные пятна посреди полос — мягкие, едва заметные
    for _ in range(2):
        x, y = random.randint(m(3.5), T - m(3.5)), random.randint(m(3.5), T - m(3.5))
        rr = random.randint(6, 12) * K
        d.ellipse([x - rr, y - rr * 0.6, x + rr, y + rr * 0.6], fill=(24, 26, 36, 30))
    for _ in range(random.randint(1, 2)):
        crack(d)
    if random.random() < 0.45:
        patch(img, d)
    W = m(2.0)
    c = m(0.25)
    N, E, S, Wd = mask & 1, mask & 2, mask & 4, mask & 8
    # сплошные тротуары по сторонам без дороги
    if not N: sidewalk_strip(d, (0, 0, T, W))
    if not S: sidewalk_strip(d, (0, T - W, T, T))
    if not Wd: sidewalk_strip(d, (0, 0, W, T))
    if not E: sidewalk_strip(d, (T - W, 0, T, T))
    # угловые квадраты (углы кварталов)
    for (x0, y0) in [(0, 0), (T - W, 0), (0, T - W), (T - W, T - W)]:
        sidewalk_strip(d, (x0, y0, x0 + W, y0 + W))
    # бордюр: светлый верх с бликом, тёмная боковая грань к дороге, мягкая тень на асфальте
    gut = m(0.38)   # бетонный лоток вдоль бордюра
    def curb_h(y, down):
        d.rectangle([0, y - c // 2, T, y + c // 2], fill=CURB)
        d.line([(0, y - c // 2 + K), (T, y - c // 2 + K)], fill=(246, 244, 238), width=K)
        f = y + c // 2 if down else y - c // 2 - m(0.09)
        d.rectangle([0, f, T, f + m(0.09)], fill=(132, 132, 142))
        g = f + m(0.09) if down else f - gut
        d.rectangle([0, g, T, g + gut], fill=(150, 152, 162))
        for jx in range(0, T, m(1.0)):
            d.line([(jx, g), (jx, g + gut)], fill=(124, 126, 138), width=K)
        sy = g + gut if down else g - m(0.35)
        d.rectangle([0, sy, T, sy + m(0.35)], fill=(0, 0, 0, 26))
    def curb_v(x, right):
        d.rectangle([x - c // 2, 0, x + c // 2, T], fill=CURB)
        d.line([(x - c // 2 + K, 0), (x - c // 2 + K, T)], fill=(246, 244, 238), width=K)
        f = x + c // 2 if right else x - c // 2 - m(0.09)
        d.rectangle([f, 0, f + m(0.09), T], fill=(132, 132, 142))
        g = f + m(0.09) if right else f - gut
        d.rectangle([g, 0, g + gut, T], fill=(150, 152, 162))
        for jy in range(0, T, m(1.0)):
            d.line([(g, jy), (g + gut, jy)], fill=(124, 126, 138), width=K)
        sx = g + gut if right else g - m(0.35)
        d.rectangle([sx, 0, sx + m(0.35), T], fill=(0, 0, 0, 26))
    if not N: curb_h(W, True)
    if not S: curb_h(T - W, False)
    if not Wd: curb_v(W, True)
    if not E: curb_v(T - W, False)
    # бордюры углов
    for (cx, cy) in [(W, W), (T - W, W), (W, T - W), (T - W, T - W)]:
        pass
    if N and Wd: d.rectangle([0, W - c // 2, W, W + c // 2], fill=CURB); d.rectangle([W - c // 2, 0, W + c // 2, W], fill=CURB)
    if N and E: d.rectangle([T - W, W - c // 2, T, W + c // 2], fill=CURB); d.rectangle([T - W - c // 2, 0, T - W + c // 2, W], fill=CURB)
    if S and Wd: d.rectangle([0, T - W - c // 2, W, T - W + c // 2], fill=CURB); d.rectangle([W - c // 2, T - W, W + c // 2, T], fill=CURB)
    if S and E: d.rectangle([T - W, T - W - c // 2, T, T - W + c // 2], fill=CURB); d.rectangle([T - W - c // 2, T - W, T - W + c // 2, T], fill=CURB)
    # ливнёвки в лотке у бордюра
    if not cross:
        if not N: drain(d, m(random.choice([3.5, 8.5])), W + c // 2 + m(0.25), True)
        if not S: drain(d, m(random.choice([3.5, 8.5])), T - W - c // 2 - m(0.25), True)
        if not Wd: drain(d, W + c // 2 + m(0.25), m(random.choice([3.5, 8.5])), False)
        if not E: drain(d, T - W - c // 2 - m(0.25), m(random.choice([3.5, 8.5])), False)
        if random.random() < 0.55:
            manhole(d, m(random.choice([4.2, 7.8])), m(random.choice([4.2, 7.8])))
    # разметка: прерывистая по центру на прямых
    lw = m(0.22)
    if mask == 5:  # север-юг
        for y0 in (m(1.5), m(7.5)):
            if cross & 1 and y0 < m(4.5): continue
            if cross & 4 and y0 > m(6): continue
            worn_paint(img, [T // 2 - lw // 2, y0, T // 2 + lw // 2, y0 + m(3)], PAINT)
    if mask == 10:  # запад-восток
        for x0 in (m(1.5), m(7.5)):
            if cross & 8 and x0 < m(4.5): continue
            if cross & 2 and x0 > m(6): continue
            worn_paint(img, [x0, T // 2 - lw // 2, x0 + m(3), T // 2 + lw // 2], PAINT)
    # зебры
    def zebra_h(y0):
        x = W + m(0.4)
        while x + m(0.5) <= T - W - m(0.2):
            worn_paint(img, [x, y0, x + m(0.5), y0 + m(2.6)], PAINT)
            x += m(1.0)
    def zebra_v(x0):
        y = W + m(0.4)
        while y + m(0.5) <= T - W - m(0.2):
            worn_paint(img, [x0, y, x0 + m(2.6), y + m(0.5)], PAINT)
            y += m(1.0)
    if cross & 1: zebra_h(m(0.6))
    if cross & 4: zebra_h(T - m(3.2))
    if cross & 8: zebra_v(m(0.6))
    if cross & 2: zebra_v(T - m(3.2))
    # стоп-линия и надпись STOP на асфальте перед зеброй (как на листе пользователя),
    # в правой полосе — для машин, подъезжающих к переходу
    def stop_mark(side):
        lane = T // 2 - W                      # ширина полосы в пикселях
        mark = Image.new("RGBA", (lane, m(3.0)), (0, 0, 0, 0))
        md = ImageDraw.Draw(mark)
        md.rectangle([0, 0, lane, m(0.35)], fill=PAINT + (255,))               # стоп-линия
        font = ImageFont.truetype(FONT, m(1.15))
        bb = md.textbbox((0, 0), "STOP", font=font)
        tw, th = bb[2] - bb[0], bb[3] - bb[1]
        tx = Image.new("RGBA", (tw + 4, th + 4), (0, 0, 0, 0))
        ImageDraw.Draw(tx).text((2 - bb[0], 2 - bb[1]), "STOP", font=font, fill=PAINT + (235,))
        tx = tx.resize((int(lane * 0.8), m(1.9)))                           # вытянутые буквы, как на дорогах
        mark.alpha_composite(tx, ((lane - tx.size[0]) // 2, m(0.8)))
        # side: 1 — зебра сверху, машины едут вверх по правой (восточной) полосе
        rot = {1: 0, 4: 180, 8: 90, 2: 270}[side]
        mk = mark.rotate(rot, expand=True)
        if side == 1: pos = (T // 2, m(3.45))
        elif side == 4: pos = (W, T - m(3.45) - mk.size[1])
        elif side == 8: pos = (m(3.45), W)
        else: pos = (T - m(3.45) - mk.size[0], T // 2)
        img.paste(mk, pos, mk)
    for side in (1, 2, 4, 8):
        if cross & side:
            stop_mark(side)
    return img

def grass_tile():
    """Мультяшная трава: крупные светлые/тёмные пятна, пучки травинок «галочкой», редкие цветы."""
    img = base(GRASS, 2)
    blotches(img, 16, 30, 70, [(150, 220, 90, 70), (70, 150, 60, 60), (128, 206, 84, 60)], 18)
    d = ImageDraw.Draw(img, "RGBA")
    def tuft(d, x, y, col):
        for dx, h in ((-4, 7), (0, 10), (4, 7)):
            d.line([(x, y), (x + dx * K, y - h * K)], fill=col, width=2 * K)
    for _ in range(170 * K * K):
        x, y = random.randint(0, T - 1), random.randint(0, T - 1)
        col = random.choice([(70, 146, 56, 210), (150, 222, 98, 220), (84, 160, 62, 200)])
        wrap(d, lambda d, x, y: tuft(d, x, y, col), x, y)
    for _ in range(14 * K * K):  # цветы кучками
        cx, cy = random.randint(0, T), random.randint(0, T)
        col = random.choice([(255, 255, 255, 255), (255, 222, 90, 255), (250, 150, 190, 255)])
        for _ in range(4):
            x, y = cx + random.randint(-9, 9) * K, cy + random.randint(-9, 9) * K
            wrap(d, lambda d, x, y: (d.ellipse([x - 3 * K, y - 3 * K, x + 3 * K, y + 3 * K], fill=col),
                                       d.ellipse([x - K, y - K, x + K, y + K], fill=(250, 200, 60, 255))), x, y)
    return img

def pave_tile():
    """Мощение площадей — кирпич в стиле листа пользователя (цвета взяты с его кирпичной клетки),
    нарисованный в полном разрешении: кладка вразбежку, светлая фаска сверху, тень снизу, шов."""
    a = np.asarray(SHEET.crop((1341, 495, 1453, 600))).reshape(-1, 3).astype(np.float32)
    lum = a.mean(1)
    pal = a[(lum > np.percentile(lum, 35)) & (lum < np.percentile(lum, 90))]
    base_c = pal.mean(0)
    mortar = tuple(int(v) for v in base_c * 0.62)
    img = Image.new("RGB", (T, T), mortar)
    d = ImageDraw.Draw(img)
    bw, bh, gap = T // 16, T // 40, max(2, m(0.035))     # 0.75 x 0.3 м, ровно делится на клетку
    rows = T // bh
    for r in range(rows):
        y = r * bh
        off = bw // 2 if r % 2 else 0
        for x in range(-off, T + bw, bw):
            c = pal[random.randrange(len(pal))] * 0.45 + base_c * 0.55
            c = (c - c.mean()) * 0.55 + c.mean()                       # спокойнее листа: площадь не должна забивать дома
            c = tuple(int(np.clip(v * 1.13, 0, 255)) for v in c)
            x0, y0, x1, y1 = x + gap // 2, y + gap // 2, x + bw - gap // 2, y + bh - gap // 2
            d.rectangle([x0, y0, x1, y1], fill=c)
            hl = tuple(min(255, int(v * 1.12)) for v in c)
            sh = tuple(int(v * 0.86) for v in c)
            d.rectangle([x0, y0, x1, y0 + K * 2], fill=hl)
            d.rectangle([x0, y1 - K * 2, x1, y1], fill=sh)
    return img

def _old_pave_tile():
    """Мощение площадей: кирпичики 1x0.5 м вразбежку, у каждого свой оттенок, светлая фаска."""
    img = base(PAVE, 2)
    d = ImageDraw.Draw(img)
    bw, bh = m(1.0), m(0.5)
    rows = T // bh
    for r in range(rows + 1):
        y = r * bh
        off = bw // 2 if r % 2 else 0
        for x in range(-off, T + bw, bw):
            k = random.randint(-9, 9)
            c = (PAVE[0] + k, PAVE[1] + k - 2, PAVE[2] + k - 4)
            d.rectangle([x, y, x + bw, y + bh], fill=c)
            d.line([(x + 1, y + 1), (x + bw - 2, y + 1)], fill=(236, 206, 182), width=2)
            d.line([(x, y + bh - 1), (x + bw, y + bh - 1)], fill=(176, 142, 122), width=2)
            d.line([(x + bw - 1, y), (x + bw - 1, y + bh)], fill=(176, 142, 122), width=2)
    return img

def sand_tile(shore=False):
    img = base(SAND, 3)
    blotches(img, 10, 30, 70, [(255, 240, 200, 70), (210, 180, 130, 60)], 16)
    d = ImageDraw.Draw(img, "RGBA")
    for _ in range(26 * K * K):   # волны песка — короткие дуги
        x, y = random.randint(0, T), random.randint(0, T)
        w = random.randint(18, 40) * K
        wrap(d, lambda d, x, y: d.arc([x - w, y - 6 * K, x + w, y + 6 * K], 200, 340, fill=(206, 176, 124, 200), width=2 * K), x, y)
    for _ in range(10 * K * K):   # ракушки
        x, y = random.randint(4, T - 4), random.randint(4, T - 4)
        d.ellipse([x - 2 * K, y - 2 * K, x + 2 * K, y + 2 * K], fill=(255, 250, 240, 230))
    if shore:
        # мокрый песок и пена у восточного края (к воде)
        for x in range(m(7), T):
            a = int(110 * (x - m(7)) / (T - m(7)))
            d.line([(x, 0), (x, T)], fill=(170, 140, 95, a))
        for k in range(3):
            pts = []
            for y in range(0, T + 1, 8):
                pts.append((T - m(1.2 + k * 1.1) + random.randint(-4, 4) * K, y))
            d.line(pts, fill=(255, 255, 255, 200 - k * 60), width=(4 - k) * K)
    return img

def dirt_tile():
    img = base(DIRT, 3)
    blotches(img, 10, 20, 50, [(230, 196, 146, 70), (170, 132, 92, 60)], 12)
    d = ImageDraw.Draw(img, "RGBA")
    for _ in range(80 * K * K):
        x, y, r = random.randint(0, T), random.randint(0, T), random.randint(1, 3) * K
        d.ellipse([x - r, y - r, x + r, y + r], fill=(150, 120, 90, 160))
    return img

def parking_tile():
    img = asphalt()
    for i in range(5):
        x = m(0.2 + i * 2.8)
        worn_paint(img, [x, 0, x + m(0.15), m(5)], PAINT)
        worn_paint(img, [x, T - m(5), x + m(0.15), T], PAINT)
    return img

def seabed_tile():
    return base((60, 120, 140), 6)

tiles = []
for mask in range(16):
    tiles.append(road_tile(mask))
tiles += [road_tile(5, 1), road_tile(5, 4), road_tile(5, 5), road_tile(10, 2), road_tile(10, 8), road_tile(10, 10)]
tiles += [grass_tile(), pave_tile(), sand_tile(), sand_tile(True), dirt_tile(), parking_tile(), seabed_tile()]
print(len(tiles), "tiles")

atlas = Image.new("RGB", (4096, 4096), (0, 0, 0))
for i, t in enumerate(tiles):
    cx, cy = (i % COLS) * C, (i // COLS) * C
    # поля: растягиваем края
    big = t.resize((T, T))
    padded = Image.new("RGB", (C, C))
    padded.paste(big.resize((C, C)), (0, 0))
    padded.paste(big, (PAD, PAD))
    atlas.paste(padded, (cx, cy))
atlas.save("assets/textures/ground_atlas.png")

# отдельные повторяющиеся текстуры
grass_tile().resize((256, 256)).save("assets/textures/grass.png")
sand_tile().resize((256, 256)).save("assets/textures/sand.png")
# доски для пирса
wood = Image.new("RGB", (256, 256))
d = ImageDraw.Draw(wood)
for i in range(8):
    base_c = random.choice([(160, 112, 70), (170, 120, 76), (150, 104, 64)])
    d.rectangle([0, i * 32, 256, i * 32 + 31], fill=base_c)
    d.line([(0, i * 32), (256, i * 32)], fill=(100, 70, 45), width=3)
    for _ in range(6):
        y = i * 32 + random.randint(6, 26)
        d.line([(random.randint(0, 128), y), (random.randint(128, 256), y)], fill=(140, 95, 60), width=1)
    x = random.randint(40, 220)
    d.line([(x, i * 32), (x, i * 32 + 31)], fill=(100, 70, 45), width=2)
noise(wood, 5).save("assets/textures/wood.png")
