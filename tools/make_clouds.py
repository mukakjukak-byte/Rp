# Мультяшные облака для неба: assets/textures/clouds.png (RGBA, 4 x 2 варианта по 512 x 256).
# В стиле города: чистый белый верх, два тона тени (голубой и сиреневый низ), блик на клубах,
# тёмно-синяя «тушь» по контуру и тонкие линии внутри между клубами.
# Рисуется с двойным разрешением и уменьшается.
import random
import numpy as np
from PIL import Image

W, H = 512, 256           # ячейка
SS = 2                    # сглаживание
COLS, ROWS = 4, 2
random.seed(11)

LIGHT = np.array([255, 255, 255])
GLINT = np.array([255, 255, 255])
MID = np.array([214, 230, 255])
SHADE = np.array([178, 196, 244])
BELLY = np.array([158, 168, 230])
LINE = np.array([44, 60, 124])


def disk(xx, yy, cx, cy, r):
    return (xx - cx) ** 2 + (yy - cy) ** 2 <= r * r


def dilate(mask, rad):
    out = mask.copy()
    for dy in range(-rad, rad + 1):
        for dx in range(-rad, rad + 1):
            if dx * dx + dy * dy <= rad * rad:
                out |= np.roll(np.roll(mask, dy, 0), dx, 1)
    return out


def cloud(seed):
    rnd = random.Random(seed)
    w, h = W * SS, H * SS
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    base = h * 0.82                       # почти плоский низ
    puffs = []
    n = rnd.randint(4, 6)
    x0, x1 = w * 0.13, w * 0.87
    for i in range(n):
        t = (i + 0.5) / n
        cx = x0 + (x1 - x0) * t + rnd.uniform(-0.03, 0.03) * w
        mid = 1.0 - abs(t - 0.5) * 1.5                 # в середине клубы выше и крупнее
        r = h * (0.16 + 0.17 * mid) * rnd.uniform(0.85, 1.15)
        cy = base - r * rnd.uniform(0.3, 0.7)
        puffs.append((cx, cy, r))
    for i in range(rnd.randint(1, 3)):                 # верхний ярус
        cx = w * rnd.uniform(0.3, 0.7)
        r = h * rnd.uniform(0.19, 0.29)
        cy = base - h * rnd.uniform(0.38, 0.52)
        puffs.append((cx, cy, r))
    puffs.sort(key=lambda p: p[1] - p[2])               # дальние (выше) первыми
    # низ слегка выпуклый, а не по линейке
    bottom_y = base + h * 0.025 * np.sin((xx / w) * np.pi)
    mask = np.zeros((h, w), bool)
    for cx, cy, r in puffs:
        mask |= disk(xx, yy, cx, cy, r)
    mask &= yy <= bottom_y
    # тона: свет сверху-слева (смещённые клубы), полутень, тень у низа
    lit = np.zeros((h, w), bool)
    glint = np.zeros((h, w), bool)
    for cx, cy, r in puffs:
        lit |= disk(xx, yy, cx - r * 0.18, cy - r * 0.24, r * 0.86)
        glint |= disk(xx, yy, cx - r * 0.42, cy - r * 0.5, r * 0.22) & disk(xx, yy, cx, cy, r * 0.97)
    lit &= mask
    glint &= lit
    shade_band = yy > bottom_y - h * 0.15
    belly = yy > bottom_y - h * 0.065
    col = np.where(lit[..., None], LIGHT, MID).astype(np.float32)
    col = np.where((shade_band & mask & ~lit)[..., None] | (shade_band & mask & (yy > bottom_y - h * 0.11))[..., None], SHADE, col)
    col = np.where((belly & mask)[..., None], BELLY, col)
    col = np.where(glint[..., None], GLINT, col)
    img = np.zeros((h, w, 4), np.float32)
    img[..., :3] = col
    img[..., 3] = mask * 255
    # линии между клубами: край каждого клуба, который лежит поверх уже нарисованных (как тушь внутри)
    inner = np.zeros((h, w), bool)
    acc = np.zeros((h, w), bool)
    for cx, cy, r in puffs:
        d = disk(xx, yy, cx, cy, r)
        ring = d & ~disk(xx, yy, cx, cy, r - 2.2 * SS)
        inner |= ring & acc & (yy < cy - r * 0.45) & (xx < cx)   # короткий штрих сверху-слева
        acc |= d
    inner &= mask & ~belly
    img[inner, :3] = img[inner, :3] * 0.5 + LINE * 0.5
    # контур: тушь 4 px
    line = dilate(mask, int(4.0 * SS)) & ~mask
    img[line, :3] = LINE
    img[line, 3] = 255
    im = Image.fromarray(img.clip(0, 255).astype(np.uint8), "RGBA")
    return im.resize((W, H), Image.LANCZOS)


atlas = Image.new("RGBA", (W * COLS, H * ROWS), (0, 0, 0, 0))
for i in range(COLS * ROWS):
    atlas.paste(cloud(100 + i * 7), ((i % COLS) * W, (i // COLS) * H))
# прозрачные пиксели — цвет обводки (без светлой каймы при фильтрации)
a = np.array(atlas)
z = a[..., 3] == 0
a[z, :3] = LINE
Image.fromarray(a, "RGBA").save("assets/textures/clouds.png")
print("clouds.png", atlas.size)
