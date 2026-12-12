"""Dec 12 (Daniel: "PLEASE JUST MAKE THIS A LIMEZU WORLD WITH DETAIL ... WHY ARE WE USING UGLY ASSETS STILL"):
put LimeZu pictures in place of the remaining non-LimeZu or code-drawn ones.

  python3 tools/limezu_swap.py <packs folder> <art folder>

- Crafting stations: LimeZu Modern Farm crafting tables, cheese machine, stone ovens; Camping barbecue; barrels and milk
  cans. The bigger ones take more than one tile (Catalog.FOOTPRINT gives each its size in tiles).
- Tire stacks: LimeZu's lone tires lying in the grass (four kinds, picked by the object's variant).
- Hay bales, the farm's water pump (LimeZu stone well).
- The gates that keep you out of an area until it's opened: LimeZu worksite fences, road barriers, a fallen trunk
  (pieces per tile: objects/gate_<region>_<s|m|c|e>[_open].png, s = first tile, e = last, c = middle).

Every picture written is listed in tools/limezu_swap.json, so limezu_recolour.py leaves them alone.
Run before limezu_recolour.py (import_packs.py does).
"""
import sys, os, json, glob, colorsys
from PIL import Image

SRC, OUT = sys.argv[1], sys.argv[2]
HERE = os.path.dirname(os.path.abspath(__file__))
ME = os.path.join(SRC, "modernexteriors-win", "Modern_Exteriors_16x16")
ME_ALL = os.path.join(ME, "Modern_Exteriors_Complete_Singles_16x16")
FARM = os.path.join(SRC, "Modern_Farm", "16x16", "Single_Files_16x16", "Props_and_Buildings_16x16")
written = []


def find(name):
    """A LimeZu single by (part of) its file name, searched in the Modern Exteriors and Modern Farm folders."""
    for d in [ME_ALL, FARM]:
        p = os.path.join(d, name)
        if os.path.exists(p): return p
    hits = glob.glob(os.path.join(ME, "**", name), recursive=True) + glob.glob(os.path.join(SRC, "Modern_Farm", "**", name), recursive=True)
    hits = [h for h in hits if "16x16" in h]
    if not hits: raise SystemExit("limezu_swap: missing " + name)
    return hits[0]


def load(name):
    im = Image.open(find(name)).convert("RGBA")
    return im.crop(im.getbbox())


def dull(im, sat=0.88, val=0.96):
    """The slight dulling every LimeZu picture gets so it sits in the game's darker world."""
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a == 0: continue
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            r2, g2, b2 = colorsys.hsv_to_rgb(h, s * sat, v * val)
            px[x, y] = (int(r2 * 255 + 0.5), int(g2 * 255 + 0.5), int(b2 * 255 + 0.5), a)
    return im


def soot(im, k=0.62):
    """Blackened by fire (the charcoal kiln)."""
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a == 0: continue
            l = (r + g + b) / 3
            px[x, y] = (int((r * 0.5 + l * 0.5) * k), int((g * 0.5 + l * 0.5) * k), int((b * 0.5 + l * 0.5) * k * 1.05), a)
    return im


def save(im, rel):
    p = os.path.join(OUT, rel)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    im.save(p)
    written.append(rel)


def canvas(w, h):
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


# ---------------------------------------------------------------- crafting stations
STATIONS = {
    "workbench": "Woodwork_Crafting_Table_Full_16x16.png",
    "armory_bench": "DIY_Crafting_Table_Full_16x16.png",
    "ammo_bench": "DIY_Crafting_Table_16x16.png",
    "sewing_table": "Tailor_Crafting_Table_Full_16x16.png",
    "loom": "Tailor_Crafting_Table_16x16.png",
    "cheese_press": "Cheese_Machine_Full_16x16.png",
    "smoker": "ME_Singles_Camping_16x16_Barbecue_1.png",
    "butter_churn": "Milk_Can_1_16x16.png",
    "ferment_barrel": "ME_Singles_City_Props_16x16_Brown_Barrel_1.png",
}
sizes = {}
for sid, name in STATIONS.items():
    im = dull(load(name))
    save(im, "objects/%s.png" % sid)
    sizes[sid] = im.size
# the stone oven: the brick furnace keeps a stretch of its brick worktop, the charcoal kiln is the dome alone, sooty
oven = load("Stone_Oven_3_16x16.png")
save(dull(oven.crop((oven.width - 48, 0, oven.width, oven.height))), "objects/brick_furnace.png")
dome = load("Stone_Oven_1_16x16.png")
save(soot(dull(dome.crop((dome.width - 36, 0, dome.width, dome.height)))), "objects/charcoal_kiln.png")
sizes["brick_furnace"] = (48, oven.height); sizes["charcoal_kiln"] = (36, dome.height)

# ---------------------------------------------------------------- farm and wild props
save(dull(load("Raw_Bale_Small_16x16.png")), "objects/hay_bale.png")
save(dull(load("Well_Usable_16x16.png")), "objects/pump.png")
TIRES = ["ME_Singles_Camping_16x16_Tire_1.png", "ME_Singles_City_Props_16x16_Tire_1.png",
         "ME_Singles_Camping_16x16_Tire_2.png", "ME_Singles_City_Props_16x16_Tire_2.png"]
for i, n in enumerate(TIRES):
    t = dull(load(n))
    c = canvas(16, 16)
    c.alpha_composite(t, ((16 - t.width) // 2, 16 - t.height))
    save(c, "objects/tire_stack_%d.png" % i)

# ---------------------------------------------------------------- the gates into locked areas
def tile_piece(im, top=0):
    """A 16 x h piece (the picture as is, bottom-aligned on the tile)."""
    c = canvas(16, im.height)
    c.alpha_composite(im, ((16 - im.width) // 2, 0))
    return c

# The gate lines in town and on the coast road run north-south, so their fences are LimeZu construction-fence panels
# stacked down the line (each tile one panel, the one below overlapping the one above, like a fence seen running away).
def stack_piece(panel, extra=None):
    c = canvas(16, panel.height)
    c.alpha_composite(panel, ((16 - panel.width) // 2, 0))
    if extra is not None:
        q = canvas(16, max(c.height, extra.height))
        q.alpha_composite(c, (0, q.height - c.height))
        q.alpha_composite(extra, ((16 - extra.width) // 2, q.height - extra.height))
        c = q
    return c

# Maple Street (residential): Cole's padlocked red construction fence, a warning sign in the middle
red = load("ME_Singles_Worksite_16x16_Fence_2_2.png")
sign = load("ME_Singles_City_Props_16x16_Danger_Sign_13.png")
for role in "smce":
    save(dull(stack_piece(red, sign if role == "c" else None)), "objects/gate_residential_%s.png" % role)
for role in "se":
    save(dull(stack_piece(red)), "objects/gate_residential_%s_open.png" % role)
# east gate (industrial): yellow-and-black construction fence, the dead power box at the middle
yel = load("ME_Singles_Worksite_16x16_Fence_1_2.png")
box = load("ME_Singles_City_Props_16x16_Electric_Box_1.png")
for role in "smce":
    save(dull(stack_piece(yel, box.crop((0, 0, min(16, box.width), box.height)) if role == "c" else None)), "objects/gate_industrial_%s.png" % role)
for role in "se":
    save(dull(stack_piece(yel)), "objects/gate_industrial_%s_open.png" % role)
# south road (riverlands, east-west): striped road barriers, each two tiles wide (even tiles the left half, odd the
# right); an odd tile at the end gets a traffic cone. Opened: a cone at each end.
bars = [load("ME_Singles_City_Props_16x16_Traffic_Barrier_3.png"), load("ME_Singles_City_Props_16x16_Traffic_Barrier_1.png")]
cone = load("ME_Singles_City_Props_16x16_Cone_3.png")
def half(bar, right):
    c = canvas(16, bar.height)
    full = canvas(32, bar.height); full.alpha_composite(bar, ((32 - bar.width) // 2, 0))
    c.alpha_composite(full.crop((16, 0, 32, bar.height)) if right else full.crop((0, 0, 16, bar.height)), (0, 0))
    return c
for role in "smce":
    for par in "01":
        bar = bars[0] if role in "sc" or (role == "m" and par == "1") else bars[1]
        save(dull(half(bar, par == "1")), "objects/gate_riverlands_%s%s.png" % (role, par))
save(dull(stack_piece(cone)), "objects/gate_riverlands_e0.png")      # a lone last tile: a cone
for role in "se":
    save(dull(stack_piece(cone)), "objects/gate_riverlands_%s_open.png" % role)
# coast road: a fallen pine trunk lying along the gate line, in mud
trunk = load("Trunk_Big_Vertical_16x16.png")
mud = load("ME_Singles_Worksite_16x16_Worksite_Props_2.png") if os.path.exists(os.path.join(ME_ALL, "ME_Singles_Worksite_16x16_Worksite_Props_2.png")) else None
th = trunk.height
for role in "smce":
    if role == "s": seg = trunk.crop((0, 0, trunk.width, min(th, 16)))
    elif role == "e": seg = trunk.crop((0, max(0, th - 16), trunk.width, th))
    else: seg = trunk.crop((0, th // 2 - 8, trunk.width, th // 2 + 8))
    c = canvas(16, 16)
    if mud is not None and role in "mc":
        m = mud.crop((0, 0, min(16, mud.width), min(16, mud.height)))
        c.alpha_composite(m, ((16 - m.width) // 2, 16 - m.height))
    c.alpha_composite(seg, ((16 - seg.width) // 2, 16 - seg.height))
    save(dull(c), "objects/gate_coast_%s.png" % role)

# ---------------------------------------------------------------- Dec 12, 10:04: cars, the camper, the beach
# Daniel: "The turned over and run down cars are awesome in the junkyard photo. There isn't enough variety in the cars
# littered through the world." car_wreck_4-6 rusted (City Props Car_Wreck 1-3), 7-12 on their roofs (Car_Wreck 8-13),
# 13-16 stacked (Car_Wreck 4-7, only where a map asks for them: scrapyards), 17-22 more weathered car models.
# Art.WRECKS lists which ones turn up by the road.
import random
def weathered(im, seed, fade=0.45, dust=0.5, rust=0.025):
    """Faded paint, road dust low down, a little rust, dim glass (as import_packs.py does for car_wreck_0-3)."""
    r = random.Random(seed)
    out = im.copy()
    px = out.load()
    b = out.getbbox()
    for y in range(out.height):
        low = max(0.0, (y - b[1]) / max(1, b[3] - b[1]) - 0.45) / 0.55
        for x in range(out.width):
            R, G, B, A = px[x, y]
            if not A: continue
            h, s_, v = colorsys.rgb_to_hsv(R / 255, G / 255, B / 255)
            if B > R + 20 and v > 0.6 and s_ < 0.45:
                R, G, B = int(R * 0.72 + 18), int(G * 0.72 + 16), int(B * 0.68 + 12)
            else:
                s_ *= 1.0 - fade
                v *= 0.88
                R, G, B = [int(c * 255) for c in colorsys.hsv_to_rgb(h, s_, v)]
                if r.random() < rust * (0.5 + low):
                    R, G, B = int(R * 0.6 + 50), int(G * 0.45 + 22), int(B * 0.3 + 8)
            k = dust * low * (0.7 + 0.3 * r.random())
            R, G, B = int(R + (150 - R) * k), int(G + (128 - G) * k), int(B + (98 - B) * k)
            px[x, y] = (R, G, B, A)
    return out

for i, n in enumerate([1, 2, 3]):
    save(dull(load("ME_Singles_City_Props_16x16_Car_Wreck_%d.png" % n)), "objects/car_wreck_%d.png" % (4 + i))
for i, n in enumerate([8, 9, 10, 11, 12, 13]):
    save(dull(load("ME_Singles_City_Props_16x16_Car_Wreck_%d.png" % n)), "objects/car_wreck_%d.png" % (7 + i))
for i, n in enumerate([4, 5, 6, 7]):
    save(dull(load("ME_Singles_City_Props_16x16_Car_Wreck_%d.png" % n)), "objects/car_wreck_%d.png" % (13 + i))
for i, (n, sd) in enumerate([("Car_Right_5", 31), ("Car_Left_14", 33), ("Car_Right_8", 35), ("Car_Left_11", 37), ("Car_Right_25", 39), ("Car_Left_20", 41)]):
    save(weathered(load("ME_Singles_Vehicles_16x16_%s.png" % n), sd, fade=0.5, dust=0.6, rust=0.05), "objects/car_wreck_%d.png" % (17 + i))
# the ambulance in town becomes a camper like the one in Daniel's camp picture (the yellow-awning one)
save(weathered(load("ME_Singles_Vehicles_16x16_Camper_Left_3.png"), 25, fade=0.35), "objects/van_wreck_2.png")

# the beach (Daniel's sea picture: "make sure we are using the rocks, buoys and beach plants"): every sea rock in
# both looks, the broken arches, every dune plant, and the three bobbing buoys (8 frames each)
BEACH = "21_Beach_16x16_%s.png"
rocks = ["Medium_Sea_Rock_%d_Vers_%d" % (a, b) for a in (1, 2, 3, 4) for b in (1, 2)] + ["Small_Sea_Rock_1_Vers_1", "Small_Sea_Rock_2_Vers_2"]
for i, n in enumerate(rocks):
    save(dull(load(BEACH % n)), "objects/sea_rock_%d.png" % i)
for i, n in enumerate(["Big_Sea_Rock_Vers_1", "Big_Sea_Rock_Vers_2"]):
    save(dull(load(BEACH % n)), "objects/big_sea_rock_%d.png" % i)
arches = ["Broken_Arch_Sea_Rock_1_Vers_2", "Broken_Arch_Sea_Rock_2_Vers_1", "Small_Broken_Arch_Sea_Rock_1_Vers_1", "Small_Broken_Arch_Sea_Rock_3_Vers_2"]
for i, n in enumerate(arches):
    try: im = load(BEACH % n)
    except SystemExit: im = load(BEACH % n.replace("Vers_1", "Vers_1 -"))
    save(dull(im), "objects/sea_arch_%d.png" % i)
plants = ["Big_Sprout_Vers_1", "Big_Sprout_Vers_2", "Small_Sprout_1_Vers_1", "Small_Sprout_1_Vers_2", "Small_Sprout_2_Vers_1",
          "Small_Sprout_2_Vers_2", "Small_Sprout_3_Vers_1", "Small_Sprout_3_Vers_2"]
for i, n in enumerate(plants):
    save(dull(load(BEACH % n)), "objects/dune_grass_%d.png" % i)
ANIM = os.path.join(ME, "Animated_16x16", "Animated_sheets_16x16")
for b in (1, 2, 3):
    sh = Image.open(os.path.join(ANIM, "Beach_Water_Buoy_%d_16x16.png" % b)).convert("RGBA")
    nf = sh.width // 32
    for k in range(nf):
        save(dull(sh.crop((k * 32, 0, k * 32 + 32, 32))), "objects/sea_buoy_%d_f%d.png" % (b - 1, k))
    save(dull(sh.crop((0, 0, 32, 32))), "objects/sea_buoy_%d.png" % (b - 1))

json.dump({"written": written, "sizes": sizes}, open(os.path.join(HERE, "limezu_swap.json"), "w"), indent=1)
print("limezu swap: %d pictures" % len(written))
for k, v in sizes.items(): print("  %-14s %dx%d px" % (k, v[0], v[1]))
