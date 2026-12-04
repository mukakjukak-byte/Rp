"""Атлас персонажа: текстуры материалов man.glb → один PNG 2048x2048 + rects.json.
Мультяшная обработка: убираем реалистичные мелочи (волоски, поры) медианным фильтром,
чуть добавляем насыщенности. Запуск: python3 tools/char_atlas.py <папка_с_текстурами>
(текстуры выгружает tools/char_dump.gd, дальше — tools/bake_character.gd)."""
import sys, json, hashlib
from PIL import Image, ImageFilter, ImageEnhance

src = sys.argv[1]
OUT_PNG = "assets/models/characters/man_atlas.png"
OUT_JSON = "assets/models/characters/man_atlas.json"
A = 2048
PAD = 8
# материал → (размер в атласе, обработка). Не попавшие сюда (язык, зубы, роговица) не рисуются.
PLAN = {
    "Std_Skin_Head": (960, "face"), "Std_Skin_Arm": (512, "skin"), "Std_Skin_Body": (512, "skin"),
    "Std_Skin_Leg": (512, "skin"), "lambert4": (512, "cloth"), "BackShoe": (512, "cloth"),
    "FrontShoe": (512, "cloth"), "Laces": (512, "cloth"), "Sole": (512, "cloth"),
    "Std_Eye_R": (256, "none"), "Std_Eye_L": (256, "none"),
    "Classic_Taper": (512, "alpha"), "Classic_Taper_Scalp": (256, "alpha"), "Std_Eyelash": (256, "alpha"),
    "Std_Nails": (128, "skin"), "lambert3SG": (64, "flat"), "lambert5": (64, "flat"),
}

def grade(rgb):
    """Та же цветокоррекция, что у города (bake_city.gd _grade): одна палитра для всего."""
    def f(px):
        R, G, B = px
        l = R * 0.3 + G * 0.59 + B * 0.11
        out = []
        for c, add in ((R, 0.035), (G, 0.035), (B, 0.05)):
            v = (l + (c - l) * 1.12) * 0.94 + add * 255
            out.append(max(0, min(255, int(round(v)))))
        return tuple(out)
    small = {}
    data = [small.setdefault(px, f(px)) for px in rgb.getdata()]
    out = Image.new("RGB", rgb.size)
    out.putdata(data)
    return out

def stylize(im, mode, size):
    im = im.convert("RGBA")
    if mode in ("skin", "cloth", "face"):
        rgb = im.convert("RGB")
        k = 3 if mode == "face" else 5
        rgb = rgb.filter(ImageFilter.MedianFilter(k))           # убрать волоски/поры/шум ткани
        if mode != "face":
            rgb = rgb.filter(ImageFilter.ModeFilter(5))
        rgb = ImageEnhance.Color(rgb).enhance(1.05)
        rgb = ImageEnhance.Contrast(rgb).enhance(1.04)
        im = Image.merge("RGBA", (*rgb.split(), im.split()[3]))
    if mode == "flat":
        c = im.convert("RGB").resize((1, 1), Image.LANCZOS).getpixel((0, 0))
        im = Image.new("RGBA", (size, size), (*c, 255))
    im = im.resize((size, size), Image.LANCZOS)
    return Image.merge("RGBA", (*grade(im.convert("RGB")).split(), im.split()[3]))

# одинаковые текстуры (4 части ботинка, оба глаза) кладём один раз
by_hash = {}
items = []
for mat, (size, mode) in PLAN.items():
    im = Image.open(f"{src}/{mat}.png")
    h = hashlib.md5(im.tobytes()).hexdigest() + mode + str(size)
    if h in by_hash:
        by_hash[h]["mats"].append(mat)
        continue
    e = {"mats": [mat], "img": stylize(im, mode, size), "size": size}
    by_hash[h] = e
    items.append(e)

# укладка полками, крупные первыми
items.sort(key=lambda e: -e["size"])
atlas = Image.new("RGBA", (A, A), (0, 0, 0, 0))
x = y = 0
shelf = 0
rects = {}
for e in items:
    s = e["size"] + PAD * 2
    if x + s > A:
        x = 0; y += shelf; shelf = 0
    if y + s > A:
        raise SystemExit("атлас переполнен")
    # поля: растянутый край (против протекания мип-мапов)
    padded = e["img"].resize((s, s), Image.NEAREST)
    atlas.paste(padded, (x, y))
    atlas.paste(e["img"], (x + PAD, y + PAD))
    for m in e["mats"]:
        rects[m] = [(x + PAD) / A, (y + PAD) / A, e["size"] / A, e["size"] / A]
    x += s; shelf = max(shelf, s)
atlas.save(OUT_PNG)
json.dump(rects, open(OUT_JSON, "w"), indent=1)
print("атлас:", OUT_PNG, "материалов:", len(rects), "заполнено по высоте:", y + shelf)
