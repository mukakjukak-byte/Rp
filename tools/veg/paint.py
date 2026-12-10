# Текстура зелени (tools/veg/build.gd): 4 полосы по U, по V — сверху (v=0, светло) вниз (v=1, тень).
#  0.00-0.25 листва куста/кроны, 0.25-0.50 тёмная хвоя (кипарис), 0.50-0.75 цветущий куст, 0.75-1.00 кора.
# Мультяшно: плоские пятна-«листики», чёрные штрихи-завитки, без шума.
import random
from PIL import Image, ImageDraw
W, H = 512, 256
img = Image.new("RGB", (W, H))
d = ImageDraw.Draw(img)
rnd = random.Random(7)
INK = (20, 26, 18)

def lerp(a, b, t): return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))

def band(x0, top, bot, hi, flowers=None, ink=True, nflow=55):
    for y in range(H):
        d.line([(x0, y), (x0 + 127, y)], fill=lerp(top, bot, (y / (H - 1)) ** 1.2))
    # листики: светлые полукруглые пятна, чем выше, тем светлее
    for _ in range(170):
        x = x0 + rnd.randint(4, 123); y = rnd.randint(4, H - 8)
        r = rnd.randint(6, 12)
        c = lerp(hi, lerp(top, bot, y / H), 0.25 + 0.6 * y / H)
        d.pieslice([x - r, y - r, x + r, y + r], 180, 360, fill=c)
    if ink:
        for _ in range(26):   # завитки-штрихи, как нарисованные тушью
            x = x0 + rnd.randint(8, 118); y = rnd.randint(30, H - 12)
            r = rnd.randint(5, 9)
            d.arc([x - r, y - r, x + r, y + r], 200, 340, fill=INK, width=2)
    if flowers:
        for _ in range(nflow):
            x = x0 + rnd.randint(6, 121); y = rnd.randint(4, int(H * 0.7))
            c = rnd.choice(flowers); r = rnd.randint(3, 5)
            d.ellipse([x - r, y - r, x + r, y + r], fill=c)
            d.ellipse([x - 1, y - 1, x + 1, y + 1], fill=(255, 230, 90))

band(0, (122, 205, 70), (40, 112, 44), (168, 232, 102))
band(128, (70, 160, 78), (22, 80, 44), (112, 198, 104))
band(256, (110, 196, 78), (38, 108, 48), (156, 226, 108), flowers=[(255, 105, 160), (250, 80, 120), (255, 150, 200)], ink=False, nflow=26)
# кора: тёплый коричневый, вертикальные штрихи
for y in range(H):
    d.line([(384, y), (511, y)], fill=lerp((150, 98, 58), (108, 68, 40), y / H))
for _ in range(40):
    x = rnd.randint(388, 506); y = rnd.randint(0, H - 30)
    d.line([(x, y), (x + rnd.randint(-2, 2), y + rnd.randint(14, 30))], fill=(84, 52, 30), width=2)
img.save("assets/models/city/veg.png")
print("assets/models/city/veg.png")
