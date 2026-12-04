# Генерирует атлас тайлов земли: assets/textures/ground_atlas.png
# Тайл = 12x12 м. Индексы описаны в scripts/world/ground_builder.gd
import random
from PIL import Image, ImageDraw, ImageFilter
T = 320          # пикселей на тайл (содержимое)
PAD = 8          # поля против протекания мип-мапов
C = T + PAD * 2
COLS = 6
ROWS = 6
PX = T / 12.0    # пикселей на метр
random.seed(7)

ASPH = (78, 84, 100)
WALK = (178, 172, 163)
WALK_JOINT = (154, 148, 139)
CURB = (150, 148, 146)
PAINT = (245, 242, 228)
YELLOW = (250, 205, 70)
GRASS = (112, 186, 82)
SAND = (228, 200, 146)
DIRT = (196, 158, 112)
PAVE = (196, 168, 146)

def noise(img, amt, scale=1):
    w, h = img.size
    px = img.load()
    for y in range(h):
        for x in range(w):
            r, g, b = px[x, y][:3]
            n = random.randint(-amt, amt)
            px[x, y] = (max(0, min(255, r + n)), max(0, min(255, g + n)), max(0, min(255, b + n)))
    return img

def m(v):
    return int(round(v * PX))

def base(color, amt=6):
    return noise(Image.new("RGB", (T, T), color), amt)

def sidewalk_strip(d, box):
    x0, y0, x1, y1 = box
    d.rectangle(box, fill=WALK)
    # швы плитки каждые 1.5 м
    step = m(1.5)
    for x in range(x0, x1, step):
        d.line([(x, y0), (x, y1)], fill=WALK_JOINT, width=1)
    for y in range(y0, y1, step):
        d.line([(x0, y), (x1, y)], fill=WALK_JOINT, width=1)

def road_tile(mask, cross=0):
    # mask: N=1 (верх, -Z), E=2, S=4, W=8. cross: стороны с зеброй
    img = base(ASPH, 5)
    # лёгкие пятна на асфальте
    d = ImageDraw.Draw(img, "RGBA")
    for _ in range(18):
        x, y, r = random.randint(0, T), random.randint(0, T), random.randint(6, 26)
        d.ellipse([x - r, y - r, x + r, y + r], fill=(0, 0, 0, 10))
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
    # бордюр + тень на асфальте
    def curb_h(y, down):
        d.rectangle([0, y - c // 2, T, y + c // 2], fill=CURB)
        sy = y + c // 2 if down else y - c // 2 - m(0.4)
        d.rectangle([0, sy, T, sy + m(0.4)], fill=(0, 0, 0, 40))
    def curb_v(x, right):
        d.rectangle([x - c // 2, 0, x + c // 2, T], fill=CURB)
        sx = x + c // 2 if right else x - c // 2 - m(0.4)
        d.rectangle([sx, 0, sx + m(0.4), T], fill=(0, 0, 0, 40))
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
    # разметка: прерывистая по центру на прямых
    lw = m(0.22)
    if mask == 5:  # север-юг
        for y0 in (m(1.5), m(7.5)):
            if cross & 1 and y0 < m(4.5): continue
            if cross & 4 and y0 > m(6): continue
            d.rectangle([T // 2 - lw // 2, y0, T // 2 + lw // 2, y0 + m(3)], fill=PAINT)
    if mask == 10:  # запад-восток
        for x0 in (m(1.5), m(7.5)):
            if cross & 8 and x0 < m(4.5): continue
            if cross & 2 and x0 > m(6): continue
            d.rectangle([x0, T // 2 - lw // 2, x0 + m(3), T // 2 + lw // 2], fill=PAINT)
    # зебры
    def zebra_h(y0):
        x = W + m(0.4)
        while x + m(0.5) <= T - W - m(0.2):
            d.rectangle([x, y0, x + m(0.5), y0 + m(2.6)], fill=PAINT)
            x += m(1.0)
    def zebra_v(x0):
        y = W + m(0.4)
        while y + m(0.5) <= T - W - m(0.2):
            d.rectangle([x0, y, x0 + m(2.6), y + m(0.5)], fill=PAINT)
            y += m(1.0)
    if cross & 1: zebra_h(m(0.6))
    if cross & 4: zebra_h(T - m(3.2))
    if cross & 8: zebra_v(m(0.6))
    if cross & 2: zebra_v(T - m(3.2))
    # стоп-линии у зебр
    return img

def grass_tile():
    img = base(GRASS, 7)
    d = ImageDraw.Draw(img, "RGBA")
    for _ in range(900):
        x, y = random.randint(0, T - 1), random.randint(0, T - 1)
        l = random.randint(3, 7)
        col = random.choice([(80, 150, 60, 90), (150, 210, 100, 90), (95, 170, 70, 110)])
        for dx in (-T, 0, T):
            for dy in (-T, 0, T):
                d.line([(x + dx, y + dy), (x + dx + random.randint(-2, 2), y + dy - l)], fill=col, width=2)
    for _ in range(25):  # цветочки
        x, y = random.randint(4, T - 5), random.randint(4, T - 5)
        col = random.choice([(255, 255, 255, 200), (255, 220, 80, 200), (250, 150, 190, 200)])
        d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=col)
    return img

def pave_tile():
    img = base(PAVE, 5)
    d = ImageDraw.Draw(img)
    step = m(1.0)
    for y in range(0, T, step):
        off = step // 2 if (y // step) % 2 else 0
        d.line([(0, y), (T, y)], fill=(170, 146, 126), width=2)
        for x in range(-off, T, step * 2):
            d.line([(x, y), (x, y + step)], fill=(170, 146, 126), width=2)
    return img

def sand_tile(shore=False):
    img = base(SAND, 8)
    d = ImageDraw.Draw(img, "RGBA")
    for _ in range(120):
        x, y = random.randint(0, T), random.randint(0, T)
        d.point((x, y), fill=(200, 170, 120, 150))
    if shore:
        # мокрый песок и пена у восточного края (к воде)
        for x in range(m(7), T):
            a = int(110 * (x - m(7)) / (T - m(7)))
            d.line([(x, 0), (x, T)], fill=(170, 140, 95, a))
        for k in range(3):
            pts = []
            for y in range(0, T + 1, 8):
                pts.append((T - m(1.2 + k * 1.1) + random.randint(-4, 4), y))
            d.line(pts, fill=(255, 255, 255, 200 - k * 60), width=4 - k)
    return img

def dirt_tile():
    img = base(DIRT, 8)
    d = ImageDraw.Draw(img, "RGBA")
    for _ in range(80):
        x, y, r = random.randint(0, T), random.randint(0, T), random.randint(1, 3)
        d.ellipse([x - r, y - r, x + r, y + r], fill=(150, 120, 90, 160))
    return img

def parking_tile():
    img = base(ASPH, 5)
    d = ImageDraw.Draw(img)
    for i in range(5):
        x = m(0.2 + i * 2.8)
        d.rectangle([x, 0, x + m(0.15), m(5)], fill=PAINT)
        d.rectangle([x, T - m(5), x + m(0.15), T], fill=PAINT)
    return img

def seabed_tile():
    return base((60, 120, 140), 6)

tiles = []
for mask in range(16):
    tiles.append(road_tile(mask))
tiles += [road_tile(5, 1), road_tile(5, 4), road_tile(5, 5), road_tile(10, 2), road_tile(10, 8), road_tile(10, 10)]
tiles += [grass_tile(), pave_tile(), sand_tile(), sand_tile(True), dirt_tile(), parking_tile(), seabed_tile()]
print(len(tiles), "tiles")

atlas = Image.new("RGB", (2048, 2048), (0, 0, 0))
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
