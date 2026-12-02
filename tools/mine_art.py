"""The mine, redone (Dec 2, Daniel: "the mine needs WAY more detail"). Run from import_packs.py with SRC, OUT and
save, or alone: python3 tools/mine_art.py <packs> <art>.

Writes:
- mine/wall_<set>_<piece>.png for each wall set (mwall, mwall2 ... mwall6). Rock walls are LimeZu's dirt-topped
  cliff from Modern Exteriors (1_Terrains_and_Fences, columns 14-16, rows 42-46): its top turned into dark rock and
  the face recoloured per depth band (brown, dark brown, grey stone, mossy). The two dungeon bands use the brick
  faces and stone frame of the Farm Game Dungeon Cellar sheet. Pieces: n, m, s (top rows), f1, f2 (the face), each
  plain or _w / _e for the left and right ends.
- objects/ore_rock_<id>.png and objects/rock_<palette>_<v>.png: Qoupy's ROGN rock, ore and gem nodes (free set),
  recoloured for the ores and gems the pack doesn't have.
- decor/mine_<name>.png: standing props (LimeZu Worksite, Camping, City Props and Graveyard singles).
- mine/<name>.png: flat floor details (LimeZu dirt piles, puddles, pebbles, rail track, bones).
- objects/mine_lift.png: LimeZu's subway lift doors (Daniel's pick)."""
import colorsys
import os
import random
import sys
from collections import Counter
from PIL import Image, ImageDraw

if "SRC" not in globals():
    SRC, OUT = sys.argv[1], sys.argv[2]

    def save(im, rel):
        p = os.path.join(OUT, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        im.save(p)

ME = os.path.join(SRC, "modernexteriors-win", "Modern_Exteriors_16x16")
SINGLES = os.path.join(ME, "Modern_Exteriors_Complete_Singles_16x16")
TERR = os.path.join(ME, "ME_Theme_Sorter_16x16", "1_Terrains_and_Fences_16x16.png")
CELLAR = os.path.join(SRC, "Farm_Game_Dungeon_Cellar_Tileset", "Farm Game Dungeon Cellar Tileset", "Tilesets", "FG_Cellar.png")
ROGN = os.path.join(SRC, "ROGN_Free", "Nodes")
n = 0


def hls_map(im, fn):
    im = im.copy()
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if not a:
                continue
            h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
            h, l, s = fn(h, l, s, x, y)
            r2, g2, b2 = colorsys.hls_to_rgb(h % 1.0, max(0, min(1, l)), max(0, min(1, s)))
            px[x, y] = (int(r2 * 255), int(g2 * 255), int(b2 * 255), a)
    return im


def shade(im, k):
    return hls_map(im, lambda h, l, s, x, y: (h, l * k, s))


def single(name):
    p = os.path.join(SINGLES, "ME_Singles_" + name + ".png")
    return Image.open(p).convert("RGBA") if os.path.isfile(p) else None


def trim(im):
    b = im.getbbox()
    return im.crop(b) if b else im


def no_grass(im):
    """Drops the green tufts LimeZu puts at the foot of outdoor props."""
    im = im.copy()
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a and g > r + 12 and g > b + 6:
                px[x, y] = (0, 0, 0, 0)
    return im


# ---------------------------------------------------------------- rock walls
ROWS = {"n": 42, "m": 43, "s": 44, "f1": 45, "f2": 46}
COLS = {"_w": 14, "": 15, "_e": 16}
if os.path.isfile(TERR):
    T = Image.open(TERR).convert("RGBA")

    def cell(c, r):
        return T.crop((c * 16, r * 16, c * 16 + 16, r * 16 + 16))

    TOP_COLS = set(p[:3] for p in cell(15, 43).get_flattened_data() if p[3])
    TOPTEX = cell(15, 45)

    def rock_piece(c, r):
        im = no_grass(cell(c, r))
        px = im.load()
        tt = TOPTEX.load()
        for y in range(16):
            for x in range(16):
                p = px[x, y]
                if p[3] and p[:3] in TOP_COLS:
                    q = tt[x, y]
                    k = 0.3 if r != 44 or y < 9 else 0.45
                    px[x, y] = (int(q[0] * k), int(q[1] * k), int(q[2] * k), 255)
        return im

    BASE = {piece + side: rock_piece(c, r) for piece, r in ROWS.items() for side, c in COLS.items()}

    def grey(h, l, s, x, y):
        return (0.6, l * 0.95, min(s, 0.08)) if s > 0.1 else (h, l, s)

    def dark_brown(h, l, s, x, y):
        return (h + 0.01, l * 0.78, s * 0.6)

    def mossy(h, l, s, x, y):
        h2, l2, s2 = grey(h, l, s, x, y)
        if random.Random(x * 131 + y * 17).random() < 0.1 and l2 > 0.25:      # moss in specks over the stone
            return (0.28, l2 * 1.1, 0.3)
        return (0.4, l2 * 0.95, 0.1)

    ROCK_SETS = {"mwall": lambda h, l, s, x, y: (h, l * 0.9, s * 0.85), "mwall2": dark_brown, "mwall3": grey,
                 "mwall4": mossy}
    for wset, fn in ROCK_SETS.items():
        for name, im in BASE.items():
            save(hls_map(im, fn), "mine/wall_%s_%s.png" % (wset, name)); n += 1

# ---------------------------------------------------------------- dungeon walls (bricks and a stone frame)
if os.path.isfile(CELLAR):
    C = Image.open(CELLAR).convert("RGBA")
    for wset, brick_box, frame in (("mwall5", (24, 48, 40, 64), ((176, 160, 122), (120, 104, 78))),
                                   ("mwall6", (24, 160, 40, 176), ((170, 174, 184), (104, 108, 120)))):
        brick = C.crop(brick_box)
        rnd = random.Random(wset)
        if wset == "mwall5":       # crumbling: a few dark gaps and cracks
            bp = brick.load()
            for _ in range(10):
                x, y = rnd.randrange(16), rnd.randrange(16)
                r, g, b, a = bp[x, y]
                bp[x, y] = (r // 2, g // 2, b // 2, a)
        void = (20, 20, 26, 255)
        lt, dk = frame
        for side in ("", "_w", "_e"):
            for piece in ROWS:
                im = Image.new("RGBA", (16, 16), void)
                d = ImageDraw.Draw(im)
                if piece in ("f1", "f2"):
                    im.paste(brick, (0, 0))
                    if piece == "f1":
                        d.rectangle((0, 0, 15, 2), fill=lt); d.line((0, 3, 15, 3), fill=dk)
                    else:
                        d.line((0, 15, 15, 15), fill=(30, 30, 36, 255))
                    if side == "_w": d.rectangle((0, 0, 1, 15), fill=dk)
                    if side == "_e": d.rectangle((14, 0, 15, 15), fill=dk)
                else:
                    for i in range(0, 16, 4):       # a faint stone grain on the top
                        d.point(((i * 5 + (2 if piece == "m" else 0)) % 16, (i * 3) % 16), fill=(34, 34, 42, 255))
                    if piece == "n":
                        d.rectangle((0, 0, 15, 2), fill=lt); d.line((0, 3, 15, 3), fill=dk)
                    if side == "_w":
                        d.rectangle((0, 0, 2, 15), fill=lt); d.line((3, 0, 3, 15), fill=dk)
                    if side == "_e":
                        d.rectangle((13, 0, 15, 15), fill=lt); d.line((12, 0, 12, 15), fill=dk)
                save(im, "mine/wall_%s_%s%s.png" % (wset, piece, side)); n += 1

# ---------------------------------------------------------------- rocks, ores and gems (ROGN)
if os.path.isdir(ROGN):
    def node(name):
        return Image.open(os.path.join(ROGN, name + "Node.png")).convert("RGBA")

    def flecks(im, hue, sat, light=1.0, only=None):
        """Recolours the bright, coloured flecks of a node; the rock round them stays."""
        def fn(h, l, s, x, y):
            if s > 0.35 and (only is None or only(h)):
                return (hue, min(0.95, l * light), sat)
            return (h, l, s)
        return hls_map(im, fn)

    blue = lambda h: 0.5 < h < 0.75
    purple = lambda h: 0.7 < h < 0.95
    red = lambda h: h < 0.05 or h > 0.9
    ORES = {
        "coal": node("coal"), "copper_ore": node("copper"), "iron_ore": node("iron"), "tin_ore": node("tin"),
        "gold_ore": node("gold"), "jade": node("jade"), "amethyst": node("amethyst"), "ruby": node("bloodstone"),
        "garnet": shade(node("bloodstone"), 0.8),
        "silver_ore": hls_map(node("iron"), lambda h, l, s, x, y: (h, min(0.95, l * 1.15), s * 0.25)),
        "lead_ore": hls_map(node("tin"), lambda h, l, s, x, y: (0.62, l * 0.8, s * 0.4)),
        "zinc_ore": hls_map(node("iron"), lambda h, l, s, x, y: (0.5, l, s * 0.7)),
        "saltpeter": hls_map(node("tin"), lambda h, l, s, x, y: (0.1, min(0.95, l * 1.2), s * 0.2)),
        "quartz": flecks(node("amethyst"), 0.0, 0.0, 1.4, purple),
        "topaz": flecks(node("amethyst"), 0.13, 0.85, 1.25, purple),
        "emerald": flecks(node("jade"), 0.38, 0.85, 1.2),
        "sapphire": flecks(node("amethyst"), 0.61, 0.85, 1.1, purple),
        "diamond": flecks(node("amethyst"), 0.52, 0.35, 1.5, purple),
        "opal": flecks(node("amethyst"), 0.92, 0.35, 1.4, purple),
        "ember_opal": flecks(node("bloodstone"), 0.06, 0.95, 1.2, red),
        "glimmerite": flecks(node("amethyst"), 0.48, 0.9, 1.3, purple),
    }
    for oid, im in ORES.items():
        save(im, "objects/ore_rock_%s.png" % oid); n += 1
    stone = node("stone")
    for pal, fn in (("upper", lambda h, l, s, x, y: (h, min(0.9, l * 1.55), s * 0.9)),
                    ("lower", lambda h, l, s, x, y: (0.6, min(0.9, l * 1.6), 0.12))):
        a = hls_map(stone, fn)
        save(a, "objects/rock_%s_0.png" % pal)
        save(shade(a.transpose(Image.FLIP_LEFT_RIGHT), 0.9), "objects/rock_%s_1.png" % pal); n += 2
    # big boulders that stay put (scenery), and loose stones on the floor
    save(Image.open(os.path.join(ROGN, "boulderNode.png")).convert("RGBA"), "decor/mine_boulder.png")
    save(Image.open(os.path.join(ROGN, "keepStoneNode.png")).convert("RGBA"), "decor/mine_spire.png")
    save(Image.open(os.path.join(ROGN, "mediumRockNode.png")).convert("RGBA"), "decor/mine_stones.png")
    n += 3

# ---------------------------------------------------------------- props (LimeZu)
PROPS = {      # decor/mine_<name>: standing props, bottom on the tile
    "light_tower": ("Worksite_16x16_Light_Tower_1", None), "planks": ("Worksite_16x16_Stacked_Material_1", None),
    "rebar": ("Worksite_16x16_Stacked_Material_2", None), "toolbox": ("Worksite_16x16_Tool_Box_1", None),
    "shovel": ("Worksite_16x16_Shovel_5", None), "bucket": ("Worksite_16x16_Bucket_1", None),
    "lantern": ("Camping_16x16_Lantern_3", None), "lantern_blue": ("Camping_16x16_Lantern_5", None),
    "firewood": ("Camping_16x16_Cut_Wood_2", None), "log": ("Camping_16x16_Cut_Wood_1", None),
    "barrel": ("Camping_16x16_Pier_Barrel_1", None), "barrels": ("Camping_16x16_Pier_Barrel_3", None),
    "crate": ("Camping_16x16_Pier_Crates_1", None), "crates": ("Camping_16x16_Pier_Crates_4", None),
    "skeleton": ("Graveyard_16x16_Skeleton", None),
}
FLAT = {       # mine/<name>: lying on the floor
    "dirt_pile": "Worksite_16x16_Props_2", "dirt_mound": "Worksite_16x16_Props_7", "puddle": "Worksite_16x16_Props_5",
    "dirt_clods": "Worksite_16x16_Props_4", "helmet": "Worksite_16x16_Helmet_1", "pick_lying": "Worksite_16x16_Shovel_1",
    "shovel_lying": "Worksite_16x16_Shovel_3", "skull": "Graveyard_16x16_Skull", "ribs": "Graveyard_16x16_Ribcage_1",
    "rail_broken": "Subway_and_Train_Station_16x16_Brown_Rail_Broken_Fragment_1",
    "mushrooms": "Camping_16x16_Mushrooms_2", "mushrooms2": "Camping_16x16_Mushrooms_4",
}
if os.path.isdir(SINGLES):
    for k, (nm, _) in PROPS.items():
        im = single(nm)
        if im is not None:
            save(shade(trim(no_grass(im)), 0.88), "decor/mine_%s.png" % k); n += 1
    for k, nm in FLAT.items():
        im = single(nm)
        if im is not None:
            im = no_grass(im) if "Mushroom" not in nm else im
            save(shade(im, 0.85), "mine/%s.png" % k); n += 1
    # rail track: Daniel's Selected Assets track tile across; turned for the track down (LimeZu's subway rails are
    # two tiles wide, too big for a mine cart)
    rt = os.path.join(OUT, "mine", "rail_track_tile.png")
    if os.path.isfile(rt):
        im = Image.open(rt).convert("RGBA")
        save(im, "mine/rail_h.png")
        save(im.transpose(Image.ROTATE_90), "mine/rail_v.png"); n += 2
    # pebbles in each band's colour (ROGN's are blue-grey)
    pb = os.path.join(ROGN, "smallRocks.png")
    if os.path.isfile(pb):
        im = Image.open(pb).convert("RGBA")
        save(hls_map(im, lambda h, l, s, x, y: (0.07, l * 0.8, 0.2)), "mine/pebbles.png")
        save(hls_map(im, lambda h, l, s, x, y: (0.6, l * 0.8, 0.08)), "mine/pebbles_grey.png"); n += 2
    # glowing crystals (the "crystal" pickup): ROGN amethyst node, flecks turned ice blue
    if os.path.isdir(ROGN):
        save(flecks(node("amethyst"), 0.53, 0.8, 1.35, purple), "objects/crystal.png"); n += 1
    # the town's watch fires get a woodpile beside them (Dec 2)
    fw = single("Camping_16x16_Cut_Wood_2")
    if fw is not None:
        save(trim(no_grass(fw)), "objects/firewood_pile.png"); n += 1

    # ---------------------------------------------------------------- the lift (Daniel picked LimeZu's subway lift
    # doors as they are, Dec 2): closed, lights showing down; a little dulled like the other pack art
    el = single("Subway_and_Train_Station_16x16_Elevator_Closed_Lights_Down")
    if el is not None:
        save(shade(el, 0.92), "objects/mine_lift.png"); n += 1

print("mine art:", n, "pictures")
