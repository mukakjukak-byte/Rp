# Новый город: сетка дорог и районы -> assets/maps/city_map.txt + tools/city2/blocks.json
# Клетка 12 м, левый верхний угол карты в мире ORIGIN (город вырос на запад и север от старого).
# Старые привязки не трогаем: берег x = 336, ряд моста z = 258, выезд трассы М-1 z = 162, пирс z = 186.
import json

CELL = 12
ORIGIN = (-288, -216)
W, H = 58, 45
COLS = [1, 7, 13, 19, 25, 31, 37, 43, 49]          # дороги с севера на юг
ROWS = [1, 7, 13, 19, 25, 31, 35, 39, 43]          # дороги с запада на восток
HIGHWAY_ROW = 31                                    # выезд на трассу на западе (z = 162)
BRIDGE_ROW = 39                                     # улица к мосту (z = 258)
SHORE = 50                                          # песок, затем пена и море

# районы кварталов: [ряд кварталов][столбец кварталов] (с севера на юг, с запада на восток)
D = [
    # A        B         C         D         E         F         G         H
    ["garage", "industry", "industry", "panel9", "panel9", "panel9", "khrush", "khrush"],   # 1
    ["garage", "industry", "panel9", "panel9", "school", "panel9", "khrush", "khrush"],      # 2
    ["private", "market", "panel9", "park", "panel9", "khrush", "khrush", "sport"],          # 3
    ["private", "private", "shops", "office", "office", "admin", "shops", "hotel"],          # 4
    ["gas", "private", "shops", "office", "bank", "spawn", "shops", "cafe"],                 # 5
    ["autosalon", "autosalon", "shops", "brick", "police", "square", "brick", "beach"],     # 6
    ["private", "private", "brick", "brick", "hospital", "brick", "shops", "beach"],         # 7
    ["private", "private", "park", "brick", "brick", "villas", "villas", "beach"],           # 8
]

FILL = {   # чем вымощен квартал
    "garage": "P", "industry": "P", "gas": "P", "autosalon": "P", "market": "P",
    "private": ".", "park": ".", "villas": ".", "sport": ".", "school": ".",
    "panel9": ".", "khrush": ".", "beach": "s",
}

def main():
    g = [["." for _ in range(W)] for _ in range(H)]
    for z in range(H):
        g[z][SHORE] = "s"; g[z][SHORE + 1] = "~"
        for x in range(SHORE + 2, W): g[z][x] = "w"
    for c in COLS:
        for z in range(ROWS[0], ROWS[-1] + 1): g[z][c] = "#"
    for r in ROWS:
        for x in range(COLS[0], COLS[-1] + 1): g[r][x] = "#"
    g[HIGHWAY_ROW][0] = "#"
    g[BRIDGE_ROW][SHORE] = "#"
    blocks = []
    for bi in range(len(ROWS) - 1):
        for bj in range(len(COLS) - 1):
            x0, x1 = COLS[bj] + 1, COLS[bj + 1] - 1
            z0, z1 = ROWS[bi] + 1, ROWS[bi + 1] - 1
            kind = D[bi][bj]
            f = FILL.get(kind, "=")
            for z in range(z0, z1 + 1):
                for x in range(x0, x1 + 1):
                    ch = f
                    # двор панелек: дорожки крестом, по краю газон
                    if kind in ("panel9", "khrush", "school") and (x == (x0 + x1) // 2 or z == (z0 + z1) // 2): ch = "d"
                    if kind == "park" and (x == (x0 + x1) // 2 or z == (z0 + z1) // 2): ch = "d"
                    if kind in ("spawn", "square") and (x in (x0, x1) or z in (z0, z1)): ch = "="
                    g[z][x] = ch
            blocks.append(dict(kind=kind, bi=bi, bj=bj,
                               x0=ORIGIN[0] + x0 * CELL, z0=ORIGIN[1] + z0 * CELL,
                               x1=ORIGIN[0] + (x1 + 1) * CELL, z1=ORIGIN[1] + (z1 + 1) * CELL))
    open("assets/maps/city_map.txt", "w").write("\n".join("".join(r) for r in g) + "\n")
    json.dump(dict(origin=ORIGIN, cell=CELL, cols=COLS, rows=ROWS, blocks=blocks), open("tools/city2/blocks.json", "w"), indent=1)
    print("карта", W, "x", H, "клеток =", W * CELL, "x", H * CELL, "м, кварталов", len(blocks))

main()
