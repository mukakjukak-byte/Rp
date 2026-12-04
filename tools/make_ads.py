# Рекламные плакаты для щитов (мультяшные, вымышленные бренды)
from PIL import Image, ImageDraw, ImageFont
F = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
ads = [
    ("ПИЦЦА 24/7", "горячая за 30 минут", (255, 196, 60), (200, 40, 40), "pizza"),
    ("БУРГЕР БРО", "двойной сыр — двойная радость", (60, 170, 240), (255, 255, 255), "burger"),
    ("МУЛЬТИ СИТИ", "город, где всё возможно", (130, 80, 220), (255, 230, 80), "city"),
    ("АВТОСАЛОН", "тачки мечты в кредит", (40, 40, 50), (255, 120, 40), "car"),
    ("ЛИМОНАД", "освежает с первого глотка", (120, 210, 90), (255, 255, 255), "drink"),
]
for i, (t1, t2, bg, fg, icon) in enumerate(ads):
    im = Image.new("RGB", (1024, 512), bg)
    d = ImageDraw.Draw(im)
    for k in range(0, 1024, 64):
        d.polygon([(k, 512), (k + 32, 512), (k + 160, 0), (k + 128, 0)], fill=tuple(min(255, c + 18) for c in bg))
    d.rounded_rectangle([20, 20, 1004, 492], radius=40, outline=fg, width=14)
    f1 = ImageFont.truetype(F, 120); f2 = ImageFont.truetype(F, 46)
    w = d.textlength(t1, font=f1)
    d.text(((1024 - w) / 2 + 6, 126), t1, font=f1, fill=(0, 0, 0))
    d.text(((1024 - w) / 2, 120), t1, font=f1, fill=fg)
    w2 = d.textlength(t2, font=f2)
    d.text(((1024 - w2) / 2, 330), t2, font=f2, fill=fg)
    im.save(f"assets/textures/ad_{i}.png")
print("ok")
