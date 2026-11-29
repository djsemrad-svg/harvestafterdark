# The coast (Nov 29): buildings, beach props, boats, sea fish and beach-find icons.
# Run last by import_packs.py (needs SRC, OUT, save). Sources:
#   Modern Exteriors 16x16 theme singles: 21 Beach (lighthouse, beach bar, sea rocks, umbrellas, towels, plants,
#   sand castles), 11 Camping (beach cottages, life rings, buoys, fish crates, pier crates and barrels),
#   10 Vehicles (row boat, motor boat, fishing boat);
#   Daniel's Coastal Fishing v5 (18 sea fish, 18 beach finds).
import os, json, colorsys
from PIL import Image

ME = os.path.join(SRC, "modernexteriors-win", "Modern_Exteriors_16x16", "ME_Theme_Sorter_16x16")
BEACH = os.path.join(ME, "21_Beach_Singles_16x16", "21_Beach_16x16_%s.png")
CAMP = os.path.join(ME, "11_Camping_Singles_16x16", "ME_Singles_Camping_16x16_%s.png")
VEH = os.path.join(ME, "10_Vehicles_Singles_16x16", "ME_Singles_Vehicles_16x16_%s.png")
CF = os.path.join(SRC, "Coastal_Fishing_v5")


def load(p):
    return Image.open(p).convert("RGBA")


def crop(im):
    bb = im.getbbox()
    return im.crop(bb) if bb else im


def dull(im, sat=0.85, val=0.95):
    """A little less bright and saturated, like the other packs in the world."""
    im = im.copy()
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            r2, g2, b2 = colorsys.hsv_to_rgb(h, s * sat, v * val)
            px[x, y] = (int(r2 * 255), int(g2 * 255), int(b2 * 255), a)
    return im


def no_water(im):
    """Boats drawn afloat have cyan ripples under them; on the sand they go."""
    im = im.copy()
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a and b > 150 and g > 140 and r < 140:
                px[x, y] = (0, 0, 0, 0)
    return crop(im)


def hue_shift(im, pick, to_hue, sat=None):
    """Recolour pixels pick(r, g, b) says yes to, keeping their lightness."""
    im = im.copy()
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a and pick(r, g, b):
                h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
                r2, g2, b2 = colorsys.hsv_to_rgb(to_hue, s if sat is None else sat, v)
                px[x, y] = (int(r2 * 255), int(g2 * 255), int(b2 * 255), a)
    return im


n = 0
# ---------------------------------------------------------------- buildings
idx_path = os.path.join(OUT, "buildings", "index.json")
meta = json.load(open(idx_path)) if os.path.exists(idx_path) else {}
grey_roof = lambda r, g, b: abs(r - g) < 14 and abs(g - b) < 22 and b >= r and 60 < r < 150
BUILD = {
    "c_lighthouse": (crop(load(BEACH % "Example_Lighthouse")), None),
    "c_beachbar": (crop(load(BEACH % "Ship_Bar")), None),
    "c_cottage_a": (crop(load(CAMP % "Mobile_House_Small_1")), None),
    "c_cottage_b": (hue_shift(crop(load(CAMP % "Mobile_House_Small_1")), grey_roof, 0.53, 0.35), None),     # teal roof
    "c_cottage_c": (hue_shift(crop(load(CAMP % "Mobile_House_Small_1")), grey_roof, 0.02, 0.40), None),     # red roof
}
for kind, (im, _) in BUILD.items():
    im = dull(im)
    save(im, "buildings/%s.png" % kind)
    door = im.width // 2
    if kind.startswith("c_cottage"): door = 40
    meta[kind] = {"w": im.width, "h": im.height, "door": door, "nosign": True}
    n += 1
json.dump(meta, open(idx_path, "w"), indent=0)

# ---------------------------------------------------------------- objects
OBJ = {
    "rowboat": [no_water(load(VEH % "Boat_1_Left_1")), no_water(load(VEH % "Boat_1_Right_1"))],
    "motorboat": [no_water(load(VEH % "Boat_2_Left_1")), no_water(load(VEH % "Boat_2_Right_1"))],
    "fishing_boat": [no_water(load(VEH % "Boat_3_Left_1"))],
    "life_ring": [crop(load(CAMP % "Life_Buoy_1")), crop(load(CAMP % "Life_Buoy_2"))],
    "buoy": [no_water(load(CAMP % ("Buoy_%d" % i))) for i in (1, 2, 3, 4)],
    "fish_crate": [crop(load(CAMP % "Fish_Crate_1"))],
    "pier_crates": [crop(load(CAMP % ("Pier_Crates_%d" % i))) for i in (1, 2, 3)],
    "pier_barrel": [crop(load(CAMP % ("Pier_Barrel_%d" % i))) for i in (1, 2, 3)],
    "sea_rock": [crop(load(BEACH % "Medium_Sea_Rock_1_Vers_1")), crop(load(BEACH % "Medium_Sea_Rock_3_Vers_1")),
                 crop(load(BEACH % "Medium_Sea_Rock_4_Vers_1")), crop(load(BEACH % "Small_Sea_Rock_2_Vers_2"))],
    "big_sea_rock": [crop(load(BEACH % "Big_Sea_Rock_Vers_1"))],
    "dune_grass": [crop(load(BEACH % "Big_Sprout_Vers_1")), crop(load(BEACH % "Small_Sprout_2_Vers_1")), crop(load(BEACH % "Small_Sprout_3_Vers_2"))],
    "beach_umbrella": [crop(load(BEACH % "Green_Beach_Umbrella_Closed")), crop(load(BEACH % "Blue_Beach_Umbrella_Closed")),
                       crop(load(BEACH % "Blue_Beach_Umbrella_Opened")), crop(load(BEACH % "Yellow_Beach_Umbrella_Opened"))],
    "beach_towel": [crop(load(BEACH % "Grey_Beach_Towel_1")), crop(load(BEACH % "Blue_Beach_Towel_1")), crop(load(BEACH % "Multicolor_Beach_Towel_1"))],
    "sand_castle": [crop(load(BEACH % "Sand_Castle_Red_Flag_Vers_1")), crop(load(BEACH % "Sand_Castle_Blue_Flag_Vers_1"))],
    "beach_bucket": [crop(load(BEACH % "Small_Red_Bucket_Sand")), crop(load(BEACH % "Small_Blue_Bucket_Sand")), crop(load(BEACH % "Small_Green_Bucket_Sand"))],
    "beach_sign": [crop(load(BEACH % "Beach_Sign"))],
}
for t, ims in OBJ.items():
    for v, im in enumerate(ims):
        im = dull(im)
        if t in ["rowboat", "motorboat", "fishing_boat", "beach_umbrella", "beach_towel", "beach_sign"]:
            im = dull(im, 0.8, 0.92)         # left out in the weather for years
        save(im, "objects/%s_%d.png" % (t, v))
        if v == 0:
            save(im, "objects/%s.png" % t)
        n += 1

# ---------------------------------------------------------------- icons: sea fish and beach finds
SEA = ["atlantic_mackerel", "silver_sardine", "sea_herring", "bay_anchovy", "red_snapper", "sand_flounder", "atlantic_halibut",
       "striped_sea_bass", "yellowfin_tuna", "great_barracuda", "moray_eel", "spotted_dogfish", "bonnethead_shark", "moon_jellyfish",
       "reef_octopus", "market_squid", "striped_lionfish", "spiny_pufferfish"]
if os.path.isdir(CF):
    for fid in SEA:
        p = os.path.join(CF, "new_fish", "icons_16", fid + ".png")
        if os.path.exists(p):
            save(load(p), "icons/%s.png" % fid); n += 1
    for fn in sorted(os.listdir(os.path.join(CF, "beach_forage", "icons_16"))):
        if fn.endswith(".png"):
            save(load(os.path.join(CF, "beach_forage", "icons_16", fn)), "icons/" + fn); n += 1
print("coast: %d pictures" % n)
