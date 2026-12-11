# Картинки площади у спавна:
#   assets/textures/spawn_medallion.png — напольная роза из камня: кольца, 8-лучевая звезда, надпись по кругу;
#   assets/textures/city_flag.png       — флаг Мульти Сити (развевается на флагштоках).
# Запуск из корня репозитория: python3 tools/make_spawn_art.py
import math
from PIL import Image, ImageDraw, ImageFont, ImageFilter

FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
INK = (44, 40, 70)
S = 1024 * 2           # рисуем вдвое крупнее, потом уменьшаем (сглаживание)
C = S / 2


def circle(d, r, fill, outline=None, w=0):
    d.ellipse([C - r, C - r, C + r, C + r], fill=fill, outline=outline, width=w)


def medallion():
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    R = S * 0.49
    lw = int(S * 0.006)
    circle(d, R, (226, 210, 184, 255), INK, lw)                     # светлый камень
    circle(d, R * 0.9, (178, 62, 52, 255), INK, lw)                 # красное кольцо с надписью
    # надпись по кругу
    font = ImageFont.truetype(FONT, int(S * 0.045))
    text = "МУЛЬТИ СИТИ  •  РОЛЕВОЙ ПРОЕКТ  •  "
    rr = R * 0.83
    n = len(text)
    for i, ch in enumerate(text):
        a = -math.pi / 2 + 2 * math.pi * i / n
        g = Image.new("RGBA", (int(S * 0.08), int(S * 0.08)), (0, 0, 0, 0))
        gd = ImageDraw.Draw(g)
        gd.text((g.width / 2, g.height / 2), ch, font=font, fill=(255, 236, 170, 255), anchor="mm")
        g = g.rotate(-math.degrees(a) - 90, resample=Image.BICUBIC)
        im.alpha_composite(g, (int(C + math.cos(a) * rr - g.width / 2), int(C + math.sin(a) * rr - g.height / 2)))
    d = ImageDraw.Draw(im)
    circle(d, R * 0.76, (236, 224, 200, 255), INK, lw)              # внутреннее поле
    # шахматная мозаика из клиньев
    for k in range(32):
        a0 = 2 * math.pi * k / 32
        a1 = 2 * math.pi * (k + 1) / 32
        col = (206, 186, 156, 255) if k % 2 else (236, 224, 200, 255)
        pts = [(C + math.cos(a) * R * 0.76, C + math.sin(a) * R * 0.76) for a in (a0, a1)] + \
              [(C + math.cos(a) * R * 0.62, C + math.sin(a) * R * 0.62) for a in (a1, a0)]
        d.polygon(pts, fill=col)
    circle(d, R * 0.62, (72, 118, 196, 255), INK, lw)               # синее поле под звездой
    # 8-лучевая звезда: длинные лучи (стороны света) золотые, короткие — белые; каждый луч в два тона
    def ray(a, L, w, c1, c2):
        tip = (C + math.cos(a) * L, C + math.sin(a) * L)
        l = (C + math.cos(a - math.pi / 2) * w, C + math.sin(a - math.pi / 2) * w)
        r = (C + math.cos(a + math.pi / 2) * w, C + math.sin(a + math.pi / 2) * w)
        d.polygon([(C, C), l, tip], fill=c1, outline=INK, width=lw)
        d.polygon([(C, C), tip, r], fill=c2, outline=INK, width=lw)
    for k in range(4):
        ray(math.pi / 4 + k * math.pi / 2, R * 0.5, R * 0.1, (250, 250, 244, 255), (200, 206, 222, 255))
    for k in range(4):
        ray(-math.pi / 2 + k * math.pi / 2, R * 0.72, R * 0.13, (255, 214, 72, 255), (226, 160, 40, 255))
    circle(d, R * 0.13, (178, 62, 52, 255), INK, lw)
    circle(d, R * 0.07, (255, 214, 72, 255), INK, lw)
    im = im.resize((S // 2, S // 2), Image.LANCZOS)
    im.save("assets/textures/spawn_medallion.png")


def flag():
    W, H = 768, 512
    im = Image.new("RGB", (W, H), (255, 255, 255))
    d = ImageDraw.Draw(im)
    # фиолетовое поле, жёлтая диагональ, эмблема в белом круге
    d.rectangle([0, 0, W, H], fill=(112, 70, 178))
    d.polygon([(0, H * 0.78), (W * 0.78, 0), (W, 0), (W, H * 0.22), (W * 0.22, H), (0, H)], fill=(255, 200, 52))
    d.polygon([(0, H), (W * 0.22, H), (W, H * 0.22), (W, H)], fill=(36, 176, 160))
    d.ellipse([W * 0.5 - 150, H * 0.5 - 150, W * 0.5 + 150, H * 0.5 + 150], fill=(255, 255, 255), outline=INK, width=8)
    # эмблема: солнце над тремя башнями
    cx, cy = W * 0.5, H * 0.5
    for k in range(12):
        a = 2 * math.pi * k / 12
        d.line([cx + math.cos(a) * 52, cy - 18 + math.sin(a) * 52, cx + math.cos(a) * 80, cy - 18 + math.sin(a) * 80], fill=(255, 196, 40), width=10)
    d.ellipse([cx - 46, cy - 64, cx + 46, cy + 28], fill=(255, 214, 72), outline=INK, width=6)
    for x, h in ((-60, 90), (0, 130), (60, 100)):
        d.rectangle([cx + x - 24, cy + 70 - h, cx + x + 24, cy + 70], fill=(178, 62, 52), outline=INK, width=6)
    d.rectangle([cx - 110, cy + 64, cx + 110, cy + 80], fill=INK)
    d.rectangle([0, 0, W - 1, H - 1], outline=INK, width=8)
    im.save("assets/textures/city_flag.png")


medallion()
flag()
print("ok")
