#!/usr/bin/env python3
"""Dec 21 (Daniel: the cave pines need a tier 3 axe and should "look unique and/or bigger than the other trees").
Writes art/objects/cave_pine_<season>_<v>.png, v 0-3: old pines built from LimeZu's pines (art/trees/lzpine2, lzpine3).
No pixel is resized. The crown gets one or two extra tiers (repeated rows of the LimeZu crown) and is pulled wider
toward the bottom (the two halves slide apart and the middle is filled from the crown's own centre), the trunk is
taller and wider. Drawn in code: the exposed roots, moss on the trunk, and the darker, bluer old-needle colour.
Also the cave inside (FarmCave), LimeZu only: props cut from Modern Exteriors (CUTS) or copied from LimeZu pieces
already in the game (REPO); walls are the mine's LimeZu cliff (mine/wall_mwall7_*), the floor LimeZu's dirt, darker
(tiles/mfloor7_*). Packs folder: LIMEZU_PACKS (default /tmp/packs).
Run: python3 -I tools/farm_cave_art.py
"""
import colorsys, os
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SEASONS = ["spring", "summer", "autumn", "winter"]
LOOKS = [("lzpine2", 2, False), ("lzpine3", 1, True), ("lzpine2", 1, True), ("lzpine3", 2, False)]   # source, extra tiers, mirrored
SPREAD = 16          # how far each half of the crown slides out at the bottom
TRUNK_SPREAD = 4


def aged(p):
    r, g, b, a = p
    if a == 0: return p
    h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
    if 0.17 < h < 0.5 and s > 0.15:           # needles: older, deeper, a little bluer
        h = min(0.5, h + 0.03); v *= 0.86; s *= 0.95
    elif h < 0.12 and s > 0.25 and v < 0.75:  # bark: darker
        v *= 0.85
    r, g, b = colorsys.hsv_to_rgb(h, s, v)
    return (round(r * 255), round(g * 255), round(b * 255), a)


def spread_row(src, y, s, out, oy, ox):
    w = src.width; cx = w // 2
    for x in range(w):
        p = src.getpixel((x, y))
        if p[3]: out.putpixel((ox + x - s if x < cx else ox + x + s, oy), p)
    for g in range(-s, s):
        p = src.getpixel((cx + g % 6 - 3, y))
        if p[3]: out.putpixel((ox + cx + g, oy), p)


def build(name, extra, mirror, season):
    src = Image.open(os.path.join(ROOT, "art", "trees", "%s_%s.png" % (name, season))).convert("RGBA")
    w = src.width
    crown = list(range(0, 53))
    for _ in range(extra): crown += list(range(37, 53))
    crown += list(range(53, 63))
    trunk = list(range(63, 79)) + list(range(70, 85))      # a taller trunk
    bark_src = src if season != "winter" else Image.open(os.path.join(ROOT, "art", "trees", "%s_summer.png" % name)).convert("RGBA")
    out = Image.new("RGBA", (w + 2 * SPREAD + 12, len(crown) + len(trunk) + 3))
    ox = SPREAD + 6
    for i, y in enumerate(crown):
        spread_row(src, y, round(SPREAD * i / len(crown)), out, i, ox)
    base = len(crown)
    for j, y in enumerate(trunk):
        spread_row(src if y < 66 else bark_src, y, TRUNK_SPREAD, out, base + j, ox)
    px = out.load()
    bark = sorted({px[x, base + 8] for x in range(out.width) if px[x, base + 8][3]}, key=lambda c: sum(c[:3]))
    dark, mid = bark[0], bark[len(bark) // 2]
    foot = out.height - 4
    cx = out.width // 2
    # roots: wedges of the trunk's own bark spreading over the ground, thick at the trunk and thin at the tip
    tw = TRUNK_SPREAD + 9          # half the trunk's width at the foot
    for side in (-1, 1):
        for k, (reach, thick, lift) in enumerate(((11, 4, 0), (7, 3, 2))):
            for d in range(reach):
                hgt = max(1, thick - (d * thick) // reach)
                x = cx + side * (tw - 2 + d)
                for t in range(hgt):
                    y = foot - lift - t + (d * 2) // reach
                    if 0 <= x < out.width and 0 <= y < out.height:
                        src_px = px[cx + side * (tw - 4) - side * (t % 3), foot - 6 - t]
                        px[x, y] = dark if t == 0 else (src_px if src_px[3] else mid)
                y = foot - lift - hgt + (d * 2) // reach
                if 0 <= x < out.width and y >= 0: px[x, y] = dark      # outline along the top
    # moss: a few soft green patches up the trunk
    moss = (92, 112, 74, 255) if season != "winter" else (150, 160, 170, 255)
    for (dx, dy) in ((-6, 4), (-5, 5), (-6, 6), (4, 10), (5, 11), (-3, 14), (-2, 14), (6, 3)):
        x, y = cx + dx, base + dy
        if px[x, y][3]: px[x, y] = moss
    out.putdata([aged(p) for p in out.get_flattened_data()])
    if mirror: out = out.transpose(Image.FLIP_LEFT_RIGHT)
    return out


PACKS = os.environ.get("LIMEZU_PACKS", "/tmp/packs")
MX = os.path.join(PACKS, "Modern_Exteriors", "Modern_Exteriors_RPG_Maker_MV", "Tileset_%d_MV.png")
# Dec 21 (Daniel: "redo the interior of the cave using only limezu assets"): every cave prop is a LimeZu piece cut
# from Modern Exteriors (tileset, left, top, right, bottom in 16 px cells). Only the piece itself is kept.
CUTS = {
    "cave_journal": (23, 21, 32, 24, 35),      # Camping: a post with a paper notice
    "cave_campfire": (23, 24, 36, 27, 39),     # Camping: fire in a stone ring
    "cave_rock_0": (23, 0, 44, 3, 48), "cave_rock_1": (23, 3, 44, 6, 48), "cave_rock_2": (23, 6, 44, 9, 48),
    "cave_mush_0": (23, 9, 36, 12, 39), "cave_mush_1": (23, 12, 36, 15, 39),
    "cave_bedroll": (22, 18, 31, 21, 36),       # Camping: grey sleeping bag
    "cave_lantern": (22, 15, 27, 18, 30),       # Camping: lit lantern
    "cave_backpack": (22, 0, 30, 3, 34),
    "cave_logs": (22, 9, 37, 12, 41),
    "cave_herb": (106, 43, 37, 47, 42),         # Beach plants: a pale, leafy plant
}
REPO = {"cave_cache": "decor/mine_crates.png", "boarded_tunnel": "decor/mine_boards.png", "cave_barrel": "decor/mine_barrel.png"}   # LimeZu pieces already in the game


def largest(im):
    """Keep only the biggest connected piece (a cut can catch the edge of its neighbour on the sheet)."""
    w, h = im.size
    px = im.load()
    seen, best = set(), []
    for y in range(h):
        for x in range(w):
            if px[x, y][3] == 0 or (x, y) in seen: continue
            comp, stack = [], [(x, y)]
            seen.add((x, y))
            while stack:
                cx, cy = stack.pop()
                comp.append((cx, cy))
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        nx, ny = cx + dx, cy + dy
                        if 0 <= nx < w and 0 <= ny < h and (nx, ny) not in seen and px[nx, ny][3]:
                            seen.add((nx, ny)); stack.append((nx, ny))
            if len(comp) > len(best): best = comp
    out = Image.new("RGBA", im.size)
    op = out.load()
    for x, y in best: op[x, y] = px[x, y]
    return out.crop(out.getbbox())


_SHEETS = {}


def cut(n, x0, y0, x1, y1):
    """The RPG Maker sheets are LimeZu's 16 px art at exactly 3 times the size: shrink the sheet back to 16 px first
    (every 3 x 3 block is one pixel), then cut. Cells are 16 px of the big sheet."""
    if n not in _SHEETS:
        big = Image.open(MX % n).convert("RGBA")
        _SHEETS[n] = big.resize((big.width // 3, big.height // 3), Image.NEAREST)
    return largest(_SHEETS[n].crop((x0 * 16 // 3, y0 * 16 // 3, -(-x1 * 16 // 3), -(-y1 * 16 // 3))))


def cave():
    n = 0
    obj = os.path.join(ROOT, "art", "objects")
    for name, c in CUTS.items():
        cut(*c).save(os.path.join(obj, name + ".png")); n += 1
    Image.open(os.path.join(obj, "cave_rock_1.png")).transpose(Image.FLIP_LEFT_RIGHT).save(os.path.join(obj, "cave_rock_3.png")); n += 1
    for name, rel in REPO.items():
        Image.open(os.path.join(ROOT, "art", rel)).save(os.path.join(obj, name + ".png")); n += 1
    # walls: the mine's upper rock wall, which is LimeZu's dirt-topped cliff (tools/mine_art.py)
    for f in os.listdir(os.path.join(ROOT, "art", "mine")):
        if f.startswith("wall_mwall_") and f.endswith(".png"):
            Image.open(os.path.join(ROOT, "art", "mine", f)).save(os.path.join(ROOT, "art", "mine", f.replace("wall_mwall_", "wall_mwall7_"))); n += 1
    # floor: LimeZu's dirt tiles, darker for the cave
    for v in range(4):
        im = Image.open(os.path.join(ROOT, "art", "tiles", "dirt_%d.png" % (v * 2))).convert("RGBA")
        im = Image.eval(im.convert("RGB"), lambda c: int(c * 0.62)).convert("RGBA")
        im.save(os.path.join(ROOT, "art", "tiles", "mfloor7_%d.png" % v)); n += 1
    return n


def main():
    n = cave()
    for v, (name, extra, mirror) in enumerate(LOOKS):
        for season in SEASONS:
            build(name, extra, mirror, season).save(os.path.join(ROOT, "art", "objects", "cave_pine_%s_%d.png" % (season, v)))
            n += 1
    print(n, "pictures")


main()
