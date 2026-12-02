# Dec 2: small props for dressing rooms (scripts/world/dresser.gd), cut from LimeZu's Modern Interiors theme sheets.
# Each sheet is split into its separate pictures (connected areas of solid pixels, read top to bottom, left to right);
# PICKS names the ones used by their number in that order. Output: art/decor/<name>.png and art/decor/index.json
# ({name: {"kind": wall | top | floor | small | rug, "w": px, "h": px}}). Run last by import_packs.py, or alone:
#   python3 tools/dresser_art.py <packs dir> <art dir>
import json, os, sys
from collections import deque
from PIL import Image
try:
    SRC
except NameError:
    SRC, OUT = sys.argv[1], sys.argv[2]
SHEETS = os.path.join(SRC, "moderninteriors-win", "1_Interiors", "16x16", "Theme_Sorter_Shadowless")

PICKS = {
    "1_Generic": {
        "wall": {"frame_red": 17, "frame_green": 18, "frame_blue": 22, "paint_forest": 23, "paint_sunset": 24, "paint_sea": 25, "mirror_wide": 40},
        "top": {"phone_grey": 57, "phone_cream": 66, "bonsai_a": 121, "bonsai_b": 122, "bonsai_c": 123, "pot_a": 136, "pot_b": 137},
        "floor": {"palm": 36, "tree_a": 38, "tree_b": 39, "plant_a": 116, "plant_b": 117, "plant_c": 118, "plant_d": 124, "plant_e": 128, "boxes": 120},
    },
    "2_LivingRoom": {
        "wall": {"pic_a": 88, "pic_b": 89, "pic_c": 90, "pic_d": 91, "pic_e": 94, "pic_f": 99, "world_map": 78, "mirror_tall": 86},
        "top": {"plant_small": 18, "fruit_a": 29, "fruit_b": 30, "fruit_c": 31, "lamp_a": 35, "lamp_b": 36, "lamp_c": 48, "lamp_d": 49, "globe": 76, "vase_a": 79, "vase_b": 80, "vase_c": 81, "lamp_red": 27},
        "floor": {"palm_b": 1, "plant_f": 3, "plant_g": 4, "plant_h": 73, "plant_i": 74, "plant_j": 75, "floor_lamp_a": 32, "floor_lamp_b": 33, "floor_lamp_c": 34, "floor_lamp_d": 40, "floor_lamp_e": 45},
    },
    "12_Kitchen": {
        "wall": {"utensil_hooks": 64, "pan_rack": 66, "frame_small_a": 116, "frame_small_b": 117},
        "top": {"toaster": 0, "kettle_a": 1, "cup_a": 6, "cup_b": 7, "cup_c": 8, "bottle_a": 41, "bottles": 47, "dishes": 78, "plate_food_a": 82, "plate_food_b": 85,
            "plate_food_c": 87, "plate_food_d": 92, "jar_a": 100, "jars": 103, "teapot": 125, "oranges": 143, "bread": 158, "plate_a": 175, "plate_b": 176},
        "rug": {"rug_blue": 108, "rug_gold": 109},
    },
    "4_Bedroom": {
        "wall": {"poster_b": 34, "poster_d": 36},
        "top": {"book_blue": 14, "bottle_small": 146, "trinket": 155},
        "small": {"toy_train": 211, "teddy_a": 1, "teddy_b": 2, "teddy_c": 3},
        "rug": {"rug_round_pink": 47, "rug_round_brown": 48, "rug_green": 104, "rug_tan": 106, "rug_grey": 108, "rug_green_l": 111, "rug_tan_l": 113,
            "rug_grey_l": 115, "rug_round_green": 124, "rug_round_tan": 126, "rug_round_grey": 128, "rug_dots": 180, "rug_dots_l": 183},
    },
}

def pieces(path):
    im = Image.open(path).convert("RGBA")
    W, H = im.size
    a = im.getchannel("A").load()
    seen = [[False] * W for _ in range(H)]
    boxes = []
    for y in range(H):
        for x in range(W):
            if a[x, y] > 0 and not seen[y][x]:
                q = deque([(x, y)]); seen[y][x] = True
                x0 = x1 = x; y0 = y1 = y
                while q:
                    cx, cy = q.popleft()
                    x0 = min(x0, cx); x1 = max(x1, cx); y0 = min(y0, cy); y1 = max(y1, cy)
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        nx, ny = cx + dx, cy + dy
                        if 0 <= nx < W and 0 <= ny < H and not seen[ny][nx] and a[nx, ny] > 0:
                            seen[ny][nx] = True; q.append((nx, ny))
                if (x1 - x0) >= 3 and (y1 - y0) >= 3:
                    boxes.append((x0, y0, x1 + 1, y1 + 1))
    small = [b for b in boxes if (b[2] - b[0]) <= 34 and (b[3] - b[1]) <= 40]
    return im, small

index = {}
if os.path.isdir(SHEETS):
    os.makedirs(os.path.join(OUT, "decor"), exist_ok=True)
    for sheet, kinds in PICKS.items():
        im, boxes = pieces(os.path.join(SHEETS, sheet + "_Shadowless.png"))
        for kind, names in kinds.items():
            for name, i in names.items():
                p = im.crop(boxes[i])
                p.save(os.path.join(OUT, "decor", name + ".png"))
                index[name] = {"kind": kind, "w": p.size[0], "h": p.size[1]}
    json.dump(index, open(os.path.join(OUT, "decor", "index.json"), "w"), indent=0, sort_keys=True)
print("room props:", len(index))
