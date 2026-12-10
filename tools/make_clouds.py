# Мультяшные облака для неба: assets/textures/clouds.png (RGBA, 4 x 2 варианта по 512 x 256).
# Облако — круги-«клубы» с плоским низом, светлая сторона сверху-слева, тень снизу-справа,
# тонкая голубая обводка (как тушь у города, но мягче). Рисуется с двойным разрешением и уменьшается.
import random
import numpy as np
from PIL import Image

W, H = 512, 256           # ячейка
SS = 2                    # сглаживание
COLS, ROWS = 4, 2
random.seed(11)

LIGHT = np.array([255, 255, 255])
MID = np.array([208, 222, 248])
SHADE = np.array([186, 204, 240])
LINE = np.array([120, 142, 205])


def disk(xx, yy, cx, cy, r):
    return (xx - cx) ** 2 + (yy - cy) ** 2 <= r * r


def cloud(seed):
    rnd = random.Random(seed)
    w, h = W * SS, H * SS
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    base = h * 0.80                       # плоский низ
    mask = np.zeros((h, w), bool)
    lit = np.zeros((h, w), bool)
    puffs = []
    n = rnd.randint(4, 6)
    x0, x1 = w * 0.12, w * 0.88
    for i in range(n):
        t = (i + 0.5) / n
        cx = x0 + (x1 - x0) * t + rnd.uniform(-0.03, 0.03) * w
        mid = 1.0 - abs(t - 0.5) * 1.5                 # в середине клубы выше и крупнее
        r = h * (0.17 + 0.17 * mid) * rnd.uniform(0.85, 1.15)
        cy = base - r * rnd.uniform(0.35, 0.75)
        puffs.append((cx, cy, r))
    # второй ярус сверху
    for i in range(rnd.randint(1, 3)):
        cx = w * rnd.uniform(0.32, 0.68)
        r = h * rnd.uniform(0.2, 0.3)
        cy = base - h * rnd.uniform(0.38, 0.5)
        puffs.append((cx, cy, r))
    for cx, cy, r in puffs:
        mask |= disk(xx, yy, cx, cy, r)
    mask &= yy <= base
    # освещённая часть: те же клубы, сдвинутые вверх-влево и чуть меньше
    for cx, cy, r in puffs:
        lit |= disk(xx, yy, cx - r * 0.2, cy - r * 0.26, r * 0.88)
    lit &= mask
    bottom = yy > base - h * 0.09
    img = np.zeros((h, w, 4), np.float32)
    col = np.where(lit[..., None], LIGHT, MID).astype(np.float32)
    col = np.where((bottom & mask)[..., None], SHADE, col)
    # мягкая тень у края клубов (не освещена и не низ) — тон средний
    img[..., :3] = col
    img[..., 3] = mask * 255
    # обводка: расширение маски на 3.5 px (в итоговом размере)
    rad = int(3.5 * SS)
    dil = mask.copy()
    for dy in range(-rad, rad + 1):
        for dx in range(-rad, rad + 1):
            if dx * dx + dy * dy <= rad * rad:
                dil |= np.roll(np.roll(mask, dy, 0), dx, 1)
    line = dil & ~mask
    img[line, :3] = LINE
    img[line, 3] = 255
    # граница света и тени внутри облака — тонкая линия того же цвета, полупрозрачная
    edge = lit & ~np.roll(lit, 2 * SS, 0) & mask & ~bottom
    img[edge, :3] = img[edge, :3] * 0.5 + SHADE * 0.5
    im = Image.fromarray(img.clip(0, 255).astype(np.uint8), "RGBA")
    return im.resize((W, H), Image.LANCZOS)


atlas = Image.new("RGBA", (W * COLS, H * ROWS), (0, 0, 0, 0))
for i in range(COLS * ROWS):
    atlas.paste(cloud(100 + i * 7), ((i % COLS) * W, (i // COLS) * H))
# прозрачные пиксели — цвет обводки (без тёмной каймы при фильтрации)
a = np.array(atlas)
z = a[..., 3] == 0
a[z, :3] = LINE
Image.fromarray(a, "RGBA").save("assets/textures/clouds.png")
print("clouds.png", atlas.size)
