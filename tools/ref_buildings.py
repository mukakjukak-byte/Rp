"""Три здания по рисунку пользователя (tools/ref/buildings_src.jpg): пекарня, ресторан, фиолетовый дом.
Вырезает из рисунка текстуру каждого здания в assets/models/city/ref_<имя>.png и пишет
tools/ref/ref_buildings.json: прямоугольники фасада, боковой стены, крыши (UV 0..1 внутри своей текстуры),
размеры в метрах и место двери (там на рисунке ступеньки — tools/make_ref_buildings.gd ставит туда 3D-лестницу).
Запуск: python3 tools/ref_buildings.py, затем godot --headless -s tools/make_ref_buildings.gd"""
import json
from PIL import Image

SRC = "tools/ref/buildings_src.jpg"
# координаты в пикселях рисунка (1456x720); m — метров на пиксель (по высоте двери)
B = {
    "bakery": dict(crop=(56, 26, 466, 682), m=0.0116, depth=5.0,
                   front=(72, 140, 416, 676), side=(419, 152, 449, 662),
                   roof=dict(eave=(60, 142, 445, 142), ridge=(98, 78, 430, 78), h=1.4, tile=(250, 100, 300, 120)),
                   chimney=(127, 33, 197, 97), door=(105, 200)),
    "restaurant": dict(crop=(520, 48, 975, 676), m=0.014, depth=6.0,
                       front=(537, 158, 902, 668), side=(905, 162, 949, 647),
                       roof=dict(eave=(540, 150, 960, 150), ridge=(575, 62, 935, 62), h=1.6, tile=(700, 90, 780, 120)),
                       door=(558, 655)),
    "purple": dict(crop=(1005, 78, 1412, 684), m=0.021, depth=7.0,
                   front=(1045, 95, 1342, 680), side=(1344, 102, 1360, 677),
                   cornice=(1010, 82, 1408, 96), door=(1170, 1245)),
}
im = Image.open(SRC).convert("RGB")
meta = {}
for name, b in B.items():
    cx0, cy0, cx1, cy1 = b["crop"]
    cw, ch = cx1 - cx0, cy1 - cy0
    tex = im.crop(b["crop"])
    # текстура не больше 512 по длинной стороне (в атласе города всё равно ужмётся до этого)
    k = 512 / max(cw, ch)
    tex = tex.resize((round(cw * k), round(ch * k)), Image.LANCZOS)
    tex.save(f"assets/models/city/ref_{name}.png")
    def uv(r):   # прямоугольник/точки рисунка -> UV внутри вырезки
        return [(r[i] - (cx0 if i % 2 == 0 else cy0)) / (cw if i % 2 == 0 else ch) for i in range(len(r))]
    f = b["front"]
    m = b["m"]
    w, h = (f[2] - f[0]) * m, (f[3] - f[1]) * m
    d = dict(w=round(w, 3), h=round(h, 3), depth=b["depth"], front=uv(f), side=uv(b["side"]))
    # дверь: центр и ширина ступеней в метрах относительно центра фасада (+X — вправо на рисунке)
    door_c = ((b["door"][0] + b["door"][1]) / 2 - (f[0] + f[2]) / 2) * m
    d["door"] = [round(door_c, 3), round(max(1.4, (b["door"][1] - b["door"][0]) * m + 0.3), 3)]
    if "roof" in b:
        r = b["roof"]
        d["roof"] = dict(eave=uv(r["eave"]), ridge=uv(r["ridge"]), h=r["h"], tile=uv(r["tile"]),
                         ridge_inset=round(((r["ridge"][0] - r["eave"][0]) + (r["eave"][2] - r["ridge"][2])) / 2 * m, 3))
    if "chimney" in b:
        c = b["chimney"]
        d["chimney"] = dict(uv=uv(c), x=round(((c[0] + c[2]) / 2 - (f[0] + f[2]) / 2) * m, 3), w=round((c[2] - c[0]) * m, 3),
                            h=round((c[3] - c[1]) * m, 3))
    if "cornice" in b:
        d["cornice"] = uv(b["cornice"])
    meta[name] = d
    print(name, "размер %.1f x %.1f x %.1f м" % (w, h, b["depth"]), "дверь", d["door"])
json.dump(meta, open("tools/ref/ref_buildings.json", "w"), indent=1)
